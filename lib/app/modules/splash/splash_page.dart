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
/// 包含三部分：
/// 1. 品牌首屏：浅薄荷渐变背景 + 柔光装饰 + 放大的真实 App 图标（带淡入缩放入场动效）
///    与品牌名、标语、宣传文案；
/// 2. 底部网络状态区：保留原有的连接检测 / 连接正常 / 网络异常（含原因、重试、环境地址）展示；
/// 3. 连通后恢复登录态，自动进入首页或登录页。
class SplashPage extends StatefulWidget {
  /// 构造启动页
  const SplashPage({super.key});

  /// 创建状态
  @override
  State<SplashPage> createState() => _SplashPageState();
}

/// 启动页状态：负责品牌区入场动效
class _SplashPageState extends State<SplashPage>
    with SingleTickerProviderStateMixin {
  /// 入场动画控制器（只播放一次）
  late final AnimationController _entranceController;

  /// 透明度动画：从透明渐显到完全显示
  late final Animation<double> _fadeAnimation;

  /// 缩放动画：从 0.82 倍放大到 1 倍，带缓出曲线
  late final Animation<double> _scaleAnimation;

  /// 初始化入场动画：页面出现后立即向前播放一次
  @override
  void initState() {
    super.initState();
    _entranceController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    final CurvedAnimation curved = CurvedAnimation(
      parent: _entranceController,
      curve: Curves.easeOutCubic,
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1).animate(curved);
    _scaleAnimation = Tween<double>(begin: 0.82, end: 1).animate(curved);
    _entranceController.forward();
  }

  /// 释放动画控制器
  @override
  void dispose() {
    _entranceController.dispose();
    super.dispose();
  }

  /// 构建页面：渐变背景 + 柔光装饰 + 品牌区 + 底部网络状态区
  @override
  Widget build(BuildContext context) {
    final SplashController controller = Get.find<SplashController>();
    return Scaffold(
      backgroundColor: const Color(0xFFF2FBF7),
      body: Stack(
        // 铺满整个屏幕：Stack 默认按非定位子组件宽度收缩并靠左，会导致背景与内容整体偏左不居中
        fit: StackFit.expand,
        children: <Widget>[
          // 背景：顶部浅薄荷绿向下过渡到白色，与原生启动窗口背景衔接
          const Positioned.fill(
            child: DecoratedBox(
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: <Color>[
                    Color(0xFFE4F8EF),
                    Color(0xFFF2FBF7),
                    Colors.white,
                  ],
                  stops: <double>[0, 0.52, 1],
                ),
              ),
            ),
          ),
          // 右上角柔和绿色光斑，增加生鲜清新的品牌氛围
          Positioned(
            top: -110.r,
            right: -80.r,
            child: _buildSoftBlob(
              230.r,
              AppTheme.brandGreen.withValues(alpha: 0.12),
            ),
          ),
          // 左上偏中较小的光斑，与右上光斑呼应
          Positioned(
            top: 150.h,
            left: -70.r,
            child: _buildSoftBlob(
              140.r,
              const Color(0xFF19C37D).withValues(alpha: 0.08),
            ),
          ),
          // 左下角淡绿色光斑，平衡底部视觉
          Positioned(
            bottom: -110.r,
            left: -60.r,
            child: _buildSoftBlob(
              190.r,
              AppTheme.brandGreen.withValues(alpha: 0.07),
            ),
          ),
          SafeArea(
            child: Padding(
              padding: EdgeInsets.symmetric(horizontal: 32.w),
              child: Column(
                children: <Widget>[
                  const Spacer(flex: 3),
                  // 品牌区：淡入 + 缩放进入，真实 App 图标外圈加白色柔光托底
                  FadeTransition(
                    opacity: _fadeAnimation,
                    child: ScaleTransition(
                      scale: _scaleAnimation,
                      child: Column(
                        children: <Widget>[
                          Container(
                            width: 196.r,
                            height: 196.r,
                            alignment: Alignment.center,
                            decoration: BoxDecoration(
                              shape: BoxShape.circle,
                              color: Colors.white.withValues(alpha: 0.78),
                              border: Border.all(
                                color: AppTheme.brandGreen.withValues(
                                  alpha: 0.12,
                                ),
                                width: 1.5,
                              ),
                              boxShadow: <BoxShadow>[
                                BoxShadow(
                                  color: AppTheme.brandGreen.withValues(
                                    alpha: 0.12,
                                  ),
                                  blurRadius: 36.r,
                                  offset: Offset(0, 14.r),
                                ),
                              ],
                            ),
                            // 图标尺寸恢复为原来的 148
                            child: const BrandLogo(size: 148),
                          ),
                          SizedBox(height: 28.h),
                          Text(
                            '菜好购',
                            style: TextStyle(
                              fontSize: 34.sp,
                              fontWeight: FontWeight.w800,
                              color: AppTheme.textPrimary,
                              letterSpacing: 4.sp,
                            ),
                          ),
                          SizedBox(height: 12.h),
                          // 标语放在浅绿胶囊里，与图标绿色呼应
                          Container(
                            padding: EdgeInsets.symmetric(
                              horizontal: 14.w,
                              vertical: 6.h,
                            ),
                            decoration: BoxDecoration(
                              color: AppTheme.brandGreen.withValues(
                                alpha: 0.08,
                              ),
                              borderRadius: BorderRadius.circular(999),
                            ),
                            child: Text(
                              '新鲜好菜 · 极速送达',
                              style: TextStyle(
                                fontSize: 13.sp,
                                color: AppTheme.brandGreen,
                                fontWeight: FontWeight.w500,
                                letterSpacing: 1.sp,
                              ),
                            ),
                          ),
                          SizedBox(height: 12.h),
                          // 新增品牌文案：传递「从产地到餐桌的新鲜感」
                          Text(
                            '把清晨的新鲜，送到你的餐桌',
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              fontSize: 13.sp,
                              color: AppTheme.textSecondary,
                              letterSpacing: 0.6.sp,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Spacer(flex: 4),
                  _StatusArea(controller: controller),
                  const Spacer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 构建柔和圆形光斑
  ///
  /// 用径向渐变从中心颜色向透明扩散，边缘自然融入背景，避免生硬的色块。
  Widget _buildSoftBlob(double size, Color color) {
    return IgnorePointer(
      child: Container(
        width: size,
        height: size,
        decoration: BoxDecoration(
          shape: BoxShape.circle,
          gradient: RadialGradient(
            colors: <Color>[color, color.withValues(alpha: 0)],
          ),
        ),
      ),
    );
  }
}

/// 连接状态区：保留原有逻辑，根据控制器状态展示文字、图标与重试按钮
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
            // 检测中：loading + 提示文字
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
            // 连接正常：绿色勾选图标 + 文案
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
            // 网络异常：图标、原因、重试按钮与（非正式包）环境地址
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
                    textAlign: TextAlign.center,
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
