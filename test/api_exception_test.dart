import 'package:changhaogou/app/core/network/api_exception.dart';
import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';

/// 单元测试：ApiException 的错误翻译逻辑
///
/// 这层是「后端返回什么，界面就显示什么」的关键，
/// 覆盖四种常见情况：超时、连不上、FastAPI 业务异常、参数校验异常。
void main() {
  /// 构造一个只用于测试的请求配置
  RequestOptions buildOptions() => RequestOptions(path: '/test');

  group('ApiException.fromDioError', () {
    test('连接超时 → 提示网络超时', () {
      final DioException error = DioException(
        requestOptions: buildOptions(),
        type: DioExceptionType.connectionTimeout,
      );

      expect(ApiException.fromDioError(error).message, contains('超时'));
    });

    test('无法连接服务器 → 提示检查后端', () {
      final DioException error = DioException(
        requestOptions: buildOptions(),
        type: DioExceptionType.connectionError,
      );

      expect(ApiException.fromDioError(error).message, contains('无法连接服务器'));
    });

    test('FastAPI 业务异常 detail → 直接取文案与状态码', () {
      final DioException error = DioException(
        requestOptions: buildOptions(),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: buildOptions(),
          statusCode: 400,
          data: <String, dynamic>{'detail': '手机号已注册'},
        ),
      );

      final ApiException exception = ApiException.fromDioError(error);
      expect(exception.statusCode, 400);
      expect(exception.message, '手机号已注册');
      expect(exception.isUnauthorized, isFalse);
    });

    test('FastAPI 参数校验异常（detail 为数组）→ 取第一条 msg', () {
      final DioException error = DioException(
        requestOptions: buildOptions(),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: buildOptions(),
          statusCode: 422,
          data: <String, dynamic>{
            'detail': <dynamic>[
              <String, dynamic>{'loc': <String>['body', 'phone'], 'msg': '字段不能为空'},
            ],
          },
        ),
      );

      expect(ApiException.fromDioError(error).message, '字段不能为空');
    });

    test('401 会被标记为登录失效', () {
      final DioException error = DioException(
        requestOptions: buildOptions(),
        type: DioExceptionType.badResponse,
        response: Response<dynamic>(
          requestOptions: buildOptions(),
          statusCode: 401,
          data: <String, dynamic>{'detail': '登录状态已失效'},
        ),
      );

      expect(ApiException.fromDioError(error).isUnauthorized, isTrue);
    });
  });
}
