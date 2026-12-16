import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../data/datasources/device_remote_datasource.dart';
import '../../data/repositories/device_repository_impl.dart';
import '../../domain/entities/device_entity.dart';
import '../../domain/repositories/device_repository.dart';

final deviceRemoteDataSourceProvider = Provider<DeviceRemoteDataSource>((ref) {
  return DeviceRemoteDataSource(ref.watch(dioClientProvider).dio);
});

final deviceRepositoryProvider = Provider<DeviceRepository>((ref) {
  return DeviceRepositoryImpl(ref.watch(deviceRemoteDataSourceProvider));
});

final devicesProvider = FutureProvider<List<DeviceEntity>>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) return const [];
  final res = await ref
      .watch(deviceRepositoryProvider)
      .getDevices(deviceCategory: 'CSI');
  return res.when(
    success: (data) => data,
    failure: (f) => throw Exception(f.message),
  );
});

final reminderDevicesProvider = FutureProvider<List<DeviceEntity>>((ref) async {
  final userId = ref.watch(authProvider.select((s) => s.user?.id));
  if (userId == null) return const [];
  final res = await ref
      .watch(deviceRepositoryProvider)
      .getDevices(deviceCategory: 'REMINDER');
  return res.when(
    success: (data) => data,
    failure: (f) => throw Exception(f.message),
  );
});
