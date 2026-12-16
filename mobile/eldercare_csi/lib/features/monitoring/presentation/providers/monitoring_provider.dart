import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/monitoring_remote_datasource.dart';
import '../../data/repositories/monitoring_repository_impl.dart';
import '../../domain/entities/monitoring_entities.dart';
import '../../domain/repositories/monitoring_repository.dart';

final monitoringRemoteDataSourceProvider = Provider<MonitoringRemoteDataSource>(
  (ref) {
    return MonitoringRemoteDataSource(ref.watch(dioClientProvider).dio);
  },
);

final monitoringRepositoryProvider = Provider<MonitoringRepository>((ref) {
  return MonitoringRepositoryImpl(
    ref.watch(monitoringRemoteDataSourceProvider),
  );
});

class MonitoringState {
  final bool isLoading;
  final bool hasLoadedActivities;
  final List<DeviceStateEntity> deviceStates;
  final List<ActivityEventEntity> activities;
  final String? selectedActivityFilter;
  final DateTime? selectedActivityDate;
  final String? error;

  const MonitoringState({
    this.isLoading = false,
    this.hasLoadedActivities = false,
    this.deviceStates = const [],
    this.activities = const [],
    this.selectedActivityFilter,
    this.selectedActivityDate,
    this.error,
  });

  DeviceStateEntity? get primaryState =>
      deviceStates.isNotEmpty ? deviceStates.first : null;

  int get onlineCount => deviceStates.where((d) => d.isOnline).length;

  MonitoringState copyWith({
    bool? isLoading,
    bool? hasLoadedActivities,
    List<DeviceStateEntity>? deviceStates,
    List<ActivityEventEntity>? activities,
    String? selectedActivityFilter,
    DateTime? selectedActivityDate,
    bool clearFilter = false,
    String? error,
    bool clearError = false,
  }) {
    return MonitoringState(
      isLoading: isLoading ?? this.isLoading,
      hasLoadedActivities: hasLoadedActivities ?? this.hasLoadedActivities,
      deviceStates: deviceStates ?? this.deviceStates,
      activities: activities ?? this.activities,
      selectedActivityFilter: clearFilter
          ? null
          : (selectedActivityFilter ?? this.selectedActivityFilter),
      selectedActivityDate: selectedActivityDate ?? this.selectedActivityDate,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MonitoringNotifier extends StateNotifier<MonitoringState> {
  static const _activityPageSize = 500;

  final MonitoringRepository _repo;
  int _loadGeneration = 0;

  MonitoringNotifier(this._repo) : super(const MonitoringState());

  Future<void> load(
    String elderlyId, {
    String? activityFilter,
    DateTime? activityDate,
    bool forceActivityReload = false,
  }) async {
    final selectedDate = _dateOnly(
      activityDate ?? state.selectedActivityDate ?? DateTime.now(),
    );
    final previousDate = state.selectedActivityDate;
    final queryChanged =
        previousDate == null ||
        !_sameDate(previousDate, selectedDate) ||
        state.selectedActivityFilter != activityFilter;
    if (state.isLoading && !queryChanged && !forceActivityReload) return;
    final isToday = _sameDate(selectedDate, DateTime.now());
    final shouldFetchActivities =
        queryChanged ||
        !state.hasLoadedActivities ||
        forceActivityReload ||
        isToday;
    final isIncrementalRefresh =
        !queryChanged &&
        !forceActivityReload &&
        state.activities.isNotEmpty &&
        isToday;
    final generation = ++_loadGeneration;

    state = state.copyWith(
      isLoading: true,
      clearError: true,
      selectedActivityFilter: activityFilter,
      selectedActivityDate: selectedDate,
      clearFilter: activityFilter == null,
      activities: queryChanged ? const [] : null,
      hasLoadedActivities: queryChanged ? false : null,
    );

    final statesFuture = _repo.getElderlyDeviceStates(elderlyId);
    final statesRes = await statesFuture;
    if (generation != _loadGeneration) return;

    List<DeviceStateEntity> states = state.deviceStates;
    List<ActivityEventEntity> acts = state.activities;
    var hasLoadedActivities = state.hasLoadedActivities;
    String? err;

    statesRes.when(
      success: (data) => states = data,
      failure: (f) => err = f.message,
    );

    if (shouldFetchActivities) {
      final from = selectedDate;
      final now = DateTime.now();
      final to = isToday
          ? now
          : DateTime(
              selectedDate.year,
              selectedDate.month,
              selectedDate.day + 1,
            ).subtract(const Duration(microseconds: 1));
      final fetchedActivities = <ActivityEventEntity>[];
      var pageNumber = 0;
      var hasMorePages = true;
      var activityLoadSucceeded = false;
      var activityLoadCompleted = false;

      while (hasMorePages) {
        if (generation != _loadGeneration) return;
        final activitiesResult = await _repo.getElderlyActivities(
          elderlyId: elderlyId,
          activity: activityFilter,
          from: from,
          to: to,
          page: pageNumber,
          size: _activityPageSize,
        );

        activitiesResult.when(
          success: (page) {
            activityLoadSucceeded = true;
            fetchedActivities.addAll(page.content);
            activityLoadCompleted =
                isIncrementalRefresh || page.last || page.content.isEmpty;
            hasMorePages =
                !isIncrementalRefresh && !page.last && page.content.isNotEmpty;
          },
          failure: (failure) {
            err ??= failure.message;
            hasMorePages = false;
          },
        );
        if (hasMorePages) pageNumber++;
      }

      if (activityLoadSucceeded) {
        acts = isIncrementalRefresh
            ? _mergeLatestActivities(fetchedActivities, state.activities)
            : fetchedActivities;
      }
      if (activityLoadCompleted) hasLoadedActivities = true;
    }

    if (generation != _loadGeneration) return;

    state = state.copyWith(
      isLoading: false,
      hasLoadedActivities: hasLoadedActivities,
      deviceStates: states,
      activities: acts,
      error: err,
    );
  }

  List<ActivityEventEntity> _mergeLatestActivities(
    List<ActivityEventEntity> latest,
    List<ActivityEventEntity> existing,
  ) {
    final latestIds = {for (final activity in latest) activity.id};
    return [
      ...latest,
      ...existing.where((activity) => !latestIds.contains(activity.id)),
    ];
  }

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  bool _sameDate(DateTime first, DateTime second) {
    final firstDate = _dateOnly(first.toLocal());
    final secondDate = _dateOnly(second.toLocal());
    return firstDate == secondDate;
  }

  void reset() {
    _loadGeneration++;
    state = const MonitoringState();
  }
}

final monitoringProvider =
    StateNotifierProvider<MonitoringNotifier, MonitoringState>((ref) {
      final notifier = MonitoringNotifier(
        ref.watch(monitoringRepositoryProvider),
      );
      ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
        if (prev != next) {
          notifier.reset();
        }
      });
      return notifier;
    });
