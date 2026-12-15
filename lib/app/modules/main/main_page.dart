import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../cart/cart_controller.dart';
import '../cart/cart_page.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';

/// 主框架页面（底部导航：首页 / 购物车 / 我的）
///
/// 登录成功后进入的页面，使用 IndexedStack 保留各 Tab 的状态：
/// - 首页：菜品列表，MQTT 收到菜品变更通知后仍会自动刷新
/// - 购物车：服务端购物车，角标显示有效菜品总件数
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
  /// 当前选中的 Tab 下标：0 首页，1 购物车，2 我的
  int _currentIndex = 0;

  /// 三个 Tab 对应的页面（常驻，切换时不销毁，保留滚动位置与状态）
  static const List<Widget> _pages = <Widget>[
    HomePage(),
    CartPage(),
    ProfilePage(),
  ];

  /// 切换底部导航 Tab
  ///
  /// 切到购物车 Tab 时主动向服务端重新拉取一次购物车：
  /// 服务端会按当前菜品表实时对账单价、上下架与库存，
  /// 避免管理端改价/下架后本地仍展示进入页面时缓存的旧数据。
  void _onTabChanged(int index) {
    if (index == _currentIndex) {
      return;
    }
    setState(() {
      _currentIndex = index;
    });
    if (index == 1) {
      Get.find<CartController>().loadCart();
    }
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    final CartController cart = Get.find<CartController>();

    return Scaffold(
      // IndexedStack 只显示当前 Tab，但会保留另外两个 Tab 的 State
      body: IndexedStack(index: _currentIndex, children: _pages),
      // Obx 监听购物车件数，加购后底部角标即时更新
      bottomNavigationBar: Obx(() {
        final int count = cart.totalQuantity.value;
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
          items: <BottomNavigationBarItem>[
            const BottomNavigationBarItem(
              icon: Icon(Icons.storefront_outlined),
              activeIcon: Icon(Icons.storefront_rounded),
              label: '首页',
            ),
            BottomNavigationBarItem(
              icon: _cartIcon(Icons.shopping_cart_outlined, count),
              activeIcon: _cartIcon(Icons.shopping_cart_rounded, count),
              label: '购物车',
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

  /// 构建带数量角标的购物车图标
  ///
  /// 件数为 0 时隐藏角标，只显示普通图标。
  Widget _cartIcon(IconData icon, int count) {
    return Badge(
      label: Text(
        '$count',
        style: TextStyle(fontSize: 10.sp, color: Colors.white),
      ),
      isLabelVisible: count > 0,
      backgroundColor: AppTheme.brandGreen,
      child: Icon(icon),
    );
  }
}
