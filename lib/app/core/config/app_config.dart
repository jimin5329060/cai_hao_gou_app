/// 运行环境
///
/// 通过编译参数切换，默认 `dev`：
/// ```
/// flutter run --dart-define=ENV=dev
/// flutter run --dart-define=ENV=uat
/// flutter build ios --dart-define=ENV=prod
/// ```
enum AppEnv {
  /// 开发环境：默认连本机后端（模拟器按平台自动推导，真机可用 API_HOST 指定）
  dev,

  /// 联调 / 预发环境
  uat,

  /// 正式环境
  prod;

  /// 环境名称，用于界面调试信息展示
  String get label {
    switch (this) {
      case AppEnv.dev:
        return 'dev';
      case AppEnv.uat:
        return 'uat';
      case AppEnv.prod:
        return 'prod';
    }
  }

  /// 解析环境名称（不区分大小写，未知值回退到 dev）
  ///
  /// 兼容常见别名：staging → uat，production → prod。
  static AppEnv parse(String raw) {
    switch (raw.trim().toLowerCase()) {
      case 'uat':
      case 'staging':
        return AppEnv.uat;
      case 'prod':
      case 'production':
        return AppEnv.prod;
      default:
        return AppEnv.dev;
    }
  }
}

/// 应用全局配置
///
/// 集中管理 App 名称、后端地址、超时时间等常量，避免散落在各处。
/// 后端地址按「环境预设 + 临时覆盖」解析，优先级从高到低：
/// 1. `API_ORIGIN`：完整根地址，本地调试 / 公网隧道时临时指定
/// 2. `API_HOST`：仅主机地址（拼 http://主机:8000），临时连局域网后端时指定
/// 3. 当前环境（dev / uat / prod）对应的固定域名
class AppConfig {
  // 私有构造：本类只提供静态成员，禁止实例化
  AppConfig._();

  /// App 显示名称，用于界面标题等场景
  static const String appName = '菜好购';

  /// 后端服务端口（FastAPI 默认 8000，仅 dev 本机地址使用）
  static const int apiPort = 8000;

  /// API 版本前缀，与后端 router.py 中的 prefix 保持一致
  static const String apiPrefix = '/api/v1';

  /// 编译参数 ENV 的值（默认 dev）
  static const String _envName = String.fromEnvironment('ENV', defaultValue: 'dev');

  /// 当前运行环境
  ///
  /// 默认来自 `--dart-define=ENV=...`，也可以由各 flavor 入口文件
  /// （main_dev.dart / main_uat.dart / main_pro.dart）调用 [setEnv] 显式指定。
  static AppEnv _env = AppEnv.parse(_envName);

  /// 读取当前运行环境
  static AppEnv get env => _env;

  /// 设置运行环境（仅由入口文件在 runApp 之前调用）
  static void setEnv(AppEnv env) {
    _env = env;
  }

  /// 编译参数 API_ORIGIN：完整后端根地址（最高优先级，临时覆盖用）
  static const String _originOverride = String.fromEnvironment('API_ORIGIN');

  /// 编译参数 API_HOST：后端主机地址（第二优先级，dev 真机连局域网用）
  static const String _hostOverride = String.fromEnvironment('API_HOST');

  // ---------------------------------------------------------------------------
  // 各环境后端根地址配置
  // ---------------------------------------------------------------------------
  /// dev（开发）环境后端根地址
  ///
  /// 【临时方案】dev-api.jfyqlgc.cn 域名备案尚未下来，直接访问会被腾讯云拦截并跳转到
  /// dnspod 拦截页，因此暂时改用服务器公网 IP + 端口直连 dev 实例。
  /// 该地址已实测 /health 返回 {"status":"ok"}；由于是 http 明文地址，需要客户端放行明文流量：
  /// - Android 主 manifest 已开启 android:usesCleartextTraffic="true"
  /// - iOS Info.plist 已为 134.175.61.58 配置 ATS 例外（上线前需移除）
  /// 备案完成、域名恢复可访问后，务必把这里改回 https://dev-api.jfyqlgc.cn。
  /// 本地调试仍可用 --dart-define=API_ORIGIN=... 覆盖（优先级最高，不受此默认值影响）。
  static const String devOrigin = 'http://134.175.61.58:8003';

  /// uat（预发）环境后端根地址
  ///
  /// 域名已解析到腾讯云服务器 134.175.61.58，对应服务器上的 uat 实例。
  static const String uatOrigin = 'https://uat-api.jfyqlgc.cn';

  /// prod（正式）环境后端根地址
  ///
  /// 域名已解析到腾讯云服务器 134.175.61.58，对应服务器上的 prod 实例。
  static const String prodOrigin = 'https://api.jfyqlgc.cn';

  /// 当前后端根地址（不含版本前缀），健康检查 /health 直接挂在这里
  ///
  /// 解析优先级：API_ORIGIN > API_HOST > ENV 预设地址。
  static String get apiOrigin {
    if (_originOverride.isNotEmpty) {
      return _trimTrailingSlash(_originOverride);
    }
    if (_hostOverride.isNotEmpty) {
      return 'http://$_hostOverride:$apiPort';
    }
    switch (env) {
      case AppEnv.dev:
        return _trimTrailingSlash(devOrigin);
      case AppEnv.uat:
        return _trimTrailingSlash(uatOrigin);
      case AppEnv.prod:
        return _trimTrailingSlash(prodOrigin);
    }
  }

  /// 去掉地址末尾的斜杠，避免拼出 `https://xxx//api/v1`
  static String _trimTrailingSlash(String url) {
    if (url.endsWith('/')) {
      return url.substring(0, url.length - 1);
    }
    return url;
  }

  /// 业务接口根地址，Dio 的 baseUrl 用它，业务层只写相对路径
  static String get apiBaseUrl => '$apiOrigin$apiPrefix';

  /// 建立连接的超时时间
  static const Duration connectTimeout = Duration(seconds: 10);

  /// 接收响应的超时时间（图片上传等稍慢场景留足余量）
  static const Duration receiveTimeout = Duration(seconds: 20);
}
