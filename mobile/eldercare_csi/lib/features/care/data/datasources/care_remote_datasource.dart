import 'package:dio/dio.dart';
import '../../../../core/network/api_endpoints.dart';
import '../models/care_models.dart';

class CareRemoteDataSource {
  final Dio _dio;
  CareRemoteDataSource(this._dio);

  Future<List<ElderlyModel>> getMyElderly() async {
    final res = await _dio.get(ApiEndpoints.myElderly);
    final list = res.data as List<dynamic>;
    return list
        .map((e) => ElderlyModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<ElderlyModel> createElderly({
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async {
    final res = await _dio.post(
      ApiEndpoints.elderly,
      data: {
        'fullName': fullName,
        if (dateOfBirth != null && dateOfBirth.isNotEmpty)
          'dateOfBirth': dateOfBirth,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
    return ElderlyModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<ElderlyModel> updateElderly({
    required String id,
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async {
    final res = await _dio.put(
      ApiEndpoints.elderlyById(id),
      data: {
        'fullName': fullName,
        if (dateOfBirth != null && dateOfBirth.isNotEmpty)
          'dateOfBirth': dateOfBirth,
        if (gender != null && gender.isNotEmpty) 'gender': gender,
        if (phone != null && phone.isNotEmpty) 'phone': phone,
        if (notes != null && notes.isNotEmpty) 'notes': notes,
      },
    );
    return ElderlyModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteElderly(String id) async {
    await _dio.delete(ApiEndpoints.elderlyById(id));
  }

  Future<HomeModel> getElderlyHome(String elderlyId) async {
    final res = await _dio.get(ApiEndpoints.elderlyHome(elderlyId));
    return HomeModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<HomeModel> createElderlyHome({
    required String elderlyId,
    required String name,
    String? address,
    String? description,
  }) async {
    final res = await _dio.post(
      ApiEndpoints.elderlyHome(elderlyId),
      data: {
        'name': name,
        if (address != null && address.isNotEmpty) 'address': address,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
    return HomeModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<List<RoomModel>> getElderlyRooms(String elderlyId) async {
    final res = await _dio.get(ApiEndpoints.elderlyRooms(elderlyId));
    final list = res.data as List<dynamic>;
    return list
        .map((e) => RoomModel.fromJson(e as Map<String, dynamic>))
        .toList();
  }

  Future<RoomModel> createRoom({
    required String homeId,
    required String name,
    String? description,
  }) async {
    final res = await _dio.post(
      ApiEndpoints.homeRooms(homeId),
      data: {
        'name': name,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
    return RoomModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<RoomModel> updateRoom({
    required String id,
    required String name,
    String? description,
  }) async {
    final res = await _dio.put(
      ApiEndpoints.roomById(id),
      data: {
        'name': name,
        if (description != null && description.isNotEmpty)
          'description': description,
      },
    );
    return RoomModel.fromJson(res.data as Map<String, dynamic>);
  }

  Future<void> deleteRoom(String id) async {
    await _dio.delete(ApiEndpoints.roomById(id));
  }
}
