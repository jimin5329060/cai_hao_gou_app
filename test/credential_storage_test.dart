import 'package:changhaogou/app/core/storage/credential_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// 单元测试：登录页「记住密码」本地存储
///
/// 覆盖未保存、保存后读取、清除、残缺数据兜底四种情况，
/// 确保登录页回填与取消勾选清除逻辑依赖的存储行为稳定。
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  setUp(() {
    // 每个用例前重置为空的本地存储，避免用例之间互相影响
    SharedPreferences.setMockInitialValues(<String, Object>{});
  });

  test('未保存任何记录时 read 返回 null', () async {
    expect(await CredentialStorage.read(), isNull);
  });

  test('保存后能读取到相同的手机号与密码', () async {
    await CredentialStorage.save(phone: '13800000001', password: 'secret123');

    final RememberedCredential? credential = await CredentialStorage.read();
    expect(credential, isNotNull);
    expect(credential!.phone, '13800000001');
    expect(credential.password, 'secret123');
  });

  test('清除后 read 返回 null', () async {
    await CredentialStorage.save(phone: '13800000001', password: 'secret123');
    await CredentialStorage.clear();

    expect(await CredentialStorage.read(), isNull);
  });

  test('只有手机号或密码为空时视为未记住', () async {
    // 只有手机号、缺密码
    SharedPreferences.setMockInitialValues(<String, Object>{
      'remembered_login_phone': '13800000001',
    });
    expect(await CredentialStorage.read(), isNull);

    // 手机号为空串、密码存在
    SharedPreferences.setMockInitialValues(<String, Object>{
      'remembered_login_phone': '',
      'remembered_login_password': 'secret123',
    });
    expect(await CredentialStorage.read(), isNull);
  });
}
