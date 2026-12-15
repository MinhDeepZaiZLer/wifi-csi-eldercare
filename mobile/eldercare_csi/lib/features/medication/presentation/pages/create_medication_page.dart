import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/care_mascot.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../domain/repositories/medication_repository.dart';
import '../providers/medication_provider.dart';

/// Styled directly after the right-hand screen in the reference UI:
/// Top circular back button + centered title + peeking mascot + chip selector +
/// `- / +` stepper + time chips + deep navy CTA at the bottom.
class CreateMedicationPage extends ConsumerStatefulWidget {
  final String elderlyId;

  const CreateMedicationPage({super.key, required this.elderlyId});

  @override
  ConsumerState<CreateMedicationPage> createState() =>
      _CreateMedicationPageState();
}

class _CreateMedicationPageState extends ConsumerState<CreateMedicationPage> {
  final _nameCtrl = TextEditingController();
  final _instructionsCtrl = TextEditingController();

  static const _quickMedicines = [
    (label: 'Huyết áp', icon: Icons.favorite_rounded),
    (label: 'Tiểu đường', icon: Icons.water_drop_rounded),
    (label: 'Tim mạch', icon: Icons.monitor_heart_rounded),
    (label: 'Vitamin', icon: Icons.medication_rounded),
  ];

  static const _presetTimes = ['07:00', '12:00', '18:00', '21:00'];

  String? _selectedPreset;
  int _dosageCount = 1;
  final Set<String> _selectedTimes = {'07:00', '18:00'};
  bool _saving = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _instructionsCtrl.dispose();
    super.dispose();
  }

  Future<void> _pickCustomTime() async {
    final picked = await showTimePicker(
      context: context,
      initialTime: const TimeOfDay(hour: 8, minute: 0),
    );
    if (picked != null) {
      final hh = picked.hour.toString().padLeft(2, '0');
      final mm = picked.minute.toString().padLeft(2, '0');
      setState(() => _selectedTimes.add('$hh:$mm'));
    }
  }

  Future<void> _save() async {
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Vui lòng nhập tên thuốc')),
      );
      return;
    }
    if (_selectedTimes.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Chọn ít nhất 1 khung giờ nhắc')),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      final today = DateFormat('yyyy-MM-dd').format(DateTime.now());
      final err = await ref.read(medicationProvider.notifier).createSchedule(
            elderlyId: widget.elderlyId,
            medicineName: name,
            dosage: '$_dosageCount viên',
            instructions: _instructionsCtrl.text.trim(),
            startDate: today,
            reminders: _selectedTimes
                .map((t) => ReminderInput(time: t, repeatRule: 'DAILY'))
                .toList(),
          );

      if (!mounted) return;
      if (err != null) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(err)));
      } else {
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Không thể tạo lịch: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final allTimes = {..._presetTimes, ..._selectedTimes}.toList()..sort();

    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
              child: Row(
                children: [
                  const CircleBackButton(),
                  const Expanded(
                    child: Text(
                      'Tạo lịch uống thuốc',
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
                    const Text(
                      'CareBot sẽ nhắc đúng giờ mỗi ngày!',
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
                                const Text(
                                  'Loại thuốc cần nhắc?',
                                  style: TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: _quickMedicines.map((m) {
                                    final selected = _selectedPreset == m.label;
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
                                TextField(
                                  controller: _nameCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Tên thuốc chi tiết',
                                    hintText: 'VD: Amlodipine 5mg',
                                  ),
                                ),
                                const SizedBox(height: 10),
                                TextField(
                                  controller: _instructionsCtrl,
                                  decoration: const InputDecoration(
                                    labelText: 'Hướng dẫn (tuỳ chọn)',
                                    hintText: 'VD: Uống sau ăn sáng',
                                  ),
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

                    // Dosage stepper + Time chips card (like Focus time card)
                    FokuCard(
                      child: Column(
                        children: [
                          const Text(
                            'Liều lượng mỗi lần',
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              _CircleStepButton(
                                icon: Icons.remove_rounded,
                                onTap: () {
                                  if (_dosageCount > 1) {
                                    setState(() => _dosageCount--);
                                  }
                                },
                              ),
                              const SizedBox(width: 28),
                              Column(
                                children: [
                                  Text(
                                    '$_dosageCount',
                                    style: const TextStyle(
                                      fontSize: 30,
                                      fontWeight: FontWeight.w800,
                                    ),
                                  ),
                                  const Text(
                                    'viên',
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: AppColors.textSecondary,
                                    ),
                                  ),
                                ],
                              ),
                              const SizedBox(width: 28),
                              _CircleStepButton(
                                icon: Icons.add_rounded,
                                onTap: () => setState(() => _dosageCount++),
                              ),
                            ],
                          ),
                          const SizedBox(height: 18),
                          const Text(
                            'Khung giờ nhắc',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textSecondary,
                            ),
                          ),
                          const SizedBox(height: 10),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            alignment: WrapAlignment.center,
                            children: [
                              ...allTimes.map((t) {
                                final selected = _selectedTimes.contains(t);
                                return FokuChip(
                                  label: t,
                                  selected: selected,
                                  onTap: () {
                                    setState(() {
                                      if (selected &&
                                          _selectedTimes.length > 1) {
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
                      label: 'Lưu lịch uống thuốc',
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

class _CircleStepButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const _CircleStepButton({required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 42,
        height: 42,
        decoration: BoxDecoration(
          color: AppColors.background,
          shape: BoxShape.circle,
          border: Border.all(color: AppColors.border),
        ),
        child: Icon(icon, color: AppColors.textPrimary),
      ),
    );
  }
}
