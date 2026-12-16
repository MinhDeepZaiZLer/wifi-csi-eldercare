import 'dart:async';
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

  test(
    'sends date bounds and activity filters when querying activity history',
    () async {
      final server = await HttpServer.bind(InternetAddress.loopbackIPv4, 0);
      final uriCompleter = Completer<Uri>();
      final serverSubscription = server.listen((request) async {
        uriCompleter.complete(request.uri);
        request.response.headers.contentType = ContentType.json;
        request.response.write(
          '{"content":[],"totalElements":0,"totalPages":0,"size":500,'
          '"number":0,"first":true,"last":true}',
        );
        await request.response.close();
      });
      final dio = Dio(
        BaseOptions(baseUrl: 'http://${server.address.address}:${server.port}'),
      );
      final from = DateTime(2026, 12, 16);
      final to = DateTime(2026, 12, 16, 23, 59, 59, 999, 999);

      try {
        await MonitoringRemoteDataSource(dio).getElderlyActivities(
          elderlyId: 'elderly-1',
          activity: 'NORMAL',
          from: from,
          to: to,
          page: 2,
          size: 500,
        );
        final requestUri = await uriCompleter.future.timeout(
          const Duration(seconds: 3),
        );

        expect(requestUri.queryParameters['activity'], 'NORMAL');
        expect(
          requestUri.queryParameters['from'],
          from.toUtc().toIso8601String(),
        );
        expect(requestUri.queryParameters['to'], to.toUtc().toIso8601String());
        expect(requestUri.queryParameters['page'], '2');
        expect(requestUri.queryParameters['size'], '500');
      } finally {
        dio.close(force: true);
        await serverSubscription.cancel();
        await server.close(force: true);
      }
    },
  );
}
