import 'package:flutter/material.dart';

import '../theme/app_theme.dart';

/// 品牌图标
///
/// 绿色圆角方块 + 白色叶子，启动页与登录/注册页共用以保持视觉一致。
class BrandLogo extends StatelessWidget {
  /// 构造品牌图标
  ///
  /// [size] 为整体边长，内部圆角与图标尺寸按比例缩放。
  const BrandLogo({super.key, this.size = 96});

  /// 图标整体边长
  final double size;

  /// 绘制带柔和投影的绿色圆角方块
  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        color: AppTheme.brandGreen,
        borderRadius: BorderRadius.circular(size * 0.29),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: AppTheme.brandGreen.withValues(alpha: 0.26),
            blurRadius: size * 0.25,
            offset: Offset(0, size * 0.1),
          ),
        ],
      ),
      child: Icon(
        Icons.eco_rounded,
        color: Colors.white,
        size: size * 0.54,
      ),
    );
  }
}
