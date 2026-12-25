import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import '../config/app_config.dart';

/// MQTT 运行时连接配置
///
/// 负责把「配置来源」统一成一个对象给 [MqttService] 使用，支持两种来源：
/// 1. 本地资源文件 `assets/config/mqtt.local.json`：仅 debug 模式生效，
///    用于 DevEco Studio 直接运行鸿蒙工程等无法传递 `--dart-define-from-file`
///    的场景（该文件含账号密码，已在 .gitignore 中忽略，绝不提交）；
/// 2. 编译期 `--dart-define` 参数（AppConfig 中的默认值）：release / profile
///    以及没有本地配置文件时使用。
///
/// 每次启动只加载一次，后续连接与重连都复用同一份配置。test
class MqttConfig {
  /// 构造 MQTT 配置
  const MqttConfig({
    required this.enabled,
    required this.host,
    required this.port,
    required this.tls,
    required this.username,
    required this.password,
    required this.topicPrefix,
    required this.qos,
    required this.caAsset,
  });

  /// 是否启用 MQTT 实时通知
  final bool enabled;

  /// MQTT Broker 主机地址
  final String host;

  /// MQTT Broker 端口
  final int port;

  /// 是否使用 TLS 加密连接
  final bool tls;

  /// 认证用户名
  final String username;

  /// 认证密码
  final String password;

  /// 主题前缀（与后端发布主题的命名空间一致）
  final String topicPrefix;

  /// 订阅消息的 QoS 等级（0 / 1 / 2）
  final int qos;

  /// CA 根证书在安装包内的资源路径
  final String caAsset;

  /// 菜品变更通知主题（与后端 `notify_dish` 发布的主题一致）
  String get dishUpdateTopic => '$topicPrefix/dish/update';

  /// 是否具备连接 Broker 所需的账号密码
  bool get hasCredentials => username.isNotEmpty && password.isNotEmpty;

  /// 使用编译期 `--dart-define` 参数构造配置
  ///
  /// 作为本地配置文件缺失或非 debug 模式下的兜底来源。
  factory MqttConfig.fromEnvironment() {
    return MqttConfig(
      enabled: AppConfig.mqttEnabled,
      host: AppConfig.mqttHost,
      port: AppConfig.mqttPort,
      tls: AppConfig.mqttTls,
      username: AppConfig.mqttUsername,
      password: AppConfig.mqttPassword,
      topicPrefix: AppConfig.mqttTopicPrefix,
      qos: AppConfig.mqttQos,
      caAsset: AppConfig.mqttCaAsset,
    );
  }

  /// 加载 MQTT 配置（异步）
  ///
  /// 规则：
  /// - 非 debug 模式（release / profile）直接使用编译期参数，避免把本地调试
  ///   凭据误用于正式包（即使资源文件被打进包内也不会读取）；
  /// - debug 模式先尝试读取 `assets/config/mqtt.local.json`，文件不存在或
  ///   解析失败时静默回退到编译期参数；
  /// - 文件内字段缺失时，逐项回退到编译期参数的默认值。
  static Future<MqttConfig> load() async {
    final MqttConfig fallback = MqttConfig.fromEnvironment();
    if (!kDebugMode) {
      return fallback;
    }
    try {
      final String raw = await rootBundle.loadString(
        AppConfig.mqttLocalConfigAsset,
        cache: false,
      );
      final Object? decoded = jsonDecode(raw);
      if (decoded is! Map<String, dynamic>) {
        debugPrint('[MQTT] 本地配置文件格式不是 JSON 对象，改用编译期参数');
        return fallback;
      }
      final MqttConfig config = MqttConfig(
        enabled: _readBool(decoded, 'MQTT_ENABLED', fallback.enabled),
        host: _readString(decoded, 'MQTT_HOST', fallback.host),
        port: _readInt(decoded, 'MQTT_PORT', fallback.port),
        tls: _readBool(decoded, 'MQTT_TLS', fallback.tls),
        username: _readString(decoded, 'MQTT_USERNAME', fallback.username),
        password: _readString(decoded, 'MQTT_PASSWORD', fallback.password),
        topicPrefix: _readString(
          decoded,
          'MQTT_TOPIC_PREFIX',
          fallback.topicPrefix,
        ),
        qos: _readInt(decoded, 'MQTT_QOS', fallback.qos),
        caAsset: fallback.caAsset,
      );
      debugPrint(
        '[MQTT] 已加载本地配置文件 ${AppConfig.mqttLocalConfigAsset}',
      );
      return config;
    } catch (_) {
      // 资源不存在（未创建本地配置文件）或 JSON 解析失败时回退，不中断启动
      debugPrint('[MQTT] 未找到本地配置文件，使用编译期参数');
      return fallback;
    }
  }

  /// 读取字符串字段：字段不存在或为空串时返回 [fallback]
  static String _readString(
    Map<String, dynamic> json,
    String key,
    String fallback,
  ) {
    final Object? value = json[key];
    if (value == null) {
      return fallback;
    }
    final String text = value.toString();
    return text.isEmpty ? fallback : text;
  }

  /// 读取布尔字段：兼容 true/false、1/0 以及对应字符串写法
  static bool _readBool(
    Map<String, dynamic> json,
    String key,
    bool fallback,
  ) {
    final Object? value = json[key];
    if (value is bool) {
      return value;
    }
    if (value is num) {
      return value != 0;
    }
    if (value == null) {
      return fallback;
    }
    final String text = value.toString().trim().toLowerCase();
    if (text == 'true' || text == '1') {
      return true;
    }
    if (text == 'false' || text == '0') {
      return false;
    }
    return fallback;
  }

  /// 读取整数字段：兼容数字与数字字符串，非法值回退默认值
  static int _readInt(Map<String, dynamic> json, String key, int fallback) {
    final Object? value = json[key];
    if (value is int) {
      return value;
    }
    if (value == null) {
      return fallback;
    }
    return int.tryParse(value.toString().trim()) ?? fallback;
  }
}
