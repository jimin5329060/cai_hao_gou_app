import 'package:changhaogou/app/core/config/app_config.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：环境解析与后端地址优先级
///
/// 保证「ENV 预设 / API_HOST / API_ORIGIN」的优先级不会被后续改动破坏。
void main() {
  group('AppEnv.parse', () {
    test('识别 dev / uat / prod（不区分大小写）', () {
      expect(AppEnv.parse('dev'), AppEnv.dev);
      expect(AppEnv.parse('UAT'), AppEnv.uat);
      expect(AppEnv.parse('Prod'), AppEnv.prod);
    });

    test('兼容 staging / production 别名', () {
      expect(AppEnv.parse('staging'), AppEnv.uat);
      expect(AppEnv.parse('production'), AppEnv.prod);
    });

    test('未知值回退 dev', () {
      expect(AppEnv.parse('test'), AppEnv.dev);
      expect(AppEnv.parse(''), AppEnv.dev);
    });
  });

  group('AppConfig.apiOrigin（未传 API_ORIGIN / API_HOST 时）', () {
    tearDown(() {
      // 清理平台覆盖，避免影响其他测试
      debugDefaultTargetPlatformOverride = null;
    });

    test('dev 环境：默认指向 dev-api.jfyqlgc.cn', () {
      expect(AppConfig.env, AppEnv.dev);
      expect(AppConfig.apiOrigin, 'https://dev-api.jfyqlgc.cn');
      expect(AppConfig.apiBaseUrl, 'https://dev-api.jfyqlgc.cn/api/v1');
    });

    test('uat / prod 环境：分别指向 uat-api / api 子域名', () {
      // 通过 setEnv 切换到 uat / prod 验证域名映射（测试结束恢复 dev）
      AppConfig.setEnv(AppEnv.uat);
      expect(AppConfig.apiOrigin, 'https://uat-api.jfyqlgc.cn');
      AppConfig.setEnv(AppEnv.prod);
      expect(AppConfig.apiOrigin, 'https://api.jfyqlgc.cn');
      AppConfig.setEnv(AppEnv.dev);
    });
  });
}
