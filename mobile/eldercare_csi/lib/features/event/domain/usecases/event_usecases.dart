import '../../../../core/error/result.dart';
import '../../../../core/network/page_data.dart';
import '../entities/event_entities.dart';
import '../repositories/event_repository.dart';

class GetFallEventsUseCase {
  final EventRepository _repo;
  GetFallEventsUseCase(this._repo);

  Future<Result<PageData<FallEventEntity>>> call({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) =>
      _repo.getFallEvents(elderlyId: elderlyId, page: page, size: size);
}

class GetFallEventDetailUseCase {
  final EventRepository _repo;
  GetFallEventDetailUseCase(this._repo);
  Future<Result<FallEventDetailEntity>> call(String eventId) =>
      _repo.getFallEventDetail(eventId);
}

class ConfirmFallUseCase {
  final EventRepository _repo;
  ConfirmFallUseCase(this._repo);
  Future<Result<FallEventEntity>> call(String eventId, {String? note}) =>
      _repo.confirmFall(eventId, note: note);
}

class FalseAlarmFallUseCase {
  final EventRepository _repo;
  FalseAlarmFallUseCase(this._repo);
  Future<Result<FallEventEntity>> call(String eventId, {String? note}) =>
      _repo.falseAlarmFall(eventId, note: note);
}

class ResolveFallUseCase {
  final EventRepository _repo;
  ResolveFallUseCase(this._repo);
  Future<Result<FallEventEntity>> call(String eventId, {String? note}) =>
      _repo.resolveFall(eventId, note: note);
}

class TriggerSosUseCase {
  final EventRepository _repo;
  TriggerSosUseCase(this._repo);
  Future<Result<SosEventEntity>> call(String elderlyId, {String? deviceId}) =>
      _repo.triggerSos(elderlyId, deviceId: deviceId);
}

class GetSosEventsUseCase {
  final EventRepository _repo;
  GetSosEventsUseCase(this._repo);
  Future<Result<PageData<SosEventEntity>>> call({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) =>
      _repo.getSosEvents(elderlyId: elderlyId, page: page, size: size);
}

class ResolveSosUseCase {
  final EventRepository _repo;
  ResolveSosUseCase(this._repo);
  Future<Result<SosEventEntity>> call(String sosId) => _repo.resolveSos(sosId);
}
