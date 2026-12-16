import '../../../../core/error/result.dart';
import '../entities/device_entity.dart';
import '../repositories/device_repository.dart';

class GetDevicesUseCase {
  final DeviceRepository _repo;
  GetDevicesUseCase(this._repo);
  Future<Result<List<DeviceEntity>>> call({
    String? status,
    String? deviceCategory,
  }) =>
      _repo.getDevices(status: status, deviceCategory: deviceCategory);
}

class CreateDeviceUseCase {
  final DeviceRepository _repo;
  CreateDeviceUseCase(this._repo);
  Future<Result<DeviceEntity>> call({
    required String hardwareId,
    required String deviceName,
    String? deviceType,
    String? deviceCategory,
    String? thingsboardDeviceId,
  }) =>
      _repo.createDevice(
        hardwareId: hardwareId,
        deviceName: deviceName,
        deviceType: deviceType,
        deviceCategory: deviceCategory,
        thingsboardDeviceId: thingsboardDeviceId,
      );
}

class AssignDeviceRoomUseCase {
  final DeviceRepository _repo;
  AssignDeviceRoomUseCase(this._repo);
  Future<Result<DeviceAssignmentEntity>> call({
    required String deviceId,
    required String roomId,
  }) =>
      _repo.assignToRoom(deviceId: deviceId, roomId: roomId);
}

class GetRoomDevicesUseCase {
  final DeviceRepository _repo;
  GetRoomDevicesUseCase(this._repo);
  Future<Result<List<DeviceEntity>>> call(String roomId) =>
      _repo.getRoomDevices(roomId);
}
