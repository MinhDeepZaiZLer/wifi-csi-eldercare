import '../../../../core/error/result.dart';
import '../entities/user_entity.dart';

abstract class AuthRepository {
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  });

  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  });

  Future<Result<UserEntity>> getMe();

  Future<Result<void>> logout();

  Future<bool> hasSession();
}
