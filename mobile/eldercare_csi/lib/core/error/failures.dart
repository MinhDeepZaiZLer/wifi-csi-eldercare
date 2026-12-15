import 'package:equatable/equatable.dart';

/// Base failure class for domain-level error handling.
sealed class Failure extends Equatable {
  final String message;
  final int? statusCode;

  const Failure(this.message, {this.statusCode});

  @override
  List<Object?> get props => [message, statusCode];
}

class NetworkFailure extends Failure {
  const NetworkFailure([super.message = 'Không thể kết nối đến máy chủ. Vui lòng kiểm tra mạng hoặc Gateway URL.']);
}

class AuthFailure extends Failure {
  const AuthFailure([super.message = 'Phiên đăng nhập hết hạn hoặc không hợp lệ.', int? statusCode])
      : super(statusCode: statusCode ?? 401);
}

class ServerFailure extends Failure {
  const ServerFailure(super.message, {super.statusCode});
}

class ValidationFailure extends Failure {
  const ValidationFailure(super.message) : super(statusCode: 400);
}

class UnexpectedFailure extends Failure {
  const UnexpectedFailure([super.message = 'Đã xảy ra lỗi không mong muốn.']);
}
