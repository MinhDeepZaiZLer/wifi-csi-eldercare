import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/config/app_config.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../care/presentation/providers/care_provider.dart';
import '../../../device/presentation/providers/device_provider.dart';
import '../../../event/presentation/pages/monitor_page.dart';
import '../../../event/presentation/providers/event_provider.dart';
import '../../../medication/presentation/pages/medication_page.dart';
import '../../../medication/presentation/providers/medication_provider.dart';
import '../../../monitoring/presentation/providers/monitoring_provider.dart';
import '../../../notification/presentation/providers/notification_provider.dart';
import '../../../care/presentation/pages/care_hub_page.dart';
import 'home_dashboard_page.dart';

class MainShellPage extends ConsumerStatefulWidget {
  const MainShellPage({super.key});

  @override
  ConsumerState<MainShellPage> createState() => _MainShellPageState();
}

class _MainShellPageState extends ConsumerState<MainShellPage> {
  int _index = 0;
  Timer? _pollingTimer;
  StreamSubscription<Map<String, dynamic>>? _monitoringSubscription;
  String? _streamElderlyId;

  @override
  void initState() {
    super.initState();
    Future.microtask(_bootstrap);
    _pollingTimer = Timer.periodic(
      AppConfig.pollingInterval,
      (_) => _pollActiveElderlyData(),
    );
  }

  @override
  void dispose() {
    _pollingTimer?.cancel();
    _monitoringSubscription?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    ref.invalidate(devicesProvider);
    await ref.read(careProvider.notifier).loadElderlyProfiles();
    if (!mounted) return;
    final elderly = ref.read(careProvider).selectedElderly;
    if (elderly != null) {
      _connectToMonitoringStream(elderly.id);
    }
    await ref.read(notificationProvider.notifier).load();
    if (!mounted) return;
    await _pollActiveElderlyData();
  }

  Future<void> _pollActiveElderlyData() async {
    final elderly = ref.read(careProvider).selectedElderly;
    if (elderly == null) return;
    await Future.wait([
      ref
          .read(monitoringProvider.notifier)
          .load(
            elderly.id,
            activityFilter: ref.read(monitoringProvider).selectedActivityFilter,
          ),
      ref.read(eventProvider.notifier).load(elderly.id),
      ref.read(medicationProvider.notifier).load(elderly.id),
      ref.read(notificationProvider.notifier).load(),
    ]);
  }

  void _connectToMonitoringStream(String elderlyId) {
    if (_streamElderlyId == elderlyId) return;
    _streamElderlyId = elderlyId;
    _monitoringSubscription?.cancel();
    _monitoringSubscription = ref
        .read(monitoringRemoteDataSourceProvider)
        .watchElderlyUpdates(elderlyId)
        .listen(
          (update) {
            if (!mounted ||
                ref.read(careProvider).selectedElderly?.id != elderlyId) {
              return;
            }
            if (update['type'] == 'FALL_ALERT') {
              _pollActiveElderlyData();
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                  content: Text(
                    'Cảnh báo: phát hiện dấu hiệu té ngã. Vui lòng kiểm tra ngay.',
                  ),
                  duration: Duration(seconds: 6),
                ),
              );
              return;
            }
            ref
                .read(monitoringProvider.notifier)
                .load(
                  elderlyId,
                  activityFilter: ref
                      .read(monitoringProvider)
                      .selectedActivityFilter,
                );
          },
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('Monitoring realtime stream stopped: $error');
          },
        );
  }

  @override
  Widget build(BuildContext context) {
    // Reload dependent data whenever selectedElderly changes
    ref.listen<String?>(careProvider.select((s) => s.selectedElderly?.id), (
      prev,
      next,
    ) {
      if (next != null && next != prev) {
        _connectToMonitoringStream(next);
        _pollActiveElderlyData();
      } else if (next == null && prev != null) {
        _streamElderlyId = null;
        _monitoringSubscription?.cancel();
        _monitoringSubscription = null;
      }
    });

    final alertCount = ref.watch(eventProvider).activeAlertCount;

    final pages = [
      HomeDashboardPage(
        onOpenMedsTab: () => setState(() => _index = 2),
        onOpenMonitorTab: () => setState(() => _index = 1),
      ),
      const MonitorPage(),
      const MedicationPage(),
      const CareHubPage(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: pages),
      bottomNavigationBar: Container(
        decoration: const BoxDecoration(
          color: AppColors.surface,
          border: Border(top: BorderSide(color: AppColors.border)),
        ),
        child: NavigationBar(
          height: 68,
          backgroundColor: AppColors.surface,
          indicatorColor: AppColors.pastelBlueMid,
          selectedIndex: _index,
          onDestinationSelected: (i) => setState(() => _index = i),
          labelBehavior: NavigationDestinationLabelBehavior.alwaysShow,
          destinations: [
            const NavigationDestination(
              icon: Icon(Icons.home_outlined),
              selectedIcon: Icon(
                Icons.home_rounded,
                color: AppColors.primaryBlue,
              ),
              label: 'Trang chủ',
            ),
            NavigationDestination(
              icon: Badge(
                isLabelVisible: alertCount > 0,
                label: Text('$alertCount'),
                child: const Icon(Icons.sensors_outlined),
              ),
              selectedIcon: Badge(
                isLabelVisible: alertCount > 0,
                label: Text('$alertCount'),
                child: const Icon(
                  Icons.sensors_rounded,
                  color: AppColors.primaryBlue,
                ),
              ),
              label: 'Giám sát',
            ),
            const NavigationDestination(
              icon: Icon(Icons.medication_outlined),
              selectedIcon: Icon(
                Icons.medication_rounded,
                color: AppColors.primaryBlue,
              ),
              label: 'Thuốc',
            ),
            const NavigationDestination(
              icon: Icon(Icons.tune_outlined),
              selectedIcon: Icon(
                Icons.tune_rounded,
                color: AppColors.primaryBlue,
              ),
              label: 'Cài đặt',
            ),
          ],
        ),
      ),
    );
  }
}
