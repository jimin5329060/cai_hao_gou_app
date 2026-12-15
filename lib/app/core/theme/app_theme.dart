import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';

/// 全局主题
///
/// 生鲜电商的视觉基调：清爽、新鲜、可信。
/// 主色选用偏青的「菜叶绿」，背景用极浅灰，让商品图片更突出。
/// 字号/间距/圆角统一使用 flutter_screenutil 的 .sp/.w/.h/.r 做屏幕适配。
class AppTheme {
  // 私有构造：本类只提供静态成员，禁止实例化
  AppTheme._();

  /// 品牌主色（菜叶绿）
  static const Color brandGreen = Color(0xFF00B578);

  /// 页面背景色（极浅灰，衬托白色卡片）
  static const Color pageBackground = Color(0xFFF6F7F9);

  /// 主要文字颜色
  static const Color textPrimary = Color(0xFF1D2129);

  /// 次要文字颜色（说明、提示）
  static const Color textSecondary = Color(0xFF86909C);

  /// 构建按屏幕缩放后的全局默认文字样式
  ///
  /// 页面里显式写 TextStyle 的文字直接使用 `.sp`；
  /// 这里补齐 Material 默认组件文字（按钮、对话框、ListTile、Snackbar 等），
  /// 避免未单独设置字号的文字不随屏幕适配。
  /// 必须在 [ScreenUtilInit] 初始化之后调用（见 bootstrap.dart）。
  static TextTheme _buildTextTheme(TextTheme base) {
    return base.copyWith(
      bodyLarge: base.bodyLarge?.copyWith(fontSize: 16.sp),
      bodyMedium: base.bodyMedium?.copyWith(fontSize: 14.sp),
      bodySmall: base.bodySmall?.copyWith(fontSize: 12.sp),
      titleLarge: base.titleLarge?.copyWith(fontSize: 22.sp),
      titleMedium: base.titleMedium?.copyWith(fontSize: 16.sp),
      titleSmall: base.titleSmall?.copyWith(fontSize: 14.sp),
      labelLarge: base.labelLarge?.copyWith(fontSize: 14.sp),
      labelMedium: base.labelMedium?.copyWith(fontSize: 12.sp),
      labelSmall: base.labelSmall?.copyWith(fontSize: 11.sp),
    );
  }

  /// 亮色主题（当前 App 只提供亮色，后续如需暗色可在此并列扩展）
  static ThemeData get light {
    // 以品牌绿生成一套 Material 3 配色
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: brandGreen,
      brightness: Brightness.light,
    );

    // 先取 Material 3 默认文字样式，再统一按屏幕缩放字号
    final TextTheme scaledTextTheme = _buildTextTheme(
      ThemeData(useMaterial3: true).textTheme,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      // 默认字体交给系统（iOS 苹方 / Android 思源），中文显示更自然
      scaffoldBackgroundColor: pageBackground,
      // 全局默认文字样式（已按屏幕缩放）
      textTheme: scaledTextTheme,
      appBarTheme: AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 17.sp,
          fontWeight: FontWeight.w600,
        ),
      ),
      // 主按钮：绿色实心、圆角，高度 48 便于手指点击
      // 注意：minimumSize 宽度必须用有限值。Size.fromHeight 会把最小宽度设为
      // 无穷大，按钮放在 Row 等无界宽度约束下会直接布局报错；需要通栏的按钮
      // 应在使用处用 SizedBox(width: double.infinity) 或外层约束撑满。
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandGreen,
          foregroundColor: Colors.white,
          minimumSize: Size(64, 48.h),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12.r),
          ),
          textStyle: TextStyle(fontSize: 16.sp, fontWeight: FontWeight.w600),
        ),
      ),
      // 输入框：浅灰底、无边框、圆角，聚焦时描边变绿
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF2F3F5),
        contentPadding: EdgeInsets.symmetric(horizontal: 16.w, vertical: 14.h),
        hintStyle: TextStyle(color: textSecondary, fontSize: 15.sp),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: const BorderSide(color: brandGreen, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12.r),
          borderSide: BorderSide(color: colorScheme.error),
        ),
      ),
      // 提示条统一浮在底部，不遮挡内容
      snackBarTheme: const SnackBarThemeData(
        behavior: SnackBarBehavior.floating,
      ),
    );
  }
}
