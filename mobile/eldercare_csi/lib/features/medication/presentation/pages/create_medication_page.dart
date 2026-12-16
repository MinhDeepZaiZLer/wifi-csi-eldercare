import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/care_mascot.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../domain/entities/medication_entities.dart';
import '../../domain/repositories/medication_repository.dart';
import '../providers/medication_provider.dart';

/// Styled directly after the right-hand screen in the reference UI:
/// The same form is used to create and edit a medication schedule.
class CreateMedicationPage extends ConsumerStatefulWidget {
  final String elderlyId;
  final MedicationScheduleEntity? schedule;

  const CreateMedicationPage({
    super.key,
    required this.elderlyId,
    this.schedule,
  });

  @override
  ConsumerState<CreateMedicationPage> createState() =>
      _CreateMedicationPageState();
}

class _CreateMedicationPageState extends ConsumerState<CreateMedicationPage> {
  final _nameCtrl = TextEditingController();
  final _dosageCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  static const _quickMedicines = [
    (label: 'Huyết áp', icon: Icons.favorite_rounded),
    (label: 'Tiểu đường', icon: Icons.water_drop_rounded),
    (label: 'Tim mạch', icon: Icons.monitor_heart_rounded),
    (label: 'Vitamin', icon: Icons.medication_rounded),
  ];

  static const _presetTimes = ['07:00', '12:00', '18:00', '21:00'];

  String? _selectedPreset;
  final Set<String> _selectedTimes = {'07:00', '18:00'};
  final Map<String, String?> _repeatRules = {};
  final Set<String> _existingReminderTimes = {};
  late DateTime _startDate;
  DateTime? _endDate;
  bool _isActive = true;
  bool _saving = false;

  bool get _isEditing => widget.schedule != null;

  @override
  void initState() {
    super.initState();
    final schedule = widget.schedule;
    _startDate = DateTime.tryParse(schedule?.startDate ?? '') ?? DateTime.now();
    _endDate = DateTime.tryParse(schedule?.endDate ?? '');
    if (schedule == null) return;

    _nameCtrl.text = schedule.medicineName;
    _dosageCtrl.text = schedule.dosage ?? '';
    _instructionsCtrl.text = schedule.instructions ?? '';
    _isActive = schedule.status == 'ACTIVE';
    _selectedTimes.clear();
    for (final reminder in schedule.reminders) {
      final time = reminder.displayTime;
      _existingReminderTimes.add(time);
      _repeatRules[time] = reminder.repeatRule;
      if (reminder.enabled) {
        _selectedTimes.add(time);
      }
    }
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dosageCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool isEndDate}) async {
    final initialDate = isEndDate ? (_endDate ?? _startDate) : _startDate;
    final picked = await showDatePicker(
      context: context,
      initialDate: initialDate,
      firstDate: DateTime(2000),
      lastDate: DateTime(2100),
    );
    if (picked == null) return;
    setState(() {
      if (isEndDate) {
        _endDate = picked;
      } else {
        _startDate = picked;
      }
    });
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: _selectedTimes.isEmpty
          ? const TimeOfDay(hour: 8, minute: 0)
          : TimeOfDay(
              hour: int.parse(_selectedTimes.first.substring(0, 2)),
              minute: int.parse(_selectedTimes.first.substring(3, 5)),
            ),
    );
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() => _selectedTimes.add('$hh:$mm'));
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    final dosage = _dosageCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Vui lòng nhập tên thuốc')));
      return;
    }
    if (_selectedTimes.isEmpty && _isActive) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chọn ít nhất 1 khung giờ nhắc')),
      );
      return;
    }
    if (_endDate != null && _endDate!.isBefore(_startDate)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Ngày kết thúc phải sau ngày bắt đầu')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final reminders = [
        for (final time in _existingReminderTimes)
          ReminderInput(
            time: time,
            repeatRule: _repeatRules[time] ?? 'DAILY',
            enabled: _selectedTimes.contains(time),
          ),
        for (final time in _selectedTimes.where(
          (time) => !_existingReminderTimes.contains(time),
        ))
          ReminderInput(time: time),
      ]..sort((a, b) => a.time.compareTo(b.time));
      final startDate = DateFormat('yyyy-MM-dd').format(_startDate);
      final endDate = _endDate == null
          ? null
          : DateFormat('yyyy-MM-dd').format(_endDate!);
      final notifier = ref.read(medicationProvider.notifier);
      final err = _isEditing
          ? await notifier.updateSchedule(
              scheduleId: widget.schedule!.id,
              elderlyId: widget.elderlyId,
              medicineName: name,
              dosage: dosage.isEmpty ? null : dosage,
              instructions: _instructionsCtrl.text.trim().isEmpty
                  ? null
                  : _instructionsCtrl.text.trim(),
              startDate: startDate,
              endDate: endDate,
              timezone: widget.schedule!.timezone ?? 'Asia/Ho_Chi_Minh',
              status: _isActive
                  ? 'ACTIVE'
                  : widget.schedule!.status == 'ACTIVE'
                  ? 'PAUSED'
                  : widget.schedule!.status,
              reminders: reminders,
            )
          : await notifier.createSchedule(
              elderlyId: widget.elderlyId,
              medicineName: name,
              dosage: dosage.isEmpty ? null : dosage,
              instructions: _instructionsCtrl.text.trim().isEmpty
                  ? null
                  : _instructionsCtrl.text.trim(),
              startDate: startDate,
              endDate: endDate,
              reminders: reminders,
            );

      if (!mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text(err)));
      } else {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              _isEditing
                  ? 'Không thể cập nhật lịch: $e'
                  : 'Không thể tạo lịch: $e',
            ),
          ),
        );
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTimes = {
      ..._presetTimes,
      ..._selectedTimes,
      ..._existingReminderTimes,
    }.toList()..sort();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: [
                  const CircleBackButton(),
                  Expanded(
                    child: Text(
                      _isEditing ? 'Chỉnh sửa lịch' : 'Tạo lịch uống thuốc',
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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
                child: Column(
                  children: [
                    Text(
                      _isEditing
                          ? 'Cập nhật thông tin và thời gian nhắc thuốc.'
                          : 'CareBot sẽ nhắc đúng giờ mỗi ngày!',
                      style: TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 13.5,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 6),
                    // Mascot peeking over the top card (like the reference image!)
                    Stack(
                      clipBehavior: Clip.none,
                      alignment: Alignment.topCenter,
                      children: [
                        Padding(
                          padding: const EdgeInsets.only(top: 66),
                          child: FokuCard(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  _isEditing
                                      ? 'Thông tin thuốc'
                                      : 'Loại thuốc cần nhắc?',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                if (!_isEditing) ...[
                                  const SizedBox(height: 12),
                                  Wrap(
                                    spacing: 8,
                                    runSpacing: 8,
                                    children: _quickMedicines.map((m) {
                                      final selected =
                                          _selectedPreset == m.label;
                                      return FokuChip(
                                        label: m.label,
                                        icon: m.icon,
                                        selected: selected,
                                        onTap: () {
                                          setState(() {
                                            _selectedPreset = m.label;
                                            _nameCtrl.text = 'Thuốc ${m.label}';
                                          });
                                        },
                                      );
                                    }).toList(),
                                  ),
                                  const SizedBox(height: 14),
                                ] else
                                  const SizedBox(height: 14),
                                TextField(
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Tên thuốc',
                                    hintText: 'VD: Amlodipine 5mg',
                                    prefixIcon: Icon(Icons.medication_rounded),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _dosageCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Liều lượng mỗi lần',
                                    hintText: 'VD: 1 viên, 5 ml',
                                    prefixIcon: Icon(Icons.scale_rounded),
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _instructionsCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Hướng dẫn (tuỳ chọn)',
                                    hintText: 'VD: Uống sau ăn sáng',
                                    prefixIcon: Icon(Icons.notes_rounded),
                                  ),
                                  minLines: 1,
                                  maxLines: 2,
                                ),
                              ],
                            ),
                          ),
                        ),
                        const IgnorePointer(
                          child: CareMascot(mood: MascotMood.happy, size: 92),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Duration and reminder times.
                    FokuCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Row(
                            children: [
                              const Icon(
                                Icons.calendar_month_rounded,
                                color: AppColors.primaryBlue,
                              ),
                              const SizedBox(width: 8),
                              Text(
                                'Thời gian sử dụng',
                                style: Theme.of(context).textTheme.titleMedium,
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: _DatePickerTile(
                                  label: 'Bắt đầu',
                                  value: DateFormat(
                                    'dd/MM/yyyy',
                                  ).format(_startDate),
                                  onTap: () => _pickDate(isEndDate: false),
                                ),
                              ),
                              const SizedBox(width: 10),
                              Expanded(
                                child: _DatePickerTile(
                                  label: 'Kết thúc',
                                  value: _endDate == null
                                      ? 'Không giới hạn'
                                      : DateFormat(
                                          'dd/MM/yyyy',
                                        ).format(_endDate!),
                                  onTap: () => _pickDate(isEndDate: true),
                                  onClear: _endDate == null
                                      ? null
                                      : () => setState(() => _endDate = null),
                                ),
                              ),
                            ],
                          ),
                          if (_isEditing) ...[
                            const Divider(height: 26),
                            Row(
                              children: [
                                const Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        'Lịch đang hoạt động',
                                        style: TextStyle(
                                          fontWeight: FontWeight.w600,
                                        ),
                                      ),
                                      Text(
                                        'Tắt để tạm dừng nhắc thuốc',
                                        style: TextStyle(
                                          fontSize: 12,
                                          color: AppColors.textSecondary,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                Switch(
                                  value: _isActive,
                                  onChanged: (value) =>
                                      setState(() => _isActive = value),
                                ),
                              ],
                            ),
                          ],
                          const Divider(height: 26),
                          Row(
                            children: [
                              const Icon(
                                Icons.notifications_active_outlined,
                                color: AppColors.primaryBlue,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  'Khung giờ nhắc',
                                  style: Theme.of(
                                    context,
                                  ).textTheme.titleMedium,
                                ),
                              ),
                              Text(
                                '${_selectedTimes.length} khung giờ',
                                style: const TextStyle(
                                  color: AppColors.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              ...allTimes.map((t) {
                                final selected = _selectedTimes.contains(t);
                                return FokuChip(
                                  label: t,
                                  selected: selected,
                                  onTap: () {
                                    setState(() {
                                      if (selected) {
                                        _selectedTimes.remove(t);
                                      } else {
                                        _selectedTimes.add(t);
                                      }
                                    });
                                  },
                                );
                              }),
                              ActionChip(
                                avatar: const Icon(Icons.add_rounded, size: 16),
                                label: const Text('Thêm giờ'),
                                onPressed: _pickCustomTime,
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(20),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    NavyCtaButton(
                      label: _isEditing
                          ? 'Lưu thay đổi'
                          : 'Tạo lịch nhắc thuốc',
                      isLoading: _saving,
                      onPressed: _save,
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
}

class _DatePickerTile extends StatelessWidget {
  final String label;
  final String value;
  final VoidCallback onTap;
  final VoidCallback? onClear;

  const _DatePickerTile({
    required this.label,
    required this.value,
    required this.onTap,
    this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.background,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: const TextStyle(
                        color: AppColors.textSecondary,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      value,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                      ),
                    ),
                  ],
                ),
              ),
              if (onClear != null)
                IconButton(
                  visualDensity: VisualDensity.compact,
                  constraints: const BoxConstraints.tightFor(
                    width: 28,
                    height: 28,
                  ),
                  onPressed: onClear,
                  icon: const Icon(Icons.close_rounded, size: 16),
                )
              else
                const Icon(
                  Icons.calendar_today_rounded,
                  color: AppColors.textMuted,
                  size: 16,
                ),
            ],
          ),
        ),
      ),
    );
  }
}
