import 'package:equatable/equatable.dart';

class DeviceStateEntity extends Equatable {
  final String deviceId;
  final String? activity;
  final String onlineStatus;
  final DateTime? lastHeartbeatAt;
  final DateTime? lastSeenAt;
  final DateTime? lastActivityAt;
  final DateTime? updatedAt;

  const DeviceStateEntity({
    required this.deviceId,
    this.activity,
    required this.onlineStatus,
    this.lastHeartbeatAt,
    this.lastSeenAt,
    this.lastActivityAt,
    this.updatedAt,
  });

  bool get isOnline => onlineStatus == 'ONLINE';
  bool get isFall => activity == 'FALL';

  @override
  List<Object?> get props => [
        deviceId,
        activity,
        onlineStatus,
        lastHeartbeatAt,
        lastSeenAt,
        lastActivityAt,
        updatedAt,
      ];
}

class ActivityEventEntity extends Equatable {
  final String id;
  final String deviceId;
  final String activity;
  final DateTime? occurredAt;
  final DateTime? receivedAt;

  const ActivityEventEntity({
    required this.id,
    required this.deviceId,
    required this.activity,
    this.occurredAt,
    this.receivedAt,
  });

  @override
  List<Object?> get props => [id, deviceId, activity, occurredAt, receivedAt];
}
