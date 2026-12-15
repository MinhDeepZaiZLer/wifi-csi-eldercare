import '../../domain/entities/care_entities.dart';

class ElderlyModel extends ElderlyEntity {
  const ElderlyModel({
    required super.id,
    required super.fullName,
    super.dateOfBirth,
    super.gender,
    super.phone,
    super.notes,
    required super.status,
  });

  factory ElderlyModel.fromJson(Map<String, dynamic> json) {
    return ElderlyModel(
      id: (json['id'] ?? '').toString(),
      fullName: (json['fullName'] ?? '') as String,
      dateOfBirth: json['dateOfBirth']?.toString(),
      gender: json['gender'] as String?,
      phone: json['phone'] as String?,
      notes: json['notes'] as String?,
      status: (json['status'] ?? 'ACTIVE') as String,
    );
  }
}

class HomeModel extends HomeEntity {
  const HomeModel({
    required super.id,
    required super.elderlyId,
    required super.name,
    super.address,
    super.description,
  });

  factory HomeModel.fromJson(Map<String, dynamic> json) {
    return HomeModel(
      id: (json['id'] ?? '').toString(),
      elderlyId: (json['elderlyId'] ?? '').toString(),
      name: (json['name'] ?? '') as String,
      address: json['address'] as String?,
      description: json['description'] as String?,
    );
  }
}

class RoomModel extends RoomEntity {
  const RoomModel({
    required super.id,
    required super.homeId,
    required super.name,
    super.description,
  });

  factory RoomModel.fromJson(Map<String, dynamic> json) {
    return RoomModel(
      id: (json['id'] ?? '').toString(),
      homeId: (json['homeId'] ?? '').toString(),
      name: (json['name'] ?? '') as String,
      description: json['description'] as String?,
    );
  }
}
