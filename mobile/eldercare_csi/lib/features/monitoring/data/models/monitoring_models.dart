import '../../domain/entities/monitoring_entities.dart';

class DeviceStateModel extends DeviceStateEntity {
  const DeviceStateModel({
    required super.deviceId,
    super.activity,
    required super.onlineStatus,
    super.lastHeartbeatAt,
    super.lastSeenAt,
    super.lastActivityAt,
    super.updatedAt,
  });

  factory DeviceStateModel.fromJson(Map<String, dynamic> json) {
    return DeviceStateModel(
      deviceId: (json['deviceId'] ?? '').toString(),
      activity: json['activity'] as String?,
      onlineStatus: (json['onlineStatus'] ?? 'OFFLINE') as String,
      lastHeartbeatAt: json['lastHeartbeatAt'] != null
          ? DateTime.tryParse(json['lastHeartbeatAt'].toString())
          : null,
      lastSeenAt: json['lastSeenAt'] != null
          ? DateTime.tryParse(json['lastSeenAt'].toString())
          : null,
      lastActivityAt: json['lastActivityAt'] != null
          ? DateTime.tryParse(json['lastActivityAt'].toString())
          : null,
      updatedAt: json['updatedAt'] != null
          ? DateTime.tryParse(json['updatedAt'].toString())
          : null,
    );
  }
}

class ActivityEventModel extends ActivityEventEntity {
  const ActivityEventModel({
    required super.id,
    required super.deviceId,
    required super.activity,
    super.occurredAt,
    super.receivedAt,
  });

  factory ActivityEventModel.fromJson(Map<String, dynamic> json) {
    return ActivityEventModel(
      id: (json['id'] ?? '').toString(),
      deviceId: (json['deviceId'] ?? '').toString(),
      activity: (json['activity'] ?? 'UNKNOWN') as String,
      occurredAt: json['occurredAt'] != null
          ? DateTime.tryParse(json['occurredAt'].toString())
          : null,
      receivedAt: json['receivedAt'] != null
          ? DateTime.tryParse(json['receivedAt'].toString())
          : null,
    );
  }
}
