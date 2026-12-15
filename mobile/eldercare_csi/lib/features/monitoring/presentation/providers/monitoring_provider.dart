import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/monitoring_remote_datasource.dart';
import '../../data/repositories/monitoring_repository_impl.dart';
import '../../domain/entities/monitoring_entities.dart';
import '../../domain/repositories/monitoring_repository.dart';

final monitoringRemoteDataSourceProvider =
    Provider<MonitoringRemoteDataSource>((ref) {
  return MonitoringRemoteDataSource(ref.watch(dioClientProvider).dio);
});

final monitoringRepositoryProvider = Provider<MonitoringRepository>((ref) {
  return MonitoringRepositoryImpl(ref.watch(monitoringRemoteDataSourceProvider));
});

class MonitoringState {
  final bool isLoading;
  final List<DeviceStateEntity> deviceStates;
  final List<ActivityEventEntity> activities;
  final String? selectedActivityFilter;
  final String? error;

  const MonitoringState({
    this.isLoading = false,
    this.deviceStates = const [],
    this.activities = const [],
    this.selectedActivityFilter,
    this.error,
  });

  DeviceStateEntity? get primaryState =>
      deviceStates.isNotEmpty ? deviceStates.first : null;

  int get onlineCount => deviceStates.where((d) => d.isOnline).length;

  MonitoringState copyWith({
    bool? isLoading,
    List<DeviceStateEntity>? deviceStates,
    List<ActivityEventEntity>? activities,
    String? selectedActivityFilter,
    bool clearFilter = false,
    String? error,
    bool clearError = false,
  }) {
    return MonitoringState(
      isLoading: isLoading ?? this.isLoading,
      deviceStates: deviceStates ?? this.deviceStates,
      activities: activities ?? this.activities,
      selectedActivityFilter: clearFilter
          ? null
          : (selectedActivityFilter ?? this.selectedActivityFilter),
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MonitoringNotifier extends StateNotifier<MonitoringState> {
  final MonitoringRepository _repo;

  MonitoringNotifier(this._repo) : super(const MonitoringState());

  Future<void> load(String elderlyId, {String? activityFilter}) async {
    state = state.copyWith(
      isLoading: true,
      clearError: true,
      selectedActivityFilter: activityFilter,
      clearFilter: activityFilter == null,
    );

    final statesFuture = _repo.getElderlyDeviceStates(elderlyId);
    final activitiesFuture = _repo.getElderlyActivities(
      elderlyId: elderlyId,
      activity: activityFilter,
      size: 25,
    );

    final statesRes = await statesFuture;
    final actsRes = await activitiesFuture;

    List<DeviceStateEntity> states = state.deviceStates;
    List<ActivityEventEntity> acts = state.activities;
    String? err;

    statesRes.when(
      success: (data) => states = data,
      failure: (f) => err = f.message,
    );
    actsRes.when(
      success: (page) => acts = page.content,
      failure: (f) => err ??= f.message,
    );

    state = state.copyWith(
      isLoading: false,
      deviceStates: states,
      activities: acts,
      error: err,
    );
  }
  void reset() {
    state = const MonitoringState();
  }
}

final monitoringProvider =
    StateNotifierProvider<MonitoringNotifier, MonitoringState>((ref) {
  final notifier = MonitoringNotifier(ref.watch(monitoringRepositoryProvider));
  ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
    if (prev != next) {
      notifier.reset();
    }
  });
  return notifier;
});
