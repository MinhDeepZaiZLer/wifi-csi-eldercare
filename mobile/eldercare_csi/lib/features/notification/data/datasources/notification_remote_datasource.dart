import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/page_data.dart';
import '../models/notification_models.dart';

class NotificationRemoteDataSource {
  final Dio _dio;
  NotificationRemoteDataSource(this._dio);

  Future<PageData<NotificationModel>> getNotifications({
    int page = 0,
    int size = 20,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.notifications,
      queryParameters: {'page': page, 'size': size},
    );
    return PageData.fromJson(
      res.data as Map<String, dynamic>,
      NotificationModel.fromJson,
    );
  }

  Future<NotificationModel> markAsRead(String id) async {
    final res = await _dio.patch(ApiEndpoints.markNotificationRead(id));
    return NotificationModel.fromJson(res.data as Map<String, dynamic>);
  }
}
