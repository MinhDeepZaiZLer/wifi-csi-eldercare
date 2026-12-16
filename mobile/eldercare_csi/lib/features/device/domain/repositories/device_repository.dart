import '../../../../core/error/result.dart';
import '../entities/device_entity.dart';

abstract class DeviceRepository {
  Future<Result<List<DeviceEntity>>> getDevices({
    String? status,
    String? deviceCategory,
  });
  Future<Result<DeviceEntity>> createDevice({
    required String hardwareId,
    required String deviceName,
    String? deviceType,
    String? deviceCategory,
    String? thingsboardDeviceId,
  });
  Future<Result<DeviceEntity>> updateDevice({
    required String id,
    String? hardwareId,
    String? deviceName,
    String? deviceType,
    String? status,
  });
  Future<Result<DeviceAssignmentEntity>> assignToRoom({
    required String deviceId,
    required String roomId,
  });
  Future<Result<List<DeviceEntity>>> getRoomDevices(String roomId);
  Future<Result<DeviceAssignmentEntity>> unassignFromRoom(String deviceId);
  Future<Result<void>> deleteDevice(String deviceId);
  Future<Result<String>> provisionThingsBoard(String deviceId);
}
