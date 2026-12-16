import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../domain/entities/medication_entities.dart';
import '../providers/medication_provider.dart';
import 'create_medication_page.dart';

class MedicationPage extends ConsumerStatefulWidget {
  const MedicationPage({super.key});

  @override
  ConsumerState<MedicationPage> createState() => _MedicationPageState();
}

class _MedicationPageState extends ConsumerState<MedicationPage> {
  DateTime _selectedDate = DateTime.now();

  static const _weekdayLabels = ['CN', 'T2', 'T3', 'T4', 'T5', 'T6', 'T7'];
  static const _weekdayNames = [
    'Chủ nhật',
    'Thứ hai',
    'Thứ ba',
    'Thứ tư',
    'Thứ năm',
    'Thứ sáu',
    'Thứ bảy',
  ];

  DateTime _dateOnly(DateTime date) =>
      DateTime(date.year, date.month, date.day);

  DateTime _weekStart(DateTime date) =>
      DateTime(date.year, date.month, date.day - date.weekday % 7);

  bool _isSameDay(DateTime first, DateTime second) =>
      first.year == second.year &&
      first.month == second.month &&
      first.day == second.day;

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked != null) {
      setState(() => _selectedDate = _dateOnly(picked));
    }
  }

  List<_DoseReminder> _remindersForSelectedDate(MedicationState state) {
    final selectedDay = _dateOnly(_selectedDate);
    final result = <_DoseReminder>[];

    for (final schedule in state.schedules) {
      if (schedule.status != 'ACTIVE') continue;

      final startDate = DateTime.tryParse(schedule.startDate);
      if (startDate != null && selectedDay.isBefore(_dateOnly(startDate))) {
        continue;
      }
      final endDate = DateTime.tryParse(schedule.endDate ?? '');
      if (endDate != null && selectedDay.isAfter(_dateOnly(endDate))) continue;

      for (final reminder in schedule.reminders.where((item) => item.enabled)) {
        final time = reminder.displayTime;
        final matchingLog = state.logs.where((log) {
          final scheduledAt = log.scheduledAt?.toLocal();
          return log.scheduleId == schedule.id &&
              scheduledAt != null &&
              _isSameDay(scheduledAt, selectedDay) &&
              DateFormat('HH:mm').format(scheduledAt) == time;
        }).firstOrNull;

        result.add(
          _DoseReminder(
            schedule: schedule,
            reminder: reminder,
            log: matchingLog,
          ),
        );
      }
    }

    result.sort(
      (first, second) =>
          first.reminder.displayTime.compareTo(second.reminder.displayTime),
    );
    return result;
  }

  Future<void> _openSchedule(
    MedicationScheduleEntity schedule,
    String elderlyId,
  ) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) =>
            CreateMedicationPage(elderlyId: elderlyId, schedule: schedule),
      ),
    );
  }

  Future<void> _createSchedule(String elderlyId) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => CreateMedicationPage(elderlyId: elderlyId),
      ),
    );
  }

  Future<void> _deleteSchedule(
    MedicationScheduleEntity schedule,
    String elderlyId,
  ) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Xóa lịch thuốc?'),
        content: Text('Lịch "${schedule.medicineName}" sẽ bị xóa.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Giữ lại'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.dangerRed),
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Xóa lịch'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    final error = await ref
        .read(medicationProvider.notifier)
        .deleteSchedule(schedule.id, elderlyId);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'Đã xóa lịch thuốc')));
  }

  Future<void> _confirmLog(String logId, String elderlyId) async {
    final error = await ref
        .read(medicationProvider.notifier)
        .confirmLog(logId, elderlyId);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'Đã ghi nhận uống thuốc')));
  }

  Future<void> _skipLog(String logId, String elderlyId) async {
    final error = await ref
        .read(medicationProvider.notifier)
        .skipLog(logId, elderlyId);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text(error ?? 'Đã bỏ qua lần uống này')));
  }

  Future<void> _triggerCheck(String elderlyId) async {
    final error = await ref
        .read(medicationProvider.notifier)
        .triggerCheck(elderlyId);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(error ?? 'Đã kiểm tra lịch nhắc thuốc')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final care = ref.watch(careProvider);
    final elderly = care.selectedElderly;
    final medication = ref.watch(medicationProvider);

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

    final dayReminders = _remindersForSelectedDate(medication);
    final activeSchedules = medication.schedules
        .where((schedule) => schedule.status == 'ACTIVE')
        .length;

    return SafeArea(
      child: RefreshIndicator(
        onRefresh: () => ref.read(medicationProvider.notifier).load(elderly.id),
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(20, 14, 20, 30),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nhắc uống thuốc',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        elderly.fullName,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: 'Kiểm tra nhắc thuốc ngay',
                  onPressed: () => _triggerCheck(elderly.id),
                  icon: const Icon(Icons.notifications_active_outlined),
                ),
                const SizedBox(width: 8),
                FilledButton.icon(
                  onPressed: () => _createSchedule(elderly.id),
                  icon: const Icon(Icons.add_rounded),
                  label: const Text('Thêm lịch'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.navyCta,
                    minimumSize: const Size(0, 46),
                  ),
                ),
              ],
            ),
            if (medication.error != null) ...[
              const SizedBox(height: 14),
              ErrorRetryView(
                message: medication.error!,
                onRetry: () =>
                    ref.read(medicationProvider.notifier).load(elderly.id),
              ),
            ],
            const SizedBox(height: 20),
            _buildCalendarCard(context),
            const SizedBox(height: 22),
            Row(
              children: [
                Expanded(
                  child: Text(
                    _isSameDay(_selectedDate, DateTime.now())
                        ? 'Nhắc hôm nay'
                        : 'Nhắc trong ngày',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Text(
                  '${dayReminders.length} lần',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '${_weekdayNames[_selectedDate.weekday % 7]}, ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
              style: const TextStyle(
                color: AppColors.textSecondary,
                fontSize: 13,
              ),
            ),
            const SizedBox(height: 14),
            if (medication.isLoading && medication.schedules.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 20),
                child: LoadingView(),
              )
            else if (dayReminders.isEmpty)
              _buildEmptyReminders(elderly.id)
            else
              ...dayReminders.asMap().entries.map(
                (entry) => _buildTimelineItem(
                  context,
                  entry.value,
                  entry.key,
                  dayReminders.length,
                  elderly.id,
                ),
              ),
            const SizedBox(height: 24),
            Row(
              children: [
                Expanded(
                  child: Text(
                    'Lịch thuốc',
                    style: Theme.of(context).textTheme.titleLarge,
                  ),
                ),
                Text(
                  '$activeSchedules đang dùng',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (medication.schedules.isEmpty && medication.error == null)
              _buildEmptySchedules(elderly.id)
            else
              ...medication.schedules.map(
                (schedule) => _buildScheduleCard(schedule, elderly.id),
              ),
          ],
        ),
      ),
    );
  }

  Widget _buildCalendarCard(BuildContext context) {
    final firstDay = _weekStart(_selectedDate);
    final weekLabel = DateFormat('MM/yyyy').format(_selectedDate);
    final today = _isSameDay(_selectedDate, DateTime.now());

    return FokuCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 14),
      child: Column(
        children: [
          Row(
            children: [
              Text(
                weekLabel,
                style: const TextStyle(
                  fontSize: 15,
                  fontWeight: FontWeight.w700,
                  color: AppColors.textPrimary,
                ),
              ),
              const Spacer(),
              if (!today)
                TextButton(
                  onPressed: () =>
                      setState(() => _selectedDate = _dateOnly(DateTime.now())),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                  ),
                  child: const Text('Hôm nay'),
                ),
              IconButton(
                tooltip: 'Chọn ngày',
                visualDensity: VisualDensity.compact,
                onPressed: _pickDate,
                icon: const Icon(Icons.calendar_today_outlined, size: 19),
              ),
              IconButton(
                tooltip: 'Tuần trước',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(
                  () => _selectedDate = _selectedDate.subtract(
                    const Duration(days: 7),
                  ),
                ),
                icon: const Icon(Icons.chevron_left_rounded),
              ),
              IconButton(
                tooltip: 'Tuần sau',
                visualDensity: VisualDensity.compact,
                onPressed: () => setState(
                  () => _selectedDate = _selectedDate.add(
                    const Duration(days: 7),
                  ),
                ),
                icon: const Icon(Icons.chevron_right_rounded),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: List.generate(7, (index) {
              final date = firstDay.add(Duration(days: index));
              final selected = _isSameDay(date, _selectedDate);
              final isToday = _isSameDay(date, DateTime.now());
              return Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 2),
                  child: Material(
                    color: selected
                        ? AppColors.primaryBlue
                        : Colors.transparent,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => _selectedDate = date),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 10),
                        child: Column(
                          children: [
                            Text(
                              _weekdayLabels[index],
                              style: TextStyle(
                                color: selected
                                    ? Colors.white.withValues(alpha: 0.8)
                                    : AppColors.textSecondary,
                                fontSize: 11,
                              ),
                            ),
                            const SizedBox(height: 6),
                            Text(
                              '${date.day}',
                              style: TextStyle(
                                color: selected
                                    ? Colors.white
                                    : AppColors.textPrimary,
                                fontSize: 14,
                                fontWeight: selected || isToday
                                    ? FontWeight.w800
                                    : FontWeight.w600,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Container(
                              width: 4,
                              height: 4,
                              decoration: BoxDecoration(
                                color: selected
                                    ? Colors.white
                                    : isToday
                                    ? AppColors.primaryBlue
                                    : Colors.transparent,
                                shape: BoxShape.circle,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              );
            }),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyReminders(String elderlyId) {
    return FokuCard(
      color: AppColors.surfaceSoft,
      child: Column(
        children: [
          const Icon(
            Icons.event_available_rounded,
            size: 34,
            color: AppColors.primaryBlue,
          ),
          const SizedBox(height: 8),
          const Text(
            'Không có lần nhắc nào trong ngày này',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Chọn ngày khác hoặc thêm lịch thuốc mới.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () => _createSchedule(elderlyId),
            icon: const Icon(Icons.add_rounded),
            label: const Text('Thêm lịch thuốc'),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptySchedules(String elderlyId) {
    return FokuCard(
      child: Column(
        children: [
          const Icon(
            Icons.medication_outlined,
            size: 34,
            color: AppColors.primaryBlue,
          ),
          const SizedBox(height: 8),
          const Text(
            'Chưa có lịch thuốc nào',
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 4),
          const Text(
            'Tạo lịch để theo dõi liều dùng và nhận nhắc đúng giờ.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textSecondary, fontSize: 13),
          ),
          const SizedBox(height: 12),
          NavyCtaButton(
            label: 'Tạo lịch đầu tiên',
            icon: Icons.add_rounded,
            onPressed: () => _createSchedule(elderlyId),
          ),
        ],
      ),
    );
  }

  Widget _buildTimelineItem(
    BuildContext context,
    _DoseReminder dose,
    int index,
    int total,
    String elderlyId,
  ) {
    final timeParts = dose.reminder.displayTime.split(':');
    final hour = int.tryParse(timeParts.first) ?? 0;
    final period = hour < 12 ? 'sáng' : 'chiều';
    final displayHour = hour % 12 == 0 ? 12 : hour % 12;

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 54,
            child: Padding(
              padding: const EdgeInsets.only(top: 14, right: 7),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '$displayHour:${timeParts.last}',
                    style: const TextStyle(
                      color: AppColors.textPrimary,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  Text(
                    period,
                    style: const TextStyle(
                      color: AppColors.textMuted,
                      fontSize: 11,
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 18,
            child: Column(
              children: [
                Container(
                  width: 11,
                  height: 11,
                  margin: const EdgeInsets.only(top: 18),
                  decoration: BoxDecoration(
                    color: AppColors.primaryBlue,
                    shape: BoxShape.circle,
                    border: Border.all(color: Colors.white, width: 2),
                    boxShadow: [
                      BoxShadow(
                        color: AppColors.primaryBlue.withValues(alpha: 0.25),
                        blurRadius: 6,
                      ),
                    ],
                  ),
                ),
                if (index < total - 1)
                  Expanded(child: Container(width: 2, color: AppColors.border)),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: _buildDoseCard(dose, elderlyId),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDoseCard(_DoseReminder dose, String elderlyId) {
    final log = dose.log;
    final doseDetails = [
      if (dose.schedule.dosage?.isNotEmpty == true) dose.schedule.dosage!,
      if (dose.schedule.instructions?.isNotEmpty == true)
        dose.schedule.instructions!,
    ].join(' • ');
    final statusColor = log?.isTaken == true
        ? AppColors.safeGreen
        : log?.isMissed == true
        ? AppColors.dangerRed
        : AppColors.primaryBlue;
    final statusText = switch (log?.status) {
      'TAKEN' => 'Đã uống',
      'SKIPPED' => 'Đã bỏ qua',
      'MISSED' => 'Quá giờ',
      'PENDING' => 'Chờ xác nhận',
      _ => 'Theo lịch',
    };

    return FokuCard(
      padding: const EdgeInsets.all(14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: AppColors.safeGreenSoft,
                  borderRadius: BorderRadius.circular(13),
                ),
                child: const Icon(
                  Icons.medication_rounded,
                  color: AppColors.safeGreen,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      dose.schedule.medicineName,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontSize: 14,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      doseDetails.isEmpty
                          ? 'Liều dùng chưa được ghi chú'
                          : doseDetails,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 6),
              _StatusPill(label: statusText, color: statusColor),
            ],
          ),
          if (log?.isPending == true) ...[
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => _skipLog(log!.id, elderlyId),
                    style: OutlinedButton.styleFrom(
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    child: const Text('Bỏ qua'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: FilledButton.icon(
                    onPressed: () => _confirmLog(log!.id, elderlyId),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.safeGreen,
                      minimumSize: const Size(0, 40),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    icon: const Icon(Icons.check_rounded, size: 18),
                    label: const Text('Đã uống'),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _buildScheduleCard(
    MedicationScheduleEntity schedule,
    String elderlyId,
  ) {
    final times =
        schedule.reminders
            .where((reminder) => reminder.enabled)
            .map((reminder) => reminder.displayTime)
            .toList()
          ..sort();
    final active = schedule.status == 'ACTIVE';

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: FokuCard(
        padding: const EdgeInsets.all(15),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 42,
                  height: 42,
                  decoration: BoxDecoration(
                    color: active
                        ? AppColors.infoBlueSoft
                        : AppColors.background,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.medication_rounded,
                    color: active ? AppColors.primaryBlue : AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 11),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        schedule.medicineName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        schedule.dosage?.isNotEmpty == true
                            ? schedule.dosage!
                            : 'Chưa có thông tin liều dùng',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  tooltip: 'Chỉnh sửa lịch',
                  onPressed: () => _openSchedule(schedule, elderlyId),
                  icon: const Icon(Icons.edit_outlined),
                ),
                PopupMenuButton<String>(
                  tooltip: 'Tùy chọn lịch thuốc',
                  onSelected: (value) {
                    if (value == 'delete') {
                      _deleteSchedule(schedule, elderlyId);
                    }
                  },
                  itemBuilder: (context) => const [
                    PopupMenuItem(
                      value: 'delete',
                      child: Row(
                        children: [
                          Icon(
                            Icons.delete_outline_rounded,
                            color: AppColors.dangerRed,
                          ),
                          SizedBox(width: 8),
                          Text('Xóa lịch'),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 7,
              runSpacing: 7,
              children: [
                ...times.map((time) => _TimePill(time: time)),
                _StatusPill(
                  label: active ? 'Đang dùng' : 'Đã tạm dừng',
                  color: active ? AppColors.safeGreen : AppColors.textMuted,
                ),
              ],
            ),
            if (schedule.instructions?.isNotEmpty == true) ...[
              const SizedBox(height: 10),
              Text(
                schedule.instructions!,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _DoseReminder {
  final MedicationScheduleEntity schedule;
  final ReminderEntity reminder;
  final MedicationLogEntity? log;

  const _DoseReminder({
    required this.schedule,
    required this.reminder,
    required this.log,
  });
}

class _TimePill extends StatelessWidget {
  final String time;

  const _TimePill({required this.time});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
      decoration: BoxDecoration(
        color: AppColors.surfaceSoft,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        time,
        style: const TextStyle(
          color: AppColors.textPrimary,
          fontSize: 12,
          fontWeight: FontWeight.w600,
        ),
      ),
    );
  }
}

class _StatusPill extends StatelessWidget {
  final String label;
  final Color color;

  const _StatusPill({required this.label, required this.color});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        label,
        maxLines: 1,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}
