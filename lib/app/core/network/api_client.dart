import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';

import '../config/app_config.dart';
import '../storage/token_storage.dart';
import 'api_exception.dart';

/// 全局 HTTP 客户端
///
/// 封装 Dio 的三件事：
/// 1. 统一 baseUrl、超时时间、JSON 请求头（业务层只写相对路径，如 `/auth/login`）
/// 2. 请求拦截器自动附加 `Authorization: Bearer <token>`
/// 3. 把所有网络错误统一转换为 [ApiException]，业务层只需 catch 一种异常
///
/// 通过 GetX 以单例方式注册（见 InitialBinding），全局共享同一个 Dio 实例。
class ApiClient {
  /// 创建客户端并完成拦截器配置
  ApiClient() {
    _dio = Dio(
      BaseOptions(
        // 业务接口根地址，例如 http://127.0.0.1:8000/api/v1
        baseUrl: AppConfig.apiBaseUrl,
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        responseType: ResponseType.json,
        headers: <String, dynamic>{
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    _dio.interceptors.add(
      InterceptorsWrapper(
        // 每次请求前尝试补上登录 token（未登录时保持原样）
        onRequest:
            (RequestOptions options, RequestInterceptorHandler handler) async {
              final String? token = await TokenStorage.readToken();
              if (token != null) {
                options.headers['Authorization'] = 'Bearer $token';
              }
              handler.next(options);
            },
      ),
    );

    // 仅调试包打印请求/响应日志，方便在控制台排查问题
    if (kDebugMode) {
      _dio.interceptors.add(
        LogInterceptor(
          requestBody: true,
          responseBody: true,
          logPrint: (Object object) => debugPrint(object.toString()),
        ),
      );
    }
  }

  /// Dio 实例，仅在需要底层能力（取消请求、上传进度等）时暴露使用
  late final Dio _dio;

  /// 供上传等特殊场景直接拿到 Dio
  Dio get dio => _dio;

  /// 发送 GET 请求并返回反序列化后的数据
  ///
  /// - [path]：相对 `/api/v1` 的路径，如 `/dishes`
  /// - [queryParameters]：查询参数
  /// - [T]：期望的返回类型，如 `List<dynamic>` 或 `Map<String, dynamic>`
  Future<T> get<T>(String path, {Map<String, dynamic>? queryParameters}) async {
    return _send<T>(() => _dio.get<T>(path, queryParameters: queryParameters));
  }

  /// 发送 POST 请求并返回反序列化后的数据
  Future<T> post<T>(
    String path, {
    Object? data,
    Map<String, dynamic>? queryParameters,
  }) async {
    return _send<T>(
      () => _dio.post<T>(path, data: data, queryParameters: queryParameters),
    );
  }

  /// 发送 PUT 请求并返回反序列化后的数据
  Future<T> put<T>(String path, {Object? data}) async {
    return _send<T>(() => _dio.put<T>(path, data: data));
  }

  /// 发送 PATCH 请求并返回反序列化后的数据
  ///
  /// 用于局部更新资源（如修改昵称只提交 nickname 字段）。
  Future<T> patch<T>(String path, {Object? data}) async {
    return _send<T>(() => _dio.patch<T>(path, data: data));
  }

  /// 发送 multipart/form-data 表单请求并返回反序列化后的数据
  ///
  /// 用于文件上传场景（如上传头像）：[formData] 由业务层用 FormData 组装。
  /// Dio 检测到请求体是 FormData 时会自动把 Content-Type 改为
  /// `multipart/form-data; boundary=...`，无需手动设置请求头。
  Future<T> postForm<T>(String path, {required FormData formData}) async {
    return _send<T>(() => _dio.post<T>(path, data: formData));
  }

  /// 发送 DELETE 请求并返回反序列化后的数据
  Future<T> delete<T>(String path) async {
    return _send<T>(() => _dio.delete<T>(path));
  }

  /// 探测后端是否可用（访问根地址的 `/health`，不属于 /api/v1 版本前缀）
  ///
  /// 返回 true 表示后端已启动且返回了预期结果。
  /// 失败时同样抛出 [ApiException]，由调用方决定如何提示。
  Future<bool> ping() async {
    return _guard<bool>(() async {
      final Response<Map<String, dynamic>> response = await _dio
          .get<Map<String, dynamic>>('${AppConfig.apiOrigin}/health');
      return response.data?['status'] == 'ok';
    });
  }

  /// 统一执行请求并解包响应体
  ///
  /// Dio 返回的是 [Response]，业务层真正需要的是其中的 data，
  /// 这里统一取出并做类型转换，所有公开请求方法都走这里。
  Future<T> _send<T>(Future<Response<T>> Function() request) async {
    return _guard<T>(() async {
      final Response<T> response = await request();
      return response.data as T;
    });
  }

  /// 统一捕获网络异常
  ///
  /// 把 DioException 翻译成 [ApiException]，保证业务层只处理一种错误类型。
  Future<T> _guard<T>(Future<T> Function() action) async {
    try {
      return await action();
    } on DioException catch (error) {
      throw ApiException.fromDioError(error);
    }
  }
}
