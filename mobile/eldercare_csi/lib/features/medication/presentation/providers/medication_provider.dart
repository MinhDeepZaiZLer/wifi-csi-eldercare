import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/medication_remote_datasource.dart';
import '../../data/repositories/medication_repository_impl.dart';
import '../../domain/entities/medication_entities.dart';
import '../../domain/repositories/medication_repository.dart';

final medicationRemoteDataSourceProvider = Provider<MedicationRemoteDataSource>(
  (ref) {
    return MedicationRemoteDataSource(ref.watch(dioClientProvider).dio);
  },
);

final medicationRepositoryProvider = Provider<MedicationRepository>((ref) {
  return MedicationRepositoryImpl(
    ref.watch(medicationRemoteDataSourceProvider),
  );
});

class MedicationState {
  final bool isLoading;
  final List<MedicationScheduleEntity> schedules;
  final List<MedicationLogEntity> logs;
  final String? error;

  const MedicationState({
    this.isLoading = false,
    this.schedules = const [],
    this.logs = const [],
    this.error,
  });

  int get pendingCount => logs.where((l) => l.isPending).length;

  MedicationState copyWith({
    bool? isLoading,
    List<MedicationScheduleEntity>? schedules,
    List<MedicationLogEntity>? logs,
    String? error,
    bool clearError = false,
  }) {
    return MedicationState(
      isLoading: isLoading ?? this.isLoading,
      schedules: schedules ?? this.schedules,
      logs: logs ?? this.logs,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class MedicationNotifier extends StateNotifier<MedicationState> {
  final MedicationRepository _repo;
  MedicationNotifier(this._repo) : super(const MedicationState());

  Future<void> load(String elderlyId) async {
    state = state.copyWith(isLoading: true, clearError: true);
    final schedulesRes = await _repo.getSchedules(elderlyId);
    final logsRes = await _repo.getLogs(elderlyId: elderlyId);

    List<MedicationScheduleEntity> schedules = state.schedules;
    List<MedicationLogEntity> logs = state.logs;
    String? err;

    schedulesRes.when(
      success: (s) => schedules = s,
      failure: (f) => err = f.message,
    );
    logsRes.when(success: (l) => logs = l, failure: (f) => err ??= f.message);

    state = state.copyWith(
      isLoading: false,
      schedules: schedules,
      logs: logs,
      error: err,
    );
  }

  Future<String?> createSchedule({
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    required List<ReminderInput> reminders,
  }) async {
    final res = await _repo.createSchedule(
      elderlyId: elderlyId,
      medicineName: medicineName,
      dosage: dosage,
      instructions: instructions,
      startDate: startDate,
      endDate: endDate,
      reminders: reminders,
    );
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> updateSchedule({
    required String scheduleId,
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String? timezone,
    required String status,
    required List<ReminderInput> reminders,
  }) async {
    final res = await _repo.updateSchedule(
      scheduleId: scheduleId,
      medicineName: medicineName,
      dosage: dosage,
      instructions: instructions,
      startDate: startDate,
      endDate: endDate,
      timezone: timezone,
      status: status,
      reminders: reminders,
    );
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> confirmLog(String logId, String elderlyId) async {
    final res = await _repo.confirmLog(logId);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> skipLog(String logId, String elderlyId) async {
    final res = await _repo.skipLog(logId);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> triggerCheck(String elderlyId) async {
    final res = await _repo.triggerCheck(elderlyId);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> syncSchedulesForElderly(String elderlyId) async {
    final res = await _repo.syncSchedulesForElderly(elderlyId);
    return res.when(
      success: (_) => null,
      failure: (failure) => failure.message,
    );
  }

  Future<String?> deleteSchedule(String scheduleId, String elderlyId) async {
    final res = await _repo.deleteSchedule(scheduleId);
    return res.when(
      success: (_) async {
        await load(elderlyId);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  void reset() {
    state = const MedicationState();
  }
}

final medicationProvider =
    StateNotifierProvider<MedicationNotifier, MedicationState>((ref) {
      final notifier = MedicationNotifier(
        ref.watch(medicationRepositoryProvider),
      );
      ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
        if (prev != next) {
          notifier.reset();
        }
      });
      return notifier;
    });
