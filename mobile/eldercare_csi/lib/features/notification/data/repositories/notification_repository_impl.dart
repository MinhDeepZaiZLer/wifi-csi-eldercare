import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/network/page_data.dart';
import '../../domain/entities/notification_entity.dart';
import '../../domain/repositories/notification_repository.dart';
import '../datasources/notification_remote_datasource.dart';

class NotificationRepositoryImpl implements NotificationRepository {
  final NotificationRemoteDataSource _remote;
  NotificationRepositoryImpl(this._remote);

  @override
  Future<Result<PageData<NotificationEntity>>> getNotifications({
    int page = 0,
    int size = 20,
  }) async {
    try {
      return Success(await _remote.getNotifications(page: page, size: size));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<NotificationEntity>> markAsRead(String id) async {
    try {
      return Success(await _remote.markAsRead(id));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }
}
