import 'package:dio/dio.dart';
import 'package:frontend/core/constants/api_constants.dart';

import '../../storage/secure_storage.dart';
import '../session_events.dart';

class AuthInterceptor extends Interceptor {
  final SecureStorage _secureStorage;
  final Dio _dio;

  Future<bool>? _refreshFuture;
  int? _refreshVersion;

  AuthInterceptor({
    required SecureStorage secureStorage,
    required Dio dio,
  })  : _secureStorage = secureStorage,
        _dio = dio;

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    final version = _secureStorage.sessionVersion;
    options.extra['sessionVersion'] ??= version;
    if (options.extra['sessionVersion'] != version) {
      return handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
          error: 'Session ended'));
    }
    options.headers.remove('Authorization');
    if (options.extra['skipAuth'] == true) return handler.next(options);
    final token = await _secureStorage.getAccessToken();
    if (version != _secureStorage.sessionVersion) {
      return handler.reject(DioException(
          requestOptions: options,
          type: DioExceptionType.cancel,
          error: 'Session ended'));
    }

    if (token != null && token.isNotEmpty) {
      options.headers['Authorization'] = 'Bearer $token';
    }

    return handler.next(options);
  }

  @override
  void onResponse(Response response, ResponseInterceptorHandler handler) {
    if (response.requestOptions.extra['sessionVersion'] !=
        _secureStorage.sessionVersion) {
      return handler.reject(DioException(
          requestOptions: response.requestOptions,
          type: DioExceptionType.cancel,
          error: 'Session ended'));
    }
    handler.next(response);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final isUnauthorized = err.response?.statusCode == 401;
    final isRefreshRequest =
        err.requestOptions.extra['skipAuthRefresh'] == true;

    final version = err.requestOptions.extra['sessionVersion'];
    final publicAuthRequest = [
      ApiConstants.authLogin,
      ApiConstants.authRegister,
      ApiConstants.authRecover,
      ApiConstants.authReset,
      ApiConstants.authLogout
    ].contains(err.requestOptions.path);
    if (!isUnauthorized ||
        isRefreshRequest ||
        publicAuthRequest ||
        version != _secureStorage.sessionVersion) {
      return handler.next(err);
    }

    if (err.requestOptions.extra['retried'] == true) {
      await _clearSession();
      return handler.next(err);
    }

    final refreshed = await _refreshTokens();
    if (version != _secureStorage.sessionVersion) return handler.next(err);
    if (!refreshed) {
      await _clearSession();
      return handler.next(err);
    }

    try {
      err.requestOptions.extra['retried'] = true;
      final response = await _dio.fetch<dynamic>(err.requestOptions);
      return handler.resolve(response);
    } on DioException catch (e) {
      return handler.next(e);
    } catch (_) {
      return handler.next(err);
    }
  }

  Future<bool> _refreshTokens() {
    final existing = _refreshFuture;
    final version = _secureStorage.sessionVersion;
    if (existing != null && _refreshVersion == version) {
      return existing;
    }

    final future = _performRefresh().whenComplete(() {
      if (_refreshVersion == version) _refreshFuture = null;
    });
    _refreshVersion = version;
    _refreshFuture = future;
    return future;
  }

  Future<bool> _performRefresh() async {
    final version = _secureStorage.sessionVersion;
    final refreshToken = await _secureStorage.getRefreshToken();
    if (refreshToken == null || refreshToken.isEmpty) {
      return false;
    }

    try {
      final response = await _dio.post(
        ApiConstants.authRefresh,
        data: {'refresh_token': refreshToken},
        options: Options(extra: {
          'skipAuthRefresh': true,
          'skipAuth': true,
          'sessionVersion': version
        }),
      );

      final data = response.data;
      if (data is! Map) {
        return false;
      }

      final newAccessToken = data['access_token'];
      final newRefreshToken = data['refresh_token'];
      if (newAccessToken is! String || newRefreshToken is! String) {
        return false;
      }

      return await _secureStorage.saveSession(
        accessToken: newAccessToken,
        refreshToken: newRefreshToken,
        expectedVersion: version,
      );
    } on DioException {
      return false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _clearSession() async {
    await _secureStorage.clearAll();
    notifySessionExpired();
  }
}
