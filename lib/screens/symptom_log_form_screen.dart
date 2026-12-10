import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../models/symptom_log_model.dart';
import '../services/medicine_service.dart';
import '../services/profile_session.dart';
import '../services/symptom_service.dart';
import '../utils/app_colors.dart';
import '../widgets/app_header.dart';

/// Add or edit one symptom or side-effect journal entry.
class SymptomLogFormScreen extends StatefulWidget {
  const SymptomLogFormScreen({super.key, this.log});

  final SymptomLog? log;

  @override
  State<SymptomLogFormScreen> createState() => _SymptomLogFormScreenState();
}

class _SymptomLogFormScreenState extends State<SymptomLogFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _symptomController = TextEditingController();
  final _noteController = TextEditingController();
  final _service = SymptomService();
  final _medicineService = MedicineService();

  late Future<List<Medicine>> _medicines;
  late DateTime _date;
  late TimeOfDay _time;
  int _severity = 3;
  int? _medicineId;
  bool _saving = false;

  bool get _isEditing => widget.log != null;

  @override
  void initState() {
    super.initState();
    final log = widget.log;
    _severity = (log?.severity ?? 3).clamp(1, 5);
    _medicineId = log?.medicineId;

    final recordedAt = log?.recordedAt ?? DateTime.now();
    _date = DateTime(recordedAt.year, recordedAt.month, recordedAt.day);
    _time = TimeOfDay(hour: recordedAt.hour, minute: recordedAt.minute);

    if (log != null) {
      _symptomController.text = log.symptom;
      _noteController.text = log.note ?? '';
    }

    _medicines = _medicineService.getMedicines(
      includeInactive: true,
      profileId: log?.profileId ?? ProfileSession.instance.activeId,
    );
  }

  @override
  void dispose() {
    _symptomController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year, now.month, now.day),
      initialDate: _date.isAfter(now) ? now : _date,
    );
    if (picked == null) return;
    setState(() => _date = picked);
  }

  Future<void> _pickTime() async {
    final picked = await showTimePicker(context: context, initialTime: _time);
    if (picked == null) return;
    setState(() => _time = picked);
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final existing = widget.log;
      final note = _noteController.text.trim();
      final log = SymptomLog(
        id: existing?.id,
        profileId: existing?.profileId ?? ProfileSession.instance.activeId,
        medicineId: _medicineId,
        symptom: _symptomController.text.trim(),
        severity: _severity,
        recordedAt: DateTime(
          _date.year,
          _date.month,
          _date.day,
          _time.hour,
          _time.minute,
        ),
        note: note.isEmpty ? null : note,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      await _service.saveLog(log);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save journal entry: '
              '${error.toString().replaceFirst('Bad state: ', '')}',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              _isEditing ? 'Edit journal entry' : 'Add journal entry',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              _isEditing
                  ? 'Update the symptom, severity, date, time or note.'
                  : 'Record a symptom or side effect for the active profile.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            TextFormField(
              controller: _symptomController,
              decoration: const InputDecoration(
                labelText: 'Symptom or side effect *',
                hintText: 'e.g. Headache, nausea, dizziness',
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Describe the symptom';
                if (text.length > 120) return 'Keep it under 120 characters';
                return null;
              },
            ),
            const SizedBox(height: 16),
            const Text(
              'Severity',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 6),
            Wrap(
              spacing: 8,
              children: [
                for (var value = 1; value <= 5; value++)
                  ChoiceChip(
                    label: Text('$value'),
                    selected: _severity == value,
                    showCheckmark: false,
                    selectedColor: _severityColor(value),
                    labelStyle: TextStyle(
                      color: _severity == value
                          ? Colors.white
                          : AppColors.text,
                      fontWeight: FontWeight.w700,
                    ),
                    onSelected: (_) => setState(() => _severity = value),
                  ),
              ],
            ),
            const SizedBox(height: 4),
            Text(
              '1 = mild, 5 = severe. This is your own rating, not a medical '
              'assessment.',
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            FutureBuilder<List<Medicine>>(
              future: _medicines,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Linked medicine (optional)',
                    ),
                    child: Text('Loading medicines…'),
                  );
                }
                if (snapshot.hasError) {
                  return const InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'Linked medicine (optional)',
                    ),
                    child: Text('Could not load medicines'),
                  );
                }
                final medicines = snapshot.data ?? const <Medicine>[];
                final knownIds = medicines
                    .map((medicine) => medicine.id)
                    .whereType<int>()
                    .toSet();
                final value = knownIds.contains(_medicineId)
                    ? _medicineId
                    : null;
                return DropdownButtonFormField<int?>(
                  initialValue: value,
                  decoration: const InputDecoration(
                    labelText: 'Linked medicine (optional)',
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('No linked medicine'),
                    ),
                    ...medicines.map(
                      (medicine) => DropdownMenuItem<int?>(
                        value: medicine.id,
                        child: Text(
                          medicine.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _medicineId = value),
                );
              },
            ),
            const SizedBox(height: 14),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickDate,
                    icon: const Icon(Icons.calendar_today_outlined, size: 17),
                    label: Text(_formatDate(_date)),
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _pickTime,
                    icon: const Icon(Icons.schedule_outlined, size: 17),
                    label: Text(_formatTime(_time)),
                    style: OutlinedButton.styleFrom(
                      alignment: Alignment.centerLeft,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 14,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Note',
                hintText: 'Optional context, e.g. started after a new medicine',
              ),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 16),
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: AppColors.muted,
                    ),
                    SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        'The journal stores what you enter. It does not '
                        'diagnose a condition, judge whether a medicine caused '
                        'a symptom or give medical advice.',
                        style: TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined, size: 18),
              label: Text(_saving ? 'Saving…' : 'Save entry'),
              style: FilledButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 14),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

Color _severityColor(int value) => switch (value) {
  1 || 2 => AppColors.success,
  3 => AppColors.warning,
  _ => AppColors.error,
};

String _formatDate(DateTime value) =>
    '${value.day}/${value.month}/${value.year}';

String _formatTime(TimeOfDay value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
