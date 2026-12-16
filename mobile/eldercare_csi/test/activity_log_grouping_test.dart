import 'package:flutter_test/flutter_test.dart';
import 'package:eldercare_csi/features/event/presentation/utils/activity_log_grouping.dart';
import 'package:eldercare_csi/features/monitoring/domain/entities/monitoring_entities.dart';

void main() {
  test(
    'merges consecutive matching states and tracks the current duration',
    () {
      final earlier = _activity(
        'device-1',
        'NORMAL',
        DateTime(2026, 12, 16, 19, 3),
      );
      final later = _activity(
        'device-1',
        'NORMAL',
        DateTime(2026, 12, 16, 19, 21),
      );

      final groups = groupActivityEvents(
        activities: [earlier, later],
        currentStates: [_deviceState('device-1', 'NORMAL', isOnline: true)],
        canMerge: true,
      );

      expect(groups, hasLength(1));
      expect(groups.single.eventCount, 2);
      expect(groups.single.earliestAt, earlier.occurredAt);
      expect(groups.single.latestAt, later.occurredAt);
      expect(groups.single.isOngoing, isTrue);
    },
  );

  test('does not merge across intervening states, devices, or dates', () {
    final groups = groupActivityEvents(
      activities: [
        _activity('device-1', 'WALKING', DateTime(2026, 12, 16, 19, 5)),
        _activity('device-1', 'NORMAL', DateTime(2026, 12, 16, 19, 4)),
        _activity('device-1', 'WALKING', DateTime(2026, 12, 16, 19, 3)),
        _activity('device-2', 'WALKING', DateTime(2026, 12, 16, 19, 2)),
        _activity('device-2', 'WALKING', DateTime(2026, 12, 15, 23, 58)),
      ],
      currentStates: [
        _deviceState('device-1', 'WALKING', isOnline: true),
        _deviceState('device-2', 'WALKING', isOnline: false),
      ],
      canMerge: true,
    );

    expect(groups, hasLength(5));
    expect(groups.where((group) => group.isOngoing), hasLength(1));
    expect(groups.first.isOngoing, isTrue);
  });

  test(
    'keeps individual entries when the activity filter hides other states',
    () {
      final groups = groupActivityEvents(
        activities: [
          _activity('device-1', 'WALKING', DateTime(2026, 12, 16, 19, 21)),
          _activity('device-1', 'WALKING', DateTime(2026, 12, 16, 19, 3)),
        ],
        currentStates: const [],
        canMerge: false,
      );

      expect(groups, hasLength(2));
      expect(groups.every((group) => group.eventCount == 1), isTrue);
    },
  );
}

ActivityEventEntity _activity(String deviceId, String activity, DateTime at) =>
    ActivityEventEntity(
      id: '$deviceId-$activity-$at',
      deviceId: deviceId,
      activity: activity,
      occurredAt: at,
    );

DeviceStateEntity _deviceState(
  String deviceId,
  String activity, {
  required bool isOnline,
}) => DeviceStateEntity(
  deviceId: deviceId,
  activity: activity,
  onlineStatus: isOnline ? 'ONLINE' : 'OFFLINE',
);
