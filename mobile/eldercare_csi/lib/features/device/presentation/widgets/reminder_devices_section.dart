import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../medication/presentation/providers/medication_provider.dart';
import '../../domain/entities/device_entity.dart';
import '../providers/device_provider.dart';

class ReminderDevicesSection extends ConsumerWidget {
  const ReminderDevicesSection({super.key, required this.elderlyId});

  final String elderlyId;

  Future<void> _createDevice(BuildContext context, WidgetRef ref) async {
    var hardwareId = '';
    var deviceName = '';
    var deviceType = 'ESP32_REMINDER';
    var thingsBoardDeviceId = '';
    final rooms = ref.read(careProvider).rooms;
    String? selectedRoomId = rooms.isEmpty ? null : rooms.first.id;

    final created = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Thêm thiết bị nhắc thuốc'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  onChanged: (value) => hardwareId = value,
                  decoration: const InputDecoration(labelText: 'Hardware ID'),
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (value) => deviceName = value,
                  decoration: const InputDecoration(labelText: 'Tên thiết bị'),
                ),
                const SizedBox(height: 10),
                TextFormField(
                  initialValue: deviceType,
                  onChanged: (value) => deviceType = value,
                  decoration: const InputDecoration(
                    labelText: 'Model / loại phần cứng',
                  ),
                ),
                const SizedBox(height: 10),
                TextField(
                  onChanged: (value) => thingsBoardDeviceId = value,
                  decoration: const InputDecoration(
                    labelText: 'ThingsBoard Device ID (tùy chọn)',
                  ),
                ),
                if (rooms.isNotEmpty) ...[
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    initialValue: selectedRoomId ?? '',
                    decoration: const InputDecoration(labelText: 'Gán phòng'),
                    items: [
                      const DropdownMenuItem(
                        value: '',
                        child: Text('Chưa gán phòng'),
                      ),
                      ...rooms.map(
                        (room) => DropdownMenuItem<String>(
                          value: room.id,
                          child: Text(room.name),
                        ),
                      ),
                    ],
                    onChanged: (value) => setDialogState(
                      () => selectedRoomId = value?.isEmpty == true
                          ? null
                          : value,
                    ),
                  ),
                ] else
                  const Padding(
                    padding: EdgeInsets.only(top: 10),
                    child: Text(
                      'Chưa có phòng. Có thể gán thiết bị vào phòng sau khi tạo.',
                    ),
                  ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () async {
                final normalizedHardwareId = hardwareId.trim();
                final normalizedDeviceName = deviceName.trim();
                final normalizedThingsBoardDeviceId = thingsBoardDeviceId
                    .trim();
                if (normalizedHardwareId.isEmpty ||
                    normalizedDeviceName.isEmpty) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text('Nhập Hardware ID và tên thiết bị.'),
                    ),
                  );
                  return;
                }
                if (normalizedThingsBoardDeviceId.isNotEmpty &&
                    !RegExp(
                      r'^[0-9a-fA-F]{8}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{4}-[0-9a-fA-F]{12}$',
                    ).hasMatch(normalizedThingsBoardDeviceId)) {
                  ScaffoldMessenger.of(dialogContext).showSnackBar(
                    const SnackBar(
                      content: Text(
                        'ThingsBoard Device ID phải là UUID hợp lệ.',
                      ),
                    ),
                  );
                  return;
                }

                try {
                  final result = await ref
                      .read(deviceRepositoryProvider)
                      .createDevice(
                        hardwareId: normalizedHardwareId,
                        deviceName: normalizedDeviceName,
                        deviceType: deviceType.trim(),
                        deviceCategory: 'REMINDER',
                        thingsboardDeviceId:
                            normalizedThingsBoardDeviceId.isEmpty
                            ? null
                            : normalizedThingsBoardDeviceId,
                      );
                  await result.when(
                    success: (device) async {
                      var assigned = false;
                      if (selectedRoomId != null) {
                        final assignment = await ref
                            .read(deviceRepositoryProvider)
                            .assignToRoom(
                              deviceId: device.id,
                              roomId: selectedRoomId!,
                            );
                        assignment.when(
                          success: (_) {
                            assigned = true;
                          },
                          failure: (failure) {
                            if (dialogContext.mounted) {
                              ScaffoldMessenger.of(dialogContext).showSnackBar(
                                SnackBar(content: Text(failure.message)),
                              );
                            }
                          },
                        );
                      }
                      ref.invalidate(reminderDevicesProvider);
                      if (assigned) {
                        final syncError = await ref
                            .read(medicationProvider.notifier)
                            .syncSchedulesForElderly(elderlyId);
                        if (syncError != null && dialogContext.mounted) {
                          ScaffoldMessenger.of(dialogContext).showSnackBar(
                            SnackBar(
                              content: Text(
                                'Đã tạo thiết bị nhưng không đồng bộ được lịch: $syncError',
                              ),
                            ),
                          );
                        }
                      }
                      if (dialogContext.mounted) {
                        Navigator.pop(dialogContext, true);
                      }
                    },
                    failure: (failure) {
                      if (dialogContext.mounted) {
                        ScaffoldMessenger.of(dialogContext).showSnackBar(
                          SnackBar(content: Text(failure.message)),
                        );
                      }
                    },
                  );
                } catch (error) {
                  if (dialogContext.mounted) {
                    ScaffoldMessenger.of(dialogContext).showSnackBar(
                      SnackBar(
                        content: Text('Không thể đăng ký thiết bị: $error'),
                      ),
                    );
                  }
                }
              },
              child: const Text('Đăng ký'),
            ),
          ],
        ),
      ),
    );
    if (created == true && context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Đã thêm thiết bị nhắc thuốc')),
      );
    }
  }

  Future<void> _changeRoom(
    BuildContext context,
    WidgetRef ref,
    DeviceEntity device,
  ) async {
    final rooms = ref.read(careProvider).rooms;
    String? selectedRoomId = device.currentRoomId;
    final selection = await showDialog<_RoomSelection>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: const Text('Gán thiết bị vào phòng'),
          content: DropdownButtonFormField<String>(
            initialValue: selectedRoomId ?? '',
            items: [
              const DropdownMenuItem(value: '', child: Text('Chưa gán phòng')),
              ...rooms.map(
                (room) => DropdownMenuItem<String>(
                  value: room.id,
                  child: Text(room.name),
                ),
              ),
            ],
            onChanged: (value) => setDialogState(
              () => selectedRoomId = value?.isEmpty == true ? null : value,
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Hủy'),
            ),
            FilledButton(
              onPressed: () =>
                  Navigator.pop(dialogContext, _RoomSelection(selectedRoomId)),
              child: const Text('Lưu'),
            ),
          ],
        ),
      ),
    );
    if (selection == null) return;
    if (selection.roomId == device.currentRoomId) return;

    final repository = ref.read(deviceRepositoryProvider);
    final result = selection.roomId == null
        ? device.currentRoomId == null
              ? null
              : await repository.unassignFromRoom(device.id)
        : await repository.assignToRoom(
            deviceId: device.id,
            roomId: selection.roomId!,
          );
    if (result == null) return;
    var changed = false;
    result.when(
      success: (_) {
        changed = true;
        ref.invalidate(reminderDevicesProvider);
      },
      failure: (failure) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(failure.message)));
        }
      },
    );
    if (changed) {
      final syncError = await ref
          .read(medicationProvider.notifier)
          .syncSchedulesForElderly(elderlyId);
      if (syncError != null && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Không đồng bộ được lịch thuốc: $syncError')),
        );
      }
    }
  }

  Future<void> _deleteDevice(
    BuildContext context,
    WidgetRef ref,
    DeviceEntity device,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: const Text('Xóa thiết bị nhắc thuốc?'),
        content: Text('Xóa "${device.deviceName}" khỏi tài khoản này?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, false),
            child: const Text('Hủy'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.pop(dialogContext, true),
            child: const Text('Xóa'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final result = await ref
        .read(deviceRepositoryProvider)
        .deleteDevice(device.id);
    result.when(
      success: (_) {
        ref.invalidate(reminderDevicesProvider);
      },
      failure: (failure) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(failure.message)));
        }
      },
    );
  }

  Future<void> _provisionDevice(
    BuildContext context,
    WidgetRef ref,
    DeviceEntity device,
  ) async {
    final result = await ref
        .read(deviceRepositoryProvider)
        .provisionThingsBoard(device.id);
    await result.when(
      success: (message) async {
        ref.invalidate(reminderDevicesProvider);
        final syncError = await ref
            .read(medicationProvider.notifier)
            .syncSchedulesForElderly(elderlyId);
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                syncError == null
                    ? '$message. Đã gửi lại lịch thuốc cho thiết bị.'
                    : '$message, nhưng không đồng bộ được lịch: $syncError',
              ),
            ),
          );
        }
      },
      failure: (failure) {
        if (context.mounted) {
          ScaffoldMessenger.of(
            context,
          ).showSnackBar(SnackBar(content: Text(failure.message)));
        }
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final devices = ref.watch(reminderDevicesProvider);
    final rooms = ref.watch(careProvider).rooms;
    final roomNames = {for (final room in rooms) room.id: room.name};

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            Expanded(
              child: Text(
                'Thiết bị nhắc thuốc',
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            IconButton.filledTonal(
              tooltip: 'Làm mới trạng thái thiết bị',
              onPressed: () {
                ref.invalidate(reminderDevicesProvider);
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
            IconButton.filledTonal(
              tooltip: 'Thêm thiết bị nhắc thuốc',
              onPressed: () => _createDevice(context, ref),
              icon: const Icon(Icons.add_rounded),
            ),
          ],
        ),
        const SizedBox(height: 8),
        devices.when(
          loading: () => const LinearProgressIndicator(),
          error: (error, _) => TextButton.icon(
            onPressed: () => ref.invalidate(reminderDevicesProvider),
            icon: const Icon(Icons.refresh_rounded),
            label: Text('Không tải được thiết bị: $error'),
          ),
          data: (items) => items.isEmpty
              ? const Text(
                  'Chưa có thiết bị nhắc thuốc. Thêm thiết bị và gán vào phòng để nhận lịch.',
                  style: TextStyle(color: AppColors.textSecondary),
                )
              : Column(
                  children: items.map((device) {
                    final roomName = roomNames[device.currentRoomId];
                    final statusLabel = switch (device.onlineStatus) {
                      'ONLINE' => 'Online',
                      'OFFLINE' => 'Offline',
                      _ => 'Chưa có trạng thái',
                    };
                    final statusColor = switch (device.onlineStatus) {
                      'ONLINE' => AppColors.safeGreen,
                      'OFFLINE' => AppColors.warnAmber,
                      _ => AppColors.textSecondary,
                    };
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: FokuCard(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 12,
                          vertical: 8,
                        ),
                        child: Row(
                          children: [
                            const Icon(
                              Icons.notifications_active_outlined,
                              color: AppColors.primaryBlue,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    device.deviceName,
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w700,
                                    ),
                                  ),
                                  Row(
                                    children: [
                                      Flexible(
                                        child: Text(
                                          roomName ?? 'Chưa gán phòng',
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                          style: const TextStyle(
                                            color: AppColors.textSecondary,
                                            fontSize: 12,
                                          ),
                                        ),
                                      ),
                                      const SizedBox(width: 8),
                                      Container(
                                        width: 7,
                                        height: 7,
                                        decoration: BoxDecoration(
                                          color: statusColor,
                                          shape: BoxShape.circle,
                                        ),
                                      ),
                                      const SizedBox(width: 4),
                                      Text(
                                        statusLabel,
                                        style: TextStyle(
                                          color: statusColor,
                                          fontSize: 12,
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                    ],
                                  ),
                                ],
                              ),
                            ),
                            IconButton(
                              tooltip: 'Chọn phòng',
                              onPressed: () =>
                                  _changeRoom(context, ref, device),
                              icon: const Icon(Icons.meeting_room_outlined),
                            ),
                            PopupMenuButton<String>(
                              onSelected: (action) {
                                if (action == 'delete') {
                                  _deleteDevice(context, ref, device);
                                } else if (action == 'provision') {
                                  _provisionDevice(context, ref, device);
                                }
                              },
                              itemBuilder: (_) => [
                                if (device.thingsboardDeviceId == null)
                                  const PopupMenuItem(
                                    value: 'provision',
                                    child: Text('Đồng bộ ThingsBoard'),
                                  ),
                                const PopupMenuItem(
                                  value: 'delete',
                                  child: Text('Xóa thiết bị'),
                                ),
                              ],
                            ),
                          ],
                        ),
                      ),
                    );
                  }).toList(),
                ),
        ),
      ],
    );
  }
}

class _RoomSelection {
  const _RoomSelection(this.roomId);

  final String? roomId;
}
