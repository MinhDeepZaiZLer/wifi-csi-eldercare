import '../../../../core/error/result.dart';
import '../entities/medication_entities.dart';
import '../repositories/medication_repository.dart';

class GetMedicationSchedulesUseCase {
  final MedicationRepository _repo;
  GetMedicationSchedulesUseCase(this._repo);

  Future<Result<List<MedicationScheduleEntity>>> call(String elderlyId) =>
      _repo.getSchedules(elderlyId);
}

class CreateMedicationScheduleUseCase {
  final MedicationRepository _repo;
  CreateMedicationScheduleUseCase(this._repo);

  Future<Result<MedicationScheduleEntity>> call({
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String timezone = 'Asia/Ho_Chi_Minh',
    required List<ReminderInput> reminders,
  }) =>
      _repo.createSchedule(
        elderlyId: elderlyId,
        medicineName: medicineName,
        dosage: dosage,
        instructions: instructions,
        startDate: startDate,
        endDate: endDate,
        timezone: timezone,
        reminders: reminders,
      );
}

class DeleteMedicationScheduleUseCase {
  final MedicationRepository _repo;
  DeleteMedicationScheduleUseCase(this._repo);
  Future<Result<void>> call(String scheduleId) =>
      _repo.deleteSchedule(scheduleId);
}

class GetMedicationLogsUseCase {
  final MedicationRepository _repo;
  GetMedicationLogsUseCase(this._repo);

  Future<Result<List<MedicationLogEntity>>> call({
    required String elderlyId,
    String? status,
  }) =>
      _repo.getLogs(elderlyId: elderlyId, status: status);
}

class ConfirmMedicationLogUseCase {
  final MedicationRepository _repo;
  ConfirmMedicationLogUseCase(this._repo);
  Future<Result<MedicationLogEntity>> call(String logId, {String? note}) =>
      _repo.confirmLog(logId, note: note);
}

class SkipMedicationLogUseCase {
  final MedicationRepository _repo;
  SkipMedicationLogUseCase(this._repo);
  Future<Result<MedicationLogEntity>> call(String logId, {String? note}) =>
      _repo.skipLog(logId, note: note);
}

class TriggerMedicationCheckUseCase {
  final MedicationRepository _repo;
  TriggerMedicationCheckUseCase(this._repo);
  Future<Result<List<MedicationLogEntity>>> call(String elderlyId) =>
      _repo.triggerCheck(elderlyId);
}
