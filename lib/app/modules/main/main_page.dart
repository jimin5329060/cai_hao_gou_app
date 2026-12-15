import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../../core/theme/app_theme.dart';
import '../home/home_page.dart';
import '../profile/profile_page.dart';

/// 主框架页面（底部导航：首页 / 我的）
///
/// 登录成功后进入的页面，使用 IndexedStack 保留各 Tab 的状态：
/// - 首页：菜品列表，MQTT 收到菜品变更通知后仍会自动刷新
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
  /// 当前选中的 Tab 下标：0 首页，1 我的
  int _currentIndex = 0;

  /// 两个 Tab 对应的页面（常驻，切换时不销毁，保留滚动位置与状态）
  static const List<Widget> _pages = <Widget>[HomePage(), ProfilePage()];

  /// 切换底部导航 Tab
  void _onTabChanged(int index) {
    if (index == _currentIndex) {
      return;
    }
    setState(() {
      _currentIndex = index;
    });
  }

  /// 构建页面
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // IndexedStack 只显示当前 Tab，但会保留另一个 Tab 的 State
      body: IndexedStack(index: _currentIndex, children: _pages),
      bottomNavigationBar: BottomNavigationBar(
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
        items: const <BottomNavigationBarItem>[
          BottomNavigationBarItem(
            icon: Icon(Icons.storefront_outlined),
            activeIcon: Icon(Icons.storefront_rounded),
            label: '首页',
          ),
          BottomNavigationBarItem(
            icon: Icon(Icons.person_outline_rounded),
            activeIcon: Icon(Icons.person_rounded),
            label: '我的',
          ),
        ],
      ),
    );
  }
}
