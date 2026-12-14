import 'package:dio/dio.dart';

/// 统一的接口异常
///
/// Dio 抛出的 [DioException] 携带的信息面向网络层，直接抛给界面很难看。
/// 这里把它翻译成「一句中文提示 + 状态码」，业务层（Controller / Page）
/// 只需要 catch [ApiException] 并弹提示即可。
class ApiException implements Exception {
  /// 构造一个接口异常
  ///
  /// - [message]：给用户看的中文提示
  /// - [statusCode]：HTTP 状态码，网络层面的错误（如超时）为 null
  const ApiException({required this.message, this.statusCode});

  /// 中文错误提示
  final String message;

  /// HTTP 状态码（可能为空）
  final int? statusCode;

  /// 是否属于登录态失效（token 过期 / 未登录）
  ///
  /// 业务层可以据此统一跳转登录页。
  bool get isUnauthorized => statusCode == 401;

  /// 把 Dio 的异常转换成业务可读的 [ApiException]
  factory ApiException.fromDioError(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return const ApiException(message: '网络超时，请检查网络后重试');
      case DioExceptionType.transformTimeout:
        return const ApiException(message: '数据处理超时，请重试');
      case DioExceptionType.connectionError:
        return const ApiException(message: '无法连接服务器，请确认后端已启动');
      case DioExceptionType.cancel:
        return const ApiException(message: '请求已取消');
      case DioExceptionType.badCertificate:
        return const ApiException(message: '服务器证书校验失败');
      case DioExceptionType.badResponse:
        final int? statusCode = error.response?.statusCode;
        return ApiException(
          message: _parseDetail(error.response?.data) ?? '请求失败（$statusCode）',
          statusCode: statusCode,
        );
      case DioExceptionType.unknown:
        return ApiException(message: '网络异常：${error.message ?? '未知错误'}');
    }
  }

  /// 从后端返回体里提取错误信息
  ///
  /// 兼容 FastAPI 的两种格式：
  /// - 业务异常：`{"detail": "手机号已注册"}`
  /// - 参数校验失败：`{"detail": [{"msg": "字段必填", ...}]}`
  static String? _parseDetail(dynamic data) {
    if (data is Map) {
      final dynamic detail = data['detail'];
      if (detail is String && detail.isNotEmpty) {
        return detail;
      }
      if (detail is List && detail.isNotEmpty) {
        final dynamic first = detail.first;
        if (first is Map && first['msg'] != null) {
          return first['msg'].toString();
        }
      }
    }
    if (data is String && data.isNotEmpty) {
      return data;
    }
    return null;
  }

  /// 便于日志排查时直接打印
  @override
  String toString() => 'ApiException(statusCode: $statusCode, message: $message)';
}
