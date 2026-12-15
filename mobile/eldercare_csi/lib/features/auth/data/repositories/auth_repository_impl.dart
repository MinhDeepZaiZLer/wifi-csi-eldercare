import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/storage/token_storage.dart';
import '../../domain/entities/user_entity.dart';
import '../../domain/repositories/auth_repository.dart';
import '../datasources/auth_remote_datasource.dart';

class AuthRepositoryImpl implements AuthRepository {
  final AuthRemoteDataSource _remote;
  final TokenStorage _tokenStorage;

  AuthRepositoryImpl({
    required AuthRemoteDataSource remote,
    required TokenStorage tokenStorage,
  })  : _remote = remote,
        _tokenStorage = tokenStorage;

  @override
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  }) async {
    try {
      final tokenRes = await _remote.login(email: email, password: password);
      await _tokenStorage.saveTokens(
        accessToken: tokenRes.accessToken,
        refreshToken: tokenRes.refreshToken,
      );
      return Success(tokenRes.user);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    try {
      final tokenRes = await _remote.register(
        email: email,
        password: password,
        fullName: fullName,
        phone: phone,
      );
      await _tokenStorage.saveTokens(
        accessToken: tokenRes.accessToken,
        refreshToken: tokenRes.refreshToken,
      );
      return Success(tokenRes.user);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<UserEntity>> getMe() async {
    try {
      final user = await _remote.getMe();
      return Success(user);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<void>> logout() async {
    try {
      final refresh = await _tokenStorage.getRefreshToken();
      if (refresh != null && refresh.isNotEmpty) {
        await _remote.logout(refresh);
      }
      await _tokenStorage.clearTokens();
      return const Success(null);
    } catch (e) {
      await _tokenStorage.clearTokens();
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<bool> hasSession() async {
    final token = await _tokenStorage.getAccessToken();
    return token != null && token.isNotEmpty;
  }
}
