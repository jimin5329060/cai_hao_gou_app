import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../config/app_config.dart';

/// 品牌图标
///
/// 直接使用真实 App 图标资源（渐变绿 + 白色购物袋 + 绿叶），按当前环境自动选择：
/// - dev 使用带橙色 DEV 角标的图标；
/// - uat 使用带蓝色 UAT 角标的图标；
/// - prod 使用无角标的基础图标。
/// 启动页、登录页与加载指示器共用，保证应用内外品牌视觉一致。
class BrandLogo extends StatelessWidget {
  /// 构造品牌图标
  ///
  /// [size] 为设计稿基准边长（默认 96），内部按 ScreenUtil 的 `.r` 等比缩放
  /// 宽高、圆角与投影，保证不同屏幕上比例一致。
  const BrandLogo({super.key, this.size = 96});

  /// 图标整体边长（设计稿基准值）
  final double size;

  /// 根据当前运行环境返回对应的 App 图标资源路径
  static String get assetPath {
    switch (AppConfig.env) {
      case AppEnv.dev:
        return 'assets/icon_src/app_icon_dev.png';
      case AppEnv.uat:
        return 'assets/icon_src/app_icon_uat.png';
      case AppEnv.prod:
        return 'assets/icon_src/app_icon_base.png';
    }
  }

  /// 绘制带圆角、柔和投影的 App 图标
  @override
  Widget build(BuildContext context) {
    final double radius = (size * 0.29).r;
    return Container(
      width: size.r,
      height: size.r,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: const Color(0xFF00B578).withValues(alpha: 0.26),
            blurRadius: (size * 0.25).r,
            offset: Offset(0, (size * 0.1).r),
          ),
        ],
      ),
      // 裁剪为圆角并加载真实图标；filterQuality 提升缩放后的清晰度
      child: ClipRRect(
        borderRadius: BorderRadius.circular(radius),
        child: Image.asset(
          assetPath,
          width: size.r,
          height: size.r,
          fit: BoxFit.cover,
          filterQuality: FilterQuality.high,
        ),
      ),
    );
  }
}
