import 'package:flutter/material.dart';
import 'package:get/get.dart';

import 'app/core/bindings/initial_binding.dart';
import 'app/core/theme/app_theme.dart';
import 'app/routes/app_pages.dart';
import 'app/routes/app_routes.dart';

/// App 入口
///
/// 只做三件事：初始化引擎、启动 GetX 应用、指定首屏路由。
/// 具体页面的逻辑全部放在各模块内，保持入口文件干净。
void main() {
  // 使用 SharedPreferences 等平台通道前，必须先确保 Flutter 引擎完成绑定
  WidgetsFlutterBinding.ensureInitialized();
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
      title: '菜好购',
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
