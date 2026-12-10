import 'package:material_ui/material_ui.dart';

import '../models/appointment_model.dart';
import '../models/doctor_model.dart';
import '../services/appointment_service.dart';
import '../services/doctor_service.dart';
import '../services/notification_service.dart';
import '../services/profile_session.dart';
import '../utils/app_colors.dart';
import '../utils/app_constants.dart';
import '../widgets/app_header.dart';

/// Add or edit one appointment and its local reminder.
class AppointmentFormScreen extends StatefulWidget {
  const AppointmentFormScreen({super.key, this.appointment});

  final Appointment? appointment;

  @override
  State<AppointmentFormScreen> createState() => _AppointmentFormScreenState();
}

class _AppointmentFormScreenState extends State<AppointmentFormScreen> {
  static const _leadOptions = <int>[10, 30, 60, 120, 1440];

  final _formKey = GlobalKey<FormState>();
  final _reasonController = TextEditingController();
  final _noteController = TextEditingController();
  final _service = AppointmentService.instance;
  final _doctorService = DoctorService.instance;

  late Future<List<Doctor>> _doctors;
  late DateTime _date;
  late TimeOfDay _time;
  late String _status;
  late int _reminderMinutes;
  int? _doctorId;
  bool _saving = false;

  bool get _isEditing => widget.appointment != null;

  @override
  void initState() {
    super.initState();
    final appointment = widget.appointment;
    _status = Appointment.statusValues.contains(appointment?.status)
        ? appointment!.status
        : Appointment.scheduled;
    _reminderMinutes =
        appointment?.reminderMinutesBefore ??
        AppConstants.defaultAppointmentReminderMinutes;
    if (!_leadOptions.contains(_reminderMinutes)) {
      _reminderMinutes = AppConstants.defaultAppointmentReminderMinutes;
    }
    _doctorId = appointment?.doctorId;

    final scheduledAt = appointment?.scheduledAt ?? DateTime.now();
    _date = DateTime(scheduledAt.year, scheduledAt.month, scheduledAt.day);
    _time = TimeOfDay(hour: scheduledAt.hour, minute: scheduledAt.minute);

    if (appointment != null) {
      _reasonController.text = appointment.title;
      _noteController.text = appointment.note ?? '';
    }

    _doctors = _doctorService.getDoctors(
      profileId: appointment?.profileId ?? ProfileSession.instance.activeId,
    );
  }

  @override
  void dispose() {
    _reasonController.dispose();
    _noteController.dispose();
    super.dispose();
  }

  Future<void> _pickDate() async {
    final now = DateTime.now();
    final picked = await showDatePicker(
      context: context,
      firstDate: DateTime(2000),
      lastDate: DateTime(now.year + 5, 12, 31),
      initialDate: _date,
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
      final existing = widget.appointment;
      final note = _noteController.text.trim();
      final scheduledAt = DateTime(
        _date.year,
        _date.month,
        _date.day,
        _time.hour,
        _time.minute,
      );
      final willRemind =
          _status == Appointment.scheduled &&
          scheduledAt.isAfter(DateTime.now());

      // Scheduling a reminder is a user action, so ask for permission here if
      // it was previously denied. The appointment is saved either way.
      final permissionGranted = willRemind
          ? await NotificationService.instance.ensurePermissions()
          : false;

      final appointment = Appointment(
        id: existing?.id,
        profileId: existing?.profileId ?? ProfileSession.instance.activeId,
        doctorId: _doctorId,
        title: _reasonController.text.trim(),
        scheduledAt: scheduledAt,
        note: note.isEmpty ? null : note,
        status: _status,
        reminderMinutesBefore: _reminderMinutes,
        createdAt: existing?.createdAt ?? DateTime.now(),
      );

      try {
        final result = await _service.saveAppointment(appointment);
        if (mounted) {
          if (willRemind && result.reminderFailed) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Appointment saved, but the reminder could not be '
                  'scheduled. Check notification permissions.',
                ),
              ),
            );
          } else if (willRemind && !permissionGranted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text(
                  'Appointment saved. Enable notifications in Android '
                  'Settings to receive the reminder.',
                ),
              ),
            );
          }
          Navigator.pop(context, true);
        }
      } catch (error) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Could not save appointment: $error')),
          );
        }
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Could not save appointment: '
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
    final remindDescription = _status == Appointment.scheduled
        ? 'A local notification is scheduled ${_leadLabel(_reminderMinutes)} '
              'before the appointment while it is in the future.'
        : 'No reminder is scheduled while the status is not '
              '"scheduled".';

    return Scaffold(
      appBar: const AppHeader(showBack: true),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
          children: [
            Text(
              _isEditing ? 'Edit appointment' : 'Add appointment',
              style: Theme.of(
                context,
              ).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900),
            ),
            const SizedBox(height: 4),
            Text(
              _isEditing
                  ? 'Update the appointment, status or reminder.'
                  : 'Save an appointment for the active profile.',
              style: const TextStyle(color: AppColors.muted),
            ),
            const SizedBox(height: 18),
            FutureBuilder<List<Doctor>>(
              future: _doctors,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const InputDecorator(
                    decoration: InputDecoration(labelText: 'Doctor (optional)'),
                    child: Text('Loading doctors…'),
                  );
                }
                if (snapshot.hasError) {
                  return const InputDecorator(
                    decoration: InputDecoration(labelText: 'Doctor (optional)'),
                    child: Text('Could not load doctors'),
                  );
                }
                final doctors = snapshot.data ?? const <Doctor>[];
                final knownIds = doctors
                    .map((doctor) => doctor.id)
                    .whereType<int>()
                    .toSet();
                final value = knownIds.contains(_doctorId) ? _doctorId : null;
                return DropdownButtonFormField<int?>(
                  initialValue: value,
                  decoration: const InputDecoration(
                    labelText: 'Doctor (optional)',
                  ),
                  items: [
                    const DropdownMenuItem<int?>(
                      value: null,
                      child: Text('No doctor selected'),
                    ),
                    ...doctors.map(
                      (doctor) => DropdownMenuItem<int?>(
                        value: doctor.id,
                        child: Text(
                          doctor.specialty == null ||
                                  doctor.specialty!.trim().isEmpty
                              ? doctor.name
                              : '${doctor.name} · ${doctor.specialty}',
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ),
                  ],
                  onChanged: (value) => setState(() => _doctorId = value),
                );
              },
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _reasonController,
              decoration: const InputDecoration(
                labelText: 'Reason *',
                hintText: 'e.g. Follow-up visit, blood test review',
              ),
              textCapitalization: TextCapitalization.sentences,
              validator: (value) {
                final text = value?.trim() ?? '';
                if (text.isEmpty) return 'Enter the appointment reason';
                if (text.length > 140) {
                  return 'Keep the reason under 140 characters';
                }
                return null;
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
            DropdownButtonFormField<String>(
              initialValue: _status,
              decoration: const InputDecoration(labelText: 'Status'),
              items: Appointment.statusValues
                  .map(
                    (status) => DropdownMenuItem(
                      value: status,
                      child: Text(_statusLabel(status)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => _status = value);
              },
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _reminderMinutes,
              decoration: const InputDecoration(
                labelText: 'Reminder before appointment',
              ),
              items: _leadOptions
                  .map(
                    (minutes) => DropdownMenuItem(
                      value: minutes,
                      child: Text(_leadLabel(minutes)),
                    ),
                  )
                  .toList(),
              onChanged: (value) {
                if (value == null) return;
                setState(() => _reminderMinutes = value);
              },
            ),
            const SizedBox(height: 6),
            Text(
              remindDescription,
              style: const TextStyle(color: AppColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _noteController,
              decoration: const InputDecoration(
                labelText: 'Notes',
                hintText: 'Optional, e.g. bring test results',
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
                        'Reminders are informational only. The app does not '
                        'confirm attendance or give medical advice.',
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
              label: Text(_saving ? 'Saving…' : 'Save appointment'),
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

String _statusLabel(String status) => switch (status) {
  Appointment.scheduled => 'Scheduled',
  Appointment.completed => 'Completed',
  Appointment.cancelled => 'Cancelled',
  _ => status,
};

String _leadLabel(int minutes) => switch (minutes) {
  60 => '1 hour before',
  120 => '2 hours before',
  1440 => '1 day before',
  _ => '$minutes minutes before',
};

String _formatDate(DateTime value) =>
    '${value.day}/${value.month}/${value.year}';

String _formatTime(TimeOfDay value) =>
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
