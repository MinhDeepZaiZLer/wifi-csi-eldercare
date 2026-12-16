import 'package:flutter_test/flutter_test.dart';
import 'package:eldercare_csi/core/error/result.dart';
import 'package:eldercare_csi/core/network/page_data.dart';
import 'package:eldercare_csi/features/monitoring/domain/entities/monitoring_entities.dart';
import 'package:eldercare_csi/features/monitoring/domain/repositories/monitoring_repository.dart';
import 'package:eldercare_csi/features/monitoring/presentation/providers/monitoring_provider.dart';

void main() {
  test(
    'loads every page for today and incrementally refreshes the latest page',
    () async {
      final now = DateTime.now();
      final today = DateTime(now.year, now.month, now.day);
      final olderActivity = _activity(
        'old',
        today.add(const Duration(hours: 8)),
      );
      final latestActivity = _activity(
        'latest',
        today.add(const Duration(hours: 12)),
      );
      final repository = _FakeMonitoringRepository([
        _page([latestActivity], page: 0, totalPages: 2),
        _page([olderActivity], page: 1, totalPages: 2),
      ]);
      final notifier = MonitoringNotifier(repository);
      addTearDown(notifier.dispose);

      await notifier.load('elderly-1', activityDate: now);

      expect(repository.requests.map((request) => request.page), [0, 1]);
      expect(repository.requests.first.from, today);
      expect(repository.requests.first.to!.isBefore(DateTime.now()), isTrue);
      expect(
        repository.requests.first.to!
            .difference(DateTime.now())
            .inSeconds
            .abs(),
        lessThan(2),
      );
      expect(repository.requests.first.size, 500);
      expect(notifier.state.activities.map((activity) => activity.id), [
        'latest',
        'old',
      ]);

      final newestActivity = _activity(
        'newest',
        today.add(const Duration(hours: 13)),
      );
      repository.pageResponses = [
        _page(
          [newestActivity, latestActivity],
          page: 0,
          totalPages: 2,
          last: false,
        ),
      ];

      await notifier.load('elderly-1');

      expect(repository.requests.map((request) => request.page), [0, 1, 0]);
      expect(notifier.state.activities.map((activity) => activity.id), [
        'newest',
        'latest',
        'old',
      ]);
    },
  );

  test(
    'loads a selected past day in full and skips historical polling',
    () async {
      final today = DateTime.now();
      final yesterday = DateTime(today.year, today.month, today.day - 1);
      final repository = _FakeMonitoringRepository([
        _page(
          [_activity('event-1', yesterday.add(const Duration(hours: 8)))],
          page: 0,
          totalPages: 2,
        ),
        _page(
          [_activity('event-2', yesterday.add(const Duration(hours: 9)))],
          page: 1,
          totalPages: 2,
        ),
      ]);
      final notifier = MonitoringNotifier(repository);
      addTearDown(notifier.dispose);

      await notifier.load('elderly-1', activityDate: yesterday);

      expect(repository.requests.map((request) => request.page), [0, 1]);
      expect(repository.requests.first.from, yesterday);
      expect(
        repository.requests.first.to,
        yesterday
            .add(const Duration(days: 1))
            .subtract(const Duration(microseconds: 1)),
      );
      expect(notifier.state.activities, hasLength(2));

      await notifier.load('elderly-1');

      expect(repository.requests, hasLength(2));
      expect(notifier.state.selectedActivityDate, yesterday);
    },
  );
}

ActivityEventEntity _activity(String id, DateTime at) => ActivityEventEntity(
  id: id,
  deviceId: 'device-1',
  activity: 'NORMAL',
  occurredAt: at,
);

PageData<ActivityEventEntity> _page(
  List<ActivityEventEntity> content, {
  required int page,
  required int totalPages,
  bool? last,
}) => PageData(
  content: content,
  totalElements: totalPages * 500,
  totalPages: totalPages,
  size: 500,
  number: page,
  first: page == 0,
  last: last ?? page == totalPages - 1,
);

class _FakeMonitoringRepository implements MonitoringRepository {
  List<PageData<ActivityEventEntity>> pageResponses;
  final requests =
      <
        ({String? activity, DateTime? from, DateTime? to, int page, int size})
      >[];

  _FakeMonitoringRepository(this.pageResponses);

  @override
  Future<Result<List<DeviceStateEntity>>> getElderlyDeviceStates(
    String elderlyId,
  ) async => const Success([]);

  @override
  Future<Result<PageData<ActivityEventEntity>>> getElderlyActivities({
    required String elderlyId,
    String? activity,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) async {
    requests.add((
      activity: activity,
      from: from,
      to: to,
      page: page,
      size: size,
    ));
    return Success(pageResponses[page]);
  }
}
