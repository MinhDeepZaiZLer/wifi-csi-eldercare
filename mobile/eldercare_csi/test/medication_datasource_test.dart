import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:eldercare_csi/features/medication/data/datasources/medication_remote_datasource.dart';
import 'package:eldercare_csi/features/medication/domain/repositories/medication_repository.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('updates a medication schedule with the edited reminders', () async {
    final request = await _captureUpdateRequest();

    expect(request.method, 'PUT');
    expect(request.path, '/api/v1/medication-schedules/schedule-1');
    expect(request.body['medicineName'], 'Vitamin D');
    expect(request.body['dosage'], '2 viên');
    expect(request.body['startDate'], '2026-12-16');
    expect(request.body['endDate'], isNull);
    expect(request.body['status'], 'PAUSED');
    expect(request.body['reminders'], [
      {'time': '08:30', 'repeatRule': 'DAILY', 'enabled': true},
    ]);
  });
}

Future<_CapturedRequest> _captureUpdateRequest() async {
  final requestBody = Completer<_CapturedRequest>();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final subscription = server.listen((request) async {
    final body = await utf8.decoder.bind(request).join();
    requestBody.complete(
      _CapturedRequest(
        method: request.method,
        path: request.uri.path,
        body: jsonDecode(body) as Map<String, dynamic>,
      ),
    );
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode({
        'id': 'schedule-1',
        'elderlyId': 'elderly-1',
        'medicineName': 'Vitamin D',
        'dosage': '2 viên',
        'startDate': '2026-12-16',
        'status': 'PAUSED',
        'reminders': [
          {
            'id': 'reminder-1',
            'time': '08:30:00',
            'repeatRule': 'DAILY',
            'enabled': true,
          },
        ],
      }),
    );
    await request.response.close();
  });
  final dio = Dio(
    BaseOptions(baseUrl: 'http://${server.address.address}:${server.port}'),
  );

  try {
    await MedicationRemoteDataSource(dio).updateSchedule(
      scheduleId: 'schedule-1',
      medicineName: 'Vitamin D',
      dosage: '2 viên',
      startDate: '2026-12-16',
      status: 'PAUSED',
      reminders: const [ReminderInput(time: '08:30')],
    );
    return await requestBody.future;
  } finally {
    dio.close(force: true);
    await subscription.cancel();
    await server.close(force: true);
  }
}

class _CapturedRequest {
  final String method;
  final String path;
  final Map<String, dynamic> body;

  const _CapturedRequest({
    required this.method,
    required this.path,
    required this.body,
  });
}
