import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'core/providers/core_providers.dart';
import 'core/theme/app_theme.dart';
import 'features/auth/presentation/pages/login_page.dart';
import 'features/auth/presentation/providers/auth_provider.dart';
import 'features/home/presentation/pages/main_shell_page.dart';
import 'features/notification/data/services/fcm_push_service.dart';
import 'features/notification/presentation/pages/notifications_page.dart';
import 'features/notification/presentation/providers/notification_provider.dart';
import 'shared/widgets/care_mascot.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final prefs = await SharedPreferences.getInstance();
  var firebaseConfigured = false;
  if (defaultTargetPlatform == TargetPlatform.android ||
      defaultTargetPlatform == TargetPlatform.iOS) {
    try {
      await Firebase.initializeApp();
      firebaseConfigured = true;
    } on FirebaseException catch (error) {
      debugPrint(
        'Firebase initialization failed; push notifications are disabled: '
        '${error.message}',
      );
    }
  }

  runApp(
    ProviderScope(
      overrides: [
        sharedPreferencesProvider.overrideWithValue(prefs),
        firebaseConfiguredProvider.overrideWithValue(firebaseConfigured),
      ],
      child: const EldercareApp(),
    ),
  );
}

class EldercareApp extends ConsumerStatefulWidget {
  const EldercareApp({super.key});

  @override
  ConsumerState<EldercareApp> createState() => _EldercareAppState();
}

class _EldercareAppState extends ConsumerState<EldercareApp> {
  final _navigatorKey = GlobalKey<NavigatorState>();
  final _messengerKey = GlobalKey<ScaffoldMessengerState>();

  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(authProvider.notifier).checkSession());
  }

  void _openNotifications() {
    _navigatorKey.currentState?.push(
      MaterialPageRoute<void>(builder: (_) => const NotificationsPage()),
    );
  }

  void _startPushNotifications() {
    ref
        .read(fcmPushServiceProvider)
        .start(
          onForegroundMessage: (message) {
            final notification = message.notification;
            _messengerKey.currentState
              ?..hideCurrentSnackBar()
              ..showSnackBar(
                SnackBar(
                  content: Text(
                    notification?.title ??
                        notification?.body ??
                        'Thông báo mới',
                  ),
                  duration: const Duration(seconds: 6),
                  action: SnackBarAction(
                    label: 'XEM',
                    onPressed: _openNotifications,
                  ),
                ),
              );
            ref.read(notificationProvider.notifier).load();
          },
          onNotificationOpened: (_) => _openNotifications(),
        );
  }

  @override
  Widget build(BuildContext context) {
    ref.listen<AuthStatus>(authProvider.select((state) => state.status), (
      _,
      status,
    ) {
      if (status == AuthStatus.authenticated) {
        _startPushNotifications();
      } else {
        ref.read(fcmPushServiceProvider).stop();
      }
    });
    final auth = ref.watch(authProvider);

    return MaterialApp(
      title: 'WiFi CSI Eldercare',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      navigatorKey: _navigatorKey,
      scaffoldMessengerKey: _messengerKey,
      home: switch (auth.status) {
        AuthStatus.initial || AuthStatus.loading => const _SplashView(),
        AuthStatus.authenticated => const MainShellPage(),
        AuthStatus.unauthenticated => const LoginPage(),
      },
    );
  }
}

class _SplashView extends StatelessWidget {
  const _SplashView();

  @override
  Widget build(BuildContext context) {
    return const Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CareMascot(mood: MascotMood.happy, size: 112),
            SizedBox(height: 16),
            CircularProgressIndicator(color: AppColors.primaryBlue),
          ],
        ),
      ),
    );
  }
}
