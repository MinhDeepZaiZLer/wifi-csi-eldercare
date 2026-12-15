import '../../../../core/error/result.dart';
import '../../../../core/network/page_data.dart';
import '../entities/notification_entity.dart';

abstract class NotificationRepository {
  Future<Result<PageData<NotificationEntity>>> getNotifications({
    int page = 0,
    int size = 20,
  });

  Future<Result<NotificationEntity>> markAsRead(String id);
}
