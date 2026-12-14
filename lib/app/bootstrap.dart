import 'package:flutter/material.dart';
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
class CaiHaoGouApp extends StatelessWidget {
  /// 构造主应用
  const CaiHaoGouApp({super.key});

  /// 构建 GetMaterialApp：由 GetX 接管路由与依赖注入
  @override
  Widget build(BuildContext context) {
    return GetMaterialApp(
      title: AppConfig.appName,
      // 隐藏右上角 debug 角标，截图/演示更干净
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      initialRoute: AppRoutes.splash,
      // 启动时注册全局服务（网络客户端等）
      initialBinding: InitialBinding(),
      getPages: AppPages.pages,
    );
  }
}
