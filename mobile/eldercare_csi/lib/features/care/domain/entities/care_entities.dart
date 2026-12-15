import 'package:equatable/equatable.dart';

class ElderlyEntity extends Equatable {
  final String id;
  final String fullName;
  final String? dateOfBirth;
  final String? gender;
  final String? phone;
  final String? notes;
  final String status;

  const ElderlyEntity({
    required this.id,
    required this.fullName,
    this.dateOfBirth,
    this.gender,
    this.phone,
    this.notes,
    required this.status,
  });

  @override
  List<Object?> get props => [id, fullName, dateOfBirth, gender, phone, notes, status];
}

class HomeEntity extends Equatable {
  final String id;
  final String elderlyId;
  final String name;
  final String? address;
  final String? description;

  const HomeEntity({
    required this.id,
    required this.elderlyId,
    required this.name,
    this.address,
    this.description,
  });

  @override
  List<Object?> get props => [id, elderlyId, name, address, description];
}

class RoomEntity extends Equatable {
  final String id;
  final String homeId;
  final String name;
  final String? description;

  const RoomEntity({
    required this.id,
    required this.homeId,
    required this.name,
    this.description,
  });

  @override
  List<Object?> get props => [id, homeId, name, description];
}
