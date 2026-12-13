import 'package:flutter_test/flutter_test.dart';
import 'package:medtime_plus/models/medicine_model.dart';
import 'package:medtime_plus/models/symptom_log_model.dart';
import 'package:medtime_plus/models/user_model.dart';
import 'package:medtime_plus/models/vitals_log_model.dart';
import 'package:medtime_plus/services/report_service.dart';
import 'package:medtime_plus/services/statistics_service.dart';

UserProfile _profile({String name = 'Sara Ali'}) => UserProfile(
  id: 1,
  name: name,
  email: 'sara@example.com',
  age: 34,
  relation: 'self',
  emergencyContact: 'Ali 0100 000 000',
  bloodGroup: 'O+',
  createdAt: DateTime(2026, 1, 5),
);

ReportData _data({
  String name = 'Sara Ali',
  List<ReportMedicine> medicines = const [],
  List<MedicineAdherence> medicineAdherence = const [],
  List<VitalsLog> vitals = const [],
  List<SymptomLog> symptoms = const [],
  Map<int, String> medicineNames = const {},
  DoseStatistics adherence = const DoseStatistics(
    taken: 0,
    missed: 0,
    skipped: 0,
  ),
}) => ReportData(
  profile: _profile(name: name),
  start: DateTime(2026, 11, 1),
  end: DateTime(2026, 11, 30),
  generatedAt: DateTime(2026, 12, 13, 9, 30),
  medicines: medicines,
  adherence: adherence,
  medicineAdherence: medicineAdherence,
  vitals: vitals,
  symptoms: symptoms,
  medicineNames: medicineNames,
);

Medicine _medicine({
  int id = 1,
  String name = 'Panadol',
  String? strength = '500 mg',
  bool isActive = true,
  bool isAsNeeded = false,
  String scheduleType = Medicine.fixedSchedule,
  int? intervalHours,
  String? weekdays,
  DateTime? startDate,
  DateTime? endDate,
}) => Medicine(
  id: id,
  name: name,
  strength: strength,
  type: 'Tablet',
  instructions: 'Take after food',
  startDate: startDate,
  endDate: endDate,
  stockQuantity: 24,
  stockUnit: 'tablets',
  doseQuantity: 1,
  lowStockThreshold: 5,
  isActive: isActive,
  scheduleType: scheduleType,
  intervalHours: intervalHours,
  weekdays: weekdays,
  isAsNeeded: isAsNeeded,
  createdAt: DateTime(2026, 1, 6),
);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Date and number formatting is stable and unambiguous', () {
    expect(ReportService.formatDate(DateTime(2026, 12, 13)), '13 Dec 2026');
    expect(
      ReportService.formatDateTime(DateTime(2026, 12, 13, 8, 5)),
      '13 Dec 2026, 08:05',
    );
    expect(
      ReportService.formatRange(DateTime(2026, 11, 1), DateTime(2026, 11, 30)),
      '1 Nov 2026 - 30 Nov 2026',
    );
    expect(ReportService.formatNumber(24), '24');
    expect(ReportService.formatNumber(22.50), '22.5');
    expect(ReportService.formatNumber(0.25), '0.25');
  });

  test('The report includes both end dates in the day count', () {
    expect(_data().dayCount, 30);
    expect(
      ReportService.dayCountBetween(
        DateTime(2026, 11, 1),
        DateTime(2026, 11, 1, 23, 59),
      ),
      1,
    );
    expect(
      ReportService.dayCountBetween(
        DateTime(2026, 12, 31),
        DateTime(2027, 1, 1),
      ),
      2,
    );
    expect(
      ReportService.dayCountBetween(
        DateTime(2028, 2, 28),
        DateTime(2028, 3, 1),
      ),
      3,
    );
  });

  test('File names are readable and safe', () {
    expect(
      ReportService.fileNameFor(_data(name: 'Sara Ali')),
      'medtime-report-sara-ali-2026-11-01-to-2026-11-30.pdf',
    );
    expect(
      ReportService.fileNameFor(_data(name: '  Ahmed / Mariam  ')),
      'medtime-report-ahmed-mariam-2026-11-01-to-2026-11-30.pdf',
    );
    expect(
      ReportService.fileNameFor(_data(name: 'أحمد')),
      'medtime-report-profile-2026-11-01-to-2026-11-30.pdf',
    );
  });

  test(
    'Builds a PDF containing the profile, medicines, vitals and symptoms',
    () async {
      final data = _data(
        medicines: [
          ReportMedicine(
            medicine: _medicine(
              startDate: DateTime(2026, 11, 1),
              endDate: DateTime(2026, 11, 10),
              weekdays: '1,3,5',
            ),
            reminderTimes: const ['08:00', '20:00'],
          ),
          ReportMedicine(
            medicine: _medicine(
              id: 2,
              name: 'Aspirin',
              strength: null,
              isActive: false,
              isAsNeeded: true,
            ),
            reminderTimes: const [],
          ),
          ReportMedicine(
            medicine: _medicine(
              id: 3,
              name: 'Metformin',
              scheduleType: Medicine.intervalSchedule,
              intervalHours: 8,
            ),
            reminderTimes: const [],
          ),
        ],
        medicineAdherence: const [
          MedicineAdherence(
            medicineId: 1,
            medicineName: 'Panadol',
            statistics: DoseStatistics(taken: 30, missed: 1, skipped: 0),
          ),
          MedicineAdherence(
            medicineId: 2,
            medicineName: 'Aspirin',
            statistics: DoseStatistics(taken: 8, missed: 2, skipped: 1),
          ),
        ],
        adherence: const DoseStatistics(taken: 48, missed: 3, skipped: 1),
        vitals: [
          VitalsLog(
            id: 1,
            recordedAt: DateTime(2026, 11, 2, 8, 15),
            vitalType: 'blood_pressure',
            value: 120,
            secondaryValue: 80,
            createdAt: DateTime(2026, 11, 2, 8, 15),
          ),
          VitalsLog(
            id: 2,
            recordedAt: DateTime(2026, 11, 3, 7, 30),
            vitalType: 'weight',
            value: 72.5,
            note: 'Morning reading',
            createdAt: DateTime(2026, 11, 3, 7, 30),
          ),
          VitalsLog(
            id: 3,
            recordedAt: DateTime(2026, 11, 4, 7, 30),
            vitalType: 'heart_rate',
            value: 108,
            createdAt: DateTime(2026, 11, 4, 7, 30),
          ),
        ],
        symptoms: [
          SymptomLog(
            id: 1,
            medicineId: 1,
            symptom: 'Headache',
            severity: 3,
            recordedAt: DateTime(2026, 11, 5, 14, 0),
            note: 'After lunch',
            createdAt: DateTime(2026, 11, 5, 14, 0),
          ),
          SymptomLog(
            id: 2,
            medicineId: 99,
            symptom: 'Nausea',
            severity: 2,
            recordedAt: DateTime(2026, 11, 6, 9, 0),
            createdAt: DateTime(2026, 11, 6, 9, 0),
          ),
        ],
        medicineNames: const {1: 'Panadol', 2: 'Aspirin', 3: 'Metformin'},
      );

      final bytes = await ReportService().buildPdf(data);

      expect(bytes.length, greaterThan(2000));
      expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    },
  );

  test('Builds an empty report with the no-records notes', () async {
    final bytes = await ReportService().buildPdf(_data());

    expect(bytes.length, greaterThan(1200));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('Builds a PDF for Arabic names, medicines and notes', () async {
    final data = _data(
      name: 'أحمد علي',
      medicines: [
        ReportMedicine(
          medicine: _medicine(name: 'باراسيتامول', strength: null),
          reminderTimes: const ['08:00'],
        ),
      ],
      medicineNames: const {1: 'باراسيتامول'},
      symptoms: [
        SymptomLog(
          id: 1,
          medicineId: 1,
          symptom: 'صداع',
          severity: 2,
          recordedAt: DateTime(2026, 11, 5, 14, 0),
          note: 'بعد الغداء',
          createdAt: DateTime(2026, 11, 5, 14, 0),
        ),
      ],
      medicineAdherence: const [
        MedicineAdherence(
          medicineId: 1,
          medicineName: 'باراسيتامول',
          statistics: DoseStatistics(taken: 3, missed: 0, skipped: 0),
        ),
      ],
    );

    final bytes = await ReportService().buildPdf(data);

    expect(bytes.length, greaterThan(2000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });

  test('Builds a long report across several pages', () async {
    final symptoms = [
      for (var index = 0; index < 90; index++)
        SymptomLog(
          id: index + 1,
          symptom: 'Symptom ${index + 1} with a longer description that wraps',
          severity: index % 5 + 1,
          recordedAt: DateTime(2026, 11, 1, 9).add(Duration(hours: index)),
          note: 'Note ${index + 1}',
          createdAt: DateTime(2026, 11, 1),
        ),
    ];
    final vitals = [
      for (var index = 0; index < 60; index++)
        VitalsLog(
          id: index + 1,
          recordedAt: DateTime(2026, 11, 1, 8).add(Duration(days: index)),
          vitalType: 'blood_glucose',
          value: 90 + index.toDouble(),
          createdAt: DateTime(2026, 11, 1),
        ),
    ];

    final bytes = await ReportService().buildPdf(
      _data(symptoms: symptoms, vitals: vitals),
    );

    expect(bytes.length, greaterThan(4000));
    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
  });
}
