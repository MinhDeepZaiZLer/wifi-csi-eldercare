import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../device/presentation/providers/device_provider.dart';
import '../../../monitoring/presentation/providers/monitoring_provider.dart';
import '../providers/event_provider.dart';
import 'fall_event_detail_page.dart';

class MonitorPage extends ConsumerStatefulWidget {
  const MonitorPage({super.key});

  @override
  ConsumerState<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends ConsumerState<MonitorPage> {
  static const _filters = <({String? value, String label, IconData icon})>[
    (value: null, label: 'Tất cả', icon: Icons.grid_view_rounded),
    (
      value: 'NORMAL',
      label: 'Bình thường',
      icon: Icons.check_circle_outline_rounded,
    ),
    (value: 'WALKING', label: 'Đi bộ', icon: Icons.directions_walk_rounded),
    (value: 'SITTING', label: 'Ngồi', icon: Icons.chair_rounded),
    (value: 'STANDING', label: 'Đứng', icon: Icons.accessibility_new_rounded),
    (value: 'LYING', label: 'Nằm', icon: Icons.bed_rounded),
    (value: 'FALL', label: 'Té ngã', icon: Icons.warning_amber_rounded),
  ];

  Future<void> _refresh() async {
    final elderly = ref.read(careProvider).selectedElderly;
    if (elderly == null) return;
    final filter = ref.read(monitoringProvider).selectedActivityFilter;
    await Future.wait([
      ref
          .read(monitoringProvider.notifier)
          .load(elderly.id, activityFilter: filter),
      ref.read(eventProvider.notifier).load(elderly.id),
    ]);
  }

  String _activityLabel(String act) {
    return switch (act) {
      'NORMAL' => 'Bình thường',
      'WALKING' => 'Đang đi bộ',
      'SITTING' => 'Đang ngồi',
      'STANDING' => 'Đang đứng',
      'LYING' => 'Đang nằm nghỉ',
      'FALL' => 'Phát hiện té ngã!',
      _ => act,
    };
  }

  @override
  Widget build(BuildContext context) {
    final care = ref.watch(careProvider);
    final elderly = care.selectedElderly;
    final monState = ref.watch(monitoringProvider);
    final evtState = ref.watch(eventProvider);
    final deviceNames = ref
        .watch(devicesProvider)
        .maybeWhen(
          data: (devices) => <String, String>{
            for (final device in devices) device.id: device.deviceName,
          },
          orElse: () => const <String, String>{},
        );

    if (care.isLoading && care.elderlyList.isEmpty) {
      return const SafeArea(
        child: LoadingView(message: 'Đang tải hồ sơ người thân...'),
      );
    }

    if (care.error != null && care.elderlyList.isEmpty) {
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: ErrorRetryView(
            message: care.error!,
            onRetry: () =>
                ref.read(careProvider.notifier).loadElderlyProfiles(),
          ),
        ),
      );
    }

    if (elderly == null) {
      return const SafeArea(
        child: Padding(
          padding: EdgeInsets.all(20),
          child: EmptyStateView(
            icon: Icons.sensors_rounded,
            title: 'Chưa có hồ sơ người thân',
            subtitle:
                'Tài khoản caregiver không thay thế hồ sơ người cao tuổi. Tạo hồ sơ để bắt đầu giám sát.',
            action: _CreateElderlyProfileButton(),
          ),
        ),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Giám sát WiFi CSI',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      elderly.fullName,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                IconButton.filledTonal(
                  style: IconButton.styleFrom(
                    backgroundColor: AppColors.dangerRedSoft,
                    foregroundColor: AppColors.dangerRed,
                  ),
                  onPressed: () async {
                    final err = await ref
                        .read(eventProvider.notifier)
                        .triggerSos(elderly.id);
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(err ?? 'Đã gửi tín hiệu SOS khẩn cấp!'),
                        ),
                      );
                    }
                  },
                  icon: const Icon(Icons.sos_rounded),
                  tooltip: 'Gửi SOS',
                ),
              ],
            ),
            const SizedBox(height: 16),

            if (monState.error != null) ...[
              ErrorRetryView(message: monState.error!, onRetry: _refresh),
              const SizedBox(height: 12),
            ],
            if (evtState.error != null) ...[
              ErrorRetryView(message: evtState.error!, onRetry: _refresh),
              const SizedBox(height: 12),
            ],

            Text(
              'Trạng thái thiết bị trong phòng',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (monState.deviceStates.isEmpty)
              const FokuCard(
                child: Text(
                  'Chưa có thiết bị được gán vào phòng của hồ sơ này.',
                  style: TextStyle(color: AppColors.textSecondary),
                ),
              )
            else
              ...monState.deviceStates.map((deviceState) {
                final isOnline = deviceState.onlineStatus == 'ONLINE';
                final statusText = switch (deviceState.onlineStatus) {
                  'ONLINE' => 'Online',
                  'OFFLINE' => 'Offline',
                  _ => 'Chưa xác định',
                };
                final shortId = deviceState.deviceId.length <= 8
                    ? deviceState.deviceId
                    : deviceState.deviceId.substring(0, 8);
                final deviceName =
                    deviceNames[deviceState.deviceId] ?? 'Thiết bị $shortId';
                final activity = deviceState.activity == null
                    ? 'Chưa có dữ liệu hoạt động'
                    : _activityLabel(deviceState.activity!);
                final lastSeen = deviceState.lastSeenAt == null
                    ? null
                    : DateFormat(
                        'dd/MM HH:mm:ss',
                      ).format(deviceState.lastSeenAt!.toLocal());
                return Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: FokuCard(
                    child: Row(
                      children: [
                        Icon(
                          Icons.sensors_rounded,
                          color: isOnline
                              ? AppColors.safeGreen
                              : AppColors.warnAmber,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                deviceName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                activity,
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 13,
                                ),
                              ),
                              if (lastSeen != null)
                                Text(
                                  'Cập nhật $lastSeen',
                                  style: const TextStyle(
                                    color: AppColors.textMuted,
                                    fontSize: 11,
                                  ),
                                ),
                            ],
                          ),
                        ),
                        Text(
                          statusText,
                          style: TextStyle(
                            color: isOnline
                                ? AppColors.safeGreen
                                : AppColors.warnAmber,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
            const SizedBox(height: 16),

            // Fall & SOS Alerts section
            if (evtState.fallEvents.isNotEmpty ||
                evtState.sosEvents.isNotEmpty) ...[
              Text(
                'Cảnh báo & Sự cố',
                style: Theme.of(context).textTheme.titleLarge,
              ),
              const SizedBox(height: 10),
              ...evtState.sosEvents.take(3).map((sos) {
                final timeStr = sos.triggeredAt != null
                    ? DateFormat(
                        'dd/MM HH:mm',
                      ).format(sos.triggeredAt!.toLocal())
                    : '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FokuCard(
                    color: sos.isPending
                        ? AppColors.dangerRedSoft
                        : AppColors.surface,
                    child: Row(
                      children: [
                        Icon(
                          Icons.sos_rounded,
                          color: sos.isPending
                              ? AppColors.dangerRed
                              : AppColors.safeGreen,
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'SOS • ${sos.status}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              Text(
                                timeStr,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (sos.isPending)
                          TextButton(
                            onPressed: () => ref
                                .read(eventProvider.notifier)
                                .resolveSos(sos.id, elderly.id),
                            child: const Text('Đã xử lý'),
                          ),
                      ],
                    ),
                  ),
                );
              }),
              ...evtState.fallEvents.take(5).map((fall) {
                final timeStr = fall.detectedAt != null
                    ? DateFormat(
                        'dd/MM HH:mm:ss',
                      ).format(fall.detectedAt!.toLocal())
                    : '';
                final urgent = fall.isPending || fall.isConfirmed;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FokuCard(
                    color: urgent ? AppColors.dangerRedSoft : AppColors.surface,
                    onTap: () {
                      Navigator.of(context).push(
                        MaterialPageRoute(
                          builder: (_) => FallEventDetailPage(
                            eventId: fall.id,
                            elderlyId: elderly.id,
                          ),
                        ),
                      );
                    },
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: urgent
                                ? AppColors.dangerRed
                                : AppColors.surfaceSoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            Icons.personal_injury_rounded,
                            size: 20,
                            color: urgent
                                ? Colors.white
                                : AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                'Té ngã • ${fall.status}',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 14.5,
                                ),
                              ),
                              Text(
                                timeStr,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const Icon(
                          Icons.chevron_right_rounded,
                          color: AppColors.textMuted,
                        ),
                      ],
                    ),
                  ),
                );
              }),
              const SizedBox(height: 10),
            ],

            // Activity Filter Chips (Foku-style pill chips)
            Text(
              'Lịch sử hoạt động CSI',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _filters.map((f) {
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FokuChip(
                      label: f.label,
                      icon: f.icon,
                      selected: monState.selectedActivityFilter == f.value,
                      onTap: () {
                        ref
                            .read(monitoringProvider.notifier)
                            .load(elderly.id, activityFilter: f.value);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 14),

            if (monState.isLoading && monState.activities.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 32),
                child: LoadingView(),
              )
            else if (monState.activities.isEmpty && monState.error == null)
              const EmptyStateView(
                icon: Icons.timeline_rounded,
                title: 'Chưa có dữ liệu hoạt động',
                subtitle:
                    'Khi cảm biến WiFi CSI gửi dữ liệu qua ThingsBoard, hoạt động sẽ hiển thị tại đây.',
              )
            else if (monState.activities.isNotEmpty)
              ...monState.activities.map((act) {
                final isFall = act.activity == 'FALL';
                final timeStr = act.occurredAt != null
                    ? DateFormat(
                        'dd/MM HH:mm:ss',
                      ).format(act.occurredAt!.toLocal())
                    : '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FokuCard(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 14,
                    ),
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: isFall
                                ? AppColors.dangerRedSoft
                                : AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            isFall
                                ? Icons.warning_amber_rounded
                                : Icons.sensors_rounded,
                            color: isFall
                                ? AppColors.dangerRed
                                : AppColors.primaryBlue,
                            size: 20,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _activityLabel(act.activity),
                                style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: isFall
                                      ? AppColors.dangerRed
                                      : AppColors.textPrimary,
                                ),
                              ),
                              const SizedBox(height: 2),
                              Text(
                                timeStr,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textMuted,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}

class _CreateElderlyProfileButton extends ConsumerWidget {
  const _CreateElderlyProfileButton();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return FilledButton.icon(
      onPressed: () => Navigator.of(
        context,
      ).push(MaterialPageRoute(builder: (_) => const ElderlyFormPage())),
      icon: const Icon(Icons.person_add_alt_1_rounded),
      label: const Text('Tạo hồ sơ người thân'),
    );
  }
}
