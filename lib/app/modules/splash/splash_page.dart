import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import '../../core/config/app_config.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/brand_logo.dart';
import 'splash_controller.dart';

/// 启动页
///
/// 目前承担三件事：
/// 1. 展示品牌标识，作为冷启动的第一屏
/// 2. 检测后端连通性，并把结果（检测中 / 正常 / 失败 + 原因）显示在底部
/// 3. 连通后恢复登录态，自动进入首页或登录页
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
          padding: EdgeInsets.symmetric(horizontal: 32.w),
          child: Column(
            children: <Widget>[
              const Spacer(flex: 3),
              const BrandLogo(),
              SizedBox(height: 22.h),
              Text(
                '菜好购',
                style: TextStyle(
                  fontSize: 30.sp,
                  fontWeight: FontWeight.w700,
                  color: AppTheme.textPrimary,
                  letterSpacing: 3.sp,
                ),
              ),
              SizedBox(height: 10.h),
              Text(
                '新鲜好菜 · 极速送达',
                style: TextStyle(
                  fontSize: 14.sp,
                  color: AppTheme.textSecondary,
                  letterSpacing: 1.sp,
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
                SizedBox(
                  width: 20.r,
                  height: 20.r,
                  child: const CircularProgressIndicator(
                    strokeWidth: 2,
                    color: AppTheme.brandGreen,
                  ),
                ),
                SizedBox(height: 14.h),
                Text(
                  c.message.value,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
              ],
            );
          case BackendStatus.online:
            return Column(
              children: <Widget>[
                Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: <Widget>[
                    Icon(
                      Icons.check_circle_rounded,
                      size: 18.r,
                      color: AppTheme.brandGreen,
                    ),
                    SizedBox(width: 6.w),
                    Text(
                      c.message.value,
                      style: TextStyle(
                        fontSize: 14.sp,
                        color: AppTheme.brandGreen,
                      ),
                    ),
                  ],
                ),
              ],
            );
          case BackendStatus.offline:
            return Column(
              children: <Widget>[
                Icon(
                  Icons.cloud_off_rounded,
                  size: 28.r,
                  color: AppTheme.textSecondary,
                ),
                SizedBox(height: 10.h),
                Text(
                  c.message.value,
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14.sp,
                    color: AppTheme.textSecondary,
                  ),
                ),
                SizedBox(height: 16.h),
                OutlinedButton(
                  onPressed: c.checkBackend,
                  style: OutlinedButton.styleFrom(
                    foregroundColor: AppTheme.brandGreen,
                    side: const BorderSide(color: AppTheme.brandGreen),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12.r),
                    ),
                  ),
                  child: const Text('重新连接'),
                ),
                // 非正式包中显示当前环境与请求地址，方便排查「连不上」的原因
                if (!kReleaseMode) ...<Widget>[
                  SizedBox(height: 12.h),
                  Text(
                    '${AppConfig.env.label} · ${AppConfig.apiBaseUrl}',
                    style: TextStyle(
                      fontSize: 11.sp,
                      color: AppTheme.textSecondary,
                    ),
                  ),
                ],
              ],
            );
        }
      },
    );
  }
}
