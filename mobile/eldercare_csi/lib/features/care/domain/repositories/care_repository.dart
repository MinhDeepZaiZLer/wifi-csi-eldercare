import '../../../../core/error/result.dart';
import '../entities/care_entities.dart';

abstract class CareRepository {
  Future<Result<List<ElderlyEntity>>> getMyElderly();
  Future<Result<ElderlyEntity>> createElderly({
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  });
  Future<Result<ElderlyEntity>> updateElderly({
    required String id,
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  });
  Future<Result<void>> deleteElderly(String id);
  Future<Result<HomeEntity>> getElderlyHome(String elderlyId);
  Future<Result<HomeEntity>> createElderlyHome({
    required String elderlyId,
    required String name,
    String? address,
    String? description,
  });
  Future<Result<List<RoomEntity>>> getElderlyRooms(String elderlyId);
  Future<Result<RoomEntity>> createRoom({
    required String homeId,
    required String name,
    String? description,
  });
  Future<Result<RoomEntity>> updateRoom({
    required String id,
    required String name,
    String? description,
  });
  Future<Result<void>> deleteRoom(String id);
}
