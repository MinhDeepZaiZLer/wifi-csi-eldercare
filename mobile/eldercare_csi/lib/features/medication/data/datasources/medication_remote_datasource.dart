import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../domain/repositories/medication_repository.dart';
import '../models/medication_models.dart';

class MedicationRemoteDataSource {
  final Dio _dio;
  MedicationRemoteDataSource(this._dio);

  Future<List<MedicationScheduleModel>> getSchedules(String elderlyId) async {
    final res = await _dio.get(
      ApiEndpoints.elderlyMedicationSchedules(elderlyId),
    );
    final list = res.data as List<dynamic>;
    return list
        .map((e) => MedicationScheduleModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<void> syncSchedulesForElderly(String elderlyId) async {
    await _dio.post(ApiEndpoints.syncElderlyMedicationSchedules(elderlyId));
  }

  Future<MedicationScheduleModel> createSchedule({
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String timezone = 'Asia/Ho_Chi_Minh',
    required List<ReminderInput> reminders,
  }) async {
    final res = await _dio.post(
      ApiEndpoints.elderlyMedicationSchedules(elderlyId),
      data: {
        'medicineName': medicineName,
        if (dosage != null && dosage.isNotEmpty) 'dosage': dosage,
        if (instructions != null && instructions.isNotEmpty)
          'instructions': instructions,
        'startDate': startDate,
        if (endDate != null && endDate.isNotEmpty) 'endDate': endDate,
        'timezone': timezone,
        'reminders': reminders.map((e) => e.toJson()).toList(),
      },
    );
    return MedicationScheduleModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<MedicationScheduleModel> updateSchedule({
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
    final res = await _dio.put(
      ApiEndpoints.medicationScheduleById(scheduleId),
      data: {
        'medicineName': medicineName,
        'dosage': dosage,
        'instructions': instructions,
        'startDate': startDate,
        'endDate': endDate,
        'timezone': timezone,
        'status': status,
        'reminders': reminders.map((reminder) => reminder.toJson()).toList(),
      },
    );
    return MedicationScheduleModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteSchedule(String scheduleId) async {
    await _dio.delete(ApiEndpoints.medicationScheduleById(scheduleId));
  }

  Future<List<MedicationLogModel>> getLogs({
    required String elderlyId,
    String? status,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.elderlyMedicationLogs(elderlyId),
      queryParameters: {
        if (status != null && status.isNotEmpty) 'status': status,
      },
    );
    final list = res.data as List<dynamic>;
    return list
        .map((e) => MedicationLogModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<MedicationLogModel> confirmLog(String logId, {String? note}) async {
    final res = await _dio.post(
      ApiEndpoints.confirmMedicationLog(logId),
      data: note != null ? {'note': note} : null,
    );
    return MedicationLogModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<MedicationLogModel> skipLog(String logId, {String? note}) async {
    final res = await _dio.post(
      ApiEndpoints.skipMedicationLog(logId),
      data: note != null ? {'note': note} : null,
    );
    return MedicationLogModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<MedicationLogModel>> triggerCheck(String elderlyId) async {
    final res = await _dio.post(ApiEndpoints.triggerMedicationCheck(elderlyId));
    final list = res.data as List<dynamic>;
    return list
        .map((e) => MedicationLogModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }
}
