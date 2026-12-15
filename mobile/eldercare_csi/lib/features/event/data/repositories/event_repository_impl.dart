import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/page_data.dart';
import '../../domain/entities/event_entities.dart';
import '../../domain/repositories/event_repository.dart';
import '../datasources/event_remote_datasource.dart';

class EventRepositoryImpl implements EventRepository {
  final EventRemoteDataSource _remote;
  EventRepositoryImpl(this._remote);

  @override
  Future<Result<PageData<FallEventEntity>>> getFallEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) async {
    try {
      return Success(
        await _remote.getFallEvents(elderlyId: elderlyId, page: page, size: size),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<FallEventDetailEntity>> getFallEventDetail(String eventId) async {
    try {
      return Success(await _remote.getFallEventDetail(eventId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<FallEventEntity>> confirmFall(String eventId, {String? note}) async {
    try {
      return Success(await _remote.confirmFall(eventId, note: note));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<FallEventEntity>> falseAlarmFall(String eventId, {String? note}) async {
    try {
      return Success(await _remote.falseAlarmFall(eventId, note: note));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<FallEventEntity>> resolveFall(String eventId, {String? note}) async {
    try {
      return Success(await _remote.resolveFall(eventId, note: note));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<SosEventEntity>> triggerSos(String elderlyId, {String? deviceId}) async {
    try {
      return Success(await _remote.triggerSos(elderlyId, deviceId: deviceId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<PageData<SosEventEntity>>> getSosEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) async {
    try {
      return Success(
        await _remote.getSosEvents(elderlyId: elderlyId, page: page, size: size),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<SosEventEntity>> resolveSos(String sosId) async {
    try {
      return Success(await _remote.resolveSos(sosId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }
}
