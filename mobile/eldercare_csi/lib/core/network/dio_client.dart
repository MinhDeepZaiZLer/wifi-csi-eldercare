import 'package:dio/dio.dart';
import '../config/app_config.dart';
import '../error/failures.dart';
import '../storage/app_preferences.dart';
import '../storage/token_storage.dart';
import 'auth_interceptor.dart';

/// Configured Dio HTTP client + centralized DioException -> Failure mapper.
class DioClient {
  late final Dio dio;
  final AppPreferences _preferences;

  DioClient({
    required AppPreferences preferences,
    required TokenStorage tokenStorage,
    void Function()? onSessionExpired,
  }) : _preferences = preferences {
    dio = Dio(
      BaseOptions(
        baseUrl: _preferences.getBaseUrl(),
        connectTimeout: AppConfig.connectTimeout,
        receiveTimeout: AppConfig.receiveTimeout,
        sendTimeout: AppConfig.sendTimeout,
        headers: {
          'Content-Type': 'application/json',
          'Accept': 'application/json',
        },
      ),
    );

    dio.interceptors.add(
      AuthInterceptor(
        dio: dio,
        tokenStorage: tokenStorage,
        onSessionExpired: onSessionExpired,
      ),
    );
  }

  void updateBaseUrl(String newBaseUrl) {
    dio.options.baseUrl = newBaseUrl.trim().replaceAll(RegExp(r'/+$'), '');
  }

  static Failure mapDioError(Object error) {
    if (error is DioException) {
      switch (error.type) {
        case DioExceptionType.connectionTimeout:
        case DioExceptionType.sendTimeout:
        case DioExceptionType.receiveTimeout:
        case DioExceptionType.connectionError:
        case DioExceptionType.transformTimeout:
          return const NetworkFailure();
        case DioExceptionType.badResponse:
          final status = error.response?.statusCode;
          final data = error.response?.data;
          String msg = 'Lỗi máy chủ ($status)';
          if (data is Map<String, dynamic>) {
            msg = (data['message'] ?? data['error'] ?? data['detail'] ?? msg)
                .toString();
          } else if (data is String && data.isNotEmpty) {
            msg = data;
          }
          if (status == 401 || status == 403) {
            return AuthFailure(msg, status);
          }
          if (status == 400 || status == 422) {
            return ValidationFailure(msg);
          }
          return ServerFailure(msg, statusCode: status);
        case DioExceptionType.cancel:
          return const UnexpectedFailure('Yêu cầu đã bị huỷ.');
        case DioExceptionType.badCertificate:
          return const NetworkFailure('Lỗi chứng chỉ SSL.');
        case DioExceptionType.unknown:
          return const NetworkFailure();
      }
    }
    return UnexpectedFailure(error.toString());
  }
}
