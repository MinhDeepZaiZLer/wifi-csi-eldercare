import 'package:equatable/equatable.dart';

class FallEventEntity extends Equatable {
  final String id;
  final String elderlyId;
  final String? roomId;
  final String? deviceId;
  final DateTime? detectedAt;
  final String status;
  final String severity;
  final DateTime? confirmedAt;
  final DateTime? resolvedAt;

  const FallEventEntity({
    required this.id,
    required this.elderlyId,
    this.roomId,
    this.deviceId,
    this.detectedAt,
    required this.status,
    required this.severity,
    this.confirmedAt,
    this.resolvedAt,
  });

  bool get isPending => status == 'PENDING_CONFIRMATION';
  bool get isConfirmed => status == 'CONFIRMED';

  @override
  List<Object?> get props => [
        id,
        elderlyId,
        roomId,
        deviceId,
        detectedAt,
        status,
        severity,
        confirmedAt,
        resolvedAt,
      ];
}

class FallTransitionEntity extends Equatable {
  final String id;
  final String? fromStatus;
  final String toStatus;
  final String? changedBy;
  final DateTime? changedAt;
  final String? note;

  const FallTransitionEntity({
    required this.id,
    this.fromStatus,
    required this.toStatus,
    this.changedBy,
    this.changedAt,
    this.note,
  });

  @override
  List<Object?> get props =>
      [id, fromStatus, toStatus, changedBy, changedAt, note];
}

class FallEventDetailEntity extends Equatable {
  final FallEventEntity event;
  final List<FallTransitionEntity> transitions;

  const FallEventDetailEntity({
    required this.event,
    required this.transitions,
  });

  @override
  List<Object?> get props => [event, transitions];
}

class SosEventEntity extends Equatable {
  final String id;
  final String elderlyId;
  final String? deviceId;
  final DateTime? triggeredAt;
  final String status;
  final DateTime? resolvedAt;

  const SosEventEntity({
    required this.id,
    required this.elderlyId,
    this.deviceId,
    this.triggeredAt,
    required this.status,
    this.resolvedAt,
  });

  bool get isPending => status == 'PENDING_CONFIRMATION';

  @override
  List<Object?> get props =>
      [id, elderlyId, deviceId, triggeredAt, status, resolvedAt];
}
