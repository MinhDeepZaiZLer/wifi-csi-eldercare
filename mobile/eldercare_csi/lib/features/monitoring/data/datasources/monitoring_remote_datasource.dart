import 'dart:async';
import 'dart:convert';

import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../../../../core/network/page_data.dart';
import '../models/monitoring_models.dart';

class MonitoringRemoteDataSource {
  final Dio _dio;
  MonitoringRemoteDataSource(this._dio);

  Future<List<DeviceStateModel>> getElderlyDeviceStates(
    String elderlyId,
  ) async {
    final res = await _dio.get(ApiEndpoints.elderlyDeviceStates(elderlyId));
    final list = res.data as List<dynamic>;
    return list
        .map((e) => DeviceStateModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Stream<Map<String, dynamic>> watchElderlyUpdates(String elderlyId) async* {
    var retrySeconds = 1;
    while (true) {
      try {
        final response = await _dio.get<ResponseBody>(
          ApiEndpoints.elderlyMonitoringStream(elderlyId),
          options: Options(
            responseType: ResponseType.stream,
            receiveTimeout: Duration.zero,
            headers: const {'Accept': 'text/event-stream'},
          ),
        );
        final body = response.data;
        if (body == null) {
          throw const FormatException('Monitoring stream returned no body');
        }
        await for (final event in _decodeSseEvents(body.stream)) {
          retrySeconds = 1;
          yield event;
        }
      } on DioException catch (error) {
        final statusCode = error.response?.statusCode;
        if (statusCode == 401 || statusCode == 403) {
          rethrow;
        }
        await Future<void>.delayed(Duration(seconds: retrySeconds));
        retrySeconds = (retrySeconds * 2).clamp(1, 30).toInt();
        continue;
      }

      await Future<void>.delayed(Duration(seconds: retrySeconds));
      retrySeconds = (retrySeconds * 2).clamp(1, 30).toInt();
    }
  }

  Stream<Map<String, dynamic>> _decodeSseEvents(
    Stream<List<int>> bytes,
  ) async* {
    final data = StringBuffer();

    Stream<Map<String, dynamic>> decodeCurrentEvent() async* {
      if (data.length == 0) return;
      final decoded = jsonDecode(data.toString());
      data.clear();
      if (decoded is! Map<String, dynamic>) {
        throw const FormatException(
          'Monitoring SSE data must be a JSON object',
        );
      }
      yield decoded;
    }

    await for (final line
        in bytes
            .cast<List<int>>()
            .transform(utf8.decoder)
            .transform(const LineSplitter())) {
      if (line.isEmpty) {
        yield* decodeCurrentEvent();
      } else if (line.startsWith('data:')) {
        if (data.length > 0) data.write('\n');
        data.write(line.substring(5).trimLeft());
      }
    }
    yield* decodeCurrentEvent();
  }

  Future<PageData<ActivityEventModel>> getElderlyActivities({
    required String elderlyId,
    String? activity,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.elderlyActivities(elderlyId),
      queryParameters: {
        if (activity != null && activity.isNotEmpty) 'activity': activity,
        if (from != null) 'from': from.toUtc().toIso8601String(),
        if (to != null) 'to': to.toUtc().toIso8601String(),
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
