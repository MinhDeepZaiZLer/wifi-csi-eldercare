import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/page_data.dart';
import '../models/event_models.dart';

class EventRemoteDataSource {
  final Dio _dio;
  EventRemoteDataSource(this._dio);

  Future<PageData<FallEventModel>> getFallEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.elderlyEvents(elderlyId),
      queryParameters: {'page': page, 'size': size},
    );
    return PageData.fromJson(
      res.data as Map<String, dynamic>,
      FallEventModel.fromJson,
    );
  }

  Future<FallEventDetailModel> getFallEventDetail(String eventId) async {
    final res = await _dio.get(ApiEndpoints.eventById(eventId));
    return FallEventDetailModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<FallEventModel> confirmFall(String eventId, {String? note}) async {
    final res = await _dio.post(
      ApiEndpoints.confirmEvent(eventId),
      data: note != null ? {'note': note} : null,
    );
    return FallEventModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<FallEventModel> falseAlarmFall(String eventId, {String? note}) async {
    final res = await _dio.post(
      ApiEndpoints.falseAlarmEvent(eventId),
      data: note != null ? {'note': note} : null,
    );
    return FallEventModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<FallEventModel> resolveFall(String eventId, {String? note}) async {
    final res = await _dio.post(
      ApiEndpoints.resolveEvent(eventId),
      data: note != null ? {'note': note} : null,
    );
    return FallEventModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<SosEventModel> triggerSos(String elderlyId, {String? deviceId}) async {
    final res = await _dio.post(
      ApiEndpoints.elderlySos(elderlyId),
      data: deviceId != null ? {'deviceId': deviceId} : null,
    );
    return SosEventModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<PageData<SosEventModel>> getSosEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.elderlySos(elderlyId),
      queryParameters: {'page': page, 'size': size},
    );
    return PageData.fromJson(
      res.data as Map<String, dynamic>,
      SosEventModel.fromJson,
    );
  }

  Future<SosEventModel> resolveSos(String sosId) async {
    final res = await _dio.post(ApiEndpoints.resolveSos(sosId));
    return SosEventModel.fromJson(res.data as Map<String, dynamic>);
  }
}
