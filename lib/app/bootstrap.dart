import 'package:flutter/material.dart';
import 'package:flutter_screenutil/flutter_screenutil.dart';
import 'package:get/get.dart';

import 'core/bindings/initial_binding.dart';
import 'core/config/app_config.dart';
import 'core/theme/app_theme.dart';
import 'routes/app_pages.dart';
import 'routes/app_routes.dart';

/// 启动菜好购 App
///
/// 所有 flavor 入口（main_dev.dart / main_uat.dart / main_pro.dart）都调用这里：
/// 1. 确保 Flutter 引擎完成绑定（使用平台通道前必须执行）
/// 2. 写入运行环境，决定后端请求地址
/// 3. 启动 GetX 应用
void runCaiHaoGou(AppEnv env) {
  WidgetsFlutterBinding.ensureInitialized();
  AppConfig.setEnv(env);
  runApp(const CaiHaoGouApp());
}

/// 菜好购主应用
///
/// 用 [ScreenUtilInit] 包住 [GetMaterialApp]，统一以 375×812 设计稿为基准
/// 进行屏幕适配（字号 `.sp`、横向尺寸 `.w`、纵向尺寸 `.h`、圆角/图标 `.r`）。
/// flutter_screenutil 是纯 Dart 实现，Android / iOS / 鸿蒙三端共用同一套代码。
class CaiHaoGouApp extends StatelessWidget {
  /// 构造主应用
  const CaiHaoGouApp({super.key});

  /// 构建 GetMaterialApp：由 GetX 接管路由与依赖注入
  @override
  Widget build(BuildContext context) {
    return ScreenUtilInit(
      // 设计稿基准尺寸：页面尺寸按此基准同比缩放到实际屏幕
      designSize: const Size(375, 812),
      // 字号缩放取宽高缩放比例的较小值，避免只按某一维度缩放导致文字过大或过小
      minTextAdapt: true,
      // 支持分屏/折叠屏：按实际可用窗口尺寸计算，避免使用整屏尺寸导致内容溢出
      splitScreenMode: true,
      builder: (BuildContext context, Widget? child) {
        return GetMaterialApp(
          title: AppConfig.appName,
          // 隐藏右上角 debug 角标，截图/演示更干净
          debugShowCheckedModeBanner: false,
          // AppTheme.light 内使用 .sp/.w/.h/.r，此时 ScreenUtil 已在此 builder 前完成初始化
          theme: AppTheme.light,
          initialRoute: AppRoutes.splash,
          // 启动时注册全局服务（网络客户端等）
          initialBinding: InitialBinding(),
          getPages: AppPages.pages,
        );
      },
    );
  }
}
