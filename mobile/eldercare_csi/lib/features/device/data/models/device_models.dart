import '../../domain/entities/device_entity.dart';

class DeviceModel extends DeviceEntity {
  const DeviceModel({
    required super.id,
    required super.hardwareId,
    super.thingsboardDeviceId,
    required super.deviceName,
    super.deviceType,
    super.deviceCategory,
    super.onlineStatus,
    required super.status,
    super.currentRoomId,
    super.lastConnectedAt,
  });

  factory DeviceModel.fromJson(Map<String, dynamic> json) {
    return DeviceModel(
      id: (json['id'] ?? '').toString(),
      hardwareId: (json['hardwareId'] ?? '') as String,
      thingsboardDeviceId: json['thingsboardDeviceId']?.toString(),
      deviceName: (json['deviceName'] ?? '') as String,
      deviceType: json['deviceType'] as String?,
      deviceCategory: (json['deviceCategory'] ?? 'CSI') as String,
      onlineStatus: json['onlineStatus'] as String?,
      status: (json['status'] ?? 'ACTIVE') as String,
      currentRoomId: json['currentRoomId']?.toString(),
      lastConnectedAt: json['lastConnectedAt'] != null
          ? DateTime.tryParse(json['lastConnectedAt'].toString())
          : null,
    );
  }
}

class DeviceAssignmentModel extends DeviceAssignmentEntity {
  const DeviceAssignmentModel({
    required super.id,
    required super.deviceId,
    required super.roomId,
    super.assignedAt,
    required super.active,
  });

  factory DeviceAssignmentModel.fromJson(Map<String, dynamic> json) {
    return DeviceAssignmentModel(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['deviceId'] ?? '').toString(),
      roomId: (json['roomId'] ?? '').toString(),
      assignedAt: json['assignedAt'] != null
          ? DateTime.tryParse(json['assignedAt'].toString())
          : null,
      active: json['active'] as bool? ?? true,
    );
  }
}
