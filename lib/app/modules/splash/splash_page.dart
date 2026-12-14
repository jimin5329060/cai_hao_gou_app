import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import 'splash_controller.dart';

/// 启动页
///
/// 目前承担两件事：
/// 1. 展示品牌标识，作为冷启动的第一屏
/// 2. 检测后端连通性，并把结果（检测中 / 正常 / 失败 + 原因）显示在底部
///
/// 后续接入登录态后，这里会在检测通过后自动跳转到首页或登录页。
class SplashPage extends GetView<SplashController> {
  /// 构造启动页
  const SplashPage({super.key});

  /// 构建页面骨架：上部品牌区 + 底部连接状态区
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 32),
          child: Column(
            children: <Widget>[
              const Spacer(flex: 3),
              const _BrandLogo(),
              const SizedBox(height: 22),
              const Text(
                '菜好购',
                style: TextStyle(
                  fontSize: 30,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  letterSpacing: 3,
                ),
              ),
              const SizedBox(height: 10),
              const Text(
                '新鲜好菜 · 极速送达',
                style: TextStyle(
                  fontSize: 14,
                  color: AppTheme.textSecondary,
                  letterSpacing: 1,
                ),
              ),
              const Spacer(flex: 4),
              _StatusArea(controller: controller),
              const Spacer(),
            ],
          ),
        ),
      ),
    );
  }
}

/// 品牌图标：绿色圆角方块 + 叶子图标
class _BrandLogo extends StatelessWidget {
  /// 构造品牌图标
  const _BrandLogo();

  /// 绘制带柔和投影的绿色圆角方块
  @override
  Widget build(BuildContext context) {
    return Container(
      width: 96,
      height: 96,
      decoration: BoxDecoration(
        color: AppTheme.brandGreen,
        borderRadius: BorderRadius.circular(28),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.brandGreen.withValues(alpha: 0.28),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: const Icon(Icons.eco_rounded, color: Colors.white, size: 52),
    );
  }
}

/// 连接状态区：根据控制器状态展示文字、图标与重试按钮
class _StatusArea extends StatelessWidget {
  /// 构造状态区
  ///
  /// [controller] 由宿主页面传入，内部用 [GetX] 订阅其状态变化。
  const _StatusArea({required this.controller});

  /// 启动页控制器
  final SplashController controller;

  /// 根据当前状态渲染不同内容
  @override
  Widget build(BuildContext context) {
    return GetX<SplashController>(
      builder: (SplashController c) {
        switch (c.status.value) {
          case BackendStatus.checking:
            return Column(
              children: <Widget>[
                const SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.brandGreen,
                  ),
                ),
                const SizedBox(height: 14),
                Text(
                  c.message.value,
                  style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
                ),
              ],
            );
          case BackendStatus.online:
            return Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    const Icon(Icons.check_circle_rounded, size: 18, color: AppTheme.brandGreen),
                    const SizedBox(width: 6),
                    Text(
                      c.message.value,
                      style: const TextStyle(fontSize: 14, color: AppTheme.brandGreen),
                    ),
                  ],
                ),
              ],
            );
          case BackendStatus.offline:
            return Column(
              children: <Widget>[
                const Icon(Icons.cloud_off_rounded, size: 28, color: AppTheme.textSecondary),
                const SizedBox(height: 10),
                Text(
                  c.message.value,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 14, color: AppTheme.textSecondary),
                ),
                const SizedBox(height: 16),
                OutlinedButton(
                  onPressed: c.checkBackend,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.brandGreen,
                    side: const BorderSide(color: AppTheme.brandGreen),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: const Text('重新连接'),
                ),
                // 调试包中显示当前请求的后端地址，方便排查「连不上」的原因
                if (kDebugMode) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    AppConfig.apiBaseUrl,
                    style: const TextStyle(fontSize: 11, color: AppTheme.textSecondary),
                  ),
                ],
              ],
            );
        }
      },
    );
  }
}
