import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/domain/entities/care_entities.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../medication/presentation/providers/medication_provider.dart';
import '../../domain/entities/device_entity.dart';
import '../providers/device_provider.dart';

class DevicesPage extends ConsumerWidget {
  const DevicesPage({super.key});

  Future<RoomEntity?> _showQuickCreateRoomDialog(
    BuildContext context,
    WidgetRef ref,
  ) async {
    final care = ref.read(careProvider);
    final elderly = care.selectedElderly;
    if (elderly == null) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Vui lòng tạo hồ sơ người thân trước khi tạo phòng.'),
          ),
        );
      }
      return null;
    }

    final homeCtrl = TextEditingController(
      text: care.home?.name ?? 'Nhà riêng',
    );
    final roomCtrl = TextEditingController();
    final needsHome = care.home == null;

    final created = await showDialog<RoomEntity?>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: Text(needsHome ? 'Tạo nhà & phòng mới' : 'Thêm phòng mới'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (needsHome) ...[
              TextField(
                controller: homeCtrl,
                decoration: const InputDecoration(
                  labelText: 'Tên ngôi nhà',
                  hintText: 'Nhà riêng',
                ),
              ),
              const SizedBox(height: 10),
            ],
            TextField(
              controller: roomCtrl,
              autofocus: true,
              decoration: const InputDecoration(
                labelText: 'Tên phòng',
                hintText: 'VD: Phòng ngủ tầng 1',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(90, 42),
              backgroundColor: AppColors.primaryBlue,
            ),
            onPressed: () async {
              final roomName = roomCtrl.text.trim();
              if (roomName.isEmpty) return;

              String? homeId = ref.read(careProvider).home?.id;
              if (homeId == null) {
                final homeName = homeCtrl.text.trim().isEmpty
                    ? 'Nhà riêng'
                    : homeCtrl.text.trim();
                final homeErr = await ref
                    .read(careProvider.notifier)
                    .createHome(elderlyId: elderly.id, name: homeName);
                if (homeErr != null) {
                  if (context.mounted) {
                    ScaffoldMessenger.of(
                      context,
                    ).showSnackBar(SnackBar(content: Text(homeErr)));
                  }
                  return;
                }
                homeId = ref.read(careProvider).home?.id;
              }

              if (homeId == null) return;
              final roomErr = await ref
                  .read(careProvider.notifier)
                  .createRoom(homeId: homeId, name: roomName);
              if (roomErr != null) {
                if (context.mounted) {
                  ScaffoldMessenger.of(
                    context,
                  ).showSnackBar(SnackBar(content: Text(roomErr)));
                }
                return;
              }
              final rooms = ref.read(careProvider).rooms;
              final newRoom = rooms.isNotEmpty ? rooms.last : null;
              if (ctx.mounted) Navigator.pop(ctx, newRoom);
            },
            child: const Text('Tạo'),
          ),
        ],
      ),
    );
    return created;
  }

  void _showCreateDeviceDialog(BuildContext context, WidgetRef ref) {
    final hwCtrl = TextEditingController();
    final nameCtrl = TextEditingController();
    final typeCtrl = TextEditingController(text: 'ESP32_CSI');
    final thingsBoardDeviceIdCtrl = TextEditingController();
    String deviceCategory = 'CSI';
    String? selectedRoomId;
    final initialRooms = ref.read(careProvider).rooms;
    if (initialRooms.isNotEmpty) {
      selectedRoomId = initialRooms.first.id;
    }

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setStateDialog) {
          final care = ref.watch(careProvider);
          final rooms = care.rooms;
          final elderly = care.selectedElderly;
          if (selectedRoomId != null &&
              !rooms.any((r) => r.id == selectedRoomId)) {
            selectedRoomId = rooms.isNotEmpty ? rooms.first.id : null;
          }

          return AlertDialog(
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            title: const Text('Đăng ký thiết bị'),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: hwCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Hardware ID / MAC',
                      hintText: 'ESP32-CSI-001',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: nameCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Tên thiết bị',
                      hintText: 'Cảm biến phòng ngủ',
                    ),
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: typeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'Model / loại phần cứng',
                    ),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: deviceCategory,
                    decoration: const InputDecoration(
                      labelText: 'Phân loại thiết bị',
                    ),
                    items: const [
                      DropdownMenuItem(value: 'CSI', child: Text('WiFi CSI')),
                      DropdownMenuItem(
                        value: 'REMINDER',
                        child: Text('Nhắc thuốc'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setStateDialog(() => deviceCategory = value);
                      }
                    },
                  ),
                  const SizedBox(height: 10),
                  TextField(
                    controller: thingsBoardDeviceIdCtrl,
                    decoration: const InputDecoration(
                      labelText: 'ThingsBoard Device ID (tùy chọn)',
                      hintText: 'UUID, không phải access token',
                      helperText:
                          'Dùng khi device đã được tạo trên ThingsBoard.',
                    ),
                  ),
                  const SizedBox(height: 14),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Gán vào phòng',
                        style: TextStyle(
                          fontWeight: FontWeight.w600,
                          fontSize: 13.5,
                        ),
                      ),
                      if (elderly != null)
                        TextButton.icon(
                          onPressed: () async {
                            final newRoom = await _showQuickCreateRoomDialog(
                              context,
                              ref,
                            );
                            if (newRoom != null) {
                              setStateDialog(() {
                                selectedRoomId = newRoom.id;
                              });
                            }
                          },
                          icon: const Icon(Icons.add_rounded, size: 16),
                          label: const Text('Tạo phòng'),
                        ),
                    ],
                  ),
                  if (elderly == null)
                    TextButton.icon(
                      onPressed: () {
                        Navigator.pop(ctx);
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => const ElderlyFormPage(),
                          ),
                        );
                      },
                      icon: const Icon(
                        Icons.person_add_alt_1_rounded,
                        size: 18,
                      ),
                      label: const Text('Tạo hồ sơ người thân để thêm phòng'),
                    )
                  else if (rooms.isEmpty)
                    const Text(
                      'Chưa có phòng nào. Bấm "Tạo phòng" ở trên.',
                      style: TextStyle(
                        fontSize: 12.5,
                        color: AppColors.textSecondary,
                      ),
                    )
                  else
                    DropdownButtonFormField<String?>(
                      initialValue: selectedRoomId,
                      decoration: const InputDecoration(
                        contentPadding: EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 10,
                        ),
                      ),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Chưa gán phòng'),
                        ),
                        ...rooms.map(
                          (r) => DropdownMenuItem<String?>(
                            value: r.id,
                            child: Text(r.name),
                          ),
                        ),
                      ],
                      onChanged: (val) =>
                          setStateDialog(() => selectedRoomId = val),
                    ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx),
                child: const Text('Huỷ'),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                  minimumSize: const Size(100, 42),
                  backgroundColor: AppColors.primaryBlue,
                ),
                onPressed: () async {
                  if (hwCtrl.text.trim().isEmpty ||
                      nameCtrl.text.trim().isEmpty) {
                    return;
                  }
                  final thingsBoardDeviceId = thingsBoardDeviceIdCtrl.text
                      .trim();
                  if (thingsBoardDeviceId.isNotEmpty &&
                      !RegExp(
                        r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
                      ).hasMatch(thingsBoardDeviceId)) {
                    ScaffoldMessenger.of(ctx).showSnackBar(
                      const SnackBar(
                        content: Text(
                          'ThingsBoard Device ID phải là UUID hợp lệ.',
                        ),
                      ),
                    );
                    return;
                  }
                  final repo = ref.read(deviceRepositoryProvider);
                  final res = await repo.createDevice(
                    hardwareId: hwCtrl.text.trim(),
                    deviceName: nameCtrl.text.trim(),
                    deviceType: typeCtrl.text.trim(),
                    deviceCategory: deviceCategory,
                    thingsboardDeviceId: thingsBoardDeviceId.isEmpty
                        ? null
                        : thingsBoardDeviceId,
                  );
                  await res.when(
                    success: (created) async {
                      if (selectedRoomId != null) {
                        final assignRes = await repo.assignToRoom(
                          deviceId: created.id,
                          roomId: selectedRoomId!,
                        );
                        await assignRes.when(
                          success: (_) async {
                            if (deviceCategory == 'REMINDER' &&
                                elderly != null) {
                              final syncError = await ref
                                  .read(medicationProvider.notifier)
                                  .syncSchedulesForElderly(elderly.id);
                              if (syncError != null && context.mounted) {
                                ScaffoldMessenger.of(context).showSnackBar(
                                  SnackBar(
                                    content: Text(
                                      'Đã gán thiết bị nhưng không đồng bộ được lịch: $syncError',
                                    ),
                                  ),
                                );
                              }
                            }
                          },
                          failure: (f) {
                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(f.message)),
                              );
                            }
                          },
                        );
                      }
                      if (ctx.mounted) Navigator.pop(ctx);
                      ref.invalidate(devicesProvider);
                      ref.invalidate(reminderDevicesProvider);
                    },
                    failure: (f) {
                      if (ctx.mounted) Navigator.pop(ctx);
                      if (context.mounted) {
                        ScaffoldMessenger.of(
                          context,
                        ).showSnackBar(SnackBar(content: Text(f.message)));
                      }
                    },
                  );
                },
                child: const Text('Đăng ký'),
              ),
            ],
          );
        },
      ),
    );
  }

  void _showEditDeviceDialog(
    BuildContext context,
    WidgetRef ref,
    DeviceEntity device,
  ) {
    final hwCtrl = TextEditingController(text: device.hardwareId);
    final nameCtrl = TextEditingController(text: device.deviceName);
    final typeCtrl = TextEditingController(text: device.deviceType ?? '');
    var status = device.status;

    showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialogState) => AlertDialog(
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(24),
          ),
          title: const Text('Chỉnh sửa thiết bị'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: hwCtrl,
                  decoration: const InputDecoration(labelText: 'Hardware ID'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Tên thiết bị'),
                ),
                const SizedBox(height: 10),
                TextField(
                  controller: typeCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Model / loại phần cứng',
                  ),
                ),
                const SizedBox(height: 10),
                InputDecorator(
                  decoration: const InputDecoration(
                    labelText: 'Phân loại thiết bị',
                  ),
                  child: Text(
                    device.deviceCategory == 'REMINDER'
                        ? 'Nhắc thuốc'
                        : 'WiFi CSI',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  initialValue: status,
                  decoration: const InputDecoration(labelText: 'Trạng thái'),
                  items: const [
                    DropdownMenuItem(
                      value: 'ACTIVE',
                      child: Text('Đang hoạt động'),
                    ),
                    DropdownMenuItem(
                      value: 'INACTIVE',
                      child: Text('Ngừng hoạt động'),
                    ),
                  ],
                  onChanged: (value) {
                    if (value != null) {
                      setDialogState(() => status = value);
                    }
                  },
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(ctx),
              child: const Text('Huỷ'),
            ),
            ElevatedButton(
              onPressed: () async {
                if (hwCtrl.text.trim().isEmpty ||
                    nameCtrl.text.trim().isEmpty) {
                  return;
                }
                final result = await ref
                    .read(deviceRepositoryProvider)
                    .updateDevice(
                      id: device.id,
                      hardwareId: hwCtrl.text.trim(),
                      deviceName: nameCtrl.text.trim(),
                      deviceType: typeCtrl.text.trim(),
                      status: status,
                    );
                if (!ctx.mounted) return;
                result.when(
                  success: (_) {
                    Navigator.pop(ctx);
                    ref.invalidate(devicesProvider);
                    ref.invalidate(reminderDevicesProvider);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(content: Text('Đã cập nhật thiết bị')),
                      );
                    }
                  },
                  failure: (failure) {
                    ScaffoldMessenger.of(
                      ctx,
                    ).showSnackBar(SnackBar(content: Text(failure.message)));
                  },
                );
              },
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
  }

  Future<bool> _confirmDeleteDevice(
    BuildContext context,
    DeviceEntity device,
  ) async {
    return await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
            title: const Text('Xoá thiết bị?'),
            content: Text(
              'Bạn có chắc muốn xoá "${device.deviceName}"? Lịch sử gán phòng của thiết bị cũng sẽ bị xoá.',
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Huỷ'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text(
                  'Xoá thiết bị',
                  style: TextStyle(color: AppColors.dangerRed),
                ),
              ),
            ],
          ),
        ) ??
        false;
  }

  void _showAssignRoomSheet(
    BuildContext context,
    WidgetRef ref,
    DeviceEntity device,
  ) {
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Consumer(
        builder: (ctx, sheetRef, _) {
          final care = sheetRef.watch(careProvider);
          final rooms = care.rooms;
          final elderly = care.selectedElderly;

          return Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      'Gán thiết bị vào phòng',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    if (elderly != null)
                      TextButton.icon(
                        onPressed: () =>
                            _showQuickCreateRoomDialog(context, sheetRef),
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Tạo phòng'),
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                if (elderly == null)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Chưa có hồ sơ người thân để tạo phòng.'),
                        const SizedBox(height: 10),
                        NavyCtaButton(
                          label: 'Tạo hồ sơ người thân',
                          onPressed: () {
                            Navigator.pop(ctx);
                            Navigator.of(context).push(
                              MaterialPageRoute(
                                builder: (_) => const ElderlyFormPage(),
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  )
                else if (rooms.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Chưa có phòng nào. Tạo phòng ngay để gán thiết bị.',
                        ),
                        const SizedBox(height: 10),
                        NavyCtaButton(
                          label: 'Tạo nhà & phòng mới',
                          onPressed: () =>
                              _showQuickCreateRoomDialog(context, sheetRef),
                        ),
                      ],
                    ),
                  )
                else
                  ...rooms.map((room) {
                    final isCurrent = device.currentRoomId == room.id;
                    return ListTile(
                      leading: Icon(
                        Icons.meeting_room_rounded,
                        color: isCurrent
                            ? AppColors.safeGreen
                            : AppColors.primaryBlue,
                      ),
                      title: Text(room.name),
                      trailing: isCurrent
                          ? const Icon(
                              Icons.check_circle_rounded,
                              color: AppColors.safeGreen,
                            )
                          : null,
                      onTap: isCurrent
                          ? () => Navigator.pop(ctx)
                          : () async {
                              final res = await ref
                                  .read(deviceRepositoryProvider)
                                  .assignToRoom(
                                    deviceId: device.id,
                                    roomId: room.id,
                                  );
                              if (ctx.mounted) Navigator.pop(ctx);
                              ref.invalidate(devicesProvider);
                              if (context.mounted) {
                                res.when(
                                  success: (_) => ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                        SnackBar(
                                          content: Text(
                                            'Đã gán vào ${room.name}',
                                          ),
                                        ),
                                      ),
                                  failure: (f) => ScaffoldMessenger.of(context)
                                      .showSnackBar(
                                        SnackBar(content: Text(f.message)),
                                      ),
                                );
                              }
                            },
                    );
                  }),
              ],
            ),
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asyncDevices = ref.watch(devicesProvider);
    final rooms = ref.watch(careProvider).rooms;

    String roomLabel(String? roomId) {
      if (roomId == null) return 'Chưa gán phòng';
      final match = rooms.where((r) => r.id == roomId).firstOrNull;
      return match != null ? 'Phòng: ${match.name}' : 'Đã gán phòng';
    }

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
              child: Row(
                children: [
                  const CircleBackButton(),
                  const Expanded(
                    child: Text(
                      'Thiết bị WiFi CSI',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  IconButton.filled(
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.navyCta,
                    ),
                    onPressed: () => _showCreateDeviceDialog(context, ref),
                    icon: const Icon(Icons.add_rounded),
                  ),
                ],
              ),
            ),
            Expanded(
              child: asyncDevices.when(
                loading: () => const LoadingView(),
                error: (e, _) => Padding(
                  padding: const EdgeInsets.all(20),
                  child: ErrorRetryView(
                    message: e.toString(),
                    onRetry: () => ref.invalidate(devicesProvider),
                  ),
                ),
                data: (devices) {
                  if (devices.isEmpty) {
                    return Padding(
                      padding: const EdgeInsets.all(20),
                      child: EmptyStateView(
                        icon: Icons.router_rounded,
                        title: 'Chưa có thiết bị',
                        subtitle:
                            'Đăng ký thiết bị WiFi CSI hoặc reminder và gán vào phòng của người thân.',
                        action: NavyCtaButton(
                          label: 'Thêm thiết bị',
                          onPressed: () =>
                              _showCreateDeviceDialog(context, ref),
                        ),
                      ),
                    );
                  }
                  return RefreshIndicator(
                    onRefresh: () async => ref.invalidate(devicesProvider),
                    child: ListView.separated(
                      padding: const EdgeInsets.all(20),
                      itemCount: devices.length,
                      separatorBuilder: (_, _) => const SizedBox(height: 12),
                      itemBuilder: (context, idx) {
                        final d = devices[idx];
                        return FokuCard(
                          child: Row(
                            children: [
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AppColors.surfaceSoft,
                                  borderRadius: BorderRadius.circular(14),
                                ),
                                child: const Icon(
                                  Icons.router_rounded,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      d.deviceName,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 15,
                                      ),
                                    ),
                                    Text(
                                      '${d.hardwareId} • ${d.status}',
                                      style: const TextStyle(
                                        fontSize: 12.5,
                                        color: AppColors.textSecondary,
                                      ),
                                    ),
                                    const SizedBox(height: 2),
                                    Text(
                                      roomLabel(d.currentRoomId),
                                      style: TextStyle(
                                        fontSize: 12,
                                        fontWeight: FontWeight.w600,
                                        color: d.currentRoomId != null
                                            ? AppColors.safeGreen
                                            : AppColors.warnAmber,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              PopupMenuButton<String>(
                                icon: const Icon(Icons.more_vert_rounded),
                                onSelected: (action) async {
                                  final repo = ref.read(
                                    deviceRepositoryProvider,
                                  );
                                  if (action == 'assign') {
                                    _showAssignRoomSheet(context, ref, d);
                                  } else if (action == 'edit') {
                                    _showEditDeviceDialog(context, ref, d);
                                  } else if (action == 'unassign') {
                                    final res = await repo.unassignFromRoom(
                                      d.id,
                                    );
                                    ref.invalidate(devicesProvider);
                                    if (context.mounted) {
                                      res.when(
                                        success: (_) =>
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Đã gỡ thiết bị khỏi phòng',
                                                ),
                                              ),
                                            ),
                                        failure: (f) =>
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(f.message),
                                              ),
                                            ),
                                      );
                                    }
                                  } else if (action == 'provision') {
                                    final res = await repo.provisionThingsBoard(
                                      d.id,
                                    );
                                    ref.invalidate(devicesProvider);
                                    if (context.mounted) {
                                      res.when(
                                        success: (msg) =>
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(content: Text(msg)),
                                            ),
                                        failure: (f) =>
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(f.message),
                                              ),
                                            ),
                                      );
                                    }
                                  } else if (action == 'delete') {
                                    final confirmed =
                                        await _confirmDeleteDevice(context, d);
                                    if (!confirmed) return;
                                    final res = await repo.deleteDevice(d.id);
                                    ref.invalidate(devicesProvider);
                                    if (context.mounted) {
                                      res.when(
                                        success: (_) =>
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              const SnackBar(
                                                content: Text(
                                                  'Đã xoá thiết bị',
                                                ),
                                              ),
                                            ),
                                        failure: (f) =>
                                            ScaffoldMessenger.of(
                                              context,
                                            ).showSnackBar(
                                              SnackBar(
                                                content: Text(f.message),
                                              ),
                                            ),
                                      );
                                    }
                                  }
                                },
                                itemBuilder: (ctx) => [
                                  const PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Chỉnh sửa thiết bị'),
                                  ),
                                  const PopupMenuItem(
                                    value: 'assign',
                                    child: Text('Gán / Đổi phòng'),
                                  ),
                                  if (d.currentRoomId != null)
                                    const PopupMenuItem(
                                      value: 'unassign',
                                      child: Text('Gỡ khỏi phòng'),
                                    ),
                                  if (d.thingsboardDeviceId == null)
                                    const PopupMenuItem(
                                      value: 'provision',
                                      child: Text('Đồng bộ ThingsBoard'),
                                    ),
                                  const PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      'Xoá thiết bị',
                                      style: TextStyle(
                                        color: AppColors.dangerRed,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        );
                      },
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
