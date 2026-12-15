import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/event_remote_datasource.dart';
import '../../data/repositories/event_repository_impl.dart';
import '../../domain/entities/event_entities.dart';
import '../../domain/repositories/event_repository.dart';

final eventRemoteDataSourceProvider = Provider<EventRemoteDataSource>((ref) {
  return EventRemoteDataSource(ref.watch(dioClientProvider).dio);
});

final eventRepositoryProvider = Provider<EventRepository>((ref) {
  return EventRepositoryImpl(ref.watch(eventRemoteDataSourceProvider));
});

class EventState {
  final bool isLoading;
  final List<FallEventEntity> fallEvents;
  final List<SosEventEntity> sosEvents;
  final String? error;

  const EventState({
    this.isLoading = false,
    this.fallEvents = const [],
    this.sosEvents = const [],
    this.error,
  });

  int get activeAlertCount =>
      fallEvents.where((e) => e.isPending || e.isConfirmed).length +
      sosEvents.where((e) => e.isPending).length;

  FallEventEntity? get latestPendingFall {
    for (final e in fallEvents) {
      if (e.isPending || e.isConfirmed) return e;
    }
    return null;
  }

  EventState copyWith({
    bool? isLoading,
    List<FallEventEntity>? fallEvents,
    List<SosEventEntity>? sosEvents,
    String? error,
    bool clearError = false,
  }) {
    return EventState(
      isLoading: isLoading ?? this.isLoading,
      fallEvents: fallEvents ?? this.fallEvents,
      sosEvents: sosEvents ?? this.sosEvents,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class EventNotifier extends StateNotifier<EventState> {
  final EventRepository _repo;
  EventNotifier(this._repo) : super(const EventState());

  Future<void> load(String elderlyId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final fallRes = await _repo.getFallEvents(elderlyId: elderlyId, size: 20);
    final sosRes = await _repo.getSosEvents(elderlyId: elderlyId, size: 20);

    List<FallEventEntity> falls = state.fallEvents;
    List<SosEventEntity> sos = state.sosEvents;
    String? err;

    fallRes.when(
      success: (p) => falls = p.content,
      failure: (f) => err = f.message,
    );
    sosRes.when(
      success: (p) => sos = p.content,
      failure: (f) => err ??= f.message,
    );

    state = state.copyWith(
      isLoading: false,
      fallEvents: falls,
      sosEvents: sos,
      error: err,
    );
  }

  Future<String?> triggerSos(String elderlyId, {String? deviceId}) async {
    final res = await _repo.triggerSos(elderlyId, deviceId: deviceId);
    return res.when(
      success: (created) {
        state = state.copyWith(sosEvents: [created, ...state.sosEvents]);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> resolveSos(String sosId, String elderlyId) async {
    final res = await _repo.resolveSos(sosId);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> confirmFall(String eventId, String elderlyId,
      {String? note}) async {
    final res = await _repo.confirmFall(eventId, note: note);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> falseAlarmFall(String eventId, String elderlyId,
      {String? note}) async {
    final res = await _repo.falseAlarmFall(eventId, note: note);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> resolveFall(String eventId, String elderlyId,
      {String? note}) async {
    final res = await _repo.resolveFall(eventId, note: note);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }
  void reset() {
    state = const EventState();
  }
}

final eventProvider = StateNotifierProvider<EventNotifier, EventState>((ref) {
  final notifier = EventNotifier(ref.watch(eventRepositoryProvider));
  ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
    if (prev != next) {
      notifier.reset();
    }
  });
  return notifier;
});
