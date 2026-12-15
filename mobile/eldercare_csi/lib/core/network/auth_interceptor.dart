import 'dart:async';
import 'package:dio/dio.dart';
import '../network/api_endpoints.dart';
import '../storage/token_storage.dart';

/// Injects `Authorization: Bearer <accessToken>` and transparently refreshes
/// expired tokens on HTTP 401 before retrying the failed request once.
class AuthInterceptor extends Interceptor {
  final Dio _dio;
  final TokenStorage _tokenStorage;
  final void Function()? onSessionExpired;

  Completer<String?>? _refreshCompleter;

  AuthInterceptor({
    required Dio dio,
    required TokenStorage tokenStorage,
    this.onSessionExpired,
  })  : _dio = dio,
        _tokenStorage = tokenStorage;

  static bool _isAuthPublicEndpoint(String path) {
    return path.endsWith(ApiEndpoints.login) ||
        path.endsWith(ApiEndpoints.register) ||
        path.endsWith(ApiEndpoints.refresh) ||
        path.endsWith(ApiEndpoints.testGateway);
  }

  @override
  Future<void> onRequest(
    RequestOptions options,
    RequestInterceptorHandler handler,
  ) async {
    if (!_isAuthPublicEndpoint(options.path)) {
      final token = await _tokenStorage.getAccessToken();
      if (token != null && token.isNotEmpty) {
        options.headers['Authorization'] = 'Bearer $token';
      }
    }
    handler.next(options);
  }

  @override
  Future<void> onError(
    DioException err,
    ErrorInterceptorHandler handler,
  ) async {
    final status = err.response?.statusCode;
    final requestOptions = err.requestOptions;

    if (status == 401 &&
        !_isAuthPublicEndpoint(requestOptions.path) &&
        requestOptions.extra['_retried'] != true) {
      final newAccessToken = await _refreshAccessToken();
      if (newAccessToken != null && newAccessToken.isNotEmpty) {
        requestOptions.extra['_retried'] = true;
        requestOptions.headers['Authorization'] = 'Bearer $newAccessToken';
        try {
          final response = await _dio.fetch(requestOptions);
          return handler.resolve(response);
        } on DioException catch (retryError) {
          return handler.next(retryError);
        }
      } else {
        await _tokenStorage.clearTokens();
        onSessionExpired?.call();
      }
    }
    handler.next(err);
  }

  Future<String?> _refreshAccessToken() async {
    if (_refreshCompleter != null) {
      return _refreshCompleter!.future;
    }

    _refreshCompleter = Completer<String?>();
    try {
      final refreshToken = await _tokenStorage.getRefreshToken();
      if (refreshToken == null || refreshToken.isEmpty) {
        _refreshCompleter!.complete(null);
        return null;
      }

      // Use a fresh Dio without AuthInterceptor to avoid recursive loops
      final refreshDio = Dio(
        BaseOptions(
          baseUrl: _dio.options.baseUrl,
          connectTimeout: _dio.options.connectTimeout,
          receiveTimeout: _dio.options.receiveTimeout,
          headers: {'Content-Type': 'application/json'},
        ),
      );

      final response = await refreshDio.post(
        ApiEndpoints.refresh,
        data: {'refreshToken': refreshToken},
      );

      final data = response.data as Map<String, dynamic>;
      final access = data['accessToken'] as String?;
      final refresh = data['refreshToken'] as String? ?? refreshToken;

      if (access != null && access.isNotEmpty) {
        await _tokenStorage.saveTokens(
          accessToken: access,
          refreshToken: refresh,
        );
        _refreshCompleter!.complete(access);
        return access;
      }
      _refreshCompleter!.complete(null);
      return null;
    } catch (_) {
      _refreshCompleter!.complete(null);
      return null;
    } finally {
      _refreshCompleter = null;
    }
  }
}
