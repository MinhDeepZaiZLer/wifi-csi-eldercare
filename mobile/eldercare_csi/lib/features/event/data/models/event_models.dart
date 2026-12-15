import '../../domain/entities/event_entities.dart';

class FallEventModel extends FallEventEntity {
  const FallEventModel({
    required super.id,
    required super.elderlyId,
    super.roomId,
    super.deviceId,
    super.detectedAt,
    required super.status,
    required super.severity,
    super.confirmedAt,
    super.resolvedAt,
  });

  factory FallEventModel.fromJson(Map<String, dynamic> json) {
    return FallEventModel(
      id: (json['id'] ?? '').toString(),
      elderlyId: (json['elderlyId'] ?? '').toString(),
      roomId: json['roomId']?.toString(),
      deviceId: json['deviceId']?.toString(),
      detectedAt: json['detectedAt'] != null
          ? DateTime.tryParse(json['detectedAt'].toString())
          : null,
      status: (json['status'] ?? 'PENDING_CONFIRMATION') as String,
      severity: (json['severity'] ?? 'HIGH') as String,
      confirmedAt: json['confirmedAt'] != null
          ? DateTime.tryParse(json['confirmedAt'].toString())
          : null,
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.tryParse(json['resolvedAt'].toString())
          : null,
    );
  }
}

class FallTransitionModel extends FallTransitionEntity {
  const FallTransitionModel({
    required super.id,
    super.fromStatus,
    required super.toStatus,
    super.changedBy,
    super.changedAt,
    super.note,
  });

  factory FallTransitionModel.fromJson(Map<String, dynamic> json) {
    return FallTransitionModel(
      id: (json['id'] ?? '').toString(),
      fromStatus: json['fromStatus'] as String?,
      toStatus: (json['toStatus'] ?? '') as String,
      changedBy: json['changedBy']?.toString(),
      changedAt: json['changedAt'] != null
          ? DateTime.tryParse(json['changedAt'].toString())
          : null,
      note: json['note'] as String?,
    );
  }
}

class FallEventDetailModel extends FallEventDetailEntity {
  const FallEventDetailModel({
    required super.event,
    required super.transitions,
  });

  factory FallEventDetailModel.fromJson(Map<String, dynamic> json) {
    final rawTransitions = (json['transitions'] as List<dynamic>? ?? const []);
    return FallEventDetailModel(
      event: FallEventModel.fromJson(json['event'] as Map<String, dynamic>),
      transitions: rawTransitions
          .map((e) => FallTransitionModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SosEventModel extends SosEventEntity {
  const SosEventModel({
    required super.id,
    required super.elderlyId,
    super.deviceId,
    super.triggeredAt,
    required super.status,
    super.resolvedAt,
  });

  factory SosEventModel.fromJson(Map<String, dynamic> json) {
    return SosEventModel(
      id: (json['id'] ?? '').toString(),
      elderlyId: (json['elderlyId'] ?? '').toString(),
      deviceId: json['deviceId']?.toString(),
      triggeredAt: json['triggeredAt'] != null
          ? DateTime.tryParse(json['triggeredAt'].toString())
          : null,
      status: (json['status'] ?? 'PENDING_CONFIRMATION') as String,
      resolvedAt: json['resolvedAt'] != null
          ? DateTime.tryParse(json['resolvedAt'].toString())
          : null,
    );
  }
}
