import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:eldercare_csi/features/device/data/datasources/device_remote_datasource.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test(
    'sends an optional ThingsBoard device ID when creating a device',
    () async {
      final request = await _captureCreateRequest(
        thingsboardDeviceId: 'a2fdf370-e365-11f1-bab1-0dcd09e3d48b',
        deviceCategory: 'REMINDER',
      );

      expect(
        request['thingsboardDeviceId'],
        'a2fdf370-e365-11f1-bab1-0dcd09e3d48b',
      );
      expect(request['deviceCategory'], 'REMINDER');
    },
  );

  test('omits the ThingsBoard device ID when it is not provided', () async {
    final request = await _captureCreateRequest();

    expect(request, isNot(contains('thingsboardDeviceId')));
  });
}

Future<Map<String, dynamic>> _captureCreateRequest({
  String? thingsboardDeviceId,
  String? deviceCategory,
}) async {
  final requestBody = Completer<Map<String, dynamic>>();
  final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
  final subscription = server.listen((request) async {
    final body = await utf8.decoder.bind(request).join();
    requestBody.complete(jsonDecode(body) as Map<String, dynamic>);
    request.response.headers.contentType = ContentType.json;
    request.response.write(
      jsonEncode({
        'id': 'internal-device-id',
        'hardwareId': 'ESP32-RX-001',
        'thingsboardDeviceId': thingsboardDeviceId,
        'deviceName': 'CSI sensor',
        'deviceCategory': deviceCategory ?? 'CSI',
        'onlineStatus': deviceCategory == 'REMINDER' ? 'ONLINE' : null,
        'status': 'ACTIVE',
      }),
    );
    await request.response.close();
  });
  final dio = Dio(
    BaseOptions(baseUrl: 'http://${server.address.address}:${server.port}'),
  );

  try {
    await DeviceRemoteDataSource(dio).createDevice(
      hardwareId: 'ESP32-RX-001',
      deviceName: 'CSI sensor',
      deviceCategory: deviceCategory,
      thingsboardDeviceId: thingsboardDeviceId,
    );
    return await requestBody.future;
  } finally {
    dio.close(force: true);
    await subscription.cancel();
    await server.close(force: true);
  }
}
