import 'package:flutter/foundation.dart';

/// Application-wide configuration constants.
class AppConfig {
  AppConfig._();

  /// Default API Gateway base URL.
  /// Android Emulator uses 10.0.2.2 to reach host localhost:8080.
  /// Desktop/Web/iOS Simulator can use localhost:8080.
  static String get defaultBaseUrl {
    if (kIsWeb) return 'http://localhost:8080';
    switch (defaultTargetPlatform) {
      case TargetPlatform.android:
        // return 'http://10.0.2.2:8080';
        return 'https://jusskynn.tail5c0944.ts.net';
      default:
        return 'http://localhost:8080';
    }
  }

  static const Duration connectTimeout = Duration(seconds: 12);
  static const Duration receiveTimeout = Duration(seconds: 15);
  static const Duration sendTimeout = Duration(seconds: 15);
  static const Duration pollingInterval = Duration(seconds: 15);
}
