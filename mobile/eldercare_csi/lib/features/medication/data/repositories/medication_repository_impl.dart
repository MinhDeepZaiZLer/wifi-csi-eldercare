import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/medication_entities.dart';
import '../../domain/repositories/medication_repository.dart';
import '../datasources/medication_remote_datasource.dart';

class MedicationRepositoryImpl implements MedicationRepository {
  final MedicationRemoteDataSource _remote;
  MedicationRepositoryImpl(this._remote);

  @override
  Future<Result<List<MedicationScheduleEntity>>> getSchedules(
    String elderlyId,
  ) async {
    try {
      return Success(await _remote.getSchedules(elderlyId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<void>> syncSchedulesForElderly(String elderlyId) async {
    try {
      await _remote.syncSchedulesForElderly(elderlyId);
      return const Success(null);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<MedicationScheduleEntity>> createSchedule({
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String timezone = 'Asia/Ho_Chi_Minh',
    required List<ReminderInput> reminders,
  }) async {
    try {
      return Success(
        await _remote.createSchedule(
          elderlyId: elderlyId,
          medicineName: medicineName,
          dosage: dosage,
          instructions: instructions,
          startDate: startDate,
          endDate: endDate,
          timezone: timezone,
          reminders: reminders,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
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
  }) async {
    try {
      return Success(
        await _remote.updateSchedule(
          scheduleId: scheduleId,
          medicineName: medicineName,
          dosage: dosage,
          instructions: instructions,
          startDate: startDate,
          endDate: endDate,
          timezone: timezone,
          status: status,
          reminders: reminders,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<void>> deleteSchedule(String scheduleId) async {
    try {
      await _remote.deleteSchedule(scheduleId);
      return const Success(null);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<List<MedicationLogEntity>>> getLogs({
    required String elderlyId,
    String? status,
  }) async {
    try {
      return Success(
        await _remote.getLogs(elderlyId: elderlyId, status: status),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<MedicationLogEntity>> confirmLog(
    String logId, {
    String? note,
  }) async {
    try {
      return Success(await _remote.confirmLog(logId, note: note));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<MedicationLogEntity>> skipLog(
    String logId, {
    String? note,
  }) async {
    try {
      return Success(await _remote.skipLog(logId, note: note));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<List<MedicationLogEntity>>> triggerCheck(
    String elderlyId,
  ) async {
    try {
      return Success(await _remote.triggerCheck(elderlyId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }
}
