import 'dart:async';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/care_remote_datasource.dart';
import '../../data/repositories/care_repository_impl.dart';
import '../../domain/entities/care_entities.dart';
import '../../domain/repositories/care_repository.dart';

final careRemoteDataSourceProvider = Provider<CareRemoteDataSource>((ref) {
  return CareRemoteDataSource(ref.watch(dioClientProvider).dio);
});

final careRepositoryProvider = Provider<CareRepository>((ref) {
  return CareRepositoryImpl(ref.watch(careRemoteDataSourceProvider));
});

class CareState {
  final bool isLoading;
  final List<ElderlyEntity> elderlyList;
  final ElderlyEntity? selectedElderly;
  final HomeEntity? home;
  final List<RoomEntity> rooms;
  final String? error;

  const CareState({
    this.isLoading = false,
    this.elderlyList = const [],
    this.selectedElderly,
    this.home,
    this.rooms = const [],
    this.error,
  });

  CareState copyWith({
    bool? isLoading,
    List<ElderlyEntity>? elderlyList,
    ElderlyEntity? selectedElderly,
    bool clearSelectedElderly = false,
    HomeEntity? home,
    bool clearHome = false,
    List<RoomEntity>? rooms,
    String? error,
    bool clearError = false,
  }) {
    return CareState(
      isLoading: isLoading ?? this.isLoading,
      elderlyList: elderlyList ?? this.elderlyList,
      selectedElderly: clearSelectedElderly
          ? null
          : (selectedElderly ?? this.selectedElderly),
      home: clearHome ? null : (home ?? this.home),
      rooms: rooms ?? this.rooms,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class CareNotifier extends StateNotifier<CareState> {
  final CareRepository _repo;
  final Ref _ref;

  CareNotifier(this._repo, this._ref) : super(const CareState());

  Future<void> loadElderlyProfiles() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final res = await _repo.getMyElderly();
    await res.when(
      success: (list) async {
        final savedId = _ref
            .read(appPreferencesProvider)
            .getSelectedElderlyId();
        ElderlyEntity? active;
        if (list.isNotEmpty) {
          final savedIndex = list.indexWhere((e) => e.id == savedId);
          final selected = list[savedIndex < 0 ? 0 : savedIndex];
          active = selected;
          await _ref
              .read(appPreferencesProvider)
              .setSelectedElderlyId(selected.id);
        }
        state = state.copyWith(
          isLoading: false,
          elderlyList: list,
          selectedElderly: active,
          clearSelectedElderly: active == null,
        );
        if (active != null) {
          await loadHomeAndRooms(active.id);
        }
      },
      failure: (f) async {
        state = state.copyWith(isLoading: false, error: f.message);
      },
    );
  }

  Future<void> selectElderly(ElderlyEntity elderly) async {
    await _ref.read(appPreferencesProvider).setSelectedElderlyId(elderly.id);
    state = state.copyWith(
      selectedElderly: elderly,
      clearHome: true,
      rooms: const [],
    );
    await loadHomeAndRooms(elderly.id);
  }

  Future<String?> updateElderly({
    required String id,
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async {
    final res = await _repo.updateElderly(
      id: id,
      fullName: fullName,
      dateOfBirth: dateOfBirth,
      gender: gender,
      phone: phone,
      notes: notes,
    );
    return res.when(
      success: (updated) {
        final updatedList = state.elderlyList
            .map((profile) => profile.id == id ? updated : profile)
            .toList();
        state = state.copyWith(
          elderlyList: updatedList,
          selectedElderly: state.selectedElderly?.id == id ? updated : null,
          clearError: true,
        );
        return null;
      },
      failure: (failure) => failure.message,
    );
  }

  Future<String?> deleteElderly(String id) async {
    final res = await _repo.deleteElderly(id);
    return await res.when(
      success: (_) async {
        final remaining = state.elderlyList
            .where((profile) => profile.id != id)
            .toList();
        final wasSelected = state.selectedElderly?.id == id;
        final nextSelected = wasSelected
            ? (remaining.isEmpty ? null : remaining.first)
            : state.selectedElderly;
        if (wasSelected) {
          await _ref
              .read(appPreferencesProvider)
              .setSelectedElderlyId(nextSelected?.id);
        }
        state = state.copyWith(
          elderlyList: remaining,
          selectedElderly: nextSelected,
          clearSelectedElderly: wasSelected && nextSelected == null,
          clearHome: wasSelected,
          rooms: wasSelected ? const [] : null,
          clearError: true,
        );
        if (wasSelected && nextSelected != null) {
          await loadHomeAndRooms(nextSelected.id);
        }
        return null;
      },
      failure: (failure) async => failure.message,
    );
  }

  Future<void> loadHomeAndRooms(String elderlyId) async {
    final homeFuture = _repo.getElderlyHome(elderlyId);
    final roomsFuture = _repo.getElderlyRooms(elderlyId);
    final homeRes = await homeFuture;
    final roomsRes = await roomsFuture;

    HomeEntity? home;
    List<RoomEntity> rooms = const [];
    String? error;
    homeRes.when(
      success: (value) => home = value,
      failure: (failure) {
        if (failure.statusCode != 404) error = failure.message;
      },
    );
    roomsRes.when(
      success: (r) => rooms = r,
      failure: (failure) => error ??= failure.message,
    );

    state = state.copyWith(
      home: home,
      clearHome: home == null,
      rooms: rooms,
      error: error,
      clearError: error == null,
    );
  }

  Future<String?> createElderly({
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async {
    final res = await _repo.createElderly(
      fullName: fullName,
      dateOfBirth: dateOfBirth,
      gender: gender,
      phone: phone,
      notes: notes,
    );
    return await res.when(
      success: (created) async {
        await _ref
            .read(appPreferencesProvider)
            .setSelectedElderlyId(created.id);
        final updatedList = [
          created,
          ...state.elderlyList.where((e) => e.id != created.id),
        ];
        state = state.copyWith(
          isLoading: false,
          elderlyList: updatedList,
          selectedElderly: created,
          clearHome: true,
          rooms: const [],
          clearError: true,
        );
        unawaited(loadHomeAndRooms(created.id));
        return null;
      },
      failure: (f) async => f.message,
    );
  }

  Future<String?> createHome({
    required String elderlyId,
    required String name,
    String? address,
  }) async {
    final res = await _repo.createElderlyHome(
      elderlyId: elderlyId,
      name: name,
      address: address,
    );
    return res.when(
      success: (h) {
        state = state.copyWith(home: h);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> createRoom({
    required String homeId,
    required String name,
    String? description,
  }) async {
    final res = await _repo.createRoom(
      homeId: homeId,
      name: name,
      description: description,
    );
    return res.when(
      success: (r) {
        state = state.copyWith(rooms: [...state.rooms, r]);
        return null;
      },
      failure: (f) => f.message,
    );
  }

  Future<String?> updateRoom({
    required String id,
    required String name,
    String? description,
  }) async {
    final res = await _repo.updateRoom(
      id: id,
      name: name,
      description: description,
    );
    return res.when(
      success: (updated) {
        state = state.copyWith(
          rooms: state.rooms
              .map((room) => room.id == id ? updated : room)
              .toList(),
        );
        return null;
      },
      failure: (failure) => failure.message,
    );
  }

  Future<String?> deleteRoom(String id) async {
    final res = await _repo.deleteRoom(id);
    return res.when(
      success: (_) {
        state = state.copyWith(
          rooms: state.rooms.where((room) => room.id != id).toList(),
        );
        return null;
      },
      failure: (failure) => failure.message,
    );
  }

  void reset() {
    state = const CareState();
  }
}

final careProvider = StateNotifierProvider<CareNotifier, CareState>((ref) {
  final notifier = CareNotifier(ref.watch(careRepositoryProvider), ref);
  ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
    if (prev != next) {
      notifier.reset();
    }
  });
  return notifier;
});
