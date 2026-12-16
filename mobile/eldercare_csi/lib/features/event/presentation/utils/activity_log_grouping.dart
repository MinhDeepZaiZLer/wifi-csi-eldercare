import '../../../monitoring/domain/entities/monitoring_entities.dart';

DateTime? activityTimestamp(ActivityEventEntity activity) =>
    activity.occurredAt ?? activity.receivedAt;

class ActivityLogGroup {
  final String activity;
  final String deviceId;
  DateTime? earliestAt;
  DateTime? latestAt;
  int eventCount = 1;
  bool isOngoing = false;

  ActivityLogGroup(ActivityEventEntity event)
    : activity = event.activity,
      deviceId = event.deviceId,
      earliestAt = activityTimestamp(event)?.toLocal(),
      latestAt = activityTimestamp(event)?.toLocal();

  void add(ActivityEventEntity event) {
    eventCount++;
    final time = activityTimestamp(event)?.toLocal();
    if (time == null) return;
    if (earliestAt == null || time.isBefore(earliestAt!)) earliestAt = time;
    if (latestAt == null || time.isAfter(latestAt!)) latestAt = time;
  }
}

List<ActivityLogGroup> groupActivityEvents({
  required List<ActivityEventEntity> activities,
  required List<DeviceStateEntity> currentStates,
  required bool canMerge,
}) {
  final sortedActivities = [...activities]
    ..sort((first, second) {
      final firstAt = activityTimestamp(first);
      final secondAt = activityTimestamp(second);
      if (firstAt == null) return secondAt == null ? 0 : 1;
      if (secondAt == null) return -1;
      return secondAt.compareTo(firstAt);
    });

  final groups = <ActivityLogGroup>[];
  final lastGroupByDevice = <String, ActivityLogGroup>{};
  for (final activity in sortedActivities) {
    final previousGroup = lastGroupByDevice[activity.deviceId];
    final time = activityTimestamp(activity)?.toLocal();
    if (canMerge &&
        previousGroup != null &&
        previousGroup.activity == activity.activity &&
        _sameDay(previousGroup.latestAt, time)) {
      previousGroup.add(activity);
    } else {
      final group = ActivityLogGroup(activity);
      groups.add(group);
      lastGroupByDevice[activity.deviceId] = group;
    }
  }

  final statesByDevice = {
    for (final device in currentStates) device.deviceId: device,
  };
  final mostRecentGroupByDevice = <String, ActivityLogGroup>{};
  for (final group in groups) {
    mostRecentGroupByDevice.putIfAbsent(group.deviceId, () => group);
  }
  for (final entry in mostRecentGroupByDevice.entries) {
    final currentState = statesByDevice[entry.key];
    entry.value.isOngoing =
        currentState?.isOnline == true &&
        currentState?.activity == entry.value.activity;
  }

  return groups;
}

bool _sameDay(DateTime? first, DateTime? second) {
  if (first == null || second == null) return first == second;
  final firstLocal = first.toLocal();
  final secondLocal = second.toLocal();
  return firstLocal.year == secondLocal.year &&
      firstLocal.month == secondLocal.month &&
      firstLocal.day == secondLocal.day;
}
