import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_theme.dart';

/// 用户头像组件
///
/// 统一首页用户信息卡与「我的」页面的头像展示：
/// - 有头像地址时用圆形网络图片展示，加载中/失败自动回退到文字占位；
/// - 没有头像时用昵称首字作为占位，底色为品牌绿浅色，保持视觉统一。
class UserAvatar extends StatelessWidget {
  /// 构造用户头像
  ///
  /// [name]：展示名（用于取首字占位）；[avatarUrl]：头像网络地址（可空）；
  /// [size]：设计稿基准头像直径，默认 52（首页用户卡尺寸），
  /// 组件内部按 ScreenUtil `.r` 自动缩放到实际屏幕。
  const UserAvatar({
    super.key,
    required this.name,
    this.avatarUrl,
    this.size = 52,
  });

  /// 展示名（有昵称用昵称，否则手机号），取首字作为无头像时的占位
  final String name;

  /// 头像地址（对象存储返回的 URL），为空表示未上传头像
  final String? avatarUrl;

  /// 头像直径（设计稿基准值，展示时通过 `.r` 适配屏幕）
  final double size;

  /// 构建头像
  ///
  /// 有有效地址时加载网络图片并裁剪成圆形；无地址时直接显示文字占位。
  @override
  Widget build(BuildContext context) {
    final String? url = avatarUrl?.trim();
    if (url == null || url.isEmpty) {
      return _buildFallback();
    }
    return ClipOval(
      child: Image.network(
        url,
        width: size.r,
        height: size.r,
        fit: BoxFit.cover,
        // 加载过程中先用文字占位，避免出现空白闪烁
        loadingBuilder:
            (
              BuildContext context,
              Widget child,
              ImageChunkEvent? loadingProgress,
            ) {
              if (loadingProgress == null) {
                return child;
              }
              return _buildFallback();
            },
        // 图片地址失效或网络异常时回退到文字占位，避免破图
        errorBuilder:
            (BuildContext context, Object error, StackTrace? stackTrace) =>
                _buildFallback(),
      ),
    );
  }

  /// 构建文字占位头像
  ///
  /// 圆形浅绿底 + 展示名首字（取不到时用「菜」兜底）。
  Widget _buildFallback() {
    final String initial = name.isNotEmpty ? name.substring(0, 1) : '菜';
    return Container(
      width: size.r,
      height: size.r,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppTheme.brandGreen.withValues(alpha: 0.12),
        shape: BoxShape.circle,
      ),
      child: Text(
        initial,
        style: TextStyle(
          fontSize: (size * 0.38).sp,
          fontWeight: FontWeight.w600,
          color: AppTheme.brandGreen,
        ),
      ),
    );
  }
}
