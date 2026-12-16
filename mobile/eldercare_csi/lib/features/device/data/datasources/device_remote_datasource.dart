import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/device_models.dart';

class DeviceRemoteDataSource {
  final Dio _dio;
  DeviceRemoteDataSource(this._dio);

  Future<List<DeviceModel>> getDevices({
    String? status,
    String? deviceCategory,
  }) async {
    final res = await _dio.get(
      ApiEndpoints.devices,
      queryParameters: {'status': ?status, 'deviceCategory': ?deviceCategory},
    );
    final list = res.data as List<dynamic>;
    return list
        .map((e) => DeviceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DeviceModel> createDevice({
    required String hardwareId,
    required String deviceName,
    String? deviceType,
    String? deviceCategory,
    String? thingsboardDeviceId,
  }) async {
    final res = await _dio.post(
      ApiEndpoints.devices,
      data: {
        'hardwareId': hardwareId,
        'deviceName': deviceName,
        if (deviceType != null && deviceType.isNotEmpty)
          'deviceType': deviceType,
        if (deviceCategory != null && deviceCategory.isNotEmpty)
          'deviceCategory': deviceCategory,
        if (thingsboardDeviceId != null && thingsboardDeviceId.isNotEmpty)
          'thingsboardDeviceId': thingsboardDeviceId,
      },
    );
    return DeviceModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<DeviceModel> updateDevice({
    required String id,
    String? hardwareId,
    String? deviceName,
    String? deviceType,
    String? status,
  }) async {
    final res = await _dio.put(
      ApiEndpoints.deviceById(id),
      data: {
        'hardwareId': ?hardwareId,
        'deviceName': ?deviceName,
        'deviceType': ?deviceType,
        'status': ?status,
      },
    );
    return DeviceModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<DeviceAssignmentModel> assignToRoom({
    required String deviceId,
    required String roomId,
  }) async {
    final res = await _dio.post(
      ApiEndpoints.assignDeviceRoom(deviceId),
      data: {'roomId': roomId},
    );
    return DeviceAssignmentModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<DeviceModel>> getRoomDevices(String roomId) async {
    final res = await _dio.get(ApiEndpoints.roomDevices(roomId));
    final list = res.data as List<dynamic>;
    return list
        .map((e) => DeviceModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<DeviceAssignmentModel> unassignFromRoom(String deviceId) async {
    final res = await _dio.post(ApiEndpoints.unassignDevice(deviceId));
    return DeviceAssignmentModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteDevice(String deviceId) async {
    await _dio.delete(ApiEndpoints.deviceById(deviceId));
  }

  Future<String> provisionThingsBoard(String deviceId) async {
    final res = await _dio.post(ApiEndpoints.provisionThingsBoard(deviceId));
    final data = res.data as Map<String, dynamic>;
    return (data['message'] ?? 'Đã đồng bộ ThingsBoard') as String;
  }
}
