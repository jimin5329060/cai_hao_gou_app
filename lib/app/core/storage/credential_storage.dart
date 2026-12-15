import 'package:shared_preferences/shared_preferences.dart';

/// 记住的登录账号信息
///
/// 仅承载「记住密码」功能所需的手机号与密码，不做业务校验。
class RememberedCredential {
  /// 构造记住的登录账号信息
  const RememberedCredential({required this.phone, required this.password});

  /// 手机号
  final String phone;

  /// 密码
  final String password;
}

/// 「记住密码」本地存储
///
/// 登录页勾选「记住密码」且登录成功后，把手机号与密码写入
/// [SharedPreferences]，下次打开登录页自动回填；未勾选并登录成功时清除。
///
/// 与 TokenStorage 分离：退出登录只清理 token / 用户信息，
/// 不会清掉这里记住的账号密码。
///
/// 说明：当前为明文存储，满足个人项目 + 测试阶段需要；
/// 若后续要求更高安全性，可替换为 flutter_secure_storage，调用方无需改动。
class CredentialStorage {
  // 私有构造：全部用静态方法访问，禁止实例化
  CredentialStorage._();

  /// SharedPreferences 中存放记住的手机号的键名
  static const String _phoneKey = 'remembered_login_phone';

  /// SharedPreferences 中存放记住的密码的键名
  static const String _passwordKey = 'remembered_login_password';

  /// 读取本地记住的账号密码
  ///
  /// 手机号或密码任一缺失/为空都视为未记住，返回 null，
  /// 避免出现只回填手机号或只回填密码的半残状态。
  static Future<RememberedCredential?> read() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    final String? phone = prefs.getString(_phoneKey);
    final String? password = prefs.getString(_passwordKey);
    if (phone == null || phone.isEmpty || password == null || password.isEmpty) {
      return null;
    }
    return RememberedCredential(phone: phone, password: password);
  }

  /// 保存记住的账号密码（勾选「记住密码」且登录成功时调用）
  static Future<void> save({
    required String phone,
    required String password,
  }) async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.setString(_phoneKey, phone);
    await prefs.setString(_passwordKey, password);
  }

  /// 清除记住的账号密码（取消勾选「记住密码」且登录成功时调用）
  static Future<void> clear() async {
    final SharedPreferences prefs = await SharedPreferences.getInstance();
    await prefs.remove(_phoneKey);
    await prefs.remove(_passwordKey);
  }
}
