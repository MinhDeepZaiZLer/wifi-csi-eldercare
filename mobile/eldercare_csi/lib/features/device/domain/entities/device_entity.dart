import 'package:equatable/equatable.dart';

class DeviceEntity extends Equatable {
  final String id;
  final String hardwareId;
  final String? thingsboardDeviceId;
  final String deviceName;
  final String? deviceType;
  final String deviceCategory;
  final String? onlineStatus;
  final String status;
  final String? currentRoomId;
  final DateTime? lastConnectedAt;

  const DeviceEntity({
    required this.id,
    required this.hardwareId,
    this.thingsboardDeviceId,
    required this.deviceName,
    this.deviceType,
    this.deviceCategory = 'CSI',
    this.onlineStatus,
    required this.status,
    this.currentRoomId,
    this.lastConnectedAt,
  });

  @override
  List<Object?> get props => [
    id,
    hardwareId,
    thingsboardDeviceId,
    deviceName,
    deviceType,
    deviceCategory,
    onlineStatus,
    status,
    currentRoomId,
    lastConnectedAt,
  ];
}

class DeviceAssignmentEntity extends Equatable {
  final String id;
  final String deviceId;
  final String roomId;
  final DateTime? assignedAt;
  final bool active;

  const DeviceAssignmentEntity({
    required this.id,
    required this.deviceId,
    required this.roomId,
    this.assignedAt,
    required this.active,
  });

  @override
  List<Object?> get props => [id, deviceId, roomId, assignedAt, active];
}
