import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../providers/medication_provider.dart';
import 'create_medication_page.dart';

class MedicationPage extends ConsumerWidget {
  const MedicationPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final care = ref.watch(careProvider);
    final elderly = care.selectedElderly;
    final medState = ref.watch(medicationProvider);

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
      return SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: EmptyStateView(
            icon: Icons.medication_rounded,
            title: 'Chưa có hồ sơ người thân',
            subtitle:
                'Tài khoản caregiver không thay thế hồ sơ người cao tuổi. Tạo hồ sơ để quản lý thuốc.',
            action: FilledButton.icon(
              onPressed: () => Navigator.of(context).push(
                MaterialPageRoute(builder: (_) => const ElderlyFormPage()),
              ),
              icon: const Icon(Icons.person_add_alt_1_rounded),
              label: const Text('Tạo hồ sơ người thân'),
            ),
          ),
        ),
      );
    }

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => ref.read(medicationProvider.notifier).load(elderly.id),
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
                      'Nhắc uống thuốc',
                      style: Theme.of(context).textTheme.headlineMedium,
                    ),
                    Text(
                      elderly.fullName,
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                  ],
                ),
                Row(
                  children: [
                    IconButton.filledTonal(
                      onPressed: () async {
                        final err = await ref
                            .read(medicationProvider.notifier)
                            .triggerCheck(elderly.id);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text(
                                err ?? 'Đã kích hoạt kiểm tra nhắc thuốc!',
                              ),
                            ),
                          );
                        }
                      },
                      icon: const Icon(Icons.notifications_active_outlined),
                      tooltip: 'Kiểm tra nhắc thuốc ngay',
                    ),
                    const SizedBox(width: 6),
                    IconButton.filled(
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.navyCta,
                      ),
                      onPressed: () {
                        Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) =>
                                CreateMedicationPage(elderlyId: elderly.id),
                          ),
                        );
                      },
                      icon: const Icon(Icons.add_rounded),
                      tooltip: 'Thêm lịch thuốc',
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),

            if (medState.error != null) ...[
              ErrorRetryView(
                message: medState.error!,
                onRetry: () =>
                    ref.read(medicationProvider.notifier).load(elderly.id),
              ),
              const SizedBox(height: 12),
            ],

            Text(
              'Nhật ký uống thuốc',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (medState.isLoading && medState.logs.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 24),
                child: LoadingView(),
              )
            else if (medState.logs.isEmpty && medState.error == null)
              const EmptyStateView(
                icon: Icons.check_circle_outline_rounded,
                title: 'Chưa có lượt nhắc nào',
                subtitle:
                    'Tạo lịch thuốc mới hoặc bấm nút chuông để kiểm tra nhắc thuốc.',
              )
            else if (medState.logs.isNotEmpty)
              ...medState.logs.take(15).map((log) {
                final schedule = medState.schedules
                    .where((s) => s.id == log.scheduleId)
                    .firstOrNull;
                final timeStr = log.scheduledAt != null
                    ? DateFormat(
                        'dd/MM HH:mm',
                      ).format(log.scheduledAt!.toLocal())
                    : '';
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FokuCard(
                    child: Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: log.isTaken
                                ? AppColors.safeGreenSoft
                                : log.isMissed
                                ? AppColors.dangerRedSoft
                                : AppColors.infoBlueSoft,
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Icon(
                            log.isTaken
                                ? Icons.check_rounded
                                : Icons.medication_rounded,
                            color: log.isTaken
                                ? AppColors.safeGreen
                                : log.isMissed
                                ? AppColors.dangerRed
                                : AppColors.primaryBlue,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                schedule?.medicineName ?? 'Lịch uống thuốc',
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15,
                                ),
                              ),
                              Text(
                                '$timeStr • ${log.status}',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (log.isPending) ...[
                          TextButton(
                            onPressed: () => ref
                                .read(medicationProvider.notifier)
                                .skipLog(log.id, elderly.id),
                            child: const Text('Bỏ qua'),
                          ),
                          FilledButton(
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primaryBlue,
                              padding: const EdgeInsets.symmetric(
                                horizontal: 12,
                              ),
                            ),
                            onPressed: () => ref
                                .read(medicationProvider.notifier)
                                .confirmLog(log.id, elderly.id),
                            child: const Text('Đã uống'),
                          ),
                        ],
                      ],
                    ),
                  ),
                );
              }),

            const SizedBox(height: 18),
            Text(
              'Danh sách lịch thuốc (${medState.schedules.length})',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 10),
            if (medState.schedules.isEmpty && medState.error == null)
              EmptyStateView(
                icon: Icons.calendar_month_rounded,
                title: 'Chưa có lịch uống thuốc',
                subtitle: 'Thêm lịch uống thuốc để CareBot nhắc người thân.',
                action: NavyCtaButton(
                  label: 'Tạo lịch uống thuốc',
                  onPressed: () {
                    Navigator.of(context).push(
                      MaterialPageRoute(
                        builder: (_) =>
                            CreateMedicationPage(elderlyId: elderly.id),
                      ),
                    );
                  },
                ),
              )
            else if (medState.schedules.isNotEmpty)
              ...medState.schedules.map((s) {
                final times = s.reminders.map((r) => r.displayTime).join(' • ');
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: FokuCard(
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                s.medicineName,
                                style: const TextStyle(
                                  fontWeight: FontWeight.w700,
                                  fontSize: 15.5,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '${s.dosage ?? ''} ${s.instructions != null && s.instructions!.isNotEmpty ? '• ${s.instructions}' : ''}',
                                style: const TextStyle(
                                  fontSize: 13,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                              const SizedBox(height: 6),
                              Text(
                                'Giờ nhắc: $times',
                                style: const TextStyle(
                                  fontSize: 12.5,
                                  fontWeight: FontWeight.w600,
                                  color: AppColors.primaryBlue,
                                ),
                              ),
                            ],
                          ),
                        ),
                        IconButton(
                          icon: const Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.textMuted,
                          ),
                          onPressed: () => ref
                              .read(medicationProvider.notifier)
                              .deleteSchedule(s.id, elderly.id),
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
