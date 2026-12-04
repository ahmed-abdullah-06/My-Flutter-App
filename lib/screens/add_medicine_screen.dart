import 'package:flutter/material.dart';

import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../services/medicine_service.dart';
import '../services/notification_service.dart';
import '../services/profile_session.dart';
import '../services/reminder_service.dart';
import '../utils/app_constants.dart';
import '../widgets/app_header.dart';

class AddMedicineScreen extends StatefulWidget {
  const AddMedicineScreen({super.key, this.medicine});

  final Medicine? medicine;

  @override
  State<AddMedicineScreen> createState() => _AddMedicineScreenState();
}

class _AddMedicineScreenState extends State<AddMedicineScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _strengthController = TextEditingController();
  final _instructionsController = TextEditingController();
  final _stockController = TextEditingController();
  final _unitController = TextEditingController();
  final _doseController = TextEditingController();
  final _thresholdController = TextEditingController();
  final _medicineService = MedicineService();
  final _reminderService = ReminderService();
  final _reminders = <TimeOfDay>[];
  DateTime? _startDate;
  DateTime? _endDate;
  String _type = 'Tablet';
  bool _saving = false;

  bool get _isEditing => widget.medicine != null;

  @override
  void initState() {
    super.initState();
    final medicine = widget.medicine;
    if (medicine != null) {
      _nameController.text = medicine.name;
      _strengthController.text = medicine.strength ?? '';
      _instructionsController.text = medicine.instructions ?? '';
      _stockController.text = medicine.stockQuantity?.toString() ?? '';
      _unitController.text = medicine.stockUnit ?? '';
      _doseController.text = medicine.doseQuantity?.toString() ?? '';
      _thresholdController.text = medicine.lowStockThreshold?.toString() ?? '';
      _type = medicine.type ?? 'Other';
      _startDate = medicine.startDate;
      _endDate = medicine.endDate;
      _loadReminders(medicine.id!);
    }
  }

  Future<void> _loadReminders(int medicineId) async {
    final reminders = await _reminderService.getReminders(medicineId);
    if (!mounted) return;
    setState(() {
      _reminders.addAll(reminders.map((reminder) {
        final parts = reminder.reminderTime.split(':');
        return TimeOfDay(hour: int.parse(parts[0]), minute: int.parse(parts[1]));
      }));
    });
  }

  @override
  void dispose() {
    for (final controller in [
      _nameController,
      _strengthController,
      _instructionsController,
      _stockController,
      _unitController,
      _doseController,
      _thresholdController,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2100),
      initialDate: (start ? _startDate : _endDate) ?? DateTime.now(),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _startDate = picked;
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _addReminder() async {
    if (_reminders.length >= AppConstants.maxRemindersPerMedicine) {
      _showError('A medicine can have at most ${AppConstants.maxRemindersPerMedicine} reminder times.');
      return;
    }
    final picked = await showTimePicker(context: context, initialTime: TimeOfDay.now());
    if (picked == null || _reminders.any((time) => time.hour == picked.hour && time.minute == picked.minute)) return;
    setState(() {
      _reminders.add(picked);
      _reminders.sort((a, b) =>
          (a.hour * 60 + a.minute).compareTo(b.hour * 60 + b.minute));
    });
  }

  String _formatDate(DateTime? date) => date == null ? 'Select date' : '${date.day}/${date.month}/${date.year}';

  double? _number(TextEditingController controller) => controller.text.trim().isEmpty ? null : double.tryParse(controller.text.trim());

  String _time(TimeOfDay time) => '${time.hour.toString().padLeft(2, '0')}:${time.minute.toString().padLeft(2, '0')}';

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    if (_reminders.isEmpty) {
      _showError('Add at least one reminder time.');
      return;
    }
    if (_startDate != null && _endDate != null && _endDate!.isBefore(_startDate!)) {
      _showError('End date cannot be before start date.');
      return;
    }
    final numericFields = [_stockController, _doseController, _thresholdController];
    if (numericFields.any((controller) => controller.text.trim().isNotEmpty && _number(controller) == null)) {
      _showError('Stock, dose and threshold must be valid numbers.');
      return;
    }
    if (numericFields.any((controller) => (_number(controller) ?? 0) < 0)) {
      _showError('Stock, dose and threshold cannot be negative.');
      return;
    }

    // Stock unit and dose quantity must be consistent with the stock record.
    final stock = _number(_stockController);
    final dose = _number(_doseController);
    if (stock != null) {
      if (_unitController.text.trim().isEmpty) {
        _showError('Enter a stock unit (for example tablets or ml).');
        return;
      }
      if (dose == null || dose <= 0) {
        _showError('Enter a positive dose quantity when tracking stock.');
        return;
      }
      if (dose > stock) {
        _showError('Dose quantity cannot be greater than remaining stock.');
        return;
      }
    }
    if (dose != null && dose <= 0) {
      _showError('Dose quantity must be greater than zero.');
      return;
    }

    setState(() => _saving = true);
    final medicine = Medicine(
      id: widget.medicine?.id,
      profileId: widget.medicine?.profileId ?? ProfileSession.instance.activeId,
      name: _nameController.text.trim(),
      strength: _strengthController.text.trim().isEmpty ? null : _strengthController.text.trim(),
      type: _type,
      instructions: _instructionsController.text.trim().isEmpty ? null : _instructionsController.text.trim(),
      startDate: _startDate,
      endDate: _endDate,
      stockQuantity: _number(_stockController),
      stockUnit: _unitController.text.trim().isEmpty ? null : _unitController.text.trim(),
      doseQuantity: _number(_doseController),
      lowStockThreshold: _number(_thresholdController),
      isActive: widget.medicine?.isActive ?? true,
      createdAt: widget.medicine?.createdAt ?? DateTime.now(),
    );
    final reminders = _reminders.map((time) => Reminder(medicineId: medicine.id ?? 0, reminderTime: _time(time))).toList();
    try {
      // Reminders are a user-initiated action, so this is the right moment to
      // request permission if it was denied earlier. The medicine is still
      // saved if the user declines; they can enable it later in Settings.
      final permissionGranted = await NotificationService.instance.ensurePermissions();
      final medicineId = await _medicineService.saveMedicineWithReminders(medicine, reminders);
      try {
        await NotificationService.instance.rescheduleMedicineReminders(medicineId);
      } catch (_) {
        if (mounted) {
          _showError('Medicine saved, but reminders could not be scheduled. Check notification permissions.');
        }
      }
      if (mounted) {
        if (!permissionGranted) {
          _showError('Medicine saved. Enable notifications in Android Settings to receive reminders.');
        }
        Navigator.pop(context, true);
      }
    } catch (error) {
      if (mounted) _showError('Could not save medicine: $error');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _showError(String message) => ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Text(_isEditing ? 'Edit medicine' : 'Add medicine',
                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
            const SizedBox(height: 4),
            Text(_isEditing ? 'Update the medicine schedule and stock details.' : 'Enter the medicine schedule and stock details.',
                style: const TextStyle(color: Color(0xFF667085))),
            const SizedBox(height: 16),
            TextFormField(controller: _nameController, decoration: const InputDecoration(labelText: 'Medicine name *'), validator: (value) => value == null || value.trim().isEmpty ? 'Enter a medicine name' : null),
            TextFormField(controller: _strengthController, decoration: const InputDecoration(labelText: 'Strength')),
            DropdownButtonFormField<String>(initialValue: _type, decoration: const InputDecoration(labelText: 'Type'), items: ['Tablet', 'Capsule', 'Syrup', 'Drops', 'Other'].map((type) => DropdownMenuItem(value: type, child: Text(type))).toList(), onChanged: (value) => setState(() => _type = value!)),
            TextFormField(controller: _instructionsController, decoration: const InputDecoration(labelText: 'Instructions'), maxLines: 2),
            const SizedBox(height: 12),
            _DateButton(label: 'Start date', value: _formatDate(_startDate), onPressed: () => _pickDate(start: true)),
            _DateButton(label: 'End date', value: _formatDate(_endDate), onPressed: () => _pickDate(start: false)),
            const Divider(height: 28),
            Text('Reminder times', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Wrap(spacing: 8, children: [
              ..._reminders.asMap().entries.map((entry) => InputChip(label: Text(_time(entry.value)), onDeleted: () => setState(() => _reminders.removeAt(entry.key)))),
              ActionChip(avatar: const Icon(Icons.add, size: 18), label: const Text('Add time'), onPressed: _addReminder),
            ]),
            const Divider(height: 28),
            Text('Optional stock tracking', style: Theme.of(context).textTheme.titleMedium),
            TextFormField(controller: _stockController, decoration: const InputDecoration(labelText: 'Stock quantity'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            TextFormField(controller: _unitController, decoration: const InputDecoration(labelText: 'Stock unit (e.g. tablets, ml)')),
            TextFormField(controller: _doseController, decoration: const InputDecoration(labelText: 'Dose quantity'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            TextFormField(controller: _thresholdController, decoration: const InputDecoration(labelText: 'Low-stock threshold'), keyboardType: const TextInputType.numberWithOptions(decimal: true)),
            const SizedBox(height: 24),
            FilledButton.icon(onPressed: _saving ? null : _save, icon: const Icon(Icons.save_outlined), label: Text(_saving ? 'Saving...' : 'Save medicine')),
          ],
        ),
      ),
    );
  }
}

class _DateButton extends StatelessWidget {
  const _DateButton({required this.label, required this.value, required this.onPressed});
  final String label;
  final String value;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => ListTile(contentPadding: EdgeInsets.zero, title: Text(label), subtitle: Text(value), trailing: const Icon(Icons.calendar_today_outlined), onTap: onPressed);
}
