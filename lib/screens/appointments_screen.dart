import 'package:material_ui/material_ui.dart';

import '../models/appointment_model.dart';
import '../models/doctor_model.dart';
import '../services/appointment_service.dart';
import '../services/doctor_service.dart';
import '../services/profile_session.dart';
import '../utils/app_colors.dart';
import '../utils/app_constants.dart';
import '../widgets/app_header.dart';
import 'appointment_form_screen.dart';

enum _AppointmentAction {
  edit,
  markCompleted,
  markCancelled,
  markScheduled,
  delete,
}

class _AppointmentData {
  const _AppointmentData({required this.appointments, required this.doctors});

  final List<Appointment> appointments;
  final Map<int, Doctor> doctors;
}

/// Upcoming and past appointments for the active profile.
class AppointmentsScreen extends StatefulWidget {
  const AppointmentsScreen({super.key});

  @override
  State<AppointmentsScreen> createState() => _AppointmentsScreenState();
}

class _AppointmentsScreenState extends State<AppointmentsScreen> {
  final _service = AppointmentService.instance;
  final _doctorService = DoctorService.instance;
  late Future<_AppointmentData> _data;

  @override
  void initState() {
    super.initState();
    ProfileSession.instance.addListener(_onProfileChanged);
    _reload();
  }

  @override
  void dispose() {
    ProfileSession.instance.removeListener(_onProfileChanged);
    super.dispose();
  }

  void _onProfileChanged() {
    if (mounted) setState(_reload);
  }

  void _reload() {
    _data = _load();
  }

  Future<_AppointmentData> _load() async {
    final profileId = ProfileSession.instance.activeId;
    final appointments = await _service.getAppointments(profileId: profileId);
    final doctors = await _doctorService.getDoctors(
      includeInactive: true,
      profileId: profileId,
    );
    return _AppointmentData(
      appointments: appointments,
      doctors: {
        for (final doctor in doctors)
          if (doctor.id != null) doctor.id!: doctor,
      },
    );
  }

  Future<void> _openForm([Appointment? appointment]) async {
    final saved = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => AppointmentFormScreen(appointment: appointment),
      ),
    );
    if (saved == true && mounted) setState(_reload);
  }

  Future<void> _changeStatus(Appointment appointment, String status) async {
    try {
      await _service.setStatus(
        appointment.id!,
        status,
        profileId: ProfileSession.instance.activeId,
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Appointment marked ${_statusLabel(status).toLowerCase()}.')),
      );
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not update appointment: $error')),
        );
      }
    }
  }

  Future<void> _delete(Appointment appointment) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete appointment?'),
        content: Text(
          '"${appointment.title}" on ${_dateTime(appointment.scheduledAt)} '
          'will be removed together with its reminder.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            style: FilledButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;

    try {
      await _service.deleteAppointment(
        appointment.id!,
        profileId: ProfileSession.instance.activeId,
      );
      if (!mounted) return;
      setState(_reload);
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Appointment deleted.')));
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not delete appointment: $error')),
        );
      }
    }
  }

  Future<void> _handleAction(
    _AppointmentAction action,
    Appointment appointment,
  ) async {
    switch (action) {
      case _AppointmentAction.edit:
        await _openForm(appointment);
      case _AppointmentAction.markCompleted:
        await _changeStatus(appointment, Appointment.completed);
      case _AppointmentAction.markCancelled:
        await _changeStatus(appointment, Appointment.cancelled);
      case _AppointmentAction.markScheduled:
        await _changeStatus(appointment, Appointment.scheduled);
      case _AppointmentAction.delete:
        await _delete(appointment);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: const AppHeader(showBack: true),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: _openForm,
        icon: const Icon(Icons.add),
        label: const Text('Add appointment'),
      ),
      body: FutureBuilder<_AppointmentData>(
        future: _data,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snapshot.hasError) {
            return _ErrorState(onRetry: () => setState(_reload));
          }

          final data = snapshot.data ?? const _AppointmentData(
            appointments: <Appointment>[],
            doctors: <int, Doctor>{},
          );
          final now = DateTime.now();
          final upcoming =
              data.appointments
                  .where(
                    (appointment) =>
                        appointment.status == Appointment.scheduled &&
                        appointment.scheduledAt.isAfter(now),
                  )
                  .toList()
                ..sort((a, b) => a.scheduledAt.compareTo(b.scheduledAt));
          final others =
              data.appointments
                  .where(
                    (appointment) =>
                        appointment.status != Appointment.scheduled ||
                        !appointment.scheduledAt.isAfter(now),
                  )
                  .toList()
                ..sort((a, b) => b.scheduledAt.compareTo(a.scheduledAt));

          return RefreshIndicator(
            onRefresh: () async => setState(_reload),
            child: ListView(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
              children: [
                Text(
                  'Appointments',
                  style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                    fontWeight: FontWeight.w900,
                  ),
                ),
                const SizedBox(height: 4),
                const Text(
                  'Doctor visits for the active profile. A local reminder is '
                  'scheduled ahead of each upcoming appointment.',
                  style: TextStyle(color: AppColors.muted),
                ),
                const SizedBox(height: 16),
                if (data.appointments.isEmpty)
                  _EmptyState(onAdd: _openForm)
                else ...[
                  if (upcoming.isNotEmpty) ...[
                    const _SectionHeader(label: 'Upcoming'),
                    ...upcoming.map(
                      (appointment) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AppointmentCard(
                          appointment: appointment,
                          doctor: appointment.doctorId == null
                              ? null
                              : data.doctors[appointment.doctorId],
                          onAction: (action) =>
                              _handleAction(action, appointment),
                        ),
                      ),
                    ),
                  ],
                  if (others.isNotEmpty) ...[
                    const _SectionHeader(label: 'Past and other'),
                    ...others.map(
                      (appointment) => Padding(
                        padding: const EdgeInsets.only(bottom: 10),
                        child: _AppointmentCard(
                          appointment: appointment,
                          doctor: appointment.doctorId == null
                              ? null
                              : data.doctors[appointment.doctorId],
                          onAction: (action) =>
                              _handleAction(action, appointment),
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(height: 6),
                  const Text(
                    'Reminders are informational only and do not confirm '
                    'attendance. The app does not give medical advice.',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.muted, fontSize: 11),
                  ),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SectionHeader extends StatelessWidget {
  const _SectionHeader({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 8, top: 2),
      child: Text(
        label,
        style: const TextStyle(
          color: AppColors.muted,
          fontSize: 11,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.4,
        ),
      ),
    );
  }
}

class _AppointmentCard extends StatelessWidget {
  const _AppointmentCard({
    required this.appointment,
    required this.doctor,
    required this.onAction,
  });

  final Appointment appointment;
  final Doctor? doctor;
  final ValueChanged<_AppointmentAction> onAction;

  @override
  Widget build(BuildContext context) {
    final color = _statusColor(appointment.status);
    final isUpcoming =
        appointment.status == Appointment.scheduled &&
        appointment.scheduledAt.isAfter(DateTime.now());
    final leadMinutes =
        appointment.reminderMinutesBefore ??
        AppConstants.defaultAppointmentReminderMinutes;

    return Card(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(14, 12, 6, 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(11),
                  ),
                  child: Icon(
                    Icons.event_available_outlined,
                    color: color,
                    size: 21,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        appointment.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _dateTime(appointment.scheduledAt),
                        style: const TextStyle(
                          color: AppColors.muted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 9,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.12),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    _statusLabel(appointment.status),
                    style: TextStyle(
                      color: color,
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                PopupMenuButton<_AppointmentAction>(
                  tooltip: 'Appointment options',
                  onSelected: onAction,
                  itemBuilder: (context) => [
                    const PopupMenuItem(
                      value: _AppointmentAction.edit,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(Icons.edit_outlined),
                        title: Text('Edit'),
                      ),
                    ),
                    if (appointment.status != Appointment.completed)
                      const PopupMenuItem(
                        value: _AppointmentAction.markCompleted,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(
                            Icons.check_circle_outline,
                            color: AppColors.success,
                          ),
                          title: Text('Mark completed'),
                        ),
                      ),
                    if (appointment.status != Appointment.cancelled)
                      const PopupMenuItem(
                        value: _AppointmentAction.markCancelled,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.cancel_outlined),
                          title: Text('Mark cancelled'),
                        ),
                      ),
                    if (appointment.status != Appointment.scheduled)
                      const PopupMenuItem(
                        value: _AppointmentAction.markScheduled,
                        child: ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: Icon(Icons.event_repeat_outlined),
                          title: Text('Mark scheduled'),
                        ),
                      ),
                    const PopupMenuItem(
                      value: _AppointmentAction.delete,
                      child: ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.delete_outline,
                          color: AppColors.error,
                        ),
                        title: Text(
                          'Delete',
                          style: TextStyle(color: AppColors.error),
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
            if (doctor != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.badge_outlined,
                    size: 15,
                    color: AppColors.muted,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      doctor!.specialty == null ||
                              doctor!.specialty!.trim().isEmpty
                          ? doctor!.name
                          : '${doctor!.name} · ${doctor!.specialty}',
                      style: const TextStyle(
                        color: AppColors.muted,
                        fontSize: 12,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (isUpcoming) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  const Icon(
                    Icons.notifications_active_outlined,
                    size: 15,
                    color: AppColors.primary,
                  ),
                  const SizedBox(width: 7),
                  Expanded(
                    child: Text(
                      'Reminder ${_leadLabel(leadMinutes)}',
                      style: const TextStyle(
                        color: AppColors.primary,
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (appointment.note != null &&
                appointment.note!.trim().isNotEmpty) ...[
              const SizedBox(height: 8),
              Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  appointment.note!,
                  style: const TextStyle(
                    color: AppColors.muted,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _EmptyState extends StatelessWidget {
  const _EmptyState({required this.onAdd});

  final VoidCallback onAdd;

  @override
  Widget build(BuildContext context) {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(26),
        child: Column(
          children: [
            const Icon(
              Icons.event_note_outlined,
              size: 52,
              color: AppColors.primary,
            ),
            const SizedBox(height: 14),
            Text(
              'No appointments yet',
              style: Theme.of(
                context,
              ).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 6),
            const Text(
              'Add a doctor visit with its date, time and reason. The app '
              'schedules a local reminder before upcoming appointments.',
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: onAdd,
              icon: const Icon(Icons.add, size: 18),
              label: const Text('Add appointment'),
            ),
          ],
        ),
      ),
    );
  }
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.onRetry});

  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) => Center(
    child: Column(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        const Text('Could not load appointments.'),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ],
    ),
  );
}

Color _statusColor(String status) => switch (status) {
  Appointment.completed => AppColors.success,
  Appointment.cancelled => AppColors.muted,
  _ => AppColors.primary,
};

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

String _dateTime(DateTime value) =>
    '${value.day}/${value.month}/${value.year} '
    '${value.hour.toString().padLeft(2, '0')}:'
    '${value.minute.toString().padLeft(2, '0')}';
