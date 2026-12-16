import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/device_entity.dart';
import '../../domain/repositories/device_repository.dart';
import '../datasources/device_remote_datasource.dart';

class DeviceRepositoryImpl implements DeviceRepository {
  final DeviceRemoteDataSource _remote;
  DeviceRepositoryImpl(this._remote);

  @override
  Future<Result<List<DeviceEntity>>> getDevices({
    String? status,
    String? deviceCategory,
  }) async {
    try {
      return Success(
        await _remote.getDevices(
          status: status,
          deviceCategory: deviceCategory,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<DeviceEntity>> createDevice({
    required String hardwareId,
    required String deviceName,
    String? deviceType,
    String? deviceCategory,
    String? thingsboardDeviceId,
  }) async {
    try {
      return Success(
        await _remote.createDevice(
          hardwareId: hardwareId,
          deviceName: deviceName,
          deviceType: deviceType,
          deviceCategory: deviceCategory,
          thingsboardDeviceId: thingsboardDeviceId,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<DeviceEntity>> updateDevice({
    required String id,
    String? hardwareId,
    String? deviceName,
    String? deviceType,
    String? status,
  }) async {
    try {
      return Success(
        await _remote.updateDevice(
          id: id,
          hardwareId: hardwareId,
          deviceName: deviceName,
          deviceType: deviceType,
          status: status,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<DeviceAssignmentEntity>> assignToRoom({
    required String deviceId,
    required String roomId,
  }) async {
    try {
      return Success(
        await _remote.assignToRoom(deviceId: deviceId, roomId: roomId),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<List<DeviceEntity>>> getRoomDevices(String roomId) async {
    try {
      return Success(await _remote.getRoomDevices(roomId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<DeviceAssignmentEntity>> unassignFromRoom(
    String deviceId,
  ) async {
    try {
      return Success(await _remote.unassignFromRoom(deviceId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<void>> deleteDevice(String deviceId) async {
    try {
      await _remote.deleteDevice(deviceId);
      return const Success(null);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<String>> provisionThingsBoard(String deviceId) async {
    try {
      return Success(await _remote.provisionThingsBoard(deviceId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }
}
