import 'package:shared_preferences/shared_preferences.dart';

/// 本地登录凭证存储
///
/// 只负责「读写 token」这一件事，底层用 [SharedPreferences]（iOS 为 NSUserDefaults，
/// Android 为 SharedPreferences，鸿蒙走对应的轻量存储实现）。
///
/// 说明：这里是明文存储，满足当前阶段（个人项目 + 测试环境）需要；
/// 若后续要求更高安全性，可替换为 flutter_secure_storage，调用方无需改动。
class TokenStorage {
  // 私有构造：全部用静态方法访问，禁止实例化
  TokenStorage._();

  /// SharedPreferences 中存放 token 的键名
  static const String _tokenKey = 'access_token';

  /// 单例缓存，避免每次读写都重新打开存储文件
  static SharedPreferences? _prefs;

  /// 获取 SharedPreferences 实例（首次调用时初始化，之后复用缓存）
  static Future<SharedPreferences> _instance() async {
    return _prefs ??= await SharedPreferences.getInstance();
  }

  /// 读取本地保存的 token，未登录时返回 null
  static Future<String?> readToken() async {
    final SharedPreferences prefs = await _instance();
    final String? token = prefs.getString(_tokenKey);
    // 空字符串视作未登录，避免把无效 token 带去请求头
    if (token == null || token.isEmpty) {
      return null;
    }
    return token;
  }

  /// 保存登录成功后拿到的 token
  static Future<void> saveToken(String token) async {
    final SharedPreferences prefs = await _instance();
    await prefs.setString(_tokenKey, token);
  }

  /// 清除 token（退出登录 / token 过期时调用）
  static Future<void> clearToken() async {
    final SharedPreferences prefs = await _instance();
    await prefs.remove(_tokenKey);
  }
}
