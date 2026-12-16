import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:web_socket_channel/web_socket_channel.dart';

import '../config/app_config.dart';

/// 客服 WebSocket 连接状态
enum CsSocketState {
  /// 未连接（断线待重连）
  disconnected,

  /// 正在连接
  connecting,

  /// 已连接
  connected,
}

/// 客服 WebSocket 长连接封装
///
/// 职责：
/// 1. 每次连接前通过 [ticketProvider] 领取短时票据，拼出 ws/wss 地址；
/// 2. 监听服务端推送事件（message / conversation / connected / pong）；
/// 3. 每 25 秒发送一次 ping 心跳；
/// 4. 连接断开或失败后按指数退避自动重连（最长 10 秒）；
/// 5. 断线重连成功后回调 [onReconnected]，由业务层通过 REST 补拉遗漏消息。
///
/// 使用纯 Dart 的 web_socket_channel，鸿蒙/Android/iOS 均无需原生插件。
class CustomerServiceSocket {
  /// 构造客服 WebSocket 封装
  ///
  /// [ticketProvider] 领取短时连接票据；[onEvent] 推送事件回调；
  /// [onStateChanged] 连接状态变化回调；[onReconnected] 断线重连成功回调。
  CustomerServiceSocket({
    required this.ticketProvider,
    required this.onEvent,
    required this.onStateChanged,
    this.onReconnected,
  });

  /// 领取短时票据的函数
  final Future<String> Function() ticketProvider;

  /// 服务端推送事件回调
  final void Function(Map<String, dynamic> event) onEvent;

  /// 连接状态变化回调
  final void Function(CsSocketState state) onStateChanged;

  /// 断线重连成功后的回调（用于补拉遗漏消息）
  final VoidCallback? onReconnected;

  /// 当前底层通道
  WebSocketChannel? _channel;

  /// 消息流订阅句柄
  StreamSubscription<dynamic>? _subscription;

  /// 心跳定时器
  Timer? _heartbeatTimer;

  /// 重连定时器
  Timer? _reconnectTimer;

  /// 是否正在建立连接（防止重复并发连接）
  bool _connecting = false;

  /// 是否已销毁（销毁后不再重连与回调）
  bool _disposed = false;

  /// 连续重连次数（用于指数退避）
  int _retryCount = 0;

  /// 是否曾经成功连接过（用于判断本次连接是否为「断线重连」）
  bool _hasConnected = false;

  /// 当前对外状态
  CsSocketState _state = CsSocketState.disconnected;

  /// 当前连接状态
  CsSocketState get state => _state;

  /// 更新连接状态并通知外部（相同时不重复通知）
  void _setState(CsSocketState next) {
    if (_state == next) {
      return;
    }
    _state = next;
    onStateChanged(next);
  }

  /// 发起连接；已连接/连接中/已销毁时直接忽略
  Future<void> connect() async {
    if (_disposed || _connecting || _state == CsSocketState.connected) {
      return;
    }
    _connecting = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    _setState(CsSocketState.connecting);

    try {
      final String ticket = await ticketProvider();
      if (_disposed) {
        return;
      }
      if (ticket.isEmpty) {
        throw StateError('无法获取客服连接票据');
      }
      final Uri origin = Uri.parse(AppConfig.apiOrigin);
      final Uri uri = origin.replace(
        scheme: origin.scheme == 'https' ? 'wss' : 'ws',
        path: '/api/v1/ws/customer-service',
        queryParameters: <String, String>{'ticket': ticket},
      );
      final WebSocketChannel channel = WebSocketChannel.connect(uri);
      _channel = channel;
      // 等待握手完成，握手失败会抛异常进入重连流程
      await channel.ready;
      if (_disposed) {
        await _closeChannel();
        return;
      }
      _setState(CsSocketState.connected);
      _retryCount = 0;
      final bool isReconnect = _hasConnected;
      _hasConnected = true;
      _listen(channel);
      _startHeartbeat();
      if (isReconnect) {
        onReconnected?.call();
      }
    } catch (error) {
      debugPrint('[CS-WS] 连接失败：$error');
      await _closeChannel();
      if (!_disposed) {
        // 先结束「连接中」标记，否则 _scheduleReconnect 会误以为仍在连接而跳过重连
        _connecting = false;
        _setState(CsSocketState.disconnected);
        _scheduleReconnect();
      }
    } finally {
      _connecting = false;
    }
  }

  /// 监听底层通道消息流
  void _listen(WebSocketChannel channel) {
    _subscription?.cancel();
    _subscription = channel.stream.listen(
      (dynamic raw) {
        if (_disposed) {
          return;
        }
        try {
          final Object? decoded = jsonDecode(raw as String);
          if (decoded is Map) {
            onEvent(Map<String, dynamic>.from(decoded));
          }
        } catch (_) {
          // 忽略无法解析的推送内容
        }
      },
      onError: (Object error) {
        debugPrint('[CS-WS] 消息流出错：$error');
        _handleDisconnect();
      },
      onDone: _handleDisconnect,
      cancelOnError: true,
    );
  }

  /// 处理连接断开：清理通道、更新状态并安排重连
  void _handleDisconnect() {
    if (_disposed) {
      return;
    }
    _closeChannel();
    _setState(CsSocketState.disconnected);
    _scheduleReconnect();
  }

  /// 启动心跳：每 25 秒发送一次 ping
  void _startHeartbeat() {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = Timer.periodic(const Duration(seconds: 25), (_) {
      if (_disposed || _state != CsSocketState.connected) {
        return;
      }
      try {
        _channel?.sink.add(jsonEncode(<String, String>{'type': 'ping'}));
      } catch (_) {
        // 发送失败由通道 onDone/onError 触发断线处理
      }
    });
  }

  /// 安排断线重连（指数退避，间隔 1s、2s、4s… 最长 10s）
  void _scheduleReconnect() {
    if (_disposed || _reconnectTimer != null || _connecting) {
      return;
    }
    final int seconds = 1 << _retryCount.clamp(0, 4);
    final int delaySeconds = seconds > 10 ? 10 : seconds;
    _retryCount += 1;
    _reconnectTimer = Timer(Duration(seconds: delaySeconds), () {
      _reconnectTimer = null;
      connect();
    });
  }

  /// 关闭当前通道与相关定时器（不修改 disposed 标记）
  Future<void> _closeChannel() async {
    _heartbeatTimer?.cancel();
    _heartbeatTimer = null;
    final StreamSubscription<dynamic>? sub = _subscription;
    _subscription = null;
    await sub?.cancel();
    final WebSocketChannel? channel = _channel;
    _channel = null;
    if (channel != null) {
      try {
        await channel.sink.close();
      } catch (_) {
        // 忽略关闭已断开通道的异常
      }
    }
  }

  /// 主动销毁：停止重连、关闭连接、不再触发任何回调
  Future<void> dispose() async {
    _disposed = true;
    _reconnectTimer?.cancel();
    _reconnectTimer = null;
    await _closeChannel();
    _state = CsSocketState.disconnected;
  }
}
