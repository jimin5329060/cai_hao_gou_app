/// 路由名称常量表
///
/// 所有页面跳转都用这里的常量（如 `Get.toNamed(AppRoutes.splash)`），
/// 避免手写字符串导致的拼写错误，也方便后续统一改路径。
class AppRoutes {
  // 私有构造：只读常量表，禁止实例化
  AppRoutes._();

  /// 启动页（检查后端可用性）
  static const String splash = '/splash';

  /// 登录页
  static const String login = '/login';

  /// 注册页
  static const String register = '/register';

  /// 首页（当前为登录后的占位页）
  static const String home = '/home';
}
