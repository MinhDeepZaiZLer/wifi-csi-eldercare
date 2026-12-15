import '../../../../core/error/result.dart';
import '../../../../core/network/dio_client.dart';
import '../../domain/entities/care_entities.dart';
import '../../domain/repositories/care_repository.dart';
import '../datasources/care_remote_datasource.dart';

class CareRepositoryImpl implements CareRepository {
  final CareRemoteDataSource _remote;
  CareRepositoryImpl(this._remote);

  @override
  Future<Result<List<ElderlyEntity>>> getMyElderly() async {
    try {
      return Success(await _remote.getMyElderly());
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<ElderlyEntity>> createElderly({
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async {
    try {
      return Success(
        await _remote.createElderly(
          fullName: fullName,
          dateOfBirth: dateOfBirth,
          gender: gender,
          phone: phone,
          notes: notes,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<ElderlyEntity>> updateElderly({
    required String id,
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async {
    try {
      return Success(
        await _remote.updateElderly(
          id: id,
          fullName: fullName,
          dateOfBirth: dateOfBirth,
          gender: gender,
          phone: phone,
          notes: notes,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<void>> deleteElderly(String id) async {
    try {
      await _remote.deleteElderly(id);
      return const Success(null);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<HomeEntity>> getElderlyHome(String elderlyId) async {
    try {
      return Success(await _remote.getElderlyHome(elderlyId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<HomeEntity>> createElderlyHome({
    required String elderlyId,
    required String name,
    String? address,
    String? description,
  }) async {
    try {
      return Success(
        await _remote.createElderlyHome(
          elderlyId: elderlyId,
          name: name,
          address: address,
          description: description,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<List<RoomEntity>>> getElderlyRooms(String elderlyId) async {
    try {
      return Success(await _remote.getElderlyRooms(elderlyId));
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<RoomEntity>> createRoom({
    required String homeId,
    required String name,
    String? description,
  }) async {
    try {
      return Success(
        await _remote.createRoom(
          homeId: homeId,
          name: name,
          description: description,
        ),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<RoomEntity>> updateRoom({
    required String id,
    required String name,
    String? description,
  }) async {
    try {
      return Success(
        await _remote.updateRoom(id: id, name: name, description: description),
      );
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }

  @override
  Future<Result<void>> deleteRoom(String id) async {
    try {
      await _remote.deleteRoom(id);
      return const Success(null);
    } catch (e) {
      return Err(DioClient.mapDioError(e));
    }
  }
}
