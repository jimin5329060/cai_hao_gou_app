import 'package:dio/dio.dart';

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
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>(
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
    final Map<String, dynamic> data = await _apiClient
        .post<Map<String, dynamic>>('/auth/register', data: body);
    return data['access_token'] as String;
  }

  /// 获取当前登录用户
  ///
  /// 依赖请求拦截器自动附加的 `Authorization: Bearer <token>`，
  /// 可用于校验本地 token 是否仍然有效。
  Future<User> me() async {
    final Map<String, dynamic> data = await _apiClient
        .get<Map<String, dynamic>>('/auth/me');
    return User.fromJson(data);
  }

  /// 修改当前用户昵称
  ///
  /// 调用 `PATCH /auth/me`，成功返回后端更新后的完整用户信息；
  /// 失败时 [ApiClient] 会抛出 ApiException，其中文提示可直接展示。
  Future<User> updateNickname(String nickname) async {
    final Map<String, dynamic> data = await _apiClient
        .patch<Map<String, dynamic>>(
          '/auth/me',
          data: <String, dynamic>{'nickname': nickname},
        );
    return User.fromJson(data);
  }

  /// 上传当前用户头像
  ///
  /// 调用 `POST /auth/me/avatar`，以 multipart/form-data 上传字段名为 `file`
  /// 的图片文件，成功返回后端更新后的完整用户信息。
  ///
  /// [bytes]：图片二进制内容；[filename]：文件名（需带扩展名，Dio 会据此
  /// 推断 Content-Type，如 avatar.jpg → image/jpeg，后端据此校验图片类型）。
  Future<User> uploadAvatar({
    required List<int> bytes,
    required String filename,
  }) async {
    // 用表单字段 file 承载图片，与后端 `file: UploadFile = File(...)` 对应
    final FormData formData = FormData.fromMap(<String, dynamic>{
      'file': MultipartFile.fromBytes(bytes, filename: filename),
    });
    final Map<String, dynamic> data = await _apiClient
        .postForm<Map<String, dynamic>>('/auth/me/avatar', formData: formData);
    return User.fromJson(data);
  }
}
