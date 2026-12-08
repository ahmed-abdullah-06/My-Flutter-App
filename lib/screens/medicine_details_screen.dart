import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../models/reminder_model.dart';
import '../services/medicine_service.dart';
import '../services/notification_service.dart';
import '../services/refill_service.dart';
import '../services/reminder_service.dart';
import 'add_medicine_screen.dart';
import '../widgets/app_header.dart';

class MedicineDetailsScreen extends StatefulWidget {
  const MedicineDetailsScreen({super.key, required this.medicine});
  final Medicine medicine;
  @override
  State<MedicineDetailsScreen> createState() => _MedicineDetailsScreenState();
}

class _MedicineDetailsScreenState extends State<MedicineDetailsScreen> {
  final _reminderService = ReminderService();
  late Future<List<Reminder>> _reminders;

  @override
  void initState() {
    super.initState();
    _reminders = _reminderService.getReminders(widget.medicine.id!);
  }

  Future<void> _edit() async {
    final changed = await Navigator.push<bool>(context, MaterialPageRoute(builder: (_) => AddMedicineScreen(medicine: widget.medicine)));
    if (changed == true && mounted) Navigator.pop(context, true);
  }

  Future<void> _deactivate() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Deactivate medicine?'),
        content: const Text('The medicine will leave your active list, but its history will be preserved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Deactivate')),
        ],
      ),
    );
    if (confirmed != true) return;
    await MedicineService().deactivateMedicine(widget.medicine.id!);
    await NotificationService.instance.cancelMedicineReminders(widget.medicine.id!);
    await RefillService.instance.cancelForMedicine(widget.medicine.id!);
    if (mounted) Navigator.pop(context, true);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const AppHeader(),
        body: ListView(
          padding: const EdgeInsets.all(20),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(widget.medicine.name,
                          style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                      if (widget.medicine.strength != null) Text(widget.medicine.strength!,
                          style: const TextStyle(color: Color(0xFF667085))),
                    ],
                  ),
                ),
                IconButton.filledTonal(onPressed: _edit, icon: const Icon(Icons.edit_outlined)),
                const SizedBox(width: 6),
                IconButton.filledTonal(onPressed: _deactivate, icon: const Icon(Icons.archive_outlined)),
              ],
            ),
            const SizedBox(height: 20),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  children: [
                    _InfoRow(label: 'Type', value: widget.medicine.type ?? 'Not specified'),
                    _InfoRow(label: 'Instructions', value: widget.medicine.instructions ?? 'Not specified'),
                    _InfoRow(label: 'Schedule', value: '${_formatDate(widget.medicine.startDate)} - ${_formatDate(widget.medicine.endDate)}'),
                    if (widget.medicine.stockQuantity != null)
                      _InfoRow(label: 'Stock', value: '${widget.medicine.stockQuantity} ${widget.medicine.stockUnit ?? ''}'.trim()),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text('Reminder times', style: Theme.of(context).textTheme.titleMedium),
            FutureBuilder<List<Reminder>>(
              future: _reminders,
              builder: (context, snapshot) {
                if (!snapshot.hasData) return const Padding(padding: EdgeInsets.all(16), child: CircularProgressIndicator());
                return Wrap(spacing: 8, children: snapshot.data!.map((reminder) => Chip(label: Text(reminder.reminderTime))).toList());
              },
            ),
          ],
        ),
      );

  String _formatDate(DateTime? date) => date == null ? 'Not set' : '${date.day}/${date.month}/${date.year}';
}

class _InfoRow extends StatelessWidget {
  const _InfoRow({required this.label, required this.value});
  final String label;
  final String value;
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          SizedBox(width: 110, child: Text(label, style: const TextStyle(fontWeight: FontWeight.bold))),
          Expanded(child: Text(value)),
        ]),
      );
}
