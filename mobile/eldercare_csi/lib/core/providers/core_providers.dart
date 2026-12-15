import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';
import '../network/dio_client.dart';
import '../storage/app_preferences.dart';
import '../storage/token_storage.dart';

/// Must be overridden in `main()` with an initialized SharedPreferences instance.
final sharedPreferencesProvider = Provider<SharedPreferences>((ref) {
  throw UnimplementedError('sharedPreferencesProvider must be overridden');
});

final appPreferencesProvider = Provider<AppPreferences>((ref) {
  return AppPreferences(ref.watch(sharedPreferencesProvider));
});

final tokenStorageProvider = Provider<TokenStorage>((ref) {
  return TokenStorage();
});

/// Stream/callback signal when refresh token fails and user must re-login.
final sessionExpiredCounterProvider = StateProvider<int>((ref) => 0);

final dioClientProvider = Provider<DioClient>((ref) {
  return DioClient(
    preferences: ref.watch(appPreferencesProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
    onSessionExpired: () {
      ref.read(sessionExpiredCounterProvider.notifier).state++;
    },
  );
});
