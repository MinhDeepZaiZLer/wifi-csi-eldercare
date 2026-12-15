import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/providers/core_providers.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../device/presentation/pages/devices_page.dart';
import '../../../device/presentation/providers/device_provider.dart';
import '../../domain/entities/care_entities.dart';
import '../providers/care_provider.dart';
import 'elderly_form_page.dart';

class CareHubPage extends ConsumerWidget {
  const CareHubPage({super.key});

  void _showCreateHomeDialog(
    BuildContext context,
    WidgetRef ref,
    String elderlyId,
  ) {
    final nameCtrl = TextEditingController(text: 'Nhà riêng');
    final addrCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Tạo ngôi nhà'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên nhà'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: addrCtrl,
              decoration: const InputDecoration(
                labelText: 'Địa chỉ (tuỳ chọn)',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(90, 42),
              backgroundColor: AppColors.primaryBlue,
            ),
            onPressed: () async {
              final err = await ref
                  .read(careProvider.notifier)
                  .createHome(
                    elderlyId: elderlyId,
                    name: nameCtrl.text.trim(),
                    address: addrCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              if (err != null && context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(err)));
              }
            },
            child: const Text('Tạo'),
          ),
        ],
      ),
    );
  }

  void _showCreateRoomDialog(
    BuildContext context,
    WidgetRef ref,
    String homeId,
  ) {
    final nameCtrl = TextEditingController();
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Thêm phòng'),
        content: TextField(
          controller: nameCtrl,
          decoration: const InputDecoration(
            labelText: 'Tên phòng',
            hintText: 'VD: Phòng ngủ tầng 1',
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(90, 42),
              backgroundColor: AppColors.primaryBlue,
            ),
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final err = await ref
                  .read(careProvider.notifier)
                  .createRoom(homeId: homeId, name: nameCtrl.text.trim());
              if (ctx.mounted) Navigator.pop(ctx);
              if (err != null && context.mounted) {
                ScaffoldMessenger.of(
                  context,
                ).showSnackBar(SnackBar(content: Text(err)));
              }
            },
            child: const Text('Thêm'),
          ),
        ],
      ),
    );
  }

  void _showEditRoomDialog(
    BuildContext context,
    WidgetRef ref,
    RoomEntity room,
  ) {
    final nameCtrl = TextEditingController(text: room.name);
    final descriptionCtrl = TextEditingController(text: room.description ?? '');
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Chỉnh sửa phòng'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: nameCtrl,
              decoration: const InputDecoration(labelText: 'Tên phòng'),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: descriptionCtrl,
              decoration: const InputDecoration(labelText: 'Mô tả (tuỳ chọn)'),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (nameCtrl.text.trim().isEmpty) return;
              final error = await ref
                  .read(careProvider.notifier)
                  .updateRoom(
                    id: room.id,
                    name: nameCtrl.text.trim(),
                    description: descriptionCtrl.text.trim(),
                  );
              if (ctx.mounted) Navigator.pop(ctx);
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text(error ?? 'Đã cập nhật phòng')),
                );
              }
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  Future<void> _confirmDeleteRoom(
    BuildContext context,
    WidgetRef ref,
    RoomEntity room,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá phòng?'),
        content: Text('Bạn có chắc muốn xoá phòng "${room.name}" không?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Xoá',
              style: TextStyle(color: AppColors.dangerRed),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final devicesResult = await ref
        .read(deviceRepositoryProvider)
        .getRoomDevices(room.id);
    final assignedDevices = devicesResult.when(
      success: (devices) => devices,
      failure: (_) => null,
    );
    if (!context.mounted) return;
    if (assignedDevices == null) {
      final error = devicesResult.when(
        success: (_) => '',
        failure: (failure) => failure.message,
      );
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Không thể kiểm tra thiết bị trong phòng: $error'),
        ),
      );
      return;
    }
    if (assignedDevices.isNotEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Gỡ thiết bị khỏi phòng trước khi xoá phòng.'),
        ),
      );
      return;
    }

    final error = await ref.read(careProvider.notifier).deleteRoom(room.id);
    if (context.mounted) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(error ?? 'Đã xoá phòng')));
    }
  }

  Future<void> _confirmDeleteElderly(
    BuildContext context,
    WidgetRef ref,
    ElderlyEntity elderly,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Xoá hồ sơ người thân?'),
        content: Text(
          'Hồ sơ "${elderly.fullName}" sẽ bị xoá và không thể khôi phục. Một số dữ liệu lịch sử ở dịch vụ khác có thể vẫn còn.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Huỷ'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text(
              'Xoá hồ sơ',
              style: TextStyle(color: AppColors.dangerRed),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final error = await ref
        .read(careProvider.notifier)
        .deleteElderly(elderly.id);
    if (context.mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error ?? 'Đã xoá hồ sơ người thân')),
      );
    }
  }

  void _showGatewayDialog(BuildContext context, WidgetRef ref) {
    final prefs = ref.read(appPreferencesProvider);
    final ctrl = TextEditingController(text: prefs.getBaseUrl());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Cấu hình API Gateway'),
        content: TextField(
          controller: ctrl,
          decoration: const InputDecoration(labelText: 'Gateway Base URL'),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Huỷ'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              minimumSize: const Size(90, 42),
              backgroundColor: AppColors.primaryBlue,
            ),
            onPressed: () async {
              final url = ctrl.text.trim();
              if (url.isNotEmpty) {
                await prefs.setBaseUrl(url);
                ref.read(dioClientProvider).updateBaseUrl(url);
              }
              if (ctx.mounted) Navigator.pop(ctx);
            },
            child: const Text('Lưu'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(authProvider).user;
    final care = ref.watch(careProvider);
    final selected = care.selectedElderly;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => ref.read(careProvider.notifier).loadElderlyProfiles(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          children: [
            Text(
              'Hồ sơ & Cài đặt',
              style: Theme.of(context).textTheme.headlineMedium,
            ),
            const SizedBox(height: 16),

            if (care.error != null) ...[
              ErrorRetryView(
                message: care.error!,
                onRetry: () =>
                    ref.read(careProvider.notifier).loadElderlyProfiles(),
              ),
              const SizedBox(height: 14),
            ],

            // Elderly selector card
            FokuCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Người thân đang theo dõi',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                      TextButton.icon(
                        onPressed: () {
                          Navigator.of(context).push(
                            MaterialPageRoute(
                              builder: (_) => const ElderlyFormPage(),
                            ),
                          );
                        },
                        icon: const Icon(Icons.add_rounded, size: 18),
                        label: const Text('Thêm'),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  if (care.elderlyList.isEmpty)
                    const Text(
                      'Tài khoản của bạn đã đăng nhập, nhưng chưa có hồ sơ người cao tuổi liên kết. Hãy tạo hồ sơ để dữ liệu giám sát và thuốc xuất hiện ở các tab.',
                      style: TextStyle(color: AppColors.textSecondary),
                    )
                  else
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: care.elderlyList.map((elderly) {
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            FokuChip(
                              label: elderly.fullName,
                              icon: Icons.elderly_rounded,
                              selected: selected?.id == elderly.id,
                              onTap: () => ref
                                  .read(careProvider.notifier)
                                  .selectElderly(elderly),
                            ),
                            PopupMenuButton<String>(
                              tooltip: 'Tuỳ chọn hồ sơ',
                              icon: const Icon(Icons.more_vert_rounded),
                              onSelected: (action) {
                                if (action == 'edit') {
                                  Navigator.of(context).push(
                                    MaterialPageRoute(
                                      builder: (_) =>
                                          ElderlyFormPage(elderly: elderly),
                                    ),
                                  );
                                } else if (action == 'delete') {
                                  _confirmDeleteElderly(context, ref, elderly);
                                }
                              },
                              itemBuilder: (_) => const [
                                PopupMenuItem(
                                  value: 'edit',
                                  child: Text('Chỉnh sửa hồ sơ'),
                                ),
                                PopupMenuItem(
                                  value: 'delete',
                                  child: Text(
                                    'Xoá hồ sơ',
                                    style: TextStyle(
                                      color: AppColors.dangerRed,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                        );
                      }).toList(),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),

            // Home & Rooms
            if (selected != null)
              FokuCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'Nhà & Phòng (${care.rooms.length})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        if (care.home == null)
                          TextButton(
                            onPressed: () => _showCreateHomeDialog(
                              context,
                              ref,
                              selected.id,
                            ),
                            child: const Text('Tạo nhà'),
                          )
                        else
                          TextButton.icon(
                            onPressed: () => _showCreateRoomDialog(
                              context,
                              ref,
                              care.home!.id,
                            ),
                            icon: const Icon(Icons.add_rounded, size: 18),
                            label: const Text('Thêm phòng'),
                          ),
                      ],
                    ),
                    if (care.home != null) ...[
                      Text(
                        care.home!.name,
                        style: const TextStyle(
                          fontWeight: FontWeight.w600,
                          color: AppColors.primaryBlue,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    if (care.rooms.isEmpty)
                      const Text(
                        'Chưa có phòng nào. Tạo nhà và thêm phòng để gán thiết bị ESP32.',
                        style: TextStyle(color: AppColors.textSecondary),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: care.rooms.map((room) {
                          return Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Chip(
                                avatar: const Icon(
                                  Icons.meeting_room_rounded,
                                  size: 16,
                                  color: AppColors.primaryBlue,
                                ),
                                label: Text(room.name),
                                backgroundColor: AppColors.surfaceSoft,
                                side: BorderSide.none,
                              ),
                              PopupMenuButton<String>(
                                tooltip: 'Tuỳ chọn phòng',
                                icon: const Icon(Icons.more_vert_rounded),
                                onSelected: (action) {
                                  if (action == 'edit') {
                                    _showEditRoomDialog(context, ref, room);
                                  } else if (action == 'delete') {
                                    _confirmDeleteRoom(context, ref, room);
                                  }
                                },
                                itemBuilder: (_) => const [
                                  PopupMenuItem(
                                    value: 'edit',
                                    child: Text('Chỉnh sửa phòng'),
                                  ),
                                  PopupMenuItem(
                                    value: 'delete',
                                    child: Text(
                                      'Xoá phòng',
                                      style: TextStyle(
                                        color: AppColors.dangerRed,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          );
                        }).toList(),
                      ),
                  ],
                ),
              ),
            const SizedBox(height: 14),

            // Devices & Gateway Settings
            FokuCard(
              onTap: () {
                Navigator.of(
                  context,
                ).push(MaterialPageRoute(builder: (_) => const DevicesPage()));
              },
              child: const Row(
                children: [
                  Icon(Icons.router_rounded, color: AppColors.primaryBlue),
                  SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Quản lý thiết bị WiFi CSI',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          'Đăng ký ESP32 & gán vào phòng',
                          style: TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
                ],
              ),
            ),
            const SizedBox(height: 12),
            FokuCard(
              onTap: () => _showGatewayDialog(context, ref),
              child: Row(
                children: [
                  const Icon(Icons.dns_rounded, color: AppColors.primaryBlue),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'API Gateway URL',
                          style: TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 15,
                          ),
                        ),
                        Text(
                          ref.watch(appPreferencesProvider).getBaseUrl(),
                          style: const TextStyle(
                            fontSize: 12.5,
                            color: AppColors.textSecondary,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Icon(
                    Icons.edit_outlined,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),

            if (user != null)
              FokuCard(
                child: Row(
                  children: [
                    CircleAvatar(
                      backgroundColor: AppColors.pastelBlueMid,
                      child: Text(
                        user.fullName.isNotEmpty
                            ? user.fullName[0].toUpperCase()
                            : 'U',
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user.fullName,
                            style: const TextStyle(fontWeight: FontWeight.w700),
                          ),
                          Text(
                            user.email,
                            style: const TextStyle(
                              fontSize: 12.5,
                              color: AppColors.textSecondary,
                            ),
                          ),
                        ],
                      ),
                    ),
                    TextButton(
                      onPressed: () => ref.read(authProvider.notifier).logout(),
                      child: const Text(
                        'Đăng xuất',
                        style: TextStyle(color: AppColors.dangerRed),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
