import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:eldercare_csi/core/error/result.dart';
import 'package:eldercare_csi/core/error/failures.dart';
import 'package:eldercare_csi/core/network/page_data.dart';
import 'package:eldercare_csi/core/providers/core_providers.dart';
import 'package:eldercare_csi/core/theme/app_theme.dart';
import 'package:eldercare_csi/features/auth/data/models/auth_models.dart';
import 'package:eldercare_csi/features/auth/domain/entities/user_entity.dart';
import 'package:eldercare_csi/features/auth/domain/repositories/auth_repository.dart';
import 'package:eldercare_csi/features/auth/presentation/providers/auth_provider.dart';
import 'package:eldercare_csi/features/care/domain/entities/care_entities.dart';
import 'package:eldercare_csi/features/care/domain/repositories/care_repository.dart';
import 'package:eldercare_csi/features/care/data/models/care_models.dart';
import 'package:eldercare_csi/features/care/presentation/providers/care_provider.dart';
import 'package:eldercare_csi/features/care/presentation/pages/care_hub_page.dart';
import 'package:eldercare_csi/features/event/presentation/pages/monitor_page.dart';
import 'package:eldercare_csi/features/medication/presentation/pages/medication_page.dart';
import 'package:eldercare_csi/features/device/data/models/device_models.dart';
import 'package:eldercare_csi/features/device/domain/entities/device_entity.dart';
import 'package:eldercare_csi/features/device/domain/repositories/device_repository.dart';
import 'package:eldercare_csi/features/device/presentation/providers/device_provider.dart';
import 'package:eldercare_csi/features/device/presentation/pages/devices_page.dart';
import 'package:eldercare_csi/features/event/data/models/event_models.dart';
import 'package:eldercare_csi/features/event/domain/entities/event_entities.dart';
import 'package:eldercare_csi/features/event/domain/repositories/event_repository.dart';
import 'package:eldercare_csi/features/event/presentation/providers/event_provider.dart';
import 'package:eldercare_csi/features/medication/domain/entities/medication_entities.dart';
import 'package:eldercare_csi/features/medication/domain/repositories/medication_repository.dart';
import 'package:eldercare_csi/features/medication/presentation/providers/medication_provider.dart';
import 'package:eldercare_csi/features/monitoring/data/models/monitoring_models.dart';
import 'package:eldercare_csi/features/monitoring/domain/entities/monitoring_entities.dart';
import 'package:eldercare_csi/features/monitoring/domain/repositories/monitoring_repository.dart';
import 'package:eldercare_csi/features/monitoring/presentation/providers/monitoring_provider.dart';
import 'package:eldercare_csi/features/notification/domain/entities/notification_entity.dart';
import 'package:eldercare_csi/features/notification/domain/repositories/notification_repository.dart';
import 'package:eldercare_csi/features/notification/presentation/providers/notification_provider.dart';
import 'package:eldercare_csi/main.dart';
import 'package:eldercare_csi/shared/widgets/care_mascot.dart';
import 'package:eldercare_csi/shared/widgets/foku_card.dart';

void main() {
  group('Domain & Data Model Serialization', () {
    test('TokenResponseModel parses backend login JSON', () {
      final json = {
        'accessToken': 'acc-123',
        'refreshToken': 'ref-456',
        'tokenType': 'Bearer',
        'expiresIn': 3600,
        'user': {
          'id': 'u-1',
          'email': 'admin@example.com',
          'fullName': 'Admin Caregiver',
          'status': 'ACTIVE',
          'roles': ['ADMIN', 'CAREGIVER'],
        },
      };

      final model = TokenResponseModel.fromJson(json);
      expect(model.accessToken, 'acc-123');
      expect(model.refreshToken, 'ref-456');
      expect(model.user.email, 'admin@example.com');
      expect(model.user.isAdmin, isTrue);
    });

    test('DeviceStateModel parses ONLINE & FALL state', () {
      final state = DeviceStateModel.fromJson({
        'deviceId': 'dev-1',
        'activity': 'FALL',
        'onlineStatus': 'ONLINE',
      });
      expect(state.isOnline, isTrue);
      expect(state.isFall, isTrue);
    });

    test('FallEventModel parses PENDING_CONFIRMATION state', () {
      final evt = FallEventModel.fromJson({
        'id': 'evt-1',
        'elderlyId': 'eld-1',
        'status': 'PENDING_CONFIRMATION',
        'severity': 'HIGH',
      });
      expect(evt.isPending, isTrue);
      expect(evt.isConfirmed, isFalse);
    });

    test('DeviceModel parses currentRoomId', () {
      final dev = DeviceModel.fromJson({
        'id': 'd-1',
        'hardwareId': 'ESP32-001',
        'deviceName': 'Bedroom',
        'status': 'ACTIVE',
        'currentRoomId': 'room-123',
      });
      expect(dev.currentRoomId, 'room-123');
      expect(dev.deviceName, 'Bedroom');
    });

    test('DeviceModel parses ThingsBoard connection status', () {
      final dev = DeviceModel.fromJson({
        'id': 'd-2',
        'hardwareId': 'ESP32-MED',
        'deviceName': 'Medication reminder',
        'deviceCategory': 'REMINDER',
        'onlineStatus': 'ONLINE',
        'status': 'ACTIVE',
      });

      expect(dev.onlineStatus, 'ONLINE');
    });
  });

  group('Foku-style UI Widgets', () {
    testWidgets('CareMascot and NavyCtaButton render without errors', (
      tester,
    ) async {
      var tapped = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light,
          home: Scaffold(
            body: Column(
              children: [
                const CareMascot(mood: MascotMood.happy),
                const MascotSpeechBubble(text: 'Mọi thứ đều an toàn!'),
                NavyCtaButton(
                  label: 'Gửi SOS khẩn cấp',
                  onPressed: () => tapped = true,
                ),
              ],
            ),
          ),
        ),
      );

      expect(find.text('Mọi thứ đều an toàn!'), findsOneWidget);
      expect(find.text('Gửi SOS khẩn cấp'), findsOneWidget);
      await tester.tap(find.text('Gửi SOS khẩn cấp'));
      expect(tapped, isTrue);
    });

    testWidgets('Logout and re-login reloads elderly profile data', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();

      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
          deviceRepositoryProvider.overrideWithValue(_FakeDeviceRepo()),
          monitoringRepositoryProvider.overrideWithValue(_FakeMonitoringRepo()),
          eventRepositoryProvider.overrideWithValue(_FakeEventRepo()),
          medicationRepositoryProvider.overrideWithValue(_FakeMedicationRepo()),
          notificationRepositoryProvider.overrideWithValue(
            _FakeNotificationRepo(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const EldercareApp(),
        ),
      );
      await tester.pumpAndSettle();

      // 1. Login
      await container
          .read(authProvider.notifier)
          .login('a@example.com', '123456');
      await tester.pumpAndSettle();
      expect(find.text('Ông Test'), findsWidgets);

      // 2. Logout
      await container.read(authProvider.notifier).logout();
      await tester.pumpAndSettle();
      expect(find.text('Ông Test'), findsNothing);

      // 3. Re-login
      await container
          .read(authProvider.notifier)
          .login('a@example.com', '123456');
      await tester.pumpAndSettle();
      expect(find.text('Ông Test'), findsWidgets);
    });

    testWidgets(
      'tabs explain that a caregiver account needs an elderly profile',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
            careRepositoryProvider.overrideWithValue(_EmptyCareRepo()),
            medicationRepositoryProvider.overrideWithValue(
              _FakeMedicationRepo(),
            ),
          ],
        );
        addTearDown(container.dispose);

        await container.read(careProvider.notifier).loadElderlyProfiles();
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: MedicationPage()),
          ),
        );

        expect(find.text('Chưa có hồ sơ người thân'), findsOneWidget);
        expect(find.text('Tạo hồ sơ người thân'), findsOneWidget);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: MonitorPage()),
          ),
        );
        expect(find.text('Tạo hồ sơ người thân'), findsOneWidget);
      },
    );

    testWidgets('medication tab shows API errors instead of an empty state', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
          medicationRepositoryProvider.overrideWithValue(
            _FailingMedicationRepo(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(careProvider.notifier).loadElderlyProfiles();
      await container.read(medicationProvider.notifier).load('eld-1');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: MedicationPage()),
        ),
      );

      expect(find.text('Không tải được nhật ký thuốc'), findsOneWidget);
      expect(find.text('Chưa có lượt nhắc nào'), findsNothing);
    });

    testWidgets(
      'registering a reminder device does not crash the medication tab',
      (tester) async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
            deviceRepositoryProvider.overrideWithValue(_FakeDeviceRepo()),
            medicationRepositoryProvider.overrideWithValue(
              _FakeMedicationRepo(),
            ),
            reminderDevicesProvider.overrideWith((ref) async => const []),
          ],
        );
        addTearDown(container.dispose);

        await container.read(careProvider.notifier).loadElderlyProfiles();
        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: const MaterialApp(home: Scaffold(body: MedicationPage())),
          ),
        );

        await tester.tap(find.text('Thiết bị'));
        await tester.pumpAndSettle();
        await tester.tap(find.byTooltip('Thêm thiết bị nhắc thuốc'));
        await tester.pumpAndSettle();
        await tester.enterText(find.byType(TextField).at(0), 'REMINDER-01');
        await tester.enterText(find.byType(TextField).at(1), 'Reminder');
        await tester.tap(find.text('Đăng ký'));
        await tester.pumpAndSettle();

        expect(tester.takeException(), isNull);
        expect(find.text('Đã thêm thiết bị nhắc thuốc'), findsOneWidget);
      },
    );

    testWidgets('medication list supports search and status filters', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
          medicationRepositoryProvider.overrideWithValue(
            _SearchableMedicationRepo(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(careProvider.notifier).loadElderlyProfiles();
      await container.read(medicationProvider.notifier).load('eld-1');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: MedicationPage())),
        ),
      );

      await tester.tap(find.text('Thuốc'));
      await tester.pumpAndSettle();
      expect(find.text('Amlodipine'), findsOneWidget);
      expect(find.text('Metformin'), findsOneWidget);

      await tester.enterText(
        find.byKey(const ValueKey('medication-search-field')),
        'metformin',
      );
      await tester.pumpAndSettle();
      expect(find.text('Metformin'), findsOneWidget);
      expect(find.text('Amlodipine'), findsNothing);

      await tester.enterText(
        find.byKey(const ValueKey('medication-search-field')),
        '',
      );
      await tester.pumpAndSettle();
      await tester.tap(find.text('Tạm dừng 1'));
      await tester.pumpAndSettle();
      expect(find.text('Metformin'), findsOneWidget);
      expect(find.text('Amlodipine'), findsNothing);
    });

    testWidgets('timeline groups medicines scheduled at the same time', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
          medicationRepositoryProvider.overrideWithValue(
            _GroupedTimelineMedicationRepo(),
          ),
        ],
      );
      addTearDown(container.dispose);

      await container.read(careProvider.notifier).loadElderlyProfiles();
      await container.read(medicationProvider.notifier).load('eld-1');
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: MedicationPage())),
        ),
      );

      expect(find.text('08:30'), findsOneWidget);
      expect(find.text('2 thuốc trong cữ này'), findsOneWidget);
      expect(find.text('Amlodipine'), findsOneWidget);
      expect(find.text('Metformin'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });

    testWidgets('care hub and device list expose edit and delete options', (
      tester,
    ) async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
          deviceRepositoryProvider.overrideWithValue(_OneDeviceRepo()),
        ],
      );
      addTearDown(container.dispose);

      await container
          .read(authProvider.notifier)
          .login('a@example.com', '123456');
      await container.read(careProvider.notifier).loadElderlyProfiles();
      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: Scaffold(body: CareHubPage())),
        ),
      );

      await tester.tap(find.byTooltip('Tuỳ chọn hồ sơ').first);
      await tester.pumpAndSettle();
      expect(find.text('Chỉnh sửa hồ sơ'), findsOneWidget);
      expect(find.text('Xoá hồ sơ'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.byTooltip('Tuỳ chọn phòng'));
      await tester.tap(find.byTooltip('Tuỳ chọn phòng'));
      await tester.pumpAndSettle();
      expect(find.text('Chỉnh sửa phòng'), findsOneWidget);
      expect(find.text('Xoá phòng'), findsOneWidget);
      await tester.tapAt(const Offset(20, 20));
      await tester.pumpAndSettle();

      await tester.pumpWidget(
        UncontrolledProviderScope(
          container: container,
          child: const MaterialApp(home: DevicesPage()),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byIcon(Icons.more_vert_rounded).last);
      await tester.pumpAndSettle();
      expect(find.text('Chỉnh sửa thiết bị'), findsOneWidget);
      expect(find.text('Xoá thiết bị'), findsOneWidget);
    });

    test(
      'care profile loading keeps expected missing-home response quiet',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
            careRepositoryProvider.overrideWithValue(_MissingHomeCareRepo()),
          ],
        );
        addTearDown(container.dispose);

        await container.read(careProvider.notifier).loadElderlyProfiles();

        expect(
          container.read(careProvider).selectedElderly?.fullName,
          'Ông Test',
        );
        expect(container.read(careProvider).home, isNull);
        expect(container.read(careProvider).error, isNull);
      },
    );

    test(
      'care profile loading selects from covariant response model lists',
      () async {
        SharedPreferences.setMockInitialValues({});
        final prefs = await SharedPreferences.getInstance();
        final container = ProviderContainer(
          overrides: [
            sharedPreferencesProvider.overrideWithValue(prefs),
            authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
            careRepositoryProvider.overrideWithValue(_ModelCareRepo()),
          ],
        );
        addTearDown(container.dispose);

        await container.read(careProvider.notifier).loadElderlyProfiles();

        expect(container.read(careProvider).isLoading, isFalse);
        expect(
          container.read(careProvider).selectedElderly?.id,
          'model-elderly',
        );
      },
    );

    test('care profile loading retains home and room details', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(careProvider.notifier).loadElderlyProfiles();

      expect(container.read(careProvider).home?.name, 'Nhà');
      expect(container.read(careProvider).rooms.single.name, 'Phòng ngủ');
    });

    test('care profile loading exposes unexpected home API failures', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          careRepositoryProvider.overrideWithValue(_FailedHomeCareRepo()),
        ],
      );
      addTearDown(container.dispose);

      await container.read(careProvider.notifier).loadElderlyProfiles();

      expect(
        container.read(careProvider).error,
        'Không tải được thông tin nhà',
      );
    });

    test('care edit and delete actions update provider state', () async {
      SharedPreferences.setMockInitialValues({});
      final prefs = await SharedPreferences.getInstance();
      final container = ProviderContainer(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          authRepositoryProvider.overrideWithValue(_FakeAuthRepo()),
          careRepositoryProvider.overrideWithValue(_FakeCareRepo()),
        ],
      );
      addTearDown(container.dispose);

      final notifier = container.read(careProvider.notifier);
      await notifier.loadElderlyProfiles();
      await notifier.updateElderly(id: 'eld-1', fullName: 'Ông Đã sửa');
      await notifier.updateRoom(id: 'r-1', name: 'Phòng mới');

      expect(
        container.read(careProvider).selectedElderly?.fullName,
        'Ông Đã sửa',
      );
      expect(container.read(careProvider).rooms.single.name, 'Phòng mới');

      await notifier.deleteRoom('r-1');
      expect(container.read(careProvider).rooms, isEmpty);

      await notifier.deleteElderly('eld-1');
      expect(container.read(careProvider).elderlyList, isEmpty);
      expect(container.read(careProvider).selectedElderly, isNull);
      expect(prefs.getString('eldercare_selected_elderly_id'), isNull);
    });
  });
}

class _FakeAuthRepo implements AuthRepository {
  bool _loggedIn = false;
  static const _user = UserEntity(
    id: 'user-1',
    email: 'a@example.com',
    fullName: 'User A',
    status: 'ACTIVE',
    roles: ['CAREGIVER'],
  );

  @override
  Future<Result<UserEntity>> getMe() async => const Success(_user);

  @override
  Future<bool> hasSession() async => _loggedIn;

  @override
  Future<Result<UserEntity>> login({
    required String email,
    required String password,
  }) async {
    _loggedIn = true;
    return const Success(_user);
  }

  @override
  Future<Result<void>> logout() async {
    _loggedIn = false;
    return const Success(null);
  }

  @override
  Future<Result<UserEntity>> register({
    required String email,
    required String password,
    required String fullName,
    String? phone,
  }) async {
    _loggedIn = true;
    return const Success(_user);
  }
}

class _FakeCareRepo implements CareRepository {
  static const _elderly = ElderlyEntity(
    id: 'eld-1',
    fullName: 'Ông Test',
    status: 'ACTIVE',
  );

  @override
  Future<Result<ElderlyEntity>> createElderly({
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async => const Success(_elderly);

  @override
  Future<Result<ElderlyEntity>> updateElderly({
    required String id,
    required String fullName,
    String? dateOfBirth,
    String? gender,
    String? phone,
    String? notes,
  }) async => Success(
    ElderlyEntity(
      id: id,
      fullName: fullName,
      dateOfBirth: dateOfBirth,
      gender: gender,
      phone: phone,
      notes: notes,
      status: 'ACTIVE',
    ),
  );

  @override
  Future<Result<void>> deleteElderly(String id) async => const Success(null);

  @override
  Future<Result<HomeEntity>> createElderlyHome({
    required String elderlyId,
    required String name,
    String? address,
    String? description,
  }) async =>
      const Success(HomeEntity(id: 'h-1', elderlyId: 'eld-1', name: 'Nhà'));

  @override
  Future<Result<RoomEntity>> createRoom({
    required String homeId,
    required String name,
    String? description,
  }) async =>
      const Success(RoomEntity(id: 'r-1', homeId: 'h-1', name: 'Phòng ngủ'));

  @override
  Future<Result<RoomEntity>> updateRoom({
    required String id,
    required String name,
    String? description,
  }) async => Success(
    RoomEntity(id: id, homeId: 'h-1', name: name, description: description),
  );

  @override
  Future<Result<void>> deleteRoom(String id) async => const Success(null);

  @override
  Future<Result<HomeEntity>> getElderlyHome(String elderlyId) async =>
      const Success(HomeEntity(id: 'h-1', elderlyId: 'eld-1', name: 'Nhà'));

  @override
  Future<Result<List<RoomEntity>>> getElderlyRooms(String elderlyId) async =>
      const Success([RoomEntity(id: 'r-1', homeId: 'h-1', name: 'Phòng ngủ')]);

  @override
  Future<Result<List<ElderlyEntity>>> getMyElderly() async =>
      const Success([_elderly]);
}

class _EmptyCareRepo extends _FakeCareRepo {
  @override
  Future<Result<List<ElderlyEntity>>> getMyElderly() async => const Success([]);
}

class _MissingHomeCareRepo extends _FakeCareRepo {
  @override
  Future<Result<HomeEntity>> getElderlyHome(String elderlyId) async =>
      const Err(ServerFailure('Home not found', statusCode: 404));
}

class _ModelCareRepo extends _FakeCareRepo {
  @override
  Future<Result<List<ElderlyEntity>>> getMyElderly() async {
    final profiles = <ElderlyModel>[
      const ElderlyModel(
        id: 'model-elderly',
        fullName: 'Ông Model',
        status: 'ACTIVE',
      ),
    ];
    return Success<List<ElderlyEntity>>(profiles);
  }
}

class _FailedHomeCareRepo extends _FakeCareRepo {
  @override
  Future<Result<HomeEntity>> getElderlyHome(String elderlyId) async =>
      const Err(ServerFailure('Không tải được thông tin nhà', statusCode: 500));
}

class _FakeDeviceRepo implements DeviceRepository {
  @override
  Future<Result<DeviceAssignmentEntity>> assignToRoom({
    required String deviceId,
    required String roomId,
  }) async => const Success(
    DeviceAssignmentEntity(
      id: 'a-1',
      deviceId: 'd-1',
      roomId: 'r-1',
      active: true,
    ),
  );

  @override
  Future<Result<DeviceEntity>> createDevice({
    required String hardwareId,
    required String deviceName,
    String? deviceType,
    String? deviceCategory,
    String? thingsboardDeviceId,
  }) async => const Success(
    DeviceEntity(
      id: 'd-1',
      hardwareId: 'ESP-1',
      deviceName: 'Sensor',
      status: 'ACTIVE',
    ),
  );

  @override
  Future<Result<DeviceEntity>> updateDevice({
    required String id,
    String? hardwareId,
    String? deviceName,
    String? deviceType,
    String? status,
  }) async => Success(
    DeviceEntity(
      id: id,
      hardwareId: hardwareId ?? 'ESP-1',
      deviceName: deviceName ?? 'Sensor',
      deviceType: deviceType,
      status: status ?? 'ACTIVE',
    ),
  );

  @override
  Future<Result<void>> deleteDevice(String deviceId) async =>
      const Success(null);

  @override
  Future<Result<List<DeviceEntity>>> getDevices({
    String? status,
    String? deviceCategory,
  }) async => const Success([]);

  @override
  Future<Result<List<DeviceEntity>>> getRoomDevices(String roomId) async =>
      const Success([]);

  @override
  Future<Result<String>> provisionThingsBoard(String deviceId) async =>
      const Success('OK');

  @override
  Future<Result<DeviceAssignmentEntity>> unassignFromRoom(
    String deviceId,
  ) async => const Success(
    DeviceAssignmentEntity(
      id: 'a-1',
      deviceId: 'd-1',
      roomId: 'r-1',
      active: false,
    ),
  );
}

class _OneDeviceRepo extends _FakeDeviceRepo {
  @override
  Future<Result<List<DeviceEntity>>> getDevices({
    String? status,
    String? deviceCategory,
  }) async => const Success([
    DeviceEntity(
      id: 'd-1',
      hardwareId: 'ESP-1',
      deviceName: 'Sensor',
      status: 'ACTIVE',
    ),
  ]);
}

class _FakeMonitoringRepo implements MonitoringRepository {
  @override
  Future<Result<PageData<ActivityEventEntity>>> getElderlyActivities({
    required String elderlyId,
    String? activity,
    DateTime? from,
    DateTime? to,
    int page = 0,
    int size = 20,
  }) async => const Success(
    PageData(
      content: [],
      totalElements: 0,
      totalPages: 0,
      size: 20,
      number: 0,
      first: true,
      last: true,
    ),
  );

  @override
  Future<Result<List<DeviceStateEntity>>> getElderlyDeviceStates(
    String elderlyId,
  ) async => const Success([]);
}

class _FakeEventRepo implements EventRepository {
  @override
  Future<Result<FallEventEntity>> confirmFall(
    String eventId, {
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<Result<FallEventEntity>> falseAlarmFall(
    String eventId, {
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<Result<FallEventDetailEntity>> getFallEventDetail(
    String eventId,
  ) async => throw UnimplementedError();

  @override
  Future<Result<PageData<FallEventEntity>>> getFallEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) async => const Success(
    PageData(
      content: [],
      totalElements: 0,
      totalPages: 0,
      size: 20,
      number: 0,
      first: true,
      last: true,
    ),
  );

  @override
  Future<Result<PageData<SosEventEntity>>> getSosEvents({
    required String elderlyId,
    int page = 0,
    int size = 20,
  }) async => const Success(
    PageData(
      content: [],
      totalElements: 0,
      totalPages: 0,
      size: 20,
      number: 0,
      first: true,
      last: true,
    ),
  );

  @override
  Future<Result<FallEventEntity>> resolveFall(
    String eventId, {
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<Result<SosEventEntity>> resolveSos(String sosId) async =>
      throw UnimplementedError();

  @override
  Future<Result<SosEventEntity>> triggerSos(
    String elderlyId, {
    String? deviceId,
    String? note,
  }) async => throw UnimplementedError();
}

class _FakeMedicationRepo implements MedicationRepository {
  @override
  Future<Result<void>> syncSchedulesForElderly(String elderlyId) async =>
      const Success(null);

  @override
  Future<Result<MedicationLogEntity>> confirmLog(
    String logId, {
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<Result<MedicationScheduleEntity>> createSchedule({
    required String elderlyId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String timezone = 'Asia/Ho_Chi_Minh',
    required List<ReminderInput> reminders,
  }) async => throw UnimplementedError();

  @override
  Future<Result<MedicationScheduleEntity>> updateSchedule({
    required String scheduleId,
    required String medicineName,
    String? dosage,
    String? instructions,
    required String startDate,
    String? endDate,
    String? timezone,
    required String status,
    required List<ReminderInput> reminders,
  }) async => throw UnimplementedError();

  @override
  Future<Result<void>> deleteSchedule(String scheduleId) async =>
      const Success(null);

  @override
  Future<Result<List<MedicationLogEntity>>> getLogs({
    required String elderlyId,
    String? status,
  }) async => const Success([]);

  @override
  Future<Result<List<MedicationScheduleEntity>>> getSchedules(
    String elderlyId,
  ) async => const Success([]);

  @override
  Future<Result<MedicationLogEntity>> skipLog(
    String logId, {
    String? note,
  }) async => throw UnimplementedError();

  @override
  Future<Result<List<MedicationLogEntity>>> triggerCheck(
    String elderlyId,
  ) async => const Success([]);
}

class _FailingMedicationRepo extends _FakeMedicationRepo {
  @override
  Future<Result<List<MedicationLogEntity>>> getLogs({
    required String elderlyId,
    String? status,
  }) async => const Err(NetworkFailure('Không tải được nhật ký thuốc'));
}

class _SearchableMedicationRepo extends _FakeMedicationRepo {
  @override
  Future<Result<List<MedicationScheduleEntity>>> getSchedules(
    String elderlyId,
  ) async => const Success([
    MedicationScheduleEntity(
      id: 'schedule-amlo',
      elderlyId: 'eld-1',
      medicineName: 'Amlodipine',
      dosage: '1 viên',
      startDate: '2026-12-01',
      status: 'ACTIVE',
      reminders: [
        ReminderEntity(id: 'reminder-amlo', time: '08:00', enabled: true),
      ],
    ),
    MedicationScheduleEntity(
      id: 'schedule-metformin',
      elderlyId: 'eld-1',
      medicineName: 'Metformin',
      dosage: '2 viên',
      startDate: '2026-12-01',
      status: 'PAUSED',
      reminders: [
        ReminderEntity(id: 'reminder-metformin', time: '12:00', enabled: true),
      ],
    ),
  ]);
}

class _GroupedTimelineMedicationRepo extends _FakeMedicationRepo {
  @override
  Future<Result<List<MedicationScheduleEntity>>> getSchedules(
    String elderlyId,
  ) async => const Success([
    MedicationScheduleEntity(
      id: 'schedule-amlo',
      elderlyId: 'eld-1',
      medicineName: 'Amlodipine',
      dosage: '1 viên',
      startDate: '2026-12-01',
      status: 'ACTIVE',
      reminders: [
        ReminderEntity(id: 'reminder-amlo', time: '08:30', enabled: true),
      ],
    ),
    MedicationScheduleEntity(
      id: 'schedule-metformin',
      elderlyId: 'eld-1',
      medicineName: 'Metformin',
      dosage: '2 viên',
      startDate: '2026-12-01',
      status: 'ACTIVE',
      reminders: [
        ReminderEntity(id: 'reminder-metformin', time: '08:30', enabled: true),
      ],
    ),
  ]);
}

class _FakeNotificationRepo implements NotificationRepository {
  @override
  Future<Result<PageData<NotificationEntity>>> getNotifications({
    int page = 0,
    int size = 30,
  }) async => const Success(
    PageData(
      content: [],
      totalElements: 0,
      totalPages: 0,
      size: 30,
      number: 0,
      first: true,
      last: true,
    ),
  );

  @override
  Future<Result<NotificationEntity>> markAsRead(String id) async =>
      throw UnimplementedError();
}
