import 'package:flutter/foundation.dart';

/// 应用全局配置
///
/// 集中管理 App 名称、后端地址、超时时间等常量，避免散落在各处。
/// 后端地址支持通过编译参数覆盖，例如：
/// ```
/// flutter run --dart-define=API_HOST=192.168.1.10
/// ```
/// 这样真机调试（手机与电脑同一局域网）时无需改代码。
class AppConfig {
  // 私有构造：本类只提供静态成员，禁止实例化
  AppConfig._();

  /// App 显示名称，用于界面标题等场景
  static const String appName = '菜好购';

  /// 后端服务端口（FastAPI 默认 8000）
  static const int apiPort = 8000;

  /// API 版本前缀，与后端 router.py 中的 prefix 保持一致
  static const String apiPrefix = '/api/v1';

  /// 编译期传入的主机地址（为空表示未覆盖，走默认逻辑）
  static const String _hostOverride = String.fromEnvironment('API_HOST');

  /// 后端主机地址
  ///
  /// 不同运行环境访问本机服务的方式不同：
  /// - Android 模拟器：宿主机固定映射为 10.0.2.2
  /// - iOS 模拟器 / 桌面端：直接用 127.0.0.1
  /// - 真机（含鸿蒙）：必须通过 --dart-define=API_HOST=局域网IP 指定
  static String get apiHost {
    if (_hostOverride.isNotEmpty) {
      return _hostOverride;
    }
    if (kIsWeb) {
      return '127.0.0.1';
    }
    if (defaultTargetPlatform == TargetPlatform.android) {
      return '10.0.2.2';
    }
    return '127.0.0.1';
  }

  /// 后端根地址（不含版本前缀），健康检查 /health 直接挂在这里
  static String get apiOrigin => 'http://$apiHost:$apiPort';

  /// 业务接口根地址，Dio 的 baseUrl 用它，业务层只写相对路径
  static String get apiBaseUrl => '$apiOrigin$apiPrefix';

  /// 建立连接的超时时间
  static const Duration connectTimeout = Duration(seconds: 10);

  /// 接收响应的超时时间（图片上传等稍慢场景留足余量）
  static const Duration receiveTimeout = Duration(seconds: 20);
}
