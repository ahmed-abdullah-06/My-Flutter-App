import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../models/symptom_log_model.dart';
import '../models/user_model.dart';
import '../models/vitals_log_model.dart';
import '../utils/vital_reference.dart';
import 'medicine_service.dart';
import 'profile_service.dart';
import 'reminder_service.dart';
import 'statistics_service.dart';
import 'symptom_service.dart';
import 'vitals_service.dart';

/// One medicine prepared for the report, with its reminder times.
class ReportMedicine {
  const ReportMedicine({required this.medicine, required this.reminderTimes});

  final Medicine medicine;

  /// Enabled reminder times in `HH:mm`, ascending.
  final List<String> reminderTimes;

  bool get isActive => medicine.isActive;
}

/// Everything the PDF needs for one profile and one date range.
class ReportData {
  const ReportData({
    required this.profile,
    required this.start,
    required this.end,
    required this.generatedAt,
    required this.medicines,
    required this.adherence,
    required this.medicineAdherence,
    required this.vitals,
    required this.symptoms,
    required this.medicineNames,
  });

  final UserProfile profile;

  /// First day included in the report (midnight, local).
  final DateTime start;

  /// Last day included in the report (midnight, local, inclusive).
  final DateTime end;

  final DateTime generatedAt;
  final List<ReportMedicine> medicines;
  final DoseStatistics adherence;
  final List<MedicineAdherence> medicineAdherence;

  /// Newest first, as loaded from [VitalsService].
  final List<VitalsLog> vitals;

  /// Newest first, as loaded from [SymptomService].
  final List<SymptomLog> symptoms;

  /// Medicine id to name, used to label linked symptoms.
  final Map<int, String> medicineNames;

  int get dayCount => ReportService.dayCountBetween(start, end);
}

/// Builds an offline PDF health report and hands it to the system.
///
/// The report only summarises records the user entered. It never interprets
/// them, ranks health, advises on treatment or claims to be a medical record.
/// Generation happens entirely on the device; [shareReport] and
/// [printOrSaveReport] only pass the finished bytes to Android's share and
/// print dialogs.
class ReportService {
  ReportService({
    ProfileService? profileService,
    MedicineService? medicineService,
    ReminderService? reminderService,
    StatisticsService? statisticsService,
    VitalsService? vitalsService,
    SymptomService? symptomService,
  }) : _profileService = profileService ?? ProfileService.instance,
       _medicineService = medicineService ?? MedicineService(),
       _reminderService = reminderService ?? ReminderService(),
       _statisticsService = statisticsService ?? StatisticsService(),
       _vitalsService = vitalsService ?? VitalsService.instance,
       _symptomService = symptomService ?? SymptomService.instance;

  static final ReportService instance = ReportService();

  final ProfileService _profileService;
  final MedicineService _medicineService;
  final ReminderService _reminderService;
  final StatisticsService _statisticsService;
  final VitalsService _vitalsService;
  final SymptomService _symptomService;

  static const _ink = PdfColor.fromInt(0xFF17233C);
  static const _muted = PdfColor.fromInt(0xFF667085);
  static const _primary = PdfColor.fromInt(0xFF2459A9);
  static const _primarySoft = PdfColor.fromInt(0xFFEAF1FF);
  static const _rule = PdfColor.fromInt(0xFFE0E6F0);
  static const _soft = PdfColor.fromInt(0xFFF5F7FB);
  static const _success = PdfColor.fromInt(0xFF19A477);
  static const _warning = PdfColor.fromInt(0xFFE7A43B);
  static const _error = PdfColor.fromInt(0xFFDC5555);
  static const _noticeBackground = PdfColor.fromInt(0xFFFFF8E8);
  static const _bannerMuted = PdfColor.fromInt(0xFFD3E0F5);

  static const _tableBorder = pw.TableBorder(
    horizontalInside: pw.BorderSide(color: _rule, width: 0.5),
    bottom: pw.BorderSide(color: _rule, width: 0.5),
    top: pw.BorderSide(color: _rule, width: 0.5),
  );

  static const _monthNames = <String>[
    'Jan',
    'Feb',
    'Mar',
    'Apr',
    'May',
    'Jun',
    'Jul',
    'Aug',
    'Sep',
    'Oct',
    'Nov',
    'Dec',
  ];

  /// Inclusive number of calendar days between [start] and [end].
  ///
  /// Uses UTC date arithmetic so a daylight-saving change inside the period
  /// cannot turn a 24-hour day into 23 hours and lose a day.
  static int dayCountBetween(DateTime start, DateTime end) {
    final from = DateTime.utc(start.year, start.month, start.day);
    final to = DateTime.utc(end.year, end.month, end.day);
    return to.difference(from).inDays + 1;
  }

  /// Loads the profile, medicines, adherence, vitals and symptoms for one
  /// profile and one inclusive date range.
  Future<ReportData> loadReport({
    required int profileId,
    required DateTime start,
    required DateTime end,
    DateTime? generatedAt,
  }) async {
    final from = _dateOnly(start);
    final to = _dateOnly(end);
    if (to.isBefore(from)) {
      throw ArgumentError('The end date must be on or after the start date.');
    }
    final rangeEnd = DateTime(to.year, to.month, to.day + 1);

    final profile = await _profileService.getProfileById(profileId);
    if (profile == null) {
      throw StateError('This profile no longer exists.');
    }

    final medicines = await _medicineService.getMedicines(
      profileId: profileId,
      includeInactive: true,
    );
    final reportMedicines = <ReportMedicine>[];
    for (final medicine in medicines) {
      final id = medicine.id;
      final reminders = id == null
          ? const <Reminder>[]
          : await _reminderService.getReminders(id);
      final times =
          reminders
              .where((reminder) => reminder.isEnabled)
              .map((reminder) => reminder.reminderTime)
              .toList()
            ..sort();
      reportMedicines.add(
        ReportMedicine(medicine: medicine, reminderTimes: times),
      );
    }

    final (adherence, medicineAdherence, vitals, symptoms) = await (
      _statisticsService.getStatistics(
        start: from,
        end: rangeEnd,
        profileId: profileId,
      ),
      _statisticsService.getMedicineAdherence(
        start: from,
        end: rangeEnd,
        profileId: profileId,
      ),
      _vitalsService.getLogs(profileId: profileId, start: from, end: rangeEnd),
      _symptomService.getLogs(profileId: profileId, start: from, end: rangeEnd),
    ).wait;

    return ReportData(
      profile: profile,
      start: from,
      end: to,
      generatedAt: generatedAt ?? DateTime.now(),
      medicines: reportMedicines,
      adherence: adherence,
      medicineAdherence: medicineAdherence,
      vitals: vitals,
      symptoms: symptoms,
      medicineNames: {
        for (final medicine in medicines)
          if (medicine.id != null) medicine.id!: medicine.name,
      },
    );
  }

  /// Renders the report as PDF bytes.
  Future<Uint8List> buildPdf(ReportData data) async {
    final document = pw.Document(
      title: 'MedTime Plus health report',
      author: 'MedTime Plus',
      creator: 'MedTime Plus',
      subject: 'Health report for ${data.profile.name}',
      theme: await _pdfTheme(),
    );
    document.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(34, 28, 34, 32),
        maxPages: 120,
        header: (context) => _pageHeader(context, data),
        footer: (context) => _pageFooter(context, data),
        build: (context) => _sections(data),
      ),
    );
    return document.save(enableEventLoopBalancing: true);
  }

  /// Suggested file name, e.g. `medtime-report-sara-2026-11-01-to-2026-11-30.pdf`.
  static String fileNameFor(ReportData data) {
    final slug = data.profile.name
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]+'), '-')
        .replaceAll(RegExp(r'^-+|-+$'), '');
    return 'medtime-report-${slug.isEmpty ? 'profile' : slug}'
        '-${_compactDate(data.start)}-to-${_compactDate(data.end)}.pdf';
  }

  /// Opens the system share sheet with the finished PDF.
  Future<bool> shareReport({
    required ReportData data,
    required Uint8List bytes,
  }) {
    return Printing.sharePdf(
      bytes: bytes,
      filename: fileNameFor(data),
      subject: 'MedTime Plus health report - ${data.profile.name}',
      body:
          'Health report for ${data.profile.name}, ${formatRange(data.start, data.end)}. '
          'Generated with MedTime Plus. Informational only - not medical advice.',
    );
  }

  /// Opens the system print dialog. Android can store the PDF from there with
  /// "Save as PDF", which is the app's offline save path.
  Future<bool> printOrSaveReport({
    required ReportData data,
    required Uint8List bytes,
  }) {
    return Printing.layoutPdf(
      onLayout: (_) async => bytes,
      name: fileNameFor(data),
    );
  }

  // ---------------------------------------------------------------------------
  // PDF layout
  // ---------------------------------------------------------------------------

  List<pw.Widget> _sections(ReportData data) {
    return [
      _heading('Profile'),
      _profileCard(data),
      pw.SizedBox(height: 14),
      _heading(
        'Medicines',
        trailing: _countLabel(data.medicines.length, 'medicine'),
      ),
      if (data.medicines.isEmpty)
        _emptyNote('No medicines recorded for this profile.')
      else
        for (final item in data.medicines) ...[
          _medicineCard(item),
          pw.SizedBox(height: 5),
        ],
      pw.SizedBox(height: 9),
      _heading(
        'Adherence summary',
        trailing: formatRange(data.start, data.end),
      ),
      _adherenceCard(data.adherence),
      pw.SizedBox(height: 7),
      _medicineAdherenceTable(data),
      pw.SizedBox(height: 14),
      _heading('Vitals', trailing: _countLabel(data.vitals.length, 'reading')),
      if (data.vitals.isEmpty)
        _emptyNote('No vitals recorded in this period.')
      else
        _vitalsTable(data),
      pw.SizedBox(height: 14),
      _heading(
        'Symptoms',
        trailing: _countLabel(data.symptoms.length, 'entry', plural: 'entries'),
      ),
      if (data.symptoms.isEmpty)
        _emptyNote('No symptoms recorded in this period.')
      else
        _symptomsTable(data),
      pw.SizedBox(height: 14),
      _aboutCard(data),
    ];
  }

  pw.Widget _pageHeader(pw.Context context, ReportData data) {
    if (context.pageNumber > 1) {
      return pw.Container(
        margin: const pw.EdgeInsets.only(bottom: 10),
        padding: const pw.EdgeInsets.only(bottom: 5),
        decoration: const pw.BoxDecoration(
          border: pw.Border(bottom: pw.BorderSide(color: _rule, width: 0.5)),
        ),
        child: pw.Row(
          mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
          children: [
            pw.Text(
              'MedTime Plus health report',
              style: const pw.TextStyle(color: _muted, fontSize: 8.5),
            ),
            pw.Text(
              '${data.profile.name}  |  ${formatRange(data.start, data.end)}',
              style: const pw.TextStyle(color: _muted, fontSize: 8.5),
            ),
          ],
        ),
      );
    }

    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 14),
      padding: const pw.EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: pw.BoxDecoration(
        color: _primary,
        borderRadius: pw.BorderRadius.circular(8),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'MEDTIME PLUS',
            style: const pw.TextStyle(
              color: _bannerMuted,
              fontSize: 7.5,
              letterSpacing: 1.6,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 4),
          pw.Text(
            'Health report',
            style: const pw.TextStyle(
              color: PdfColors.white,
              fontSize: 19,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            '${data.profile.name}  |  ${formatRange(data.start, data.end)}'
            '  |  ${_countLabel(data.dayCount, 'day')}',
            style: const pw.TextStyle(color: _bannerMuted, fontSize: 9.5),
          ),
        ],
      ),
    );
  }

  pw.Widget _pageFooter(pw.Context context, ReportData data) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(top: 10),
      child: pw.Column(
        mainAxisSize: pw.MainAxisSize.min,
        children: [
          pw.Container(height: 0.5, color: _rule),
          pw.SizedBox(height: 5),
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                  'Generated ${formatDateTime(data.generatedAt)} on this device '
                  'from records entered in MedTime Plus. Informational only - '
                  'not medical advice.',
                  style: const pw.TextStyle(
                    color: _muted,
                    fontSize: 7.5,
                    lineSpacing: 1.5,
                  ),
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Text(
                'Page ${context.pageNumber} of ${context.pagesCount}',
                style: const pw.TextStyle(color: _muted, fontSize: 7.5),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _heading(String title, {String? trailing}) {
    return pw.Container(
      margin: const pw.EdgeInsets.only(bottom: 6),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.center,
        children: [
          pw.Container(
            width: 3,
            height: 11,
            decoration: const pw.BoxDecoration(color: _primary),
          ),
          pw.SizedBox(width: 6),
          pw.Expanded(
            child: pw.Text(
              title.toUpperCase(),
              style: const pw.TextStyle(
                color: _ink,
                fontSize: 9.5,
                letterSpacing: 0.8,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
          ),
          if (trailing != null)
            pw.Text(
              trailing,
              style: const pw.TextStyle(color: _muted, fontSize: 8),
            ),
        ],
      ),
    );
  }

  pw.Widget _profileCard(ReportData data) {
    final profile = data.profile;
    final fields = <(String, String)>[
      ('Age', profile.age?.toString() ?? '-'),
      ('Relationship', _valueOrDash(profile.relation)),
      ('Blood group', _valueOrDash(profile.bloodGroup)),
      ('Emergency contact', _valueOrDash(profile.emergencyContact)),
      ('Email', _valueOrDash(profile.email)),
      ('Profile since', formatDate(profile.createdAt)),
      ('Report period', formatRange(data.start, data.end)),
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _soft,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _rule, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            profile.name,
            style: const pw.TextStyle(
              color: _ink,
              fontSize: 12,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            'Report covers ${_countLabel(data.dayCount, 'day')}.',
            style: const pw.TextStyle(color: _muted, fontSize: 8.5),
          ),
          pw.SizedBox(height: 8),
          pw.Wrap(
            spacing: 22,
            runSpacing: 8,
            children: [
              for (final field in fields)
                pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      field.$1,
                      style: const pw.TextStyle(color: _muted, fontSize: 7.5),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      field.$2,
                      style: const pw.TextStyle(color: _ink, fontSize: 9),
                    ),
                  ],
                ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _medicineCard(ReportMedicine item) {
    final medicine = item.medicine;
    final title = medicine.strength == null || medicine.strength!.trim().isEmpty
        ? medicine.name
        : '${medicine.name} (${medicine.strength})';
    final meta = <String>[
      if (medicine.type != null && medicine.type!.trim().isNotEmpty)
        medicine.type!,
      if (medicine.doseQuantity != null)
        'Dose ${formatNumber(medicine.doseQuantity!)}'
            '${medicine.stockUnit == null ? '' : ' ${medicine.stockUnit}'}',
      'Stock ${_stockLabel(medicine)}',
    ];

    return pw.Container(
      padding: const pw.EdgeInsets.fromLTRB(9, 7, 9, 8),
      decoration: pw.BoxDecoration(
        color: PdfColors.white,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _rule, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            crossAxisAlignment: pw.CrossAxisAlignment.start,
            children: [
              pw.Expanded(
                child: pw.Text(
                  title,
                  style: const pw.TextStyle(
                    color: _ink,
                    fontSize: 10,
                    fontWeight: pw.FontWeight.bold,
                  ),
                ),
              ),
              pw.SizedBox(width: 8),
              pw.Text(
                medicine.isActive ? 'Active' : 'Completed',
                style: pw.TextStyle(
                  color: medicine.isActive ? _success : _muted,
                  fontSize: 8,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            meta.join('  |  '),
            style: const pw.TextStyle(color: _muted, fontSize: 8),
          ),
          pw.SizedBox(height: 2),
          pw.Text(
            _scheduleLabel(medicine, item.reminderTimes),
            style: const pw.TextStyle(color: _ink, fontSize: 8.5),
          ),
          if (_courseLabel(medicine) != null) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              _courseLabel(medicine)!,
              style: const pw.TextStyle(color: _muted, fontSize: 8),
            ),
          ],
          if (medicine.instructions != null &&
              medicine.instructions!.trim().isNotEmpty) ...[
            pw.SizedBox(height: 2),
            pw.Text(
              'Instructions: ${medicine.instructions!.trim()}',
              style: const pw.TextStyle(color: _muted, fontSize: 8),
            ),
          ],
        ],
      ),
    );
  }

  pw.Widget _adherenceCard(DoseStatistics statistics) {
    final adherence = statistics.adherence;
    final color = adherence == null
        ? _muted
        : adherence >= 90
        ? _success
        : adherence >= 60
        ? _warning
        : _error;

    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _primarySoft,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _rule, width: 0.5),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Row(
            children: [
              pw.Text(
                adherence == null ? 'No data' : '${adherence.round()}%',
                style: pw.TextStyle(
                  color: color,
                  fontSize: 21,
                  fontWeight: pw.FontWeight.bold,
                ),
              ),
              pw.SizedBox(width: 10),
              pw.Expanded(
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: [
                    pw.Text(
                      'Overall adherence',
                      style: const pw.TextStyle(
                        color: _ink,
                        fontSize: 9.5,
                        fontWeight: pw.FontWeight.bold,
                      ),
                    ),
                    pw.SizedBox(height: 1),
                    pw.Text(
                      statistics.completedDue == 0
                          ? 'No completed doses in this period'
                          : '${statistics.taken} of '
                                '${statistics.completedDue} completed doses '
                                'recorded as taken',
                      style: const pw.TextStyle(color: _muted, fontSize: 8),
                    ),
                  ],
                ),
              ),
            ],
          ),
          pw.SizedBox(height: 8),
          pw.Row(
            children: [
              _statBlock('Taken', statistics.taken, _success),
              pw.SizedBox(width: 6),
              _statBlock('Missed', statistics.missed, _error),
              pw.SizedBox(width: 6),
              _statBlock('Skipped', statistics.skipped, _warning),
            ],
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Adherence counts Taken against all completed doses (Taken, Missed '
            'or Skipped). Pending future doses are excluded.',
            style: const pw.TextStyle(
              color: _muted,
              fontSize: 7.5,
              lineSpacing: 1.4,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _statBlock(String label, int value, PdfColor color) {
    return pw.Expanded(
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(vertical: 5),
        decoration: pw.BoxDecoration(
          color: PdfColors.white,
          borderRadius: pw.BorderRadius.circular(4),
          border: pw.Border.all(color: _rule, width: 0.5),
        ),
        child: pw.Column(
          children: [
            pw.Text(
              '$value',
              style: pw.TextStyle(
                color: color,
                fontSize: 13,
                fontWeight: pw.FontWeight.bold,
              ),
            ),
            pw.Text(
              label,
              style: const pw.TextStyle(color: _muted, fontSize: 7.5),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _medicineAdherenceTable(ReportData data) {
    if (data.medicineAdherence.isEmpty) {
      return _emptyNote(
        'No completed doses in this period, so there is no per-medicine '
        'adherence to show.',
      );
    }

    return pw.TableHelper.fromTextArray(
      headers: const ['Medicine', 'Taken', 'Missed', 'Skipped', 'Adherence'],
      data: [
        for (final item in data.medicineAdherence)
          [
            item.medicineName,
            '${item.statistics.taken}',
            '${item.statistics.missed}',
            '${item.statistics.skipped}',
            item.adherence == null ? '-' : '${item.adherence!.round()}%',
          ],
      ],
      border: _tableBorder,
      headerDecoration: const pw.BoxDecoration(color: _primarySoft),
      headerStyle: const pw.TextStyle(
        color: _ink,
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
      ),
      cellStyle: const pw.TextStyle(color: _ink, fontSize: 8),
      headerAlignment: pw.Alignment.centerLeft,
      cellAlignment: pw.Alignment.centerLeft,
      cellAlignments: const {
        1: pw.Alignment.center,
        2: pw.Alignment.center,
        3: pw.Alignment.center,
        4: pw.Alignment.centerRight,
      },
      columnWidths: const {
        0: pw.FlexColumnWidth(3.2),
        1: pw.FlexColumnWidth(0.9),
        2: pw.FlexColumnWidth(0.9),
        3: pw.FlexColumnWidth(0.9),
        4: pw.FlexColumnWidth(1.4),
      },
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    );
  }

  pw.Widget _vitalsTable(ReportData data) {
    final readings = [...data.vitals]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

    return pw.TableHelper.fromTextArray(
      headers: const ['Date & time', 'Vital', 'Reading', 'Reference', 'Note'],
      data: [for (final reading in readings) _vitalRow(reading)],
      border: _tableBorder,
      headerDecoration: const pw.BoxDecoration(color: _primarySoft),
      headerStyle: const pw.TextStyle(
        color: _ink,
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
      ),
      cellStyle: const pw.TextStyle(color: _ink, fontSize: 8),
      headerAlignment: pw.Alignment.centerLeft,
      cellAlignment: pw.Alignment.topLeft,
      columnWidths: const {
        0: pw.FlexColumnWidth(2.1),
        1: pw.FlexColumnWidth(1.5),
        2: pw.FlexColumnWidth(1.3),
        3: pw.FlexColumnWidth(1.3),
        4: pw.FlexColumnWidth(2.4),
      },
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    );
  }

  List<String> _vitalRow(VitalsLog reading) {
    final reference = VitalReferences.forKey(reading.vitalType);
    final unit = reference.unit;
    final value = reference.formatReading(
      reading.value,
      reading.secondaryValue,
    );
    return [
      formatDateTime(reading.recordedAt),
      reference.label,
      unit.isEmpty ? value : '$value $unit',
      _referenceLabel(reference, reading),
      _valueOrDash(reading.note),
    ];
  }

  pw.Widget _symptomsTable(ReportData data) {
    final entries = [...data.symptoms]
      ..sort((a, b) => a.recordedAt.compareTo(b.recordedAt));

    return pw.TableHelper.fromTextArray(
      headers: const [
        'Date & time',
        'Symptom',
        'Severity',
        'Linked medicine',
        'Note',
      ],
      data: [
        for (final entry in entries)
          [
            formatDateTime(entry.recordedAt),
            entry.symptom,
            entry.severity == null ? '-' : '${entry.severity} / 5',
            _linkedMedicine(data, entry),
            _valueOrDash(entry.note),
          ],
      ],
      border: _tableBorder,
      headerDecoration: const pw.BoxDecoration(color: _primarySoft),
      headerStyle: const pw.TextStyle(
        color: _ink,
        fontSize: 8,
        fontWeight: pw.FontWeight.bold,
      ),
      cellStyle: const pw.TextStyle(color: _ink, fontSize: 8),
      headerAlignment: pw.Alignment.centerLeft,
      cellAlignment: pw.Alignment.topLeft,
      columnWidths: const {
        0: pw.FlexColumnWidth(2.1),
        1: pw.FlexColumnWidth(1.9),
        2: pw.FlexColumnWidth(0.9),
        3: pw.FlexColumnWidth(1.8),
        4: pw.FlexColumnWidth(2.5),
      },
      cellAlignments: const {2: pw.Alignment.topRight},
      cellPadding: const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 4),
    );
  }

  pw.Widget _emptyNote(String message) {
    return pw.Container(
      width: double.infinity,
      padding: const pw.EdgeInsets.all(9),
      decoration: pw.BoxDecoration(
        color: _soft,
        borderRadius: pw.BorderRadius.circular(5),
        border: pw.Border.all(color: _rule, width: 0.5),
      ),
      child: pw.Text(
        message,
        style: const pw.TextStyle(color: _muted, fontSize: 8.5),
      ),
    );
  }

  pw.Widget _aboutCard(ReportData data) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(10),
      decoration: pw.BoxDecoration(
        color: _noticeBackground,
        borderRadius: pw.BorderRadius.circular(6),
        border: pw.Border.all(color: _warning, width: 0.6),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: [
          pw.Text(
            'About this report',
            style: const pw.TextStyle(
              color: _ink,
              fontSize: 8.5,
              fontWeight: pw.FontWeight.bold,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(
            'This report was generated on this device from records entered in '
            'MedTime Plus for ${data.profile.name}. It is informational only '
            'and is not medical advice, a diagnosis, a prescription or an '
            'official medical record. It does not verify that a dose was '
            'actually taken, and it does not interpret symptoms or readings. '
            'Share it only with people you choose.',
            style: const pw.TextStyle(
              color: _muted,
              fontSize: 7.5,
              lineSpacing: 1.6,
            ),
          ),
        ],
      ),
    );
  }

  // ---------------------------------------------------------------------------
  // Fonts
  // ---------------------------------------------------------------------------

  /// Loads the bundled Unicode fonts. The PDF package's built-in Helvetica
  /// fonts cannot draw Arabic, Greek or Cyrillic text, so names and notes the
  /// user typed in those scripts would abort PDF generation. If the assets
  /// cannot be read, returns null and the package's default fonts are used.
  Future<pw.ThemeData?> _pdfTheme() async {
    try {
      final regular = await _loadFont('assets/fonts/NotoSans-Regular.ttf');
      final bold = await _loadFont('assets/fonts/NotoSans-Bold.ttf');
      final arabic = await _loadFont('assets/fonts/NotoSansArabic-Regular.ttf');
      return pw.ThemeData.withFont(
        base: regular,
        bold: bold,
        italic: regular,
        boldItalic: bold,
        fontFallback: [arabic],
      );
    } catch (_) {
      return null;
    }
  }

  static Future<pw.Font> _loadFont(String asset) async {
    final bytes = await rootBundle.load(asset);
    return pw.Font.ttf(bytes);
  }

  // ---------------------------------------------------------------------------
  // Formatting helpers
  // ---------------------------------------------------------------------------

  /// Formats a date as `13 Dec 2026`.
  static String formatDate(DateTime date) =>
      '${date.day} ${_monthNames[date.month - 1]} ${date.year}';

  /// Formats a date and time as `13 Dec 2026, 08:30`.
  static String formatDateTime(DateTime value) =>
      '${formatDate(value)}, ${_two(value.hour)}:${_two(value.minute)}';

  /// Formats an inclusive range as `1 Nov 2026 - 30 Nov 2026`.
  static String formatRange(DateTime start, DateTime end) =>
      '${formatDate(start)} - ${formatDate(end)}';

  /// Trims a decimal number, e.g. `24.0` becomes `24` and `22.50` becomes
  /// `22.5`. Used for stock and dose amounts the user typed.
  static String formatNumber(double value) {
    final fixed = value.toStringAsFixed(2);
    if (!fixed.contains('.')) return fixed;
    return fixed.replaceFirst(RegExp(r'\.?0+$'), '');
  }

  static String _compactDate(DateTime date) =>
      '${date.year}-${_two(date.month)}-${_two(date.day)}';

  static String _two(int value) => value.toString().padLeft(2, '0');

  static DateTime _dateOnly(DateTime value) =>
      DateTime(value.year, value.month, value.day);

  static String _valueOrDash(String? value) {
    final trimmed = value?.trim() ?? '';
    return trimmed.isEmpty ? '-' : trimmed;
  }

  static String _countLabel(int count, String singular, {String? plural}) {
    if (count == 1) return '1 $singular';
    return '$count ${plural ?? '${singular}s'}';
  }

  static String _stockLabel(Medicine medicine) {
    final quantity = medicine.stockQuantity;
    if (quantity == null) return 'not tracked';
    final unit = medicine.stockUnit?.trim() ?? '';
    final amount = formatNumber(quantity);
    return unit.isEmpty ? amount : '$amount $unit';
  }

  static String _scheduleLabel(Medicine medicine, List<String> reminderTimes) {
    if (medicine.isAsNeeded ||
        medicine.scheduleType == Medicine.asNeededSchedule) {
      return 'Taken as needed (no scheduled reminders)';
    }
    if (medicine.scheduleType == Medicine.intervalSchedule) {
      final hours = medicine.intervalHours;
      return hours == null || hours <= 0
          ? 'Interval schedule'
          : 'Every $hours ${hours == 1 ? 'hour' : 'hours'}';
    }
    final days = _weekdayLabel(medicine.weekdays);
    final times = reminderTimes.isEmpty
        ? 'no reminder times set'
        : reminderTimes.join(', ');
    return days == null ? times : '$days at $times';
  }

  static String? _weekdayLabel(String? weekdays) {
    if (weekdays == null || weekdays.trim().isEmpty) return null;
    const names = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    final selected = <int>{};
    for (final part in weekdays.split(',')) {
      final value = int.tryParse(part.trim());
      if (value != null && value >= 1 && value <= 7) selected.add(value);
    }
    if (selected.isEmpty || selected.length == 7) return null;
    return [
      for (var day = 1; day <= 7; day++)
        if (selected.contains(day)) names[day - 1],
    ].join(', ');
  }

  static String? _courseLabel(Medicine medicine) {
    final start = medicine.startDate;
    final end = medicine.endDate;
    if (start == null && end == null) return null;
    if (start != null && end != null) {
      return 'Course: ${formatDate(start)} - ${formatDate(end)}';
    }
    if (start != null) return 'Course starts ${formatDate(start)}';
    return 'Course ends ${formatDate(end!)}';
  }

  static String _referenceLabel(VitalReference reference, VitalsLog reading) {
    if (!reference.hasRange && !reference.hasSecondaryRange) return '-';
    return reference.readingInRange(
          value: reading.value,
          secondaryValue: reading.secondaryValue,
        )
        ? 'In general range'
        : 'Outside general range';
  }

  static String _linkedMedicine(ReportData data, SymptomLog entry) {
    final id = entry.medicineId;
    if (id == null) return '-';
    return data.medicineNames[id] ?? 'Removed medicine';
  }
}
