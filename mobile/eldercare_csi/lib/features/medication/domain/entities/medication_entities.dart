import 'package:equatable/equatable.dart';

class ReminderEntity extends Equatable {
  final String id;
  final String time; // "HH:mm" or "HH:mm:ss"
  final String? repeatRule;
  final bool enabled;

  const ReminderEntity({
    required this.id,
    required this.time,
    this.repeatRule,
    required this.enabled,
  });

  String get displayTime => time.length >= 5 ? time.substring(0, 5) : time;

  @override
  List<Object?> get props => [id, time, repeatRule, enabled];
}

class MedicationScheduleEntity extends Equatable {
  final String id;
  final String elderlyId;
  final String medicineName;
  final String? dosage;
  final String? instructions;
  final String startDate;
  final String? endDate;
  final String? timezone;
  final String status;
  final List<ReminderEntity> reminders;

  const MedicationScheduleEntity({
    required this.id,
    required this.elderlyId,
    required this.medicineName,
    this.dosage,
    this.instructions,
    required this.startDate,
    this.endDate,
    this.timezone,
    required this.status,
    required this.reminders,
  });

  @override
  List<Object?> get props => [
        id,
        elderlyId,
        medicineName,
        dosage,
        instructions,
        startDate,
        endDate,
        timezone,
        status,
        reminders,
      ];
}

class MedicationLogEntity extends Equatable {
  final String id;
  final String scheduleId;
  final DateTime? scheduledAt;
  final DateTime? confirmedAt;
  final String status; // PENDING | TAKEN | SKIPPED | MISSED
  final String? note;

  const MedicationLogEntity({
    required this.id,
    required this.scheduleId,
    this.scheduledAt,
    this.confirmedAt,
    required this.status,
    this.note,
  });

  bool get isPending => status == 'PENDING';
  bool get isTaken => status == 'TAKEN';
  bool get isMissed => status == 'MISSED';

  @override
  List<Object?> get props =>
      [id, scheduleId, scheduledAt, confirmedAt, status, note];
}
