import '../../../../core/error/result.dart';
import '../entities/medication_entities.dart';

class ReminderInput {
  final String time; // "HH:mm"
  final String repeatRule;
  final bool enabled;

  const ReminderInput({
    required this.time,
    this.repeatRule = 'DAILY',
    this.enabled = true,
  });

  Map<String, dynamic> toJson() => {
    'time': time,
    'repeatRule': repeatRule,
    'enabled': enabled,
  };
}

abstract class MedicationRepository {
  Future<Result<List<MedicationScheduleEntity>>> getSchedules(String elderlyId);
  Future<Result<void>> syncSchedulesForElderly(String elderlyId);

  Future<Result<MedicationScheduleEntity>> createSchedule({
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String timezone = 'Asia/Ho_Chi_Minh',
    required List<ReminderInput> reminders,
  });

  Future<Result<MedicationScheduleEntity>> updateSchedule({
    required String scheduleId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String? timezone,
    required String status,
    required List<ReminderInput> reminders,
  });

  Future<Result<void>> deleteSchedule(String scheduleId);

  Future<Result<List<MedicationLogEntity>>> getLogs({
    required String elderlyId,
    String? status,
  });

  Future<Result<MedicationLogEntity>> confirmLog(String logId, {String? note});
  Future<Result<MedicationLogEntity>> skipLog(String logId, {String? note});
  Future<Result<List<MedicationLogEntity>>> triggerCheck(String elderlyId);
}
