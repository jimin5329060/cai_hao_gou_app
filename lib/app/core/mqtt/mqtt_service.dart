import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;
import 'package:get/get.dart';
import 'package:mqtt_client/mqtt_client.dart';
import 'package:mqtt_client/mqtt_server_client.dart';

import 'mqtt_config.dart';

/// MQTT 实时通知服务
///
/// 职责：作为 MQTT 订阅者连接云端 EMQX Broker，订阅「菜品变更」主题
/// （如 `changhaogou-dev/dish/update`）。管理端上架 / 编辑 / 下架 / 重新上架菜品后，
/// 后端会向该主题发布一条 JSON 通知，本服务解析后通过 [onDishUpdated] 回调
/// 通知全局单例 [HomeController] 重新拉取菜品列表，实现 App 端自动刷新。
///
/// 设计要点：
/// 1. 消息只作为「刷新信号」，不直接携带菜品数据，收到后统一再请求一次接口，
///    保证与后端数据库一致；
/// 2. 连接为长连接，开启库自带的自动重连与重连后自动重新订阅；
/// 3. 首次连接失败（如 App 启动时瞬时断网）时，由本服务每 10 秒重试一次；
/// 4. 不开启 mqtt_client 的底层日志，因为其认证日志会打印明文密码；
/// 5. 配置来源见 [MqttConfig]：debug 模式优先读取本地资源
///    `assets/config/mqtt.local.json`（适配 DevEco 直接运行等无法传编译参数的场景），
///    否则使用 `--dart-define` 编译期参数；未启用时不做任何网络操作。
class MqttService extends GetxService {
  /// 构造 MQTT 服务
  ///
  /// [onDishUpdated] 为菜品变更后的刷新回调，由 InitialBinding 传入
  /// `HomeController.refreshDishes`，避免本服务直接依赖首页控制器。
  MqttService({required Future<void> Function() onDishUpdated})
      : _onDishUpdated = onDishUpdated;

  /// 菜品变更通知到达时执行的刷新回调
  final Future<void> Function() _onDishUpdated;

  /// 当前生效的 MQTT 配置（onInit 异步加载完成后赋值）
  MqttConfig? _config;

  /// 当前 MQTT 客户端（未连接时为 null）
  MqttServerClient? _client;

  /// 订阅客户端消息流的监听句柄，销毁时用于取消监听
  StreamSubscription<List<MqttReceivedMessage<MqttMessage>>>? _updatesSub;

  /// 首次连接失败后的重试定时器
  Timer? _retryTimer;

  /// 是否已销毁：销毁后不再发起连接或重试，防止异步回调继续操作
  bool _disposed = false;

  /// 是否正在执行一次连接流程：防止并发重复连接
  bool _connecting = false;

  /// 当前是否处于已连接状态
  bool get isConnected =>
      _client?.connectionStatus?.state == MqttConnectionState.connected;

  /// 生命周期初始化
  ///
  /// GetX 创建本服务后自动调用：异步加载配置，未开启 MQTT 开关时只打印
  /// 一行提示并返回，已开启时立即发起首次连接（不阻塞 UI）。
  @override
  void onInit() {
    super.onInit();
    unawaited(_bootstrap());
  }

  /// 启动引导：加载配置并决定是否发起连接
  ///
  /// 先等待 [MqttConfig.load] 读取本地调试配置或编译期参数，加载完成后再
  /// 设置 [_config]；若服务在加载期间被销毁则直接放弃。
  Future<void> _bootstrap() async {
    final MqttConfig config = await MqttConfig.load();
    if (_disposed) {
      return;
    }
    _config = config;
    if (!config.enabled) {
      debugPrint('[MQTT] 未启用（MQTT_ENABLED=false），跳过连接');
      return;
    }
    await connect();
  }

  /// 建立 MQTT 连接并订阅菜品变更主题
  ///
  /// 流程：
  /// 1. 校验开关 / 并发 / 凭据；
  /// 2. 加载 TLS 所需的 CA 根证书，构建安全上下文；
  /// 3. 创建客户端并配置自动重连、心跳、超时；
  /// 4. 调用 connect 使用用户名密码认证；
  /// 5. 连接成功后监听消息流并订阅主题；
  /// 6. 任一步骤失败则清理客户端并安排 10 秒后重试。
  Future<void> connect() async {
    final MqttConfig? config = _config;
    // 配置尚未加载完成、已销毁、正在连接、已连接时都不重复发起
    if (config == null || _disposed || _connecting || isConnected) {
      return;
    }
    // 没有配置认证凭据时直接跳过，避免对 Broker 发起无意义的认证请求
    if (!config.hasCredentials) {
      debugPrint(
        '[MQTT] 缺少认证凭据（MQTT_USERNAME / MQTT_PASSWORD），跳过连接',
      );
      return;
    }

    _connecting = true;
    _retryTimer?.cancel();
    _retryTimer = null;

    try {
      // 先清理可能残留的旧客户端，保证同一时刻只有一个连接
      await _releaseClient();
      if (_disposed) {
        return;
      }

      // 开启 TLS 时加载内置 CA 证书，构建只信任该 CA 的安全上下文
      final SecurityContext? securityContext = config.tls
          ? await _buildSecurityContext(config.caAsset)
          : null;
      if (_disposed) {
        return;
      }

      final MqttServerClient client = _createClient(config, securityContext);
      _client = client;

      debugPrint(
        '[MQTT] 正在连接 ${config.host}:${config.port}'
        '（TLS=${config.tls}）...',
      );
      final MqttClientConnectionStatus? status = await client.connect(
        config.username,
        config.password,
      );
      if (_disposed) {
        // 连接过程中服务被销毁：立刻断开，避免泄漏连接
        await _releaseClient();
        return;
      }
      if (status == null ||
          status.state != MqttConnectionState.connected) {
        debugPrint(
          '[MQTT] 连接失败：state=${status?.state}, '
          'returnCode=${status?.returnCode}',
        );
        await _releaseClient();
        _scheduleRetry();
        return;
      }

      // 连接成功后再监听消息流并订阅主题，避免在未连接状态下抛出异常
      _updatesSub = client.updates?.listen(
        _handleMessages,
        onError: (Object error) {
          debugPrint('[MQTT] 消息流出错：$error');
        },
      );
      client.subscribe(config.dishUpdateTopic, _resolveQos(config.qos));
      debugPrint(
        '[MQTT] 订阅请求已发送：${config.dishUpdateTopic}'
        '（QoS=${config.qos}）',
      );
    } catch (error, stackTrace) {
      // 网络不可达、TLS 握手失败、认证失败等都会走到这里，记录后安排重试
      debugPrint('[MQTT] 连接异常：$error');
      debugPrint('[MQTT] 异常堆栈：$stackTrace');
      await _releaseClient();
      _scheduleRetry();
    } finally {
      _connecting = false;
    }
  }

  /// 创建并配置 MQTT 客户端
  ///
  /// [config] 提供 Broker 地址、端口与 TLS 开关；
  /// [securityContext] 为自定义 CA 构建的安全上下文，非 TLS 时为 null。
  /// 客户端 ID 每次连接随机生成，避免多台设备 / 多个调试端互相顶掉；
  /// 开启 autoReconnect 与 resubscribeOnAutoReconnect，网络恢复后自动重连
  /// 并恢复订阅；keepAlive 设为 30 秒以维持长连接。
  MqttServerClient _createClient(
    MqttConfig config,
    SecurityContext? securityContext,
  ) {
    final String clientId =
        'chg_${DateTime.now().millisecondsSinceEpoch}_${Random().nextInt(0xFFFF)}';
    final MqttServerClient client = MqttServerClient.withPort(
      config.host,
      clientId,
      config.port,
    )
      ..keepAlivePeriod = 30
      ..connectTimeoutPeriod = 5000
      ..connectionTimeout = 10000
      ..autoReconnect = true
      ..resubscribeOnAutoReconnect = true
      // 关闭底层日志：mqtt_client 的认证日志会输出明文密码，禁止开启
      ..logging(on: false);

    // 仅 TLS 模式设置 secure 与安全上下文
    if (config.tls) {
      client.secure = true;
      if (securityContext != null) {
        client.securityContext = securityContext;
      }
    }

    // 连接与断线回调：只用于打印调试日志，便于排查联调问题
    client.onConnected = () {
      debugPrint('[MQTT] 已连接 Broker');
    };
    client.onSubscribed = (String topic) {
      debugPrint('[MQTT] 订阅成功：$topic');
    };
    client.onDisconnected = () {
      debugPrint('[MQTT] 连接已断开');
    };
    client.onAutoReconnect = () {
      debugPrint('[MQTT] 网络异常，正在自动重连...');
    };
    client.onAutoReconnected = () {
      debugPrint('[MQTT] 自动重连成功，订阅已自动恢复');
    };
    return client;
  }

  /// 加载内置 CA 证书并构建 TLS 安全上下文
  ///
  /// [caAsset] 为 CA 根证书在安装包内的资源路径。从安装包资源读取 EMQX
  /// Serverless 的 CA 根证书，创建不加载系统根证书的 [SecurityContext]
  /// 并只信任该 CA，确保连接的是真正的 Broker。
  /// 加载失败时返回 null（退回系统默认信任库），仅打印错误日志不中断流程。
  Future<SecurityContext?> _buildSecurityContext(String caAsset) async {
    try {
      final ByteData certificate = await rootBundle.load(caAsset);
      final SecurityContext context = SecurityContext(withTrustedRoots: false);
      context.setTrustedCertificatesBytes(certificate.buffer.asUint8List());
      return context;
    } catch (error) {
      debugPrint('[MQTT] 加载 CA 证书失败（$caAsset）：$error');
      return null;
    }
  }

  /// 把配置中的整数 QoS 转换为 mqtt_client 的枚举值
  ///
  /// [qosValue] 为 0 / 1 / 2：0 → 最多一次，1 → 至少一次（默认），
  /// 2 → 恰好一次，其他非法值统一回退为至少一次，避免订阅失败。
  MqttQos _resolveQos(int qosValue) {
    switch (qosValue) {
      case 0:
        return MqttQos.atMostOnce;
      case 2:
        return MqttQos.exactlyOnce;
      default:
        return MqttQos.atLeastOnce;
    }
  }

  /// 处理收到的 MQTT 消息列表
  ///
  /// 只处理 PUBLISH 类型消息：把 payload 字节按 UTF-8 解码为 JSON，
  /// 当 `type == "dish_updated"` 时触发菜品列表刷新；其他类型（如后续的
  /// 订单状态通知）或格式异常的消息直接忽略，不影响连接稳定性。
  void _handleMessages(List<MqttReceivedMessage<MqttMessage>> messages) {
    for (final MqttReceivedMessage<MqttMessage> received in messages) {
      final MqttMessage message = received.payload;
      if (message is! MqttPublishMessage) {
        continue;
      }
      final String body = utf8.decode(
        message.payload.message,
        allowMalformed: true,
      );
      debugPrint('[MQTT] 收到消息 topic=${received.topic} payload=$body');
      try {
        final Object? decoded = jsonDecode(body);
        if (decoded is! Map<String, dynamic>) {
          continue;
        }
        if (decoded['type'] != 'dish_updated') {
          continue;
        }
        final String action = decoded['action']?.toString() ?? 'unknown';
        final Object? dishId = decoded['dishId'];
        debugPrint('[MQTT] 菜品变更通知 action=$action dishId=$dishId，开始刷新列表');
        unawaited(_refreshDishes(action));
      } catch (error) {
        debugPrint('[MQTT] 消息解析失败：$error');
      }
    }
  }

  /// 执行菜品列表刷新回调
  ///
  /// 独立成方法并吞掉异常：刷新失败只记录日志，不能让异常冒泡到
  /// MQTT 消息流导致监听被取消。
  Future<void> _refreshDishes(String action) async {
    try {
      await _onDishUpdated();
      debugPrint('[MQTT] 菜品列表刷新完成（action=$action）');
    } catch (error) {
      debugPrint('[MQTT] 菜品列表刷新失败：$error');
    }
  }

  /// 安排 10 秒后重试首次连接
  ///
  /// 库自带的自动重连只覆盖「连接成功后又断开」的场景，初始连接失败
  /// （如 App 冷启动时无网络）需要本服务自行定时重试。已有待执行定时器
  /// 或服务已销毁时不重复安排。
  void _scheduleRetry() {
    if (_disposed || _retryTimer != null) {
      return;
    }
    final Duration delay = Duration(seconds: 10);
    debugPrint('[MQTT] ${delay.inSeconds} 秒后重试连接');
    _retryTimer = Timer(delay, () {
      _retryTimer = null;
      connect();
    });
  }

  /// 释放当前客户端及其监听
  ///
  /// 依次取消消息流监听、断开连接、清空引用；断开前先移除回调，
  /// 避免释放过程触发 onDisconnected 打印误导性日志。
  Future<void> _releaseClient() async {
    await _updatesSub?.cancel();
    _updatesSub = null;
    final MqttServerClient? client = _client;
    _client = null;
    if (client == null) {
      return;
    }
    client.onConnected = null;
    client.onDisconnected = null;
    client.onAutoReconnect = null;
    client.onAutoReconnected = null;
    try {
      client.disconnect();
    } catch (error) {
      debugPrint('[MQTT] 释放客户端时出错：$error');
    }
  }

  /// 生命周期销毁
  ///
  /// GetX 回收本服务时调用：标记已销毁、取消重试定时器并断开连接，
  /// 确保不会有残留的网络连接或定时器。
  @override
  void onClose() {
    _disposed = true;
    _retryTimer?.cancel();
    _retryTimer = null;
    unawaited(_releaseClient());
    super.onClose();
  }
}
