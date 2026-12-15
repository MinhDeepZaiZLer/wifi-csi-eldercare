import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../providers/notification_provider.dart';

class NotificationsPage extends ConsumerStatefulWidget {
  const NotificationsPage({super.key});

  @override
  ConsumerState<NotificationsPage> createState() => _NotificationsPageState();
}

class _NotificationsPageState extends ConsumerState<NotificationsPage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() => ref.read(notificationProvider.notifier).load());
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(notificationProvider);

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
                      'Thông báo',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(width: 40),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: () => ref.read(notificationProvider.notifier).load(),
                child: state.isLoading && state.items.isEmpty
                    ? const LoadingView()
                    : state.items.isEmpty
                        ? ListView(
                            padding: const EdgeInsets.all(20),
                            children: const [
                              EmptyStateView(
                                icon: Icons.notifications_none_rounded,
                                title: 'Chưa có thông báo',
                                subtitle:
                                    'Các cảnh báo té ngã, SOS và nhắc thuốc sẽ hiển thị tại đây.',
                              ),
                            ],
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.all(20),
                            itemCount: state.items.length,
                            separatorBuilder: (_, _) =>
                                const SizedBox(height: 12),
                            itemBuilder: (context, index) {
                              final item = state.items[index];
                              final timeStr = item.createdAt != null
                                  ? DateFormat('dd/MM HH:mm')
                                      .format(item.createdAt!.toLocal())
                                  : '';
                              return FokuCard(
                                color: item.isUnread
                                    ? AppColors.pastelBlueMid
                                    : AppColors.surface,
                                onTap: () {
                                  if (item.isUnread) {
                                    ref
                                        .read(notificationProvider.notifier)
                                        .markAsRead(item.id);
                                  }
                                },
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Container(
                                      padding: const EdgeInsets.all(10),
                                      decoration: BoxDecoration(
                                        color: item.type.contains('FALL') ||
                                                item.type.contains('SOS')
                                            ? AppColors.dangerRedSoft
                                            : AppColors.infoBlueSoft,
                                        shape: BoxShape.circle,
                                      ),
                                      child: Icon(
                                        item.type.contains('MEDICATION')
                                            ? Icons.medication_rounded
                                            : Icons.notifications_active_rounded,
                                        size: 20,
                                        color: item.type.contains('FALL') ||
                                                item.type.contains('SOS')
                                            ? AppColors.dangerRed
                                            : AppColors.primaryBlue,
                                      ),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Row(
                                            children: [
                                              Expanded(
                                                child: Text(
                                                  item.title,
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 15,
                                                  ),
                                                ),
                                              ),
                                              if (item.isUnread)
                                                Container(
                                                  width: 8,
                                                  height: 8,
                                                  decoration:
                                                      const BoxDecoration(
                                                    color:
                                                        AppColors.primaryBlue,
                                                    shape: BoxShape.circle,
                                                  ),
                                                ),
                                            ],
                                          ),
                                          const SizedBox(height: 4),
                                          Text(
                                            item.body,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodyMedium,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            timeStr,
                                            style: const TextStyle(
                                              fontSize: 11.5,
                                              color: AppColors.textMuted,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              );
                            },
                          ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
