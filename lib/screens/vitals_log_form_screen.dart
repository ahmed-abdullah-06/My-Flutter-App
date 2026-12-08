import 'package:material_ui/material_ui.dart';

import '../models/vitals_log_model.dart';
import '../services/profile_session.dart';
import '../services/vitals_service.dart';
import '../utils/app_colors.dart';
import '../utils/vital_reference.dart';
import '../widgets/app_header.dart';
import '../widgets/vital_style.dart';

/// Add or edit one vitals reading. Pops with `true` after a successful save.
class VitalsLogFormScreen extends StatefulWidget {
  const VitalsLogFormScreen({super.key, this.log});

  final VitalsLog? log;

  @override
  State<VitalsLogFormScreen> createState() => _VitalsLogFormScreenState();
}

class _VitalsLogFormScreenState extends State<VitalsLogFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _valueController = TextEditingController();
  final _secondaryController = TextEditingController();
  final _noteController = TextEditingController();
  final _service = VitalsService();

  late String _type;
  late DateTime _date;
  late TimeOfDay _time;
  bool _saving = false;

  bool get _isEditing => widget.log != null;

  VitalReference get _reference => VitalReferences.forKey(_type);

  @override
  void initState() {
    super.initState();
    final log = widget.log;
    _type =
        log != null && VitalReferences.isKnown(log.vitalType)
        ? log.vitalType
        : VitalReferences.all.first.key;

    final recordedAt = log?.recordedAt ?? DateTime.now();
    _date = DateTime(recordedAt.year, recordedAt.month, recordedAt.day);
    _time = TimeOfDay(hour: recordedAt.hour, minute: recordedAt.minute);

    if (log != null) {
      final reference = VitalReferences.forKey(log.vitalType);
      _valueController.text = reference.format(log.value);
      final secondary = log.secondaryValue;
      if (secondary != null) {
        _secondaryController.text = reference.format(secondary);
      }
      _noteController.text = log.note ?? '';
    }
  }

  @override
  void dispose() {
    _valueController.dispose();
    _secondaryController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  bool get _isBloodPressure => _reference.hasSecondaryRange;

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

  String? _validateNumber(String? value, String label) {
    final raw = value?.trim() ?? '';
    if (raw.isEmpty) return 'Enter $label';
    final parsed = double.tryParse(raw);
    if (parsed == null || !parsed.isFinite || parsed <= 0) {
      return 'Enter a positive number';
    }
    return null;
  }

  Future<void> _save() async {
    if (_saving || !_formKey.currentState!.validate()) return;
    setState(() => _saving = true);

    try {
      final existing = widget.log;
      final note = _noteController.text.trim();
      final reading = VitalsLog(
        id: existing?.id,
        profileId: existing?.profileId ?? ProfileSession.instance.activeId,
        recordedAt: DateTime(
          _date.year,
          _date.month,
          _date.day,
          _time.hour,
          _time.minute,
        ),
        vitalType: _type,
        value: double.parse(_valueController.text.trim()),
        secondaryValue: _isBloodPressure
            ? double.parse(_secondaryController.text.trim())
            : null,
        unit: _reference.unit.isEmpty ? null : _reference.unit,
        note: note.isEmpty ? null : note,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      await _service.saveLog(reading);
      if (mounted) Navigator.pop(context, true);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save reading: '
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
    final reference = _reference;
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              _isEditing ? 'Edit reading' : 'Add reading',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              _isEditing
                  ? 'Update the reading, date, time or note.'
                  : 'Record a reading for the active profile.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            DropdownButtonFormField<String>(
              initialValue: _type,
              decoration: const InputDecoration(labelText: 'Vital type'),
              items: VitalReferences.all
                  .map(
                    (item) => DropdownMenuItem(
                      value: item.key,
                      child: Row(
                        children: [
                          Icon(
                            vitalIcon(item.key),
                            size: 18,
                            color: vitalColor(item.key),
                          ),
                          const SizedBox(width: 8),
                          Text(item.label),
                        ],
                      ),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null || value == _type) return;
                setState(() {
                  _type = value;
                  _secondaryController.clear();
                });
              },
            ),
            const SizedBox(height: 8),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _valueController,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: InputDecoration(
                      labelText: _isBloodPressure ? 'Systolic *' : 'Value *',
                      suffixText: reference.unit.isEmpty
                          ? null
                          : reference.unit,
                    ),
                    validator: (value) => _validateNumber(
                      value,
                      _isBloodPressure ? 'systolic value' : 'value',
                    ),
                  ),
                ),
                if (_isBloodPressure) ...[
                  const SizedBox(width: 12),
                  Expanded(
                    child: TextFormField(
                      controller: _secondaryController,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: InputDecoration(
                        labelText: '${reference.secondaryLabel ?? 'Second'} *',
                        suffixText: reference.secondaryUnitOrPrimary,
                      ),
                      validator: (value) =>
                          _validateNumber(value, 'diastolic value'),
                    ),
                  ),
                ],
              ],
            ),
            const SizedBox(height: 8),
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
                hintText: 'Optional context, e.g. after breakfast',
              ),
              maxLines: 3,
              textCapitalization: TextCapitalization.sentences,
            ),
            const SizedBox(height: 16),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      Icons.info_outline,
                      size: 18,
                      color: vitalColor(_type),
                    ),
                    const SizedBox(width: 9),
                    Expanded(
                      child: Text(
                        reference.rangeLabel == null
                            ? '${reference.label} has no built-in reference '
                                  'range. Readings are stored for your own '
                                  'records only.'
                            : 'Typical reference band: '
                                  '${reference.rangeLabel}. Readings outside it '
                                  'are highlighted for information only.',
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 12,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
            const Text(
              'This app does not diagnose, recommend treatment or give '
              'medical advice.',
              style: TextStyle(color: AppColors.muted, fontSize: 11),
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
              label: Text(_saving ? 'Saving…' : 'Save reading'),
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

String _formatDate(DateTime value) =>
    '${value.day}/${value.month}/${value.year}';

String _formatTime(TimeOfDay value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
