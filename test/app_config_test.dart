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

  group('形态开关', () {
    test('默认关闭联调版：使用原有 UI + 原有接口，名称保持「菜好记」', () {
      // 若用 --dart-define=INTEGRATION_BUILD=true 构建/跑测试，此处会按覆盖值变化
      expect(AppConfig.integrationBuildEnabled, isFalse);
      expect(AppConfig.isIntegrationBuild, isFalse);
      expect(AppConfig.pageTitle, '菜好记');
    });
  });

  group('AppConfig.apiOrigin（未传 API_ORIGIN / API_HOST 时）', () {
    tearDown(() {
      // 清理平台覆盖，避免影响其他测试
      debugDefaultTargetPlatformOverride = null;
    });

    test('dev 环境：备案后默认指向 HTTPS 域名', () {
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

    test('版本号规则：环境前缀-项目版本号（dev-1.0.0）', () {
      AppConfig.setEnv(AppEnv.dev);
      expect(AppConfig.versionLabel('1.0.0'), 'dev-1.0.0');
      AppConfig.setEnv(AppEnv.uat);
      expect(AppConfig.versionLabel('1.0.0'), 'uat-1.0.0');
      AppConfig.setEnv(AppEnv.prod);
      expect(AppConfig.versionLabel('1.0.0'), 'prod-1.0.0');
      AppConfig.setEnv(AppEnv.dev);
    });

    test('协议网页地址分别指向后端 agreements/user 与 agreements/privacy', () {
      AppConfig.setEnv(AppEnv.dev);
      expect(
        AppConfig.userAgreementUrl,
        'https://dev-api.jfyqlgc.cn/api/v1/agreements/user',
      );
      expect(
        AppConfig.privacyPolicyUrl,
        'https://dev-api.jfyqlgc.cn/api/v1/agreements/privacy',
      );
    });
  });
}
