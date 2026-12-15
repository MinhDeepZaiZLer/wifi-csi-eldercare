import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/notification_remote_datasource.dart';
import '../../data/repositories/notification_repository_impl.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notification_repository.dart';

final notificationRemoteDataSourceProvider =
    Provider<NotificationRemoteDataSource>((ref) {
  return NotificationRemoteDataSource(ref.watch(dioClientProvider).dio);
});

final notificationRepositoryProvider = Provider<NotificationRepository>((ref) {
  return NotificationRepositoryImpl(
      ref.watch(notificationRemoteDataSourceProvider));
});

class NotificationState {
  final bool isLoading;
  final List<NotificationEntity> items;
  final String? error;

  const NotificationState({
    this.isLoading = false,
    this.items = const [],
    this.error,
  });

  int get unreadCount => items.where((n) => n.isUnread).length;

  NotificationState copyWith({
    bool? isLoading,
    List<NotificationEntity>? items,
    String? error,
    bool clearError = false,
  }) {
    return NotificationState(
      isLoading: isLoading ?? this.isLoading,
      items: items ?? this.items,
      error: clearError ? null : (error ?? this.error),
    );
  }
}

class NotificationNotifier extends StateNotifier<NotificationState> {
  final NotificationRepository _repo;
  NotificationNotifier(this._repo) : super(const NotificationState());

  Future<void> load() async {
    state = state.copyWith(isLoading: true, clearError: true);
    final res = await _repo.getNotifications(size: 30);
    res.when(
      success: (page) =>
          state = state.copyWith(isLoading: false, items: page.content),
      failure: (f) => state = state.copyWith(isLoading: false, error: f.message),
    );
  }

  Future<void> markAsRead(String id) async {
    final res = await _repo.markAsRead(id);
    res.when(
      success: (updated) {
        final next = state.items
            .map((e) => e.id == id ? updated : e)
            .toList();
        state = state.copyWith(items: next);
      },
      failure: (_) {},
    );
  }
  void reset() {
    state = const NotificationState();
  }
}

final notificationProvider =
    StateNotifierProvider<NotificationNotifier, NotificationState>((ref) {
  final notifier =
      NotificationNotifier(ref.watch(notificationRepositoryProvider));
  ref.listen<String?>(authProvider.select((s) => s.user?.id), (prev, next) {
    if (prev != next) {
      notifier.reset();
    }
  });
  return notifier;
});
