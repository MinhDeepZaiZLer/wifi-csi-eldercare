import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:eldercare_csi/features/monitoring/data/datasources/monitoring_remote_datasource.dart';

void main() {
  test('decodes monitoring snapshots from the SSE response', () async {
    final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
    final serverSubscription = server.listen((request) async {
      request.response.headers.contentType = ContentType(
        'text',
        'event-stream',
        charset: 'utf-8',
      );
      request.response.write(
        'event: snapshot\r\ndata: {"type":"SNAPSHOT","states":[]}\r\n\r\n',
      );
      await request.response.close();
    });
    final dio = Dio(
      BaseOptions(baseUrl: 'http://${server.address.address}:${server.port}'),
    );

    try {
      final update = await MonitoringRemoteDataSource(dio)
          .watchElderlyUpdates('elderly-1')
          .first
          .timeout(const Duration(seconds: 3));
      expect(update, {'type': 'SNAPSHOT', 'states': <dynamic>[]});
    } finally {
      dio.close(force: true);
      await serverSubscription.cancel();
      await server.close(force: true);
    }
  });
}
