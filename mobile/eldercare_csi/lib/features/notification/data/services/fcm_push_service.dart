import 'dart:async';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/api_endpoints.dart';
import '../../../../core/providers/core_providers.dart';

final firebaseConfiguredProvider = Provider<bool>((ref) => false);

final fcmPushServiceProvider = Provider<FcmPushService>((ref) {
  return FcmPushService(
    dio: ref.watch(dioClientProvider).dio,
    firebaseConfigured: ref.watch(firebaseConfiguredProvider),
  );
});

class FcmPushService {
  final Dio _dio;
  final bool _firebaseConfigured;
  StreamSubscription<RemoteMessage>? _messageSubscription;
  StreamSubscription<RemoteMessage>? _openedSubscription;
  StreamSubscription<String>? _tokenSubscription;
  bool _active = false;

  FcmPushService({
    required this._dio,
    required this._firebaseConfigured,
  });

  Future<void> start({
    required void Function(RemoteMessage message) onForegroundMessage,
    required void Function(RemoteMessage message) onNotificationOpened,
  }) async {
    if (!_firebaseConfigured ||
        _active ||
        (!Platform.isAndroid && !Platform.isIOS)) {
      return;
    }
    _active = true;

    try {
      final messaging = FirebaseMessaging.instance;
      final settings = await messaging.requestPermission(
        alert: true,
        badge: true,
        sound: true,
      );
      if (!_active) return;
      if (settings.authorizationStatus == AuthorizationStatus.denied) {
        debugPrint(
          'FCM permission denied; this device will not receive pushes.',
        );
        return;
      }

      await _registerToken(await messaging.getToken());
      if (!_active) return;

      _messageSubscription = FirebaseMessaging.onMessage.listen(
        onForegroundMessage,
      );
      _openedSubscription = FirebaseMessaging.onMessageOpenedApp.listen(
        onNotificationOpened,
      );
      _tokenSubscription = messaging.onTokenRefresh.listen(
        (token) => _registerToken(token),
      );

      final initialMessage = await messaging.getInitialMessage();
      if (_active && initialMessage != null) {
        onNotificationOpened(initialMessage);
      }
    } on FirebaseException catch (error) {
      _active = false;
      debugPrint('FCM setup failed: ${error.message}');
    }
  }

  Future<void> stop() async {
    _active = false;
    await _messageSubscription?.cancel();
    await _openedSubscription?.cancel();
    await _tokenSubscription?.cancel();
    _messageSubscription = null;
    _openedSubscription = null;
    _tokenSubscription = null;
  }

  Future<void> unregisterCurrentToken() async {
    if (!_firebaseConfigured || (!Platform.isAndroid && !Platform.isIOS)) {
      return;
    }
    try {
      final token = await FirebaseMessaging.instance.getToken();
      if (token == null || token.isEmpty) return;
      await _dio.delete(
        ApiEndpoints.notificationTokens,
        queryParameters: {'fcmToken': token},
      );
    } on FirebaseException catch (error) {
      debugPrint('Could not read FCM token during logout: ${error.message}');
    } on DioException catch (error) {
      debugPrint(
        'Could not unregister FCM token during logout: ${error.message}',
      );
    }
  }

  Future<void> _registerToken(String? token) async {
    if (!_active || token == null || token.isEmpty) return;
    try {
      await _dio.post(
        ApiEndpoints.notificationTokens,
        data: {
          'fcmToken': token,
          'platform': Platform.isIOS ? 'IOS' : 'ANDROID',
        },
      );
    } on DioException catch (error) {
      debugPrint('FCM token registration failed: ${error.message}');
    }
  }
}
