import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/theme/app_theme.dart';
import '../auth/auth_controller.dart';

/// 首页（临时占位）
///
/// 当前只展示登录后的用户信息与「退出登录」，用于验证登录闭环。
/// 菜品列表、购物车、订单会在后续小功能中替换掉这里的占位内容。
class HomePage extends StatelessWidget {
  /// 构造首页
  const HomePage({super.key});

  /// 构建页面
  ///
  /// 通过 Obx 监听全局登录态，昵称/手机号变化时自动刷新。
  @override
  Widget build(BuildContext context) {
    final AuthController auth = Get.find<AuthController>();

    return Scaffold(
      appBar: AppBar(
        title: const Text('菜好购'),
        actions: <Widget>[
          IconButton(
            // 退出登录：先弹确认框，避免误触
            onPressed: () => _confirmLogout(auth),
            icon: const Icon(Icons.logout_rounded, size: 20),
            tooltip: '退出登录',
          ),
        ],
      ),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: <Widget>[
            Obx(() {
              final String name = auth.currentUser.value?.displayName ?? '未登录';
              final String phone = auth.currentUser.value?.phone ?? '';
              final bool isAdmin = auth.currentUser.value?.isAdmin ?? false;
              return Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Row(
                  children: <Widget>[
                    // 头像占位：用昵称首字展示
                    Container(
                      width: 52,
                      height: 52,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: AppTheme.brandGreen.withValues(alpha: 0.12),
                        shape: BoxShape.circle,
                      ),
                      child: Text(
                        name.isNotEmpty ? name.substring(0, 1) : '菜',
                        style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          color: AppTheme.brandGreen,
                        ),
                      ),
                    ),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: <Widget>[
                          Text(
                            name,
                            style: const TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w600,
                              color: AppTheme.textPrimary,
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            isAdmin ? '$phone · 管理员' : phone,
                            style: const TextStyle(
                              fontSize: 13,
                              color: AppTheme.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            }),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 28),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
              ),
              child: const Column(
                children: <Widget>[
                  Icon(Icons.storefront_outlined, size: 40, color: AppTheme.textSecondary),
                  SizedBox(height: 12),
                  Text(
                    '菜品列表即将上线',
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w500,
                      color: AppTheme.textPrimary,
                    ),
                  ),
                  SizedBox(height: 6),
                  Text(
                    '登录闭环已完成，下一步接入菜品浏览与下单',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 13, color: AppTheme.textSecondary),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 弹出退出确认框
  ///
  /// 确认后调用 [AuthController.logout]，由控制器清本地登录态并回登录页。
  void _confirmLogout(AuthController auth) {
    Get.defaultDialog<void>(
      title: '退出登录',
      middleText: '确定要退出当前账号吗？',
      textCancel: '取消',
      textConfirm: '退出',
      confirmTextColor: Colors.white,
      buttonColor: AppTheme.brandGreen,
      onConfirm: () {
        // 先关闭对话框，再执行退出，避免路由切换时弹窗残留
        Get.back<void>();
        auth.logout();
      },
    );
  }
}
