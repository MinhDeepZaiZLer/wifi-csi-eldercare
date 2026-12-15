import '../../../../core/error/result.dart';
import '../../../../core/network/page_data.dart';
import '../entities/event_entities.dart';

abstract class EventRepository {
  Future<Result<PageData<FallEventEntity>>> getFallEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  });

  Future<Result<FallEventDetailEntity>> getFallEventDetail(String eventId);
  Future<Result<FallEventEntity>> confirmFall(String eventId, {String? note});
  Future<Result<FallEventEntity>> falseAlarmFall(String eventId, {String? note});
  Future<Result<FallEventEntity>> resolveFall(String eventId, {String? note});

  Future<Result<SosEventEntity>> triggerSos(String elderlyId, {String? deviceId});
  Future<Result<PageData<SosEventEntity>>> getSosEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  });
  Future<Result<SosEventEntity>> resolveSos(String sosId);
}
