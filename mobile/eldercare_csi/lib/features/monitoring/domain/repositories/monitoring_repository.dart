import '../../../../core/error/result.dart';
import '../../../../core/network/page_data.dart';
import '../entities/monitoring_entities.dart';

abstract class MonitoringRepository {
  Future<Result<List<DeviceStateEntity>>> getElderlyDeviceStates(
    String elderlyId,
  );

  Future<Result<PageData<ActivityEventEntity>>> getElderlyActivities({
    required String elderlyId,
    String? activity,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  });
}
