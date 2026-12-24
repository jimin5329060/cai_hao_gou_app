import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../cart/cart_controller.dart';
import '../expense/expense_page.dart';
import '../cart/cart_page.dart';
import '../customer_service/customer_service_controller.dart';
import '../customer_service/customer_service_page.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';

/// 主框架页面（底部导航：首页 / 购物车 / 在线客服 / 我的）
///
/// 登录成功后进入的页面，使用 IndexedStack 保留各 Tab 的状态：
/// - 首页：菜品列表，MQTT 收到菜品变更通知后仍会自动刷新
/// - 购物车：服务端购物车，角标显示有效菜品总件数
/// - 在线客服：用户与平台客服的长期会话聊天页，角标显示管理端回复的未读消息数
/// - 我的：个人资料、头像/昵称修改、用户协议、版本号与退出登录
class MainPage extends StatefulWidget {
  /// 构造主框架页面
  const MainPage({super.key});

  /// 创建主框架状态
  @override
  State<MainPage> createState() => _MainPageState();
}

/// 主框架页面状态
class _MainPageState extends State<MainPage> {
  /// 当前选中的 Tab 下标：0 首页，1 购物车，2 在线客服，3 我的
  int _currentIndex = 0;

  /// 「在线客服」Tab 下标（放在购物车后面）
  static const int _customerServiceTabIndex = 2;

  /// 「购物车」Tab 下标（切换时触发购物车实时对账刷新）
  static const int _cartTabIndex = 1;

  /// 四个 Tab 对应的页面（正式业务形态，常驻不销毁，保留滚动位置与状态）
  static const List<Widget> _pages = <Widget>[
    HomePage(),
    CartPage(),
    CustomerServicePage(),
    ProfilePage(),
  ];

  /// 联调版 Tab 页面：只保留「记账」「我的」，不呈现购物车/客服等交易链路
  ///
  /// 原有页面代码完整保留，实际使用哪套 Tab 由统一开关
  /// [AppConfig.isIntegrationBuild] 决定（设置位于 AppConfig.integrationBuildEnabled，
  /// 也可用构建参数 INTEGRATION_BUILD 覆盖）；当前默认关闭，即走 [_pages] 原电商形态。
  static const List<Widget> _integrationPages = <Widget>[
    ExpensePage(),
    ProfilePage(),
  ];

  /// 联调版底部导航项
  static const List<BottomNavigationBarItem> _integrationItems =
      <BottomNavigationBarItem>[
        BottomNavigationBarItem(
          icon: Icon(Icons.receipt_long_outlined),
          activeIcon: Icon(Icons.receipt_long),
          label: '记账',
        ),
        BottomNavigationBarItem(
          icon: Icon(Icons.person_outline_rounded),
          activeIcon: Icon(Icons.person_rounded),
          label: '我的',
        ),
      ];

  /// 切换底部导航 Tab
  ///
  /// - 切到购物车 Tab 时主动向服务端重新拉取一次购物车：
  ///   服务端会按当前菜品表实时对账单价、上下架与库存，
  ///   避免管理端改价/下架后本地仍展示进入页面时缓存的旧数据；
  /// - 切换在线客服 Tab 时同步激活状态：进入时标记已读清空未读角标，
  ///   离开后仍由全局客服控制器保持 WebSocket 连接以持续更新未读数。
  void _onTabChanged(int index) {
    if (index == _currentIndex) {
      return;
    }
    final CustomerServiceController customerService =
        Get.find<CustomerServiceController>();
    setState(() {
      _currentIndex = index;
    });
    customerService.setTabActive(index == _customerServiceTabIndex);
    // 联调版没有购物车 Tab，避免下标 1（我的）误触发购物车对账刷新
    if (!AppConfig.isIntegrationBuild && index == _cartTabIndex) {
      Get.find<CartController>().loadCart();
    }
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final CartController cart = Get.find<CartController>();
    final CustomerServiceController customerService =
        Get.find<CustomerServiceController>();

    return Scaffold(
      // IndexedStack 只显示当前 Tab，但会保留另外三个 Tab 的 State
      body: IndexedStack(
        index: _currentIndex,
        children: AppConfig.isIntegrationBuild ? _integrationPages : _pages,
      ),
      // Obx 同时监听购物车件数与客服未读数，任一变化都会即时刷新底部角标
      bottomNavigationBar: Obx(() {
        final int count = cart.totalQuantity.value;
        final int unread = customerService.unreadCount;
        return BottomNavigationBar(
          currentIndex: _currentIndex,
          onTap: _onTabChanged,
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          selectedItemColor: AppTheme.brandGreen,
          unselectedItemColor: AppTheme.textSecondary,
          iconSize: 24.r,
          selectedFontSize: 12.sp,
          unselectedFontSize: 12.sp,
          elevation: 8,
          items: AppConfig.isIntegrationBuild
              ? _integrationItems
              : <BottomNavigationBarItem>[
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.storefront_outlined),
                    activeIcon: Icon(Icons.storefront_rounded),
                    label: '首页',
                  ),
                  BottomNavigationBarItem(
                    icon: _buildBadgeIcon(
                      Icons.shopping_cart_outlined,
                      count,
                      badgeColor: AppTheme.brandGreen,
                    ),
                    activeIcon: _buildBadgeIcon(
                      Icons.shopping_cart_rounded,
                      count,
                      badgeColor: AppTheme.brandGreen,
                    ),
                    label: '购物车',
                  ),
                  BottomNavigationBarItem(
                    icon: _buildBadgeIcon(
                      Icons.support_agent_outlined,
                      unread,
                      badgeColor: const Color(0xFFFF4D4F),
                    ),
                    activeIcon: _buildBadgeIcon(
                      Icons.support_agent_rounded,
                      unread,
                      badgeColor: const Color(0xFFFF4D4F),
                    ),
                    label: '在线客服',
                  ),
                  const BottomNavigationBarItem(
                    icon: Icon(Icons.person_outline_rounded),
                    activeIcon: Icon(Icons.person_rounded),
                    label: '我的',
                  ),
                ],
        );
      }),
    );
  }

  /// 构建带数量角标的底部导航图标
  ///
  /// [icon] 图标；[count] 角标数量，为 0 时隐藏角标只显示普通图标；
  /// [badgeColor] 角标底色（购物车用品牌绿，客服未读用红色提醒）。
  /// 数量超过 99 时展示 `99+`，避免角标过宽挤占底部导航空间。
  Widget _buildBadgeIcon(
    IconData icon,
    int count, {
    required Color badgeColor,
  }) {
    final String labelText = count > 99 ? '99+' : '$count';
    return Badge(
      label: Text(
        labelText,
        style: TextStyle(fontSize: 10.sp, color: Colors.white),
      ),
      isLabelVisible: count > 0,
      backgroundColor: badgeColor,
      child: Icon(icon),
    );
  }
}
