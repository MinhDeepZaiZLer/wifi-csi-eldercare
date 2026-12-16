import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../care/presentation/pages/elderly_form_page.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../device/presentation/providers/device_provider.dart';
import '../../../monitoring/domain/entities/monitoring_entities.dart';
import '../../../monitoring/presentation/providers/monitoring_provider.dart';
import '../providers/event_provider.dart';
import '../utils/activity_log_grouping.dart';
import 'fall_event_detail_page.dart';

class MonitorPage extends ConsumerStatefulWidget {
  const MonitorPage({super.key});

  @override
  ConsumerState<MonitorPage> createState() => _MonitorPageState();
}

class _MonitorPageState extends ConsumerState<MonitorPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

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
          .load(elderly.id, activityFilter: filter, forceActivityReload: true),
      ref.read(eventProvider.notifier).load(elderly.id),
    ]);
  }

  Future<void> _selectActivityDate(
    String elderlyId,
    MonitoringState state,
  ) async {
    final today = DateTime.now();
    final selectedDate = state.selectedActivityDate ?? today;
    final pickedDate = await showDatePicker(
      context: context,
      initialDate: selectedDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(today.year, today.month, today.day),
      helpText: 'Chọn ngày xem hoạt động',
      cancelText: 'Hủy',
      confirmText: 'Xem',
    );
    if (pickedDate == null || !mounted) return;

    await ref
        .read(monitoringProvider.notifier)
        .load(
          elderlyId,
          activityFilter: state.selectedActivityFilter,
          activityDate: pickedDate,
        );
  }

  String _activityDateButtonLabel(DateTime date) {
    final today = DateTime.now();
    if (date.year == today.year &&
        date.month == today.month &&
        date.day == today.day) {
      return 'Hôm nay';
    }
    return DateFormat('dd/MM/yyyy').format(date);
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
    final roomsById = {for (final room in care.rooms) room.id: room.name};
    final deviceData = ref.watch(devicesProvider);
    final deviceNames = deviceData.maybeWhen(
      data: (devices) => <String, String>{
        for (final device in devices) device.id: device.deviceName,
      },
      orElse: () => const <String, String>{},
    );
    final roomNamesByDevice = deviceData.maybeWhen(
      data: (devices) => <String, String>{
        for (final device in devices)
          device.id: roomsById[device.currentRoomId] ?? 'Chưa gán phòng',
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
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 10, 20, 12),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Giám sát',
                        style: Theme.of(context).textTheme.headlineMedium,
                      ),
                      Text(
                        elderly.fullName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                    ],
                  ),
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
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            child: _DeviceSummary(
              deviceStates: monState.deviceStates,
              deviceNames: deviceNames,
              activityLabel: _activityLabel,
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
            child: Container(
              padding: const EdgeInsets.all(4),
              decoration: BoxDecoration(
                color: AppColors.surfaceSoft,
                borderRadius: BorderRadius.circular(18),
              ),
              child: TabBar(
                controller: _tabController,
                dividerColor: Colors.transparent,
                indicatorSize: TabBarIndicatorSize.tab,
                indicator: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(14),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.primaryBlue.withValues(alpha: 0.08),
                      blurRadius: 8,
                      offset: const Offset(0, 2),
                    ),
                  ],
                ),
                labelColor: AppColors.primaryBlue,
                unselectedLabelColor: AppColors.textSecondary,
                labelStyle: const TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w700,
                ),
                tabs: [
                  const Tab(
                    iconMargin: EdgeInsets.only(bottom: 2),
                    icon: Icon(Icons.timeline_rounded, size: 18),
                    text: 'Lịch sử',
                  ),
                  Tab(
                    iconMargin: const EdgeInsets.only(bottom: 2),
                    icon: const Icon(
                      Icons.notifications_active_outlined,
                      size: 18,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Text('Cảnh báo'),
                        if (evtState.activeAlertCount > 0) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.dangerRedSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Text(
                              '${evtState.activeAlertCount}',
                              style: const TextStyle(
                                color: AppColors.dangerRed,
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                              ),
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
          Expanded(
            child: TabBarView(
              controller: _tabController,
              children: [
                _buildHistoryTab(elderly.id, monState, roomNamesByDevice),
                _buildAlertsTab(elderly.id, evtState),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHistoryTab(
    String elderlyId,
    MonitoringState state,
    Map<String, String> roomNamesByDevice,
  ) {
    final activityGroups = groupActivityEvents(
      activities: state.activities,
      currentStates: state.deviceStates,
      canMerge: state.selectedActivityFilter == null,
    );
    final groupsByDate = <DateTime?, List<ActivityLogGroup>>{};
    for (final group in activityGroups) {
      final time = group.latestAt;
      final date = time == null
          ? null
          : DateTime(time.year, time.month, time.day);
      groupsByDate.putIfAbsent(date, () => []).add(group);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  'Hoạt động gần đây',
                  style: Theme.of(context).textTheme.titleLarge,
                ),
              ),
              Material(
                color: AppColors.surface,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(16),
                  side: const BorderSide(color: AppColors.border),
                ),
                child: InkWell(
                  borderRadius: BorderRadius.circular(16),
                  onTap: () => _selectActivityDate(elderlyId, state),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 8,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          _activityDateButtonLabel(
                            state.selectedActivityDate ?? DateTime.now(),
                          ),
                          style: const TextStyle(
                            color: AppColors.primaryBlue,
                            fontSize: 12,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        const SizedBox(width: 6),
                        const Icon(
                          Icons.calendar_month_outlined,
                          size: 17,
                          color: AppColors.primaryBlue,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
        SizedBox(
          height: 42,
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: 20),
            scrollDirection: Axis.horizontal,
            child: Row(
              children: _filters.map((filter) {
                return Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: FokuChip(
                    label: filter.label,
                    icon: filter.icon,
                    selected: state.selectedActivityFilter == filter.value,
                    onTap: () => ref
                        .read(monitoringProvider.notifier)
                        .load(elderlyId, activityFilter: filter.value),
                  ),
                );
              }).toList(),
            ),
          ),
        ),
        const SizedBox(height: 4),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              children: [
                if (state.error != null) ...[
                  ErrorRetryView(message: state.error!, onRetry: _refresh),
                  const SizedBox(height: 12),
                ],
                if (state.isLoading && state.activities.isEmpty)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: LoadingView(),
                  )
                else if (state.activities.isEmpty && state.error == null)
                  const EmptyStateView(
                    icon: Icons.timeline_rounded,
                    title: 'Chưa có dữ liệu hoạt động',
                    subtitle:
                        'Hoạt động sẽ hiển thị khi cảm biến WiFi CSI gửi dữ liệu.',
                  )
                else
                  ...groupsByDate.entries.map(
                    (entry) => _buildActivityDateGroup(
                      entry.key,
                      entry.value,
                      roomNamesByDevice,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildActivityDateGroup(
    DateTime? date,
    List<ActivityLogGroup> groups,
    Map<String, String> roomNamesByDevice,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(left: 2, bottom: 8),
            child: Text(
              _activityDateLabel(date),
              style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: AppColors.textSecondary,
              ),
            ),
          ),
          FokuCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < groups.length; index++) ...[
                  _buildActivityTimelineRow(
                    groups[index],
                    roomNamesByDevice[groups[index].deviceId] ??
                        'Chưa rõ phòng',
                    isFirst: index == 0,
                    isLast: index == groups.length - 1,
                  ),
                  if (index < groups.length - 1)
                    const Divider(
                      height: 1,
                      thickness: 1,
                      indent: 92,
                      color: Color(0xFFF1F5F9),
                    ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActivityTimelineRow(
    ActivityLogGroup group,
    String roomName, {
    required bool isFirst,
    required bool isLast,
  }) {
    final latestAt = group.latestAt?.toLocal();
    final earliestAt = group.earliestAt?.toLocal();
    final time = latestAt == null
        ? '--:--'
        : DateFormat('HH:mm').format(latestAt);
    final timeRange = earliestAt == null || latestAt == null
        ? 'Thời gian không rõ'
        : '${DateFormat('HH:mm').format(earliestAt)} – ${DateFormat('HH:mm').format(latestAt)}';
    final title =
        '${_activityLabel(group.activity)} • ${_durationLabel(group)}';
    final color = _activityColor(group.activity);

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            SizedBox(
              width: 48,
              child: Center(
                child: Text(
                  time,
                  style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textSecondary,
                    fontFeatures: [FontFeature.tabularFigures()],
                  ),
                ),
              ),
            ),
            SizedBox(
              width: 16,
              child: CustomPaint(
                painter: _TimelineConnectorPainter(
                  drawTop: !isFirst,
                  drawBottom: !isLast,
                ),
                child: Center(
                  child: group.isOngoing
                      ? const _PulsingTimelineDot()
                      : Container(
                          width: 10,
                          height: 10,
                          decoration: BoxDecoration(
                            color: color,
                            shape: BoxShape.circle,
                          ),
                        ),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 13),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: group.activity == 'FALL'
                            ? color
                            : AppColors.textPrimary,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          timeRange,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textMuted,
                            fontFeatures: [FontFeature.tabularFigures()],
                          ),
                        ),
                        Text(
                          roomName,
                          style: const TextStyle(
                            fontSize: 10,
                            color: AppColors.textSecondary,
                          ),
                        ),
                        if (group.isOngoing)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 7,
                              vertical: 3,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.safeGreenSoft,
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: const Text(
                              'Đang diễn ra',
                              style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w600,
                                color: AppColors.safeGreen,
                              ),
                            ),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  String _durationLabel(ActivityLogGroup group) {
    if (group.eventCount < 2 ||
        group.earliestAt == null ||
        group.latestAt == null) {
      return 'Mới ghi nhận';
    }

    final duration = group.latestAt!.difference(group.earliestAt!).abs();
    final minutes = duration.inMinutes;
    if (minutes < 1) return 'dưới 1 phút';
    if (minutes < 60) return '$minutes phút';
    final hours = duration.inHours;
    final remainingMinutes = minutes % 60;
    return remainingMinutes == 0
        ? '$hours giờ'
        : '$hours giờ $remainingMinutes phút';
  }

  String _activityDateLabel(DateTime? date) {
    if (date == null) return 'Ngày không xác định';
    final localDate = date.toLocal();
    final today = DateTime.now();
    final todayDate = DateTime(today.year, today.month, today.day);
    final entryDate = DateTime(localDate.year, localDate.month, localDate.day);
    final formattedDate = DateFormat('dd/MM/yyyy').format(localDate);
    if (entryDate == todayDate) return 'Hôm nay, $formattedDate';
    if (entryDate == todayDate.subtract(const Duration(days: 1))) {
      return 'Hôm qua, $formattedDate';
    }
    return formattedDate;
  }

  Color _activityColor(String activity) => switch (activity) {
    'NORMAL' => AppColors.safeGreen,
    'FALL' => AppColors.dangerRed,
    _ => AppColors.primaryBlue,
  };

  Widget _buildAlertsTab(String elderlyId, EventState state) {
    final hasAlerts = state.fallEvents.isNotEmpty || state.sosEvents.isNotEmpty;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 10, 20, 10),
          child: Text(
            'Cảnh báo & sự cố',
            style: Theme.of(context).textTheme.titleLarge,
          ),
        ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(20, 6, 20, 24),
              children: [
                if (state.error != null) ...[
                  ErrorRetryView(message: state.error!, onRetry: _refresh),
                  const SizedBox(height: 12),
                ],
                if (state.isLoading && !hasAlerts)
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: 32),
                    child: LoadingView(),
                  )
                else if (!hasAlerts && state.error == null)
                  const EmptyStateView(
                    icon: Icons.notifications_none_rounded,
                    title: 'Chưa có cảnh báo',
                    subtitle: 'Cảnh báo té ngã và SOS sẽ xuất hiện tại đây.',
                  )
                else ...[
                  ...state.sosEvents.take(3).map((sos) {
                    final time = sos.triggeredAt == null
                        ? ''
                        : DateFormat(
                            'dd/MM HH:mm',
                          ).format(sos.triggeredAt!.toLocal());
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
                                    time,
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
                                    .resolveSos(sos.id, elderlyId),
                                child: const Text('Đã xử lý'),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                  ...state.fallEvents.take(5).map((fall) {
                    final time = fall.detectedAt == null
                        ? ''
                        : DateFormat(
                            'dd/MM HH:mm:ss',
                          ).format(fall.detectedAt!.toLocal());
                    final urgent = fall.isPending || fall.isConfirmed;
                    return Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: FokuCard(
                        color: urgent
                            ? AppColors.dangerRedSoft
                            : AppColors.surface,
                        onTap: () => Navigator.of(context).push(
                          MaterialPageRoute(
                            builder: (_) => FallEventDetailPage(
                              eventId: fall.id,
                              elderlyId: elderlyId,
                            ),
                          ),
                        ),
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
                                    time,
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
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _TimelineConnectorPainter extends CustomPainter {
  final bool drawTop;
  final bool drawBottom;

  const _TimelineConnectorPainter({
    required this.drawTop,
    required this.drawBottom,
  });

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final paint = Paint()
      ..color = const Color(0xFFE2E8F0)
      ..strokeWidth = 1.5;
    if (drawTop) canvas.drawLine(Offset(center.dx, 0), center, paint);
    if (drawBottom) {
      canvas.drawLine(center, Offset(center.dx, size.height), paint);
    }
  }

  @override
  bool shouldRepaint(_TimelineConnectorPainter oldDelegate) =>
      drawTop != oldDelegate.drawTop || drawBottom != oldDelegate.drawBottom;
}

class _PulsingTimelineDot extends StatefulWidget {
  const _PulsingTimelineDot();

  @override
  State<_PulsingTimelineDot> createState() => _PulsingTimelineDotState();
}

class _PulsingTimelineDotState extends State<_PulsingTimelineDot>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 1100),
  )..repeat(reverse: true);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 12,
      height: 12,
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, child) {
          final progress = _controller.value;
          return Center(
            child: Transform.scale(
              scale: 0.82 + progress * 0.18,
              child: Container(
                width: 10,
                height: 10,
                decoration: BoxDecoration(
                  color: AppColors.safeGreen.withValues(
                    alpha: 0.2 + progress * 0.15,
                  ),
                  shape: BoxShape.circle,
                ),
                child: Center(
                  child: Container(
                    width: 4,
                    height: 4,
                    decoration: const BoxDecoration(
                      color: AppColors.safeGreen,
                      shape: BoxShape.circle,
                    ),
                  ),
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}

class _DeviceSummary extends StatelessWidget {
  final List<DeviceStateEntity> deviceStates;
  final Map<String, String> deviceNames;
  final String Function(String) activityLabel;

  const _DeviceSummary({
    required this.deviceStates,
    required this.deviceNames,
    required this.activityLabel,
  });

  @override
  Widget build(BuildContext context) {
    final onlineCount = deviceStates.where((device) => device.isOnline).length;
    final statusColor = onlineCount > 0
        ? AppColors.safeGreen
        : AppColors.warnAmber;

    return FokuCard(
      padding: const EdgeInsets.fromLTRB(14, 12, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(
                Icons.sensors_rounded,
                color: AppColors.primaryBlue,
                size: 19,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: Text(
                  'Thiết bị trong phòng',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: AppColors.textPrimary,
                  ),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
                decoration: BoxDecoration(
                  color: statusColor.withValues(alpha: 0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  '$onlineCount/${deviceStates.length} đang kết nối',
                  style: TextStyle(
                    color: statusColor,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (deviceStates.isEmpty)
            const Text(
              'Chưa có thiết bị được gán vào phòng.',
              style: TextStyle(color: AppColors.textSecondary, fontSize: 12),
            )
          else
            SizedBox(
              height: 48,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: deviceStates.length,
                separatorBuilder: (_, _) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final device = deviceStates[index];
                  final shortId = device.deviceId.length <= 8
                      ? device.deviceId
                      : device.deviceId.substring(0, 8);
                  final name =
                      deviceNames[device.deviceId] ?? 'Thiết bị $shortId';
                  final isOnline = device.isOnline;
                  final activity = device.activity == null
                      ? (isOnline ? 'Đang chờ dữ liệu' : 'Offline')
                      : activityLabel(device.activity!);
                  final lastSeen = device.lastSeenAt == null
                      ? null
                      : DateFormat(
                          'dd/MM HH:mm',
                        ).format(device.lastSeenAt!.toLocal());
                  return Container(
                    width: 190,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      color: AppColors.surfaceSoft,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.sensors_rounded,
                          size: 17,
                          color: isOnline
                              ? AppColors.safeGreen
                              : AppColors.warnAmber,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary,
                                ),
                              ),
                              Text(
                                '$activity${lastSeen == null ? '' : ' • $lastSeen'}',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  fontSize: 10,
                                  color: AppColors.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 4),
                        Container(
                          width: 7,
                          height: 7,
                          decoration: BoxDecoration(
                            color: isOnline
                                ? AppColors.safeGreen
                                : AppColors.warnAmber,
                            shape: BoxShape.circle,
                          ),
                        ),
                      ],
                    ),
                  );
                },
              ),
            ),
        ],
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
