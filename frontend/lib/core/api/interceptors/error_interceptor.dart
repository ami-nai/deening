import 'package:dio/dio.dart';
import '../../error/exceptions.dart';

class ErrorInterceptor extends Interceptor {
  @override
  void onError(DioException err, ErrorInterceptorHandler handler) {
    final exception = _mapException(err);
    handler.reject(
      DioException(
        requestOptions: err.requestOptions,
        error: exception,
        type: err.type,
        response: err.response,
      ),
    );
  }

  AppException _mapException(DioException error) {
    switch (error.type) {
      case DioExceptionType.connectionTimeout:
      case DioExceptionType.sendTimeout:
      case DioExceptionType.receiveTimeout:
        return NetworkException(
          message: 'Connection timeout. Please check your internet.',
          code: 'TIMEOUT',
        );
      case DioExceptionType.connectionError:
        return NetworkException(
          message: 'No internet connection.',
          code: 'NO_CONNECTION',
        );
      case DioExceptionType.badResponse:
        return _mapStatusCodeException(error.response);
      case DioExceptionType.cancel:
        return AppException(
          message: 'Request cancelled',
          code: 'CANCELLED',
        );
      default:
        return AppException(
          message: error.message ?? 'An error occurred',
          code: 'UNKNOWN',
        );
    }
  }

  AppException _mapStatusCodeException(Response<dynamic>? response) {
    final statusCode = response?.statusCode;
    switch (statusCode) {
      case 400:
        // The backend explains a refused request in `detail`, written for
        // people (e.g. "Only today and the 3 days before it can be changed.").
        final data = response?.data;
        final detail = data is Map ? data['detail'] : null;
        return ValidationException(
          message: detail is String ? detail : 'Invalid request',
          code: '400',
        );
      case 401:
        return UnauthorizedException(
          message: 'Unauthorized',
          code: '401',
        );
      case 403:
        return UnauthorizedException(
          message: 'Forbidden',
          code: '403',
        );
      case 404:
        return ServerException(
          message: 'Not found',
          code: '404',
        );
      case 429:
        return ServerException(
          message:
              'Too many attempts. Please wait a few minutes and try again.',
          code: '429',
        );
      case 503:
        // e.g. "Password recovery by email isn't available yet."
        final data = response?.data;
        final detail = data is Map ? data['detail'] : null;
        return ServerException(
          message: detail is String ? detail : 'Server error',
          code: '503',
        );
      case 500:
      case 502:
        return ServerException(
          message: 'Server error',
          code: '$statusCode',
        );
      default:
        return ServerException(
          message: 'An error occurred',
          code: '$statusCode',
        );
    }
  }
}
