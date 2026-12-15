import '../../../../core/error/result.dart';
import '../entities/care_entities.dart';
import '../repositories/care_repository.dart';

class GetMyElderlyUseCase {
  final CareRepository _repo;
  GetMyElderlyUseCase(this._repo);
  Future<Result<List<ElderlyEntity>>> call() => _repo.getMyElderly();
}

class CreateElderlyUseCase {
  final CareRepository _repo;
  CreateElderlyUseCase(this._repo);
  Future<Result<ElderlyEntity>> call({
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) =>
      _repo.createElderly(
        fullName: fullName,
        dateOfBirth: dateOfBirth,
        gender: gender,
        phone: phone,
        notes: notes,
      );
}

class GetElderlyHomeUseCase {
  final CareRepository _repo;
  GetElderlyHomeUseCase(this._repo);
  Future<Result<HomeEntity>> call(String elderlyId) =>
      _repo.getElderlyHome(elderlyId);
}

class CreateElderlyHomeUseCase {
  final CareRepository _repo;
  CreateElderlyHomeUseCase(this._repo);
  Future<Result<HomeEntity>> call({
    required String elderlyId,
    required String name,
    String? address,
    String? description,
  }) =>
      _repo.createElderlyHome(
        elderlyId: elderlyId,
        name: name,
        address: address,
        description: description,
      );
}

class GetElderlyRoomsUseCase {
  final CareRepository _repo;
  GetElderlyRoomsUseCase(this._repo);
  Future<Result<List<RoomEntity>>> call(String elderlyId) =>
      _repo.getElderlyRooms(elderlyId);
}

class CreateRoomUseCase {
  final CareRepository _repo;
  CreateRoomUseCase(this._repo);
  Future<Result<RoomEntity>> call({
    required String homeId,
    required String name,
    String? description,
  }) =>
      _repo.createRoom(homeId: homeId, name: name, description: description);
}
