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

  /// 首页（主框架：底部导航切换 首页 / 购物车 / 在线客服 / 我的）
  static const String home = '/home';

  /// 结算页（从购物车进入，选择送达时间并填写备注后提交订单）
  static const String checkout = '/checkout';

  /// 我的订单（展示当前登录用户的订单列表与状态）
  static const String orders = '/orders';

  /// 收货地址列表（管理态可增删改默认；结算页以 selectMode 进入可做选择）
  static const String address = '/address';

  /// 新增 / 编辑收货地址（arguments 传 `{'address': 地址或null}`）
  static const String addressEdit = '/address/edit';

  /// 协议网页（WebView 展示用户协议 / 隐私政策）
  ///
  /// 跳转时通过 arguments 传入 `{'title': 标题, 'url': 网页地址}`。
  static const String agreement = '/agreement';
}
