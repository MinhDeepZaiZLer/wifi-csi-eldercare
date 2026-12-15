import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../../shared/widgets/care_mascot.dart';
import '../../../../shared/widgets/foku_card.dart';
import '../../domain/entities/care_entities.dart';
import '../providers/care_provider.dart';

class ElderlyFormPage extends ConsumerStatefulWidget {
  final ElderlyEntity? elderly;

  const ElderlyFormPage({super.key, this.elderly});

  @override
  ConsumerState<ElderlyFormPage> createState() => _ElderlyFormPageState();
}

class _ElderlyFormPageState extends ConsumerState<ElderlyFormPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _dobCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  String _gender = 'FEMALE';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final elderly = widget.elderly;
    if (elderly == null) {
      _dobCtrl.text = '1950-05-15';
      return;
    }
    _nameCtrl.text = elderly.fullName;
    _dobCtrl.text = elderly.dateOfBirth ?? '';
    _phoneCtrl.text = elderly.phone ?? '';
    _notesCtrl.text = elderly.notes ?? '';
    _gender = elderly.gender ?? 'FEMALE';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _dobCtrl.dispose();
    _phoneCtrl.dispose();
    _notesCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    try {
      final elderly = widget.elderly;
      final notifier = ref.read(careProvider.notifier);
      final err = elderly == null
          ? await notifier.createElderly(
              fullName: _nameCtrl.text.trim(),
              dateOfBirth: _dobCtrl.text.trim(),
              gender: _gender,
              phone: _phoneCtrl.text.trim(),
              notes: _notesCtrl.text.trim(),
            )
          : await notifier.updateElderly(
              id: elderly.id,
              fullName: _nameCtrl.text.trim(),
              dateOfBirth: _dobCtrl.text.trim(),
              gender: _gender,
              phone: _phoneCtrl.text.trim(),
              notes: _notesCtrl.text.trim(),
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
        final action = widget.elderly == null ? 'tạo' : 'cập nhật';
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Không thể $action hồ sơ: $e')));
      }
    } finally {
      if (mounted) {
        setState(() => _saving = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 24),
          child: Column(
            children: [
              Row(
                children: [
                  const CircleBackButton(),
                  Expanded(
                    child: Text(
                      widget.elderly == null
                          ? 'Thêm hồ sơ người thân'
                          : 'Chỉnh sửa hồ sơ người thân',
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
              const SizedBox(height: 10),
              const CareMascot(mood: MascotMood.happy, size: 84),
              const SizedBox(height: 10),
              FokuCard(
                child: Form(
                  key: _formKey,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      TextFormField(
                        controller: _nameCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Họ và tên người cao tuổi',
                          hintText: 'VD: Nguyễn Thị Lan',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Vui lòng nhập họ tên'
                            : null,
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _dobCtrl,
                        decoration: const InputDecoration(
                          labelText: 'Ngày sinh (YYYY-MM-DD)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      const Text(
                        'Giới tính',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: AppColors.textSecondary,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          FokuChip(
                            label: 'Nữ',
                            selected: _gender == 'FEMALE',
                            onTap: () => setState(() => _gender = 'FEMALE'),
                          ),
                          const SizedBox(width: 8),
                          FokuChip(
                            label: 'Nam',
                            selected: _gender == 'MALE',
                            onTap: () => setState(() => _gender = 'MALE'),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _phoneCtrl,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Số điện thoại (tuỳ chọn)',
                        ),
                      ),
                      const SizedBox(height: 12),
                      TextFormField(
                        controller: _notesCtrl,
                        maxLines: 2,
                        decoration: const InputDecoration(
                          labelText: 'Ghi chú sức khoẻ (tuỳ chọn)',
                          hintText: 'VD: Tiền sử huyết áp cao',
                        ),
                      ),
                      const SizedBox(height: 20),
                      NavyCtaButton(
                        label: widget.elderly == null
                            ? 'Tạo hồ sơ'
                            : 'Lưu thay đổi',
                        isLoading: _saving,
                        onPressed: _submit,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
