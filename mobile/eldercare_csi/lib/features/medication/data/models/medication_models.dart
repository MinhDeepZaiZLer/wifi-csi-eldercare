import '../../domain/entities/medication_entities.dart';

class ReminderModel extends ReminderEntity {
  const ReminderModel({
    required super.id,
    required super.time,
    super.repeatRule,
    required super.enabled,
  });

  factory ReminderModel.fromJson(Map<String, dynamic> json) {
    return ReminderModel(
      id: (json['id'] ?? '').toString(),
      time: (json['time'] ?? '08:00').toString(),
      repeatRule: json['repeatRule'] as String?,
      enabled: json['enabled'] as bool? ?? true,
    );
  }
}

class MedicationScheduleModel extends MedicationScheduleEntity {
  const MedicationScheduleModel({
    required super.id,
    required super.elderlyId,
    required super.medicineName,
    super.dosage,
    super.instructions,
    required super.startDate,
    super.endDate,
    super.timezone,
    required super.status,
    required super.reminders,
  });

  factory MedicationScheduleModel.fromJson(Map<String, dynamic> json) {
    final rawReminders = (json['reminders'] as List<dynamic>? ?? const []);
    return MedicationScheduleModel(
      id: (json['id'] ?? '').toString(),
      elderlyId: (json['elderlyId'] ?? '').toString(),
      medicineName: (json['medicineName'] ?? '') as String,
      dosage: json['dosage'] as String?,
      instructions: json['instructions'] as String?,
      startDate: (json['startDate'] ?? '').toString(),
      endDate: json['endDate']?.toString(),
      timezone: json['timezone'] as String?,
      status: (json['status'] ?? 'ACTIVE') as String,
      reminders: rawReminders
          .map((e) => ReminderModel.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class MedicationLogModel extends MedicationLogEntity {
  const MedicationLogModel({
    required super.id,
    required super.scheduleId,
    super.scheduledAt,
    super.confirmedAt,
    required super.status,
    super.note,
  });

  factory MedicationLogModel.fromJson(Map<String, dynamic> json) {
    return MedicationLogModel(
      id: (json['id'] ?? '').toString(),
      scheduleId: (json['scheduleId'] ?? '').toString(),
      scheduledAt: json['scheduledAt'] != null
          ? DateTime.tryParse(json['scheduledAt'].toString())
          : null,
      confirmedAt: json['confirmedAt'] != null
          ? DateTime.tryParse(json['confirmedAt'].toString())
          : null,
      status: (json['status'] ?? 'PENDING') as String,
      note: json['note'] as String?,
    );
  }
}
