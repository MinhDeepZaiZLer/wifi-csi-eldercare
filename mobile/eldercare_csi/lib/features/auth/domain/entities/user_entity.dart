import 'package:equatable/equatable.dart';

class UserEntity extends Equatable {
  final String id;
  final String email;
  final String fullName;
  final String? phone;
  final String status;
  final List<String> roles;
  final DateTime? createdAt;

  const UserEntity({
    required this.id,
    required this.email,
    required this.fullName,
    this.phone,
    required this.status,
    required this.roles,
    this.createdAt,
  });

  bool get isAdmin => roles.contains('ADMIN');

  @override
  List<Object?> get props => [id, email, fullName, phone, status, roles, createdAt];
}
