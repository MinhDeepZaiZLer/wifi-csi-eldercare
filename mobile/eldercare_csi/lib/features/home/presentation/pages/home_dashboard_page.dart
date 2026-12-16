import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/care_mascot.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../event/presentation/pages/fall_event_detail_page.dart';
import '../../../event/presentation/providers/event_provider.dart';
import '../../../medication/presentation/providers/medication_provider.dart';
import '../../../monitoring/presentation/providers/monitoring_provider.dart';
import '../../../notification/presentation/pages/notifications_page.dart';
import '../../../notification/presentation/providers/notification_provider.dart';

class HomeDashboardPage extends ConsumerWidget {
  final VoidCallback onOpenMedsTab;
  final VoidCallback onOpenMonitorTab;

  const HomeDashboardPage({
    super.key,
    required this.onOpenMedsTab,
    required this.onOpenMonitorTab,
  });

  String _greeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'Chào buổi sáng';
    if (hour < 18) return 'Chào buổi chiều';
    return 'Chào buổi tối';
  }

  String _activityText(String? act) {
    return switch (act) {
      'NORMAL' => 'Bình thường',
      'WALKING' => 'Đi bộ',
      'SITTING' => 'Đang ngồi',
      'STANDING' => 'Đang đứng',
      'LYING' => 'Đang nằm',
      'FALL' => 'TÉ NGÃ!',
      null => 'Chờ CSI',
      _ => act,
    };
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final care = ref.watch(careProvider);
    final elderly = care.selectedElderly;
    final mon = ref.watch(monitoringProvider);
    final evt = ref.watch(eventProvider);
    final med = ref.watch(medicationProvider);
    final notif = ref.watch(notificationProvider);

    final dateStr = DateFormat('dd MMMM yyyy').format(DateTime.now());
    final pendingFall = evt.latestPendingFall;
    final primaryState = mon.primaryState;
    final isAlert = pendingFall != null || (primaryState?.isFall ?? false);

    final mood = isAlert
        ? MascotMood.alert
        : (primaryState?.activity == 'LYING'
              ? MascotMood.resting
              : MascotMood.happy);

    final bubbleText = isAlert
        ? 'Phát hiện cảnh báo té ngã!\nVui lòng kiểm tra ngay!'
        : (elderly == null
              ? 'Hãy thêm hồ sơ người thân\nđể bắt đầu giám sát!'
              : med.pendingCount > 0
              ? 'Có ${med.pendingCount} cữ thuốc cần xác nhận.\nMọi chỉ số vẫn ổn định!'
              : 'Mọi thứ đều an toàn!\nCảm biến WiFi CSI đang hoạt động.');

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () async {
          if (elderly != null) {
            await Future.wait([
              ref.read(monitoringProvider.notifier).load(elderly.id),
              ref.read(eventProvider.notifier).load(elderly.id),
              ref.read(medicationProvider.notifier).load(elderly.id),
              ref.read(notificationProvider.notifier).load(),
            ]);
          } else {
            await ref.read(careProvider.notifier).loadElderlyProfiles();
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 28),
          children: [
            // Top Greeting + Notification Pill Badge (matching screenshot!)
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      _greeting(),
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary,
                        letterSpacing: -0.3,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      dateStr,
                      style: const TextStyle(
                        fontSize: 13,
                        color: AppColors.textSecondary,
                      ),
                    ),
                  ],
                ),
                GestureDetector(
                  onTap: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) => const NotificationsPage(),
                      ),
                    );
                  },
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 14,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: AppColors.surface,
                      borderRadius: BorderRadius.circular(20),
                      border: Border.all(color: AppColors.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.notifications_rounded,
                          size: 18,
                          color: notif.unreadCount > 0
                              ? AppColors.primaryBlue
                              : AppColors.textSecondary,
                        ),
                        const SizedBox(width: 6),
                        Text(
                          '${notif.unreadCount}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            fontSize: 14,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),

            // Hero Companion Card (soft pastel-blue gradient + mascot + 2 white stat tiles)
            Container(
              padding: const EdgeInsets.all(18),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(28),
                gradient: LinearGradient(
                  begin: Alignment.topCenter,
                  end: Alignment.bottomCenter,
                  colors: isAlert
                      ? [
                          const Color(0xFFFFD8D6),
                          const Color(0xFFFFF0EF),
                          Colors.white,
                        ]
                      : const [
                          AppColors.pastelBlueTop,
                          AppColors.pastelBlueMid,
                          Color(0xFFF6F9FF),
                        ],
                ),
                border: Border.all(color: AppColors.border),
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Text(
                        elderly?.fullName ?? 'CareBot',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(width: 6),
                      if (elderly != null)
                        GestureDetector(
                          onTap: () => _showElderlySwitcher(context, ref),
                          child: const Icon(
                            Icons.edit_outlined,
                            size: 16,
                            color: AppColors.textSecondary,
                          ),
                        ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  MascotSpeechBubble(text: bubbleText, isAlert: isAlert),
                  const SizedBox(height: 8),
                  CareMascot(mood: mood, size: 112),
                  const SizedBox(height: 10),
                  Row(
                    children: [
                      Expanded(
                        child: FokuStatTile(
                          icon: Icons.directions_walk_rounded,
                          iconColor: isAlert
                              ? AppColors.dangerRed
                              : AppColors.safeGreen,
                          label: 'Hoạt động',
                          value: _activityText(primaryState?.activity),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: FokuStatTile(
                          icon: Icons.wifi_tethering_rounded,
                          iconColor: mon.onlineCount > 0
                              ? AppColors.primaryBlue
                              : AppColors.warnAmber,
                          label: 'Thiết bị CSI',
                          value: mon.deviceStates.isEmpty
                              ? '0 online'
                              : '${mon.onlineCount}/${mon.deviceStates.length}',
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            // Deep Navy Primary CTA (like "Start focus session" in screenshot!)
            if (care.error != null && elderly == null)
              ErrorRetryView(
                message: care.error!,
                onRetry: () =>
                    ref.read(careProvider.notifier).loadElderlyProfiles(),
              )
            else if (care.isLoading && elderly == null)
              const LoadingView(message: 'Đang tải hồ sơ người thân...')
            else if (elderly == null)
              NavyCtaButton(
                label: 'Thêm hồ sơ người thân',
                icon: Icons.person_add_alt_1_rounded,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const ElderlyFormPage()),
                  );
                },
              )
            else if (pendingFall != null)
              NavyCtaButton(
                label: 'Kiểm tra cảnh báo té ngã ngay',
                backgroundColor: AppColors.dangerRed,
                icon: Icons.warning_amber_rounded,
                onPressed: () {
                  Navigator.of(context).push(
                    MaterialPageRoute(
                      builder: (_) => FallEventDetailPage(
                        eventId: pendingFall.id,
                        elderlyId: elderly.id,
                      ),
                    ),
                  );
                },
              )
            else
              NavyCtaButton(
                label: 'Gửi tín hiệu SOS khẩn cấp',
                icon: Icons.sos_rounded,
                onPressed: () async {
                  final err = await ref
                      .read(eventProvider.notifier)
                      .triggerSos(elderly.id);
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(err ?? 'Đã gửi SOS khẩn cấp!')),
                    );
                  }
                },
              ),
            const SizedBox(height: 8),
            if (mon.error != null) ...[
              ErrorRetryView(
                message: mon.error!,
                onRetry: () {
                  if (elderly != null) {
                    ref.read(monitoringProvider.notifier).load(elderly.id);
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            if (evt.error != null) ...[
              ErrorRetryView(
                message: evt.error!,
                onRetry: () {
                  if (elderly != null) {
                    ref.read(eventProvider.notifier).load(elderly.id);
                  }
                },
              ),
              const SizedBox(height: 12),
            ],
            const Center(
              child: Text(
                'Tự động đồng bộ mỗi 15 giây • WiFi CSI',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
            const SizedBox(height: 20),

            // Today's Medication section (like "Today's focus" + "View all ->")
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  'Nhắc thuốc hôm nay',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
                TextButton(
                  onPressed: onOpenMedsTab,
                  child: const Text('Xem tất cả →'),
                ),
              ],
            ),
            const SizedBox(height: 8),
            if (med.error != null)
              ErrorRetryView(
                message: med.error!,
                onRetry: () {
                  if (elderly != null) {
                    ref.read(medicationProvider.notifier).load(elderly.id);
                  }
                },
              )
            else if (elderly == null || med.logs.isEmpty)
              EmptyStateView(
                icon: Icons.medication_outlined,
                title: 'Chưa có cữ thuốc hôm nay',
                subtitle: 'Vào tab Thuốc để thiết lập lịch nhắc uống thuốc.',
                action: TextButton(
                  onPressed: onOpenMonitorTab,
                  child: const Text('Xem giám sát CSI'),
                ),
              )
            else
              ...med.logs.take(3).map((log) {
                final schedule = med.schedules
                    .where((s) => s.id == log.scheduleId)
                    .firstOrNull;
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
                            color: log.isTaken
                                ? AppColors.safeGreenSoft
                                : AppColors.surfaceSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            Icons.medication_rounded,
                            color: log.isTaken
                                ? AppColors.safeGreen
                                : AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                schedule?.medicineName ?? 'Cữ thuốc',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                log.status,
                                style: const TextStyle(
                                  fontSize: 12,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (log.isPending)
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                            ),
                            onPressed: () => ref
                                .read(medicationProvider.notifier)
                                .confirmLog(log.id, elderly.id),
                            child: const Text('Đã uống'),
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

  void _showElderlySwitcher(BuildContext context, WidgetRef ref) {
    final care = ref.read(careProvider);
    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) => Padding(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Chọn người thân',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            ...care.elderlyList.map(
              (e) => ListTile(
                leading: const Icon(
                  Icons.elderly_rounded,
                  color: AppColors.primaryBlue,
                ),
                title: Text(e.fullName),
                trailing: care.selectedElderly?.id == e.id
                    ? const Icon(
                        Icons.check_circle_rounded,
                        color: AppColors.primaryBlue,
                      )
                    : null,
                onTap: () {
                  ref.read(careProvider.notifier).selectElderly(e);
                  Navigator.pop(ctx);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}
