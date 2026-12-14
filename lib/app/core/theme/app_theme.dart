import 'package:flutter/material.dart';

/// 全局主题
///
/// 生鲜电商的视觉基调：清爽、新鲜、可信。
/// 主色选用偏青的「菜叶绿」，背景用极浅灰，让商品图片更突出。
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

  /// 亮色主题（当前 App 只提供亮色，后续如需暗色可在此并列扩展）
  static ThemeData get light {
    // 以品牌绿生成一套 Material 3 配色
    final ColorScheme colorScheme = ColorScheme.fromSeed(
      seedColor: brandGreen,
      brightness: Brightness.light,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      // 默认字体交给系统（iOS 苹方 / Android 思源），中文显示更自然
      scaffoldBackgroundColor: pageBackground,
      appBarTheme: const AppBarTheme(
        backgroundColor: Colors.white,
        foregroundColor: textPrimary,
        elevation: 0,
        centerTitle: true,
        titleTextStyle: TextStyle(
          color: textPrimary,
          fontSize: 17,
          fontWeight: FontWeight.w600,
        ),
      ),
      // 主按钮：绿色实心、圆角，高度 48 便于手指点击
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: brandGreen,
          foregroundColor: Colors.white,
          minimumSize: const Size.fromHeight(48),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(12),
          ),
          textStyle: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
        ),
      ),
      // 输入框：浅灰底、无边框、圆角，聚焦时描边变绿
      inputDecorationTheme: InputDecorationTheme(
        filled: true,
        fillColor: const Color(0xFFF2F3F5),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
        hintStyle: const TextStyle(color: textSecondary, fontSize: 15),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: brandGreen, width: 1.5),
        ),
        errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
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
