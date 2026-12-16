import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/page_data.dart';
import '../../domain/entities/monitoring_entities.dart';
import '../../domain/repositories/monitoring_repository.dart';
import '../datasources/monitoring_remote_datasource.dart';

class MonitoringRepositoryImpl implements MonitoringRepository {
  final MonitoringRemoteDataSource _remote;
  MonitoringRepositoryImpl(this._remote);

  @override
  Future<Result<List<DeviceStateEntity>>> getElderlyDeviceStates(
    String elderlyId,
  ) async {
    try {
      return Success(await _remote.getElderlyDeviceStates(elderlyId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<PageData<ActivityEventEntity>>> getElderlyActivities({
    required String elderlyId,
    String? activity,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) async {
    try {
      return Success(
        await _remote.getElderlyActivities(
          elderlyId: elderlyId,
          activity: activity,
          from: from,
          to: to,
          page: page,
          size: size,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }
}
