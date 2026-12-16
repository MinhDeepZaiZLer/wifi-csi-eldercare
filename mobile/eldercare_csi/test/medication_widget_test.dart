import 'package:eldercare_csi/features/medication/domain/entities/medication_entities.dart';
import 'package:eldercare_csi/features/medication/presentation/pages/create_medication_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  testWidgets('edit form is prefilled with the selected medication schedule', (
    tester,
  ) async {
    final schedule = MedicationScheduleEntity(
      id: 'schedule-1',
      elderlyId: 'elderly-1',
      medicineName: 'Amlodipine 5mg',
      dosage: '1 viên',
      instructions: 'Uống sau ăn sáng',
      startDate: '2026-12-16',
      status: 'ACTIVE',
      reminders: const [
        ReminderEntity(
          id: 'reminder-1',
          time: '08:30:00',
          repeatRule: 'DAILY',
          enabled: true,
        ),
      ],
    );

    await tester.pumpWidget(
      ProviderScope(
        child: MaterialApp(
          home: CreateMedicationPage(
            elderlyId: 'elderly-1',
            schedule: schedule,
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.text('Chỉnh sửa lịch'), findsOneWidget);
    expect(find.text('Amlodipine 5mg'), findsOneWidget);
    expect(find.text('1 viên'), findsOneWidget);
    expect(find.text('Uống sau ăn sáng'), findsOneWidget);
    expect(find.text('08:30'), findsOneWidget);
    expect(find.text('Lịch đang hoạt động'), findsOneWidget);
  });
}
