import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/page_data.dart';
import '../models/monitoring_models.dart';

class MonitoringRemoteDataSource {
  final Dio _dio;
  MonitoringRemoteDataSource(this._dio);

  Future<List<DeviceStateModel>> getElderlyDeviceStates(
      String elderlyId) async {
    final res = await _dio.get(ApiEndpoints.elderlyDeviceStates(elderlyId));
    final list = res.data as List<dynamic>;
    return list
        .map((e) => DeviceStateModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<PageData<ActivityEventModel>> getElderlyActivities({
    required String elderlyId,
    String? activity,
    int page = 0,
    int size = 20,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.elderlyActivities(elderlyId),
      queryParameters: {
        if (activity != null && activity.isNotEmpty) 'activity': activity,
        'page': page,
        'size': size,
      },
    );
    return PageData.fromJson(
      res.data as Map<String, dynamic>,
      ActivityEventModel.fromJson,
    );
  }
}
