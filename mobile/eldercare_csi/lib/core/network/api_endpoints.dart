/// Centralized API Gateway endpoint paths (`/api/v1/...`).
class ApiEndpoints {
  ApiEndpoints._();

  // Gateway health
  static const String testGateway = '/api/v1/test-gateway';

  // Identity Service
  static const String register = '/api/v1/auth/register';
  static const String login = '/api/v1/auth/login';
  static const String refresh = '/api/v1/auth/refresh';
  static const String logout = '/api/v1/auth/logout';
  static const String me = '/api/v1/auth/me';
  static const String users = '/api/v1/users';
  static String userById(String id) => '/api/v1/users/$id';

  // Care Service - Elderly & Care Relationships & Homes
  static const String elderly = '/api/v1/elderly';
  static String elderlyById(String id) => '/api/v1/elderly/$id';
  static const String myElderly = '/api/v1/me/elderly';
  static String careRelationships(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/care-relationships';
  static String elderlyCaregivers(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/caregivers';
  static String elderlyHome(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/home';
  static String elderlyRooms(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/rooms';

  // Care Service - Rooms
  static String homeRooms(String homeId) => '/api/v1/homes/$homeId/rooms';
  static String roomById(String id) => '/api/v1/rooms/$id';

  // Care Service - Medications
  static String elderlyMedicationSchedules(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/medication-schedules';
  static String syncElderlyMedicationSchedules(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/medication-schedules/sync';
  static String medicationScheduleById(String id) =>
      '/api/v1/medication-schedules/$id';
  static String syncMedicationSchedule(String id) =>
      '/api/v1/medication-schedules/$id/sync';
  static String medicationScheduleLogs(String id) =>
      '/api/v1/medication-schedules/$id/logs';
  static String confirmMedicationLog(String id) =>
      '/api/v1/medication-logs/$id/confirm';
  static String skipMedicationLog(String id) =>
      '/api/v1/medication-logs/$id/skip';
  static String elderlyMedicationLogs(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/medication-logs';
  static String triggerMedicationCheck(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/medication-reminders/trigger-check';

  // Device Service
  static const String devices = '/api/v1/devices';
  static String deviceById(String id) => '/api/v1/devices/$id';
  static String assignDeviceRoom(String id) =>
      '/api/v1/devices/$id/assign-room';
  static String unassignDevice(String id) => '/api/v1/devices/$id/unassign';
  static String provisionThingsBoard(String id) =>
      '/api/v1/devices/$id/provision-thingsboard';
  static String deviceAssignments(String id) =>
      '/api/v1/devices/$id/assignments';
  static String roomDevices(String roomId) => '/api/v1/rooms/$roomId/devices';

  // Monitoring Service
  static String deviceState(String id) => '/api/v1/devices/$id/state';
  static String deviceStatusHistory(String id) =>
      '/api/v1/devices/$id/status-history';
  static String elderlyActivities(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/activities';
  static String elderlyDeviceStates(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/devices/states';
  static String elderlyMonitoringStream(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/monitoring/stream';

  // Event Service
  static String elderlyEvents(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/events';
  static String eventById(String id) => '/api/v1/events/$id';
  static String confirmEvent(String id) => '/api/v1/events/$id/confirm';
  static String falseAlarmEvent(String id) => '/api/v1/events/$id/false-alarm';
  static String resolveEvent(String id) => '/api/v1/events/$id/resolve';
  static String elderlySos(String elderlyId) =>
      '/api/v1/elderly/$elderlyId/sos';
  static String resolveSos(String id) => '/api/v1/sos/$id/resolve';

  // Notification Service
  static const String notificationTokens = '/api/v1/notifications/tokens';
  static const String notifications = '/api/v1/notifications';
  static String markNotificationRead(String id) =>
      '/api/v1/notifications/$id/read';
}
