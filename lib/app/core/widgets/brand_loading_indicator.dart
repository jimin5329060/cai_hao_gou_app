import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

import '../theme/app_theme.dart';
import 'brand_logo.dart';

/// 品牌动效加载指示器（动效 logo + 文字描述）
///
/// 用于订单页下拉刷新、上拉加载更多与首次加载等场景：
/// 左侧/上方是品牌图标 [BrandLogo]，通过呼吸缩放 + 轻微左右摆动的动画表达「进行中」，
/// 下方配一行中文描述说明当前状态（如「正在刷新订单…」「正在加载更多订单…」）。
/// [animate] 为 false 时只展示静态 logo + 文案（用于「没有更多订单了」等非加载状态）。
class BrandLoadingIndicator extends StatefulWidget {
  /// 构造品牌动效指示器
  ///
  /// [text] 文字描述；[logoSize] 为设计稿基准边长；
  /// [animate] 是否播放呼吸/摆动动画；[compact] 为 true 时 logo 与文字横向排列。
  const BrandLoadingIndicator({
    super.key,
    required this.text,
    this.logoSize = 34,
    this.animate = true,
    this.compact = false,
  });

  /// 状态文字描述
  final String text;

  /// 品牌图标边长（设计稿基准值）
  final double logoSize;

  /// 是否播放动画
  final bool animate;

  /// 是否横向紧凑排列（logo 在左、文字在右）
  final bool compact;

  /// 创建状态
  @override
  State<BrandLoadingIndicator> createState() => _BrandLoadingIndicatorState();
}

/// 品牌动效指示器状态
class _BrandLoadingIndicatorState extends State<BrandLoadingIndicator>
    with SingleTickerProviderStateMixin {
  /// 动画控制器：循环往返驱动呼吸缩放与轻微摆动
  late final AnimationController _controller;

  /// 初始化动画：仅在需要动效时循环播放，静态状态不占用动画资源
  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 900),
    );
    if (widget.animate) {
      _controller.repeat(reverse: true);
    }
  }

  /// 动画开关变化时同步启停，避免复用 widget 时状态不一致
  @override
  void didUpdateWidget(covariant BrandLoadingIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animate != oldWidget.animate) {
      if (widget.animate) {
        _controller.repeat(reverse: true);
      } else {
        _controller.stop();
        _controller.value = 0.5;
      }
    }
  }

  /// 释放动画控制器
  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  /// 构建动效 logo + 文字描述
  @override
  Widget build(BuildContext context) {
    final Widget logo = widget.animate
        ? AnimatedBuilder(
            animation: _controller,
            builder: (BuildContext context, Widget? child) {
              // 缩放从 0.88 到 1.08 呼吸变化；旋转在 -0.1 到 0.1 弧度间轻微摆动
              final double t = Curves.easeInOut.transform(_controller.value);
              final double scale = 0.88 + 0.2 * t;
              final double angle = (_controller.value - 0.5) * 0.2;
              return Transform.rotate(
                angle: angle,
                child: Transform.scale(scale: scale, child: child),
              );
            },
            child: BrandLogo(size: widget.logoSize),
          )
        : BrandLogo(size: widget.logoSize);

    final Widget label = Text(
      widget.text,
      textAlign: TextAlign.center,
      style: TextStyle(fontSize: 12.sp, color: AppTheme.textSecondary),
    );

    if (widget.compact) {
      return Row(
        mainAxisSize: MainAxisSize.min,
        mainAxisAlignment: MainAxisAlignment.center,
        children: <Widget>[
          logo,
          SizedBox(width: 10.w),
          label,
        ],
      );
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: <Widget>[
        logo,
        SizedBox(height: 8.h),
        label,
      ],
    );
  }
}
