import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/storage/app_preferences.dart';
import '../../../notification/data/services/fcm_push_service.dart';
import '../../data/datasources/auth_remote_datasource.dart';
import '../../data/repositories/auth_repository_impl.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../../domain/usecases/auth_usecases.dart';

final authRemoteDataSourceProvider = Provider<AuthRemoteDataSource>((ref) {
  return AuthRemoteDataSource(ref.watch(dioClientProvider).dio);
});

final authRepositoryProvider = Provider<AuthRepository>((ref) {
  return AuthRepositoryImpl(
    remote: ref.watch(authRemoteDataSourceProvider),
    tokenStorage: ref.watch(tokenStorageProvider),
  );
});

enum AuthStatus { initial, loading, authenticated, unauthenticated }

class AuthState {
  final AuthStatus status;
  final UserEntity? user;
  final String? error;

  const AuthState({
    this.status = AuthStatus.initial,
    this.user,
    this.error,
  });

  AuthState copyWith({
    AuthStatus? status,
    UserEntity? user,
    String? error,
    bool clearError = false,
  }) {
    return AuthState(
      status: status ?? this.status,
      user: user ?? this.user,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class AuthNotifier extends StateNotifier<AuthState> {
  final AuthRepository _repo;
  final AppPreferences _prefs;
  final LoginUseCase _loginUseCase;
  final RegisterUseCase _registerUseCase;
  final GetCurrentUserUseCase _getMeUseCase;
  final LogoutUseCase _logoutUseCase;
  final FcmPushService _pushService;

  AuthNotifier(this._repo, this._prefs, this._pushService)
      : _loginUseCase = LoginUseCase(_repo),
        _registerUseCase = RegisterUseCase(_repo),
        _getMeUseCase = GetCurrentUserUseCase(_repo),
        _logoutUseCase = LogoutUseCase(_repo),
        super(const AuthState());

  Future<void> checkSession() async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    final hasSession = await _repo.hasSession();
    if (!hasSession) {
      state = const AuthState(status: AuthStatus.unauthenticated);
      return;
    }
    final res = await _getMeUseCase();
    res.when(
      success: (user) =>
          state = AuthState(status: AuthStatus.authenticated, user: user),
      failure: (_) =>
          state = const AuthState(status: AuthStatus.unauthenticated),
    );
  }

  Future<bool> login(String email, String password) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    final res = await _loginUseCase(email: email, password: password);
    return await res.when(
      success: (user) async {
        await _prefs.setSelectedElderlyId(null);
        state = AuthState(status: AuthStatus.authenticated, user: user);
        return true;
      },
      failure: (f) async {
        state = AuthState(status: AuthStatus.unauthenticated, error: f.message);
        return false;
      },
    );
  }

  Future<bool> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    state = state.copyWith(status: AuthStatus.loading, clearError: true);
    final res = await _registerUseCase(
      email: email,
      password: password,
      fullName: fullName,
      phone: phone,
    );
    return await res.when(
      success: (user) async {
        await _prefs.setSelectedElderlyId(null);
        state = AuthState(status: AuthStatus.authenticated, user: user);
        return true;
      },
      failure: (f) async {
        state = AuthState(status: AuthStatus.unauthenticated, error: f.message);
        return false;
      },
    );
  }

  Future<void> logout() async {
    await _pushService.stop();
    await _pushService.unregisterCurrentToken();
    await _logoutUseCase();
    await _prefs.setSelectedElderlyId(null);
    state = const AuthState(status: AuthStatus.unauthenticated);
  }

  void forceUnauthenticated() {
    _prefs.setSelectedElderlyId(null);
    state = const AuthState(
      status: AuthStatus.unauthenticated,
      error: 'Phiên đăng nhập đã hết hạn. Vui lòng đăng nhập lại.',
    );
  }
}

final authProvider = StateNotifierProvider<AuthNotifier, AuthState>((ref) {
  final notifier = AuthNotifier(
    ref.watch(authRepositoryProvider),
    ref.watch(appPreferencesProvider),
    ref.watch(fcmPushServiceProvider),
  );
  ref.listen<int>(sessionExpiredCounterProvider, (_, _) {
    notifier.forceUnauthenticated();
  });
  return notifier;
});
