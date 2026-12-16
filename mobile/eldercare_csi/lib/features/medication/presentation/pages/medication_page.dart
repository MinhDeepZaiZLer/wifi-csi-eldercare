import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../device/presentation/widgets/reminder_devices_section.dart';
import '../../../device/presentation/providers/device_provider.dart';
import '../../domain/entities/medication_entities.dart';
import '../providers/medication_provider.dart';
import 'create_medication_page.dart';

enum _MedicationSection { today, schedules, devices }

enum _ScheduleFilter { all, active, paused }

class MedicationPage extends ConsumerStatefulWidget {
  const MedicationPage({super.key});

  @override
  ConsumerState<MedicationPage> createState() => _MedicationPageState();
}

class _MedicationPageState extends ConsumerState<MedicationPage> {
  DateTime _selectedDate = DateTime.now();
  _MedicationSection _section = _MedicationSection.today;
  _ScheduleFilter _scheduleFilter = _ScheduleFilter.all;
  String _scheduleSearch = '';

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

    return SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Nhắc thuốc',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      const SizedBox(height: 3),
                      Text(
                        elderly.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
                ),
                if (_section != _MedicationSection.devices)
                  FilledButton.icon(
                    onPressed: () => _createSchedule(elderly.id),
                    icon: const Icon(Icons.add_rounded, size: 19),
                    label: const Text('Thêm lịch'),
                    style: FilledButton.styleFrom(
                      backgroundColor: AppColors.navyCta,
                      minimumSize: const Size(0, 44),
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                    ),
                  ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
            child: SegmentedButton<_MedicationSection>(
              showSelectedIcon: false,
              segments: const [
                ButtonSegment(
                  value: _MedicationSection.today,
                  icon: Icon(Icons.today_outlined),
                  label: Text('Hôm nay'),
                ),
                ButtonSegment(
                  value: _MedicationSection.schedules,
                  icon: Icon(Icons.medication_outlined),
                  label: Text('Thuốc'),
                ),
                ButtonSegment(
                  value: _MedicationSection.devices,
                  icon: Icon(Icons.notifications_active_outlined),
                  label: Text('Thiết bị'),
                ),
              ],
              selected: {_section},
              onSelectionChanged: (selection) =>
                  setState(() => _section = selection.first),
            ),
          ),
          Expanded(
            child: switch (_section) {
              _MedicationSection.today => _buildTodaySection(
                elderly.id,
                medication,
                dayReminders,
              ),
              _MedicationSection.schedules => _buildSchedulesSection(
                elderly.id,
                medication,
              ),
              _MedicationSection.devices => _buildDevicesSection(elderly.id),
            },
          ),
        ],
      ),
    );
  }

  Future<void> _refresh(String elderlyId) async {
    await ref.read(medicationProvider.notifier).load(elderlyId);
    ref.invalidate(reminderDevicesProvider);
  }

  Widget _buildTodaySection(
    String elderlyId,
    MedicationState medication,
    List<_DoseReminder> dayReminders,
  ) {
    return RefreshIndicator(
      onRefresh: () => _refresh(elderlyId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          if (medication.error != null) ...[
            ErrorRetryView(
              message: medication.error!,
              onRetry: () =>
                  ref.read(medicationProvider.notifier).load(elderlyId),
            ),
            const SizedBox(height: 16),
          ],
          Row(
            children: [
              Expanded(
                child: Text(
                  _isSameDay(_selectedDate, DateTime.now())
                      ? 'Lịch uống hôm nay'
                      : 'Lịch uống trong ngày',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              TextButton.icon(
                onPressed: () => _triggerCheck(elderlyId),
                icon: const Icon(Icons.notifications_active_outlined, size: 18),
                label: const Text('Kiểm tra'),
              ),
            ],
          ),
          Text(
            '${_weekdayNames[_selectedDate.weekday % 7]}, ${DateFormat('dd/MM/yyyy').format(_selectedDate)}',
            style: const TextStyle(
              color: AppColors.textSecondary,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 12),
          _buildCalendarCard(context),
          const SizedBox(height: 18),
          Row(
            children: [
              Expanded(
                child: Text(
                  'Các lần uống',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
              ),
              _StatusPill(
                label: '${dayReminders.length} lần',
                color: AppColors.primaryBlue,
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (medication.isLoading && medication.schedules.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 20),
              child: LoadingView(),
            )
          else if (dayReminders.isEmpty)
            _buildEmptyReminders(elderlyId)
          else
            ..._buildTimeline(context, dayReminders, elderlyId),
        ],
      ),
    );
  }

  Widget _buildSchedulesSection(String elderlyId, MedicationState medication) {
    final activeCount = medication.schedules
        .where((schedule) => schedule.status == 'ACTIVE')
        .length;
    final filteredSchedules = _filterSchedules(medication.schedules);

    return RefreshIndicator(
      onRefresh: () => _refresh(elderlyId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          if (medication.error != null) ...[
            ErrorRetryView(
              message: medication.error!,
              onRetry: () =>
                  ref.read(medicationProvider.notifier).load(elderlyId),
            ),
            const SizedBox(height: 16),
          ],
          Text(
            'Danh sách thuốc',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 4),
          Text(
            '$activeCount đang dùng · ${medication.schedules.length} lịch tất cả',
            style: Theme.of(context).textTheme.bodyMedium,
          ),
          const SizedBox(height: 14),
          TextField(
            key: const ValueKey('medication-search-field'),
            onChanged: (value) => setState(() => _scheduleSearch = value),
            decoration: InputDecoration(
              hintText: 'Tìm theo tên thuốc, liều dùng...',
              prefixIcon: const Icon(Icons.search_rounded),
              suffixIcon: _scheduleSearch.isEmpty
                  ? null
                  : IconButton(
                      tooltip: 'Xóa tìm kiếm',
                      onPressed: () => setState(() => _scheduleSearch = ''),
                      icon: const Icon(Icons.close_rounded),
                    ),
              contentPadding: const EdgeInsets.symmetric(vertical: 12),
            ),
          ),
          const SizedBox(height: 12),
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              children: [
                _scheduleFilterChip(
                  label: 'Tất cả',
                  count: medication.schedules.length,
                  filter: _ScheduleFilter.all,
                ),
                const SizedBox(width: 8),
                _scheduleFilterChip(
                  label: 'Đang dùng',
                  count: activeCount,
                  filter: _ScheduleFilter.active,
                ),
                const SizedBox(width: 8),
                _scheduleFilterChip(
                  label: 'Tạm dừng',
                  count: medication.schedules.length - activeCount,
                  filter: _ScheduleFilter.paused,
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          if (medication.schedules.isEmpty && medication.error == null)
            _buildEmptySchedules(elderlyId)
          else if (medication.schedules.isNotEmpty && filteredSchedules.isEmpty)
            _buildNoMatchingSchedules()
          else if (medication.schedules.isNotEmpty)
            ...filteredSchedules.map(
              (schedule) => _buildScheduleCard(schedule, elderlyId),
            ),
        ],
      ),
    );
  }

  Widget _scheduleFilterChip({
    required String label,
    required int count,
    required _ScheduleFilter filter,
  }) {
    return ChoiceChip(
      label: Text('$label $count'),
      selected: _scheduleFilter == filter,
      onSelected: (_) => setState(() => _scheduleFilter = filter),
      selectedColor: AppColors.infoBlueSoft,
      labelStyle: TextStyle(
        color: _scheduleFilter == filter
            ? AppColors.primaryBlue
            : AppColors.textSecondary,
        fontWeight: FontWeight.w600,
        fontSize: 13,
      ),
      side: BorderSide(
        color: _scheduleFilter == filter
            ? AppColors.primaryBlue.withValues(alpha: 0.3)
            : AppColors.border,
      ),
      showCheckmark: false,
    );
  }

  List<MedicationScheduleEntity> _filterSchedules(
    List<MedicationScheduleEntity> schedules,
  ) {
    final query = _scheduleSearch.trim().toLowerCase();
    final filtered = schedules.where((schedule) {
      final isActive = schedule.status == 'ACTIVE';
      final matchesFilter = switch (_scheduleFilter) {
        _ScheduleFilter.all => true,
        _ScheduleFilter.active => isActive,
        _ScheduleFilter.paused => !isActive,
      };
      final searchText = [
        schedule.medicineName,
        schedule.dosage ?? '',
        schedule.instructions ?? '',
      ].join(' ').toLowerCase();
      return matchesFilter && (query.isEmpty || searchText.contains(query));
    }).toList();

    filtered.sort((first, second) {
      final activeOrder = (second.status == 'ACTIVE' ? 1 : 0).compareTo(
        first.status == 'ACTIVE' ? 1 : 0,
      );
      if (activeOrder != 0) return activeOrder;
      return first.medicineName.toLowerCase().compareTo(
        second.medicineName.toLowerCase(),
      );
    });
    return filtered;
  }

  Widget _buildNoMatchingSchedules() {
    return FokuCard(
      color: AppColors.surfaceSoft,
      child: Column(
        children: [
          const Icon(Icons.search_off_rounded, color: AppColors.textMuted),
          const SizedBox(height: 8),
          const Text(
            'Không tìm thấy lịch thuốc phù hợp',
            textAlign: TextAlign.center,
            style: TextStyle(fontWeight: FontWeight.w700),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: () => setState(() {
              _scheduleSearch = '';
              _scheduleFilter = _ScheduleFilter.all;
            }),
            child: const Text('Xóa bộ lọc'),
          ),
        ],
      ),
    );
  }

  Widget _buildDevicesSection(String elderlyId) {
    return RefreshIndicator(
      onRefresh: () => _refresh(elderlyId),
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [ReminderDevicesSection(elderlyId: elderlyId)],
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

  List<Widget> _buildTimeline(
    BuildContext context,
    List<_DoseReminder> reminders,
    String elderlyId,
  ) {
    final groupedByTime = <String, List<_DoseReminder>>{};
    for (final dose in reminders) {
      groupedByTime.putIfAbsent(dose.reminder.displayTime, () => []).add(dose);
    }

    final timeSlots = groupedByTime.entries.toList();
    return timeSlots.asMap().entries.map((entry) {
      return _buildTimelineItem(
        context,
        entry.value.key,
        entry.value.value,
        entry.key,
        timeSlots.length,
        elderlyId,
      );
    }).toList();
  }

  Widget _buildTimelineItem(
    BuildContext context,
    String time,
    List<_DoseReminder> doses,
    int index,
    int total,
    String elderlyId,
  ) {
    final hour = int.tryParse(time.split(':').first) ?? 0;
    final period = switch (hour) {
      >= 5 && < 11 => 'Buổi sáng',
      >= 11 && < 14 => 'Buổi trưa',
      >= 14 && < 18 => 'Buổi chiều',
      >= 18 && < 22 => 'Buổi tối',
      _ => 'Ban đêm',
    };

    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          SizedBox(
            width: 76,
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(
                    horizontal: 5,
                    vertical: 8,
                  ),
                  decoration: BoxDecoration(
                    color: AppColors.infoBlueSoft,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Column(
                    children: [
                      Text(
                        time,
                        style: const TextStyle(
                          color: AppColors.navyText,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        period,
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                          color: AppColors.primaryBlue,
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
                if (index < total - 1)
                  Expanded(
                    child: Container(
                      width: 2,
                      margin: const EdgeInsets.symmetric(vertical: 6),
                      color: AppColors.border,
                    ),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: FokuCard(
                padding: const EdgeInsets.all(13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (doses.length > 1) ...[
                      Text(
                        '${doses.length} thuốc trong cữ này',
                        style: const TextStyle(
                          color: AppColors.textSecondary,
                          fontSize: 11,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    ...doses.asMap().entries.expand((doseEntry) {
                      return [
                        if (doseEntry.key > 0) ...[
                          const SizedBox(height: 10),
                          const Divider(height: 1),
                          const SizedBox(height: 10),
                        ],
                        _buildDoseCard(doseEntry.value, elderlyId),
                      ];
                    }),
                  ],
                ),
              ),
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

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: AppColors.safeGreenSoft,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(
                Icons.medication_rounded,
                color: AppColors.safeGreen,
                size: 20,
              ),
            ),
            const SizedBox(width: 9),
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
                    doseDetails.isEmpty ? 'Chưa ghi liều dùng' : doseDetails,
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
          const SizedBox(height: 10),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: () => _skipLog(log!.id, elderlyId),
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 38),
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
                    minimumSize: const Size(0, 38),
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
    final startDate = DateTime.tryParse(schedule.startDate);
    final endDate = DateTime.tryParse(schedule.endDate ?? '');
    final dateRange = [
      if (startDate != null) DateFormat('dd/MM/yyyy').format(startDate),
      endDate == null
          ? 'Không thời hạn'
          : DateFormat('dd/MM/yyyy').format(endDate),
    ].join(' – ');

    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: Colors.transparent,
        child: FokuCard(
          padding: EdgeInsets.zero,
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(
              horizontal: 14,
              vertical: 6,
            ),
            childrenPadding: const EdgeInsets.fromLTRB(14, 0, 14, 14),
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            collapsedShape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(24),
            ),
            leading: Container(
              width: 42,
              height: 42,
              decoration: BoxDecoration(
                color: active ? AppColors.infoBlueSoft : AppColors.background,
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(
                Icons.medication_rounded,
                color: active ? AppColors.primaryBlue : AppColors.textMuted,
              ),
            ),
            title: Row(
              children: [
                Expanded(
                  child: Text(
                    schedule.medicineName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                const SizedBox(width: 6),
                _StatusPill(
                  label: active ? 'Đang dùng' : 'Tạm dừng',
                  color: active ? AppColors.safeGreen : AppColors.textMuted,
                ),
              ],
            ),
            subtitle: Padding(
              padding: const EdgeInsets.only(top: 3),
              child: Text(
                '${schedule.dosage?.isNotEmpty == true ? schedule.dosage : 'Chưa có liều'} · ${times.length} giờ nhắc',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                  color: AppColors.textSecondary,
                  fontSize: 12,
                ),
              ),
            ),
            children: [
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Giờ nhắc',
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
              const SizedBox(height: 7),
              if (times.isEmpty)
                const Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    'Chưa có giờ nhắc đang bật',
                    style: TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                )
              else
                Align(
                  alignment: Alignment.centerLeft,
                  child: Wrap(
                    spacing: 7,
                    runSpacing: 7,
                    children: times
                        .map((time) => _TimePill(time: time))
                        .toList(),
                  ),
                ),
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerLeft,
                child: Text(
                  'Thời gian: $dateRange',
                  style: const TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 12,
                  ),
                ),
              ),
              if (schedule.instructions?.isNotEmpty == true) ...[
                const SizedBox(height: 8),
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    schedule.instructions!,
                    style: const TextStyle(
                      color: AppColors.textSecondary,
                      fontSize: 12,
                    ),
                  ),
                ),
              ],
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => _openSchedule(schedule, elderlyId),
                      icon: const Icon(Icons.edit_outlined, size: 18),
                      label: const Text('Sửa lịch'),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: TextButton.icon(
                      onPressed: () => _deleteSchedule(schedule, elderlyId),
                      style: TextButton.styleFrom(
                        foregroundColor: AppColors.dangerRed,
                      ),
                      icon: const Icon(Icons.delete_outline_rounded, size: 18),
                      label: const Text('Xóa'),
                    ),
                  ),
                ],
              ),
            ],
          ),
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
