import '../../../../core/error/result.dart';
import '../../../../core/network/page_data.dart';
import '../entities/notification_entity.dart';
import '../repositories/notification_repository.dart';

class GetNotificationsUseCase {
  final NotificationRepository _repo;
  GetNotificationsUseCase(this._repo);

  Future<Result<PageData<NotificationEntity>>> call({
    int page = 0,
    int size = 20,
  }) =>
      _repo.getNotifications(page: page, size: size);
}

class MarkNotificationReadUseCase {
  final NotificationRepository _repo;
  MarkNotificationReadUseCase(this._repo);
  Future<Result<NotificationEntity>> call(String id) => _repo.markAsRead(id);
}
