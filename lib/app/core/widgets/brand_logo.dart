import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_theme.dart';

/// 品牌图标
///
/// 绿色圆角方块 + 白色叶子，启动页与登录/注册页共用以保持视觉一致。
class BrandLogo extends StatelessWidget {
  /// 构造品牌图标
  ///
  /// [size] 为设计稿基准边长（默认 96），内部按 ScreenUtil 的 `.r` 等比缩放
  /// 宽高、圆角与内部图标尺寸，保证不同屏幕上比例一致。
  const BrandLogo({super.key, this.size = 96});

  /// 图标整体边长（设计稿基准值）
  final double size;

  /// 绘制带柔和投影的绿色圆角方块
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size.r,
      height: size.r,
      decoration: BoxDecoration(
        color: AppTheme.brandGreen,
        borderRadius: BorderRadius.circular((size * 0.29).r),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.brandGreen.withValues(alpha: 0.26),
            blurRadius: (size * 0.25).r,
            offset: Offset(0, (size * 0.1).r),
          ),
        ],
      ),
      child: Icon(
        Icons.eco_rounded,
        color: Colors.white,
        size: (size * 0.54).r,
      ),
    );
  }
}
