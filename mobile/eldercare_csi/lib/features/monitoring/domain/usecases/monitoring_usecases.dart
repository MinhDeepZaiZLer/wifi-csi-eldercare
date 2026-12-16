import '../../../../core/error/result.dart';
import '../../../../core/network/page_data.dart';
import '../entities/monitoring_entities.dart';
import '../repositories/monitoring_repository.dart';

class GetElderlyDeviceStatesUseCase {
  final MonitoringRepository _repo;
  GetElderlyDeviceStatesUseCase(this._repo);

  Future<Result<List<DeviceStateEntity>>> call(String elderlyId) =>
      _repo.getElderlyDeviceStates(elderlyId);
}

class GetElderlyActivitiesUseCase {
  final MonitoringRepository _repo;
  GetElderlyActivitiesUseCase(this._repo);

  Future<Result<PageData<ActivityEventEntity>>> call({
    required String elderlyId,
    String? activity,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) => _repo.getElderlyActivities(
    elderlyId: elderlyId,
    activity: activity,
    from: from,
    to: to,
    page: page,
    size: size,
  );
}
