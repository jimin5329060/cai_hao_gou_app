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

  /// App 显示名称，与 App 备案名称保持一致，用于界面标题等场景
  static const String appName = '菜好记';

  /// ICP 备案号（按备案要求在 App 显著位置展示，并链接工信部备案管理系统）
  static const String icpNumber = '粤ICP备2026214583号';

  /// 工信部备案管理系统网址，备案号点击后跳转供公众查询核对
  static const String icpQueryUrl = 'https://beian.miit.gov.cn';

  /// 内部接口联调版的统一说明文案
  ///
  /// 联调版构建只用于打通接口与验证流程，不提供在线支付，也不产生真实交易，
  /// 界面上必须如实标注，保证展示内容与备案材料一致。
  static const String integrationNotice = '内部接口联调版 · 仅供功能验证，不提供在线支付与真实交易';

  /// 【形态开关】是否启用「内部接口联调版」（公安备案期间专用）
  ///
  /// 这是全 App 唯一的形态设置，改这里一处即可整体切换，无需改动任何页面代码：
  /// - `false`（当前默认）：原有电商 UI + 原有接口。底部导航恢复
  ///   「首页 / 购物车 / 在线客服 / 我的」，菜品价格与加购、结算、订单、
  ///   收货地址、客服会话等全部按原样呈现，请求仍走既有 /api/v1 接口；
  /// - `true`：备案期间的联调版。只显示「记账 / 我的」，隐藏交易相关 UI，
  ///   首页与结算改为测试文案，记账页使用新增的 /api/v1/expenses 接口。
  ///
  /// 两种形态共用同一套 service/controller 注册，新增的记账模块只是常驻不请求，
  /// 原有接口与页面代码完整保留，所以切换是可逆的，也不影响 uat / prod。
  static const bool integrationBuildEnabled = false;

  /// 编译参数 INTEGRATION_BUILD：用于不改代码临时覆盖形态开关
  ///
  /// 未传时为空串，使用 [integrationBuildEnabled]；传入 `true`/`false` 时以它为准，
  /// 例如 `flutter build apk --flavor dev --dart-define=INTEGRATION_BUILD=true`。
  static const String _integrationBuildOverride = String.fromEnvironment(
    'INTEGRATION_BUILD',
  );

  /// 是否为「内部接口联调版」构建
  ///
  /// 首页、购物车、主框架 Tab、我的页面等所有形态分支都只读取这里，
  /// 判定优先级：编译参数 INTEGRATION_BUILD > [integrationBuildEnabled]。
  /// 需要切回原来的 UI + 接口时，确认 [integrationBuildEnabled] 为 false 即可。
  static bool get isIntegrationBuild => _integrationBuildOverride.isEmpty
      ? integrationBuildEnabled
      : _integrationBuildOverride.toLowerCase() == 'true';

  /// 界面标题：联调版带明确后缀，避免与备案名称产生歧义
  static String get pageTitle =>
      isIntegrationBuild ? '$appName · 接口联调版' : appName;

  /// 后端服务端口（FastAPI 默认 8000，仅 dev 本机地址使用）
  static const int apiPort = 8000;

  /// API 版本前缀，与后端 router.py 中的 prefix 保持一致
  static const String apiPrefix = '/api/v1';

  /// 编译参数 ENV 的值（默认 dev）
  static const String _envName = String.fromEnvironment(
    'ENV',
    defaultValue: 'dev',
  );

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
  /// ICP 备案已完成，dev 实例改走备案域名的 HTTPS 443 端口，由 nginx 反代到
  /// 127.0.0.1:8003；与 uat / prod 一样不再使用 http 明文公网 IP 直连。
  /// 因此 Android 主清单的 usesCleartextTraffic、iOS ATS 中的 134.175.61.58
  /// 例外已同步移除；客服 WebSocket 会据 https 自动派生 wss（nginx 已放行 Upgrade）。
  /// 本地调试仍可用 --dart-define=API_ORIGIN=... 覆盖（优先级最高）；
  /// API_HOST 覆盖会拼出 http 明文地址，仅适合仍放行明文的临时调试包。
  static const String devOrigin = 'https://dev-api.jfyqlgc.cn';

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

  /// 兜底版本号：仅当系统包信息读取失败时使用
  ///
  /// 正常情况下版本号由 package_info_plus 从项目构建产物读取（Android/iOS 来自
  /// pubspec.yaml 的 version，鸿蒙来自 AppScope/app.json5 的 versionName）；
  /// 该常量与 pubspec.yaml 中 `version: 1.0.0+1` 的主版本保持一致，仅作兜底。
  static const String fallbackVersion = '1.0.0';

  /// 拼接「我的」页面展示的完整版本号，规则为 `环境-项目版本号`
  ///
  /// 例如 dev 环境、项目版本 1.0.0 时展示 `dev-1.0.0`。
  /// [version] 来自 package_info_plus 读取的项目版本号。
  static String versionLabel(String version) => '${env.label}-$version';

  /// 用户服务协议网页地址（后端返回 HTML，App 用 WebView 展示）
  static String get userAgreementUrl => '$apiOrigin$apiPrefix/agreements/user';

  /// 隐私政策网页地址（后端返回 HTML，App 用 WebView 展示）
  static String get privacyPolicyUrl =>
      '$apiOrigin$apiPrefix/agreements/privacy';

  // ---------------------------------------------------------------------------
  // MQTT 实时通知配置
  // ---------------------------------------------------------------------------
  // App 作为 MQTT 订阅者，连接云端 EMQX Broker，订阅「菜品变更」主题；
  // 管理端上架 / 编辑 / 下架 / 重新上架菜品时后端会发布通知，App 收到后自动刷新列表。
  //
  // 凭据（用户名、密码）不写进仓库，通过编译参数临时传入，例如：
  // ```
  // flutter run --flavor dev -t lib/main_dev.dart \
  //   --dart-define=MQTT_ENABLED=true \
  //   --dart-define=MQTT_USERNAME=xxx \
  //   --dart-define=MQTT_PASSWORD=xxx
  // ```
  // 其余参数（主机、端口、前缀等）与后端 dev 环境保持一致，已给出默认值。

  /// 编译参数 MQTT_ENABLED：MQTT 总开关
  ///
  /// 默认关闭，避免未配置账号时 App 启动就反复重连并刷错误日志；
  /// 调试或正式启用时传 `--dart-define=MQTT_ENABLED=true`。
  static const bool mqttEnabled = bool.fromEnvironment('MQTT_ENABLED');

  /// 编译参数 MQTT_HOST：MQTT Broker 主机地址（默认值与本地 backend/.env 一致）
  static const String mqttHost = String.fromEnvironment(
    'MQTT_HOST',
    defaultValue: 'ze0e6c91.ala.cn-shenzhen.emqxsl.cn',
  );

  /// 编译参数 MQTT_PORT：MQTT Broker 端口（8883 为 MQTT over TLS 标准端口）
  static const int mqttPort = int.fromEnvironment(
    'MQTT_PORT',
    defaultValue: 8883,
  );

  /// 编译参数 MQTT_TLS：是否使用 TLS 加密连接（EMQX Serverless 必须开启）
  static const bool mqttTls = bool.fromEnvironment(
    'MQTT_TLS',
    defaultValue: true,
  );

  /// 编译参数 MQTT_USERNAME：MQTT 认证用户名（无默认值，由本地配置注入）
  static const String mqttUsername = String.fromEnvironment('MQTT_USERNAME');

  /// 编译参数 MQTT_PASSWORD：MQTT 认证密码（无默认值，由本地配置注入，禁止入库）
  static const String mqttPassword = String.fromEnvironment('MQTT_PASSWORD');

  /// 编译参数 MQTT_TOPIC_PREFIX：主题前缀，与后端发布主题保持同一命名空间
  ///
  /// 默认值与服务器 dev 环境 `/opt/caihaogou/env/dev.env` 中的
  /// `MQTT_TOPIC_PREFIX=changhaogou-dev` 一致；若连本地后端（本地 backend/.env
  /// 为 `changhaogou`）或其他环境，用 `--dart-define=MQTT_TOPIC_PREFIX=...` 覆盖。
  static const String mqttTopicPrefix = String.fromEnvironment(
    'MQTT_TOPIC_PREFIX',
    defaultValue: 'changhaogou-dev',
  );

  /// 编译参数 MQTT_QOS：订阅消息的 QoS 等级（0 / 1 / 2，默认 1 至少投递一次）
  static const int mqttQos = int.fromEnvironment('MQTT_QOS', defaultValue: 1);

  /// 菜品变更通知主题：与后端 `app/core/mqtt.py` 中 `notify_dish` 发布的主题一致
  static String get mqttDishUpdateTopic => '$mqttTopicPrefix/dish/update';

  /// CA 根证书在安装包内的资源路径（对应 pubspec.yaml 中声明的 assets 项）
  static const String mqttCaAsset = 'assets/certs/emqxsl-ca.crt';

  /// 本地 MQTT 调试配置文件资源路径（仅 debug 模式读取，含密码，禁止提交）
  ///
  /// 用于 DevEco Studio 直接运行鸿蒙工程等无法传 `--dart-define-from-file`
  /// 的场景，格式见 assets/config/README.md，加载逻辑见 MqttConfig.load。
  static const String mqttLocalConfigAsset = 'assets/config/mqtt.local.json';
}
