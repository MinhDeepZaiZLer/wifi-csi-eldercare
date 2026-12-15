import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/care_mascot.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../domain/entities/event_entities.dart';
import '../providers/event_provider.dart';

class FallEventDetailPage extends ConsumerStatefulWidget {
  final String eventId;
  final String elderlyId;

  const FallEventDetailPage({
    super.key,
    required this.eventId,
    required this.elderlyId,
  });

  @override
  ConsumerState<FallEventDetailPage> createState() =>
      _FallEventDetailPageState();
}

class _FallEventDetailPageState extends ConsumerState<FallEventDetailPage> {
  FallEventDetailEntity? _detail;
  bool _loading = true;
  bool _acting = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    final res = await ref
        .read(eventRepositoryProvider)
        .getFallEventDetail(widget.eventId);
    if (!mounted) return;
    res.when(
      success: (d) => setState(() {
        _detail = d;
        _loading = false;
      }),
      failure: (f) => setState(() {
        _error = f.message;
        _loading = false;
      }),
    );
  }

  Future<void> _handleAction(Future<String?> Function() action) async {
    setState(() => _acting = true);
    final err = await action();
    if (!mounted) return;
    setState(() => _acting = false);
    if (err != null) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(err)));
    } else {
      await _load();
    }
  }

  @override
  Widget build(BuildContext context) {
    final event = _detail?.event;
    final isAlert = event != null && (event.isPending || event.isConfirmed);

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
                      'Chi tiết sự kiện té ngã',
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
              child: _loading
                  ? const LoadingView()
                  : _error != null
                      ? Padding(
                          padding: const EdgeInsets.all(20),
                          child: ErrorRetryView(
                              message: _error!, onRetry: _load),
                        )
                      : SingleChildScrollView(
                          padding: const EdgeInsets.all(20),
                          child: Column(
                            children: [
                              CareMascot(
                                mood: isAlert
                                    ? MascotMood.alert
                                    : MascotMood.happy,
                                size: 96,
                              ),
                              const SizedBox(height: 8),
                              FokuCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Row(
                                      mainAxisAlignment:
                                          MainAxisAlignment.spaceBetween,
                                      children: [
                                        const Text(
                                          'Trạng thái hiện tại',
                                          style: TextStyle(
                                            color: AppColors.textSecondary,
                                            fontWeight: FontWeight.w600,
                                          ),
                                        ),
                                        _StatusBadge(status: event!.status),
                                      ],
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      'Mức độ: ${event.severity}',
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 16,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(
                                      'Phát hiện lúc: ${event.detectedAt != null ? DateFormat('dd/MM/yyyy HH:mm:ss').format(event.detectedAt!.toLocal()) : '-'}',
                                      style: Theme.of(context)
                                          .textTheme
                                          .bodyMedium,
                                    ),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 16),
                              FokuCard(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Lịch sử chuyển trạng thái',
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleMedium,
                                    ),
                                    const SizedBox(height: 12),
                                    if (_detail!.transitions.isEmpty)
                                      const Text('Chưa có lịch sử chuyển đổi.')
                                    else
                                      ..._detail!.transitions.map((t) {
                                        final timeStr = t.changedAt != null
                                            ? DateFormat('dd/MM HH:mm:ss')
                                                .format(t.changedAt!.toLocal())
                                            : '';
                                        return Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 10),
                                          child: Row(
                                            children: [
                                              const Icon(
                                                Icons.circle,
                                                size: 8,
                                                color: AppColors.primaryBlue,
                                              ),
                                              const SizedBox(width: 10),
                                              Expanded(
                                                child: Text(
                                                  '${t.fromStatus ?? 'NEW'} → ${t.toStatus}',
                                                  style: const TextStyle(
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ),
                                              Text(
                                                timeStr,
                                                style: const TextStyle(
                                                  fontSize: 12,
                                                  color: AppColors.textMuted,
                                                ),
                                              ),
                                            ],
                                          ),
                                        );
                                      }),
                                  ],
                                ),
                              ),
                              const SizedBox(height: 20),
                              if (event.isPending) ...[
                                NavyCtaButton(
                                  label: 'Xác nhận đúng là té ngã',
                                  backgroundColor: AppColors.dangerRed,
                                  isLoading: _acting,
                                  onPressed: () => _handleAction(
                                    () => ref
                                        .read(eventProvider.notifier)
                                        .confirmFall(
                                            event.id, widget.elderlyId),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                OutlinedButton(
                                  style: OutlinedButton.styleFrom(
                                    minimumSize:
                                        const Size(double.infinity, 50),
                                    shape: RoundedRectangleBorder(
                                      borderRadius: BorderRadius.circular(18),
                                    ),
                                  ),
                                  onPressed: _acting
                                      ? null
                                      : () => _handleAction(
                                            () => ref
                                                .read(eventProvider.notifier)
                                                .falseAlarmFall(
                                                    event.id, widget.elderlyId),
                                          ),
                                  child: const Text('Báo động giả (False Alarm)'),
                                ),
                              ] else if (event.isConfirmed) ...[
                                NavyCtaButton(
                                  label: 'Đánh dấu đã xử lý (Resolve)',
                                  backgroundColor: AppColors.safeGreen,
                                  isLoading: _acting,
                                  onPressed: () => _handleAction(
                                    () => ref
                                        .read(eventProvider.notifier)
                                        .resolveFall(
                                            event.id, widget.elderlyId),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  final String status;
  const _StatusBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    Color bg = AppColors.infoBlueSoft;
    Color fg = AppColors.primaryBlue;
    if (status == 'PENDING_CONFIRMATION' || status == 'CONFIRMED') {
      bg = AppColors.dangerRedSoft;
      fg = AppColors.dangerRed;
    } else if (status == 'RESOLVED') {
      bg = AppColors.safeGreenSoft;
      fg = AppColors.safeGreen;
    } else if (status == 'FALSE_ALARM') {
      bg = AppColors.warnAmberSoft;
      fg = AppColors.warnAmber;
    }
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        status,
        style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w700, color: fg),
      ),
    );
  }
}
