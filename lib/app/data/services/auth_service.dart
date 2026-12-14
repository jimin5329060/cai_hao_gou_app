import '../../core/network/api_client.dart';
import '../models/user.dart';

/// 认证服务
///
/// 封装后端 `/api/v1/auth/*` 三个接口，只负责「发请求 + 解析返回」，
/// 不做本地存储与页面跳转（这些由 AuthController 决定）。
class AuthService {
  /// 构造认证服务
  ///
  /// [apiClient] 由 GetX 注入，全局复用同一个 Dio 实例。
  AuthService(this._apiClient);

  /// 网络客户端
  final ApiClient _apiClient;

  /// 登录
  ///
  /// 成功返回 JWT 字符串；失败时 [ApiClient] 会抛出 ApiException，
  /// 其中文提示可直接展示给用户。
  Future<String> login({
    required String phone,
    required String password,
  }) async {
    final Map<String, dynamic> data = await _apiClient.post<Map<String, dynamic>>(
      '/auth/login',
      data: <String, dynamic>{'phone': phone, 'password': password},
    );
    return data['access_token'] as String;
  }

  /// 注册
  ///
  /// 后端注册成功后直接签发 token，因此这里同样返回 JWT。
  /// [nickname] 为空时不下发该字段，交给后端使用默认规则。
  Future<String> register({
    required String phone,
    required String password,
    String? nickname,
  }) async {
    final Map<String, dynamic> body = <String, dynamic>{
      'phone': phone,
      'password': password,
    };
    final String? name = nickname?.trim();
    if (name != null && name.isNotEmpty) {
      body['nickname'] = name;
    }
    final Map<String, dynamic> data = await _apiClient.post<Map<String, dynamic>>(
      '/auth/register',
      data: body,
    );
    return data['access_token'] as String;
  }

  /// 获取当前登录用户
  ///
  /// 依赖请求拦截器自动附加的 `Authorization: Bearer <token>`，
  /// 可用于校验本地 token 是否仍然有效。
  Future<User> me() async {
    final Map<String, dynamic> data =
        await _apiClient.get<Map<String, dynamic>>('/auth/me');
    return User.fromJson(data);
  }
}
