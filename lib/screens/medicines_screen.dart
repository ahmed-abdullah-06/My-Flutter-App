import 'package:material_ui/material_ui.dart';

import '../models/medicine_model.dart';
import '../services/medicine_service.dart';
import '../services/profile_session.dart';
import 'add_medicine_screen.dart';
import 'medicine_details_screen.dart';
import '../widgets/app_header.dart';

class MedicinesScreen extends StatefulWidget {
  const MedicinesScreen({super.key});

  @override
  State<MedicinesScreen> createState() => _MedicinesScreenState();
}

class _MedicinesScreenState extends State<MedicinesScreen> {
  final _service = MedicineService();
  late Future<List<Medicine>> _medicines;
  String _search = '';
  bool _activeOnly = true;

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

  void _reload() => _medicines = _service.getMedicines(
        includeInactive: true,
        profileId: ProfileSession.instance.activeId,
      );

  Future<void> _openForm([Medicine? medicine]) async {
    final saved = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => AddMedicineScreen(medicine: medicine)),
    );
    if (saved == true && mounted) setState(_reload);
  }

  Future<void> _openDetails(Medicine medicine) async {
    final changed = await Navigator.push<bool>(
      context,
      MaterialPageRoute(builder: (_) => MedicineDetailsScreen(medicine: medicine)),
    );
    if (changed == true && mounted) setState(_reload);
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        appBar: const AppHeader(),
        body: FutureBuilder<List<Medicine>>(
          future: _medicines,
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) return const Center(child: CircularProgressIndicator());
            if (snapshot.hasError) return _ErrorState(message: 'Could not load medicines.', onRetry: () => setState(_reload));
            final medicines = snapshot.data ?? [];
            final filtered = medicines.where((medicine) {
              if (_activeOnly != medicine.isActive) return false;
              if (_search.isEmpty) return true;
              return medicine.name.toLowerCase().contains(_search.toLowerCase());
            }).toList();
            final activeCount = medicines.where((medicine) => medicine.isActive).length;
            final completedCount = medicines.where((medicine) => !medicine.isActive).length;
            if (medicines.isEmpty) return _EmptyState(onAdd: _openForm);
            return RefreshIndicator(
              onRefresh: () async => setState(_reload),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('My medicines',
                                style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w900)),
                            const SizedBox(height: 4),
                            const Text('Manage active schedules, stock levels, and medicine details.',
                                style: TextStyle(fontSize: 13)),
                          ],
                        ),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: _openForm,
                        style: FilledButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          padding: EdgeInsets.zero,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                        ),
                        child: const Icon(Icons.add),
                      ),
                    ],
                  ),
                  const SizedBox(height: 16),
                  TextField(
                    onChanged: (value) => setState(() => _search = value),
                    decoration: InputDecoration(
                      hintText: 'Search medicines',
                      prefixIcon: const Icon(Icons.search),
                      filled: true,
                      fillColor: Colors.white,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide.none,
                      ),
                    ),
                  ),
                  const SizedBox(height: 10),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Row(
                        children: [
                          Expanded(
                            child: _MedicineTab(
                              label: 'Active',
                              count: activeCount,
                              selected: _activeOnly,
                              onTap: () => setState(() => _activeOnly = true),
                            ),
                          ),
                          Expanded(
                            child: _MedicineTab(
                              label: 'Completed',
                              count: completedCount,
                              selected: !_activeOnly,
                              onTap: () => setState(() => _activeOnly = false),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (filtered.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 48),
                      child: Center(child: Text('No medicines in this category.')),
                    )
                  else
                    ...filtered.map((medicine) => Card(
                          child: InkWell(
                            borderRadius: BorderRadius.circular(16),
                            onTap: () => _openDetails(medicine),
                            child: Padding(
                              padding: const EdgeInsets.all(16),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Row(
                                    children: [
                                      Container(
                                        width: 38,
                                        height: 38,
                                        decoration: BoxDecoration(
                                          color: const Color(0xFFEAF1FF),
                                          borderRadius: BorderRadius.circular(10),
                                        ),
                                        child: const Icon(Icons.link, color: Color(0xFF2459A9)),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Text(medicine.name,
                                            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
                                      ),
                                      const Icon(Icons.chevron_right),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Text([medicine.strength, medicine.type].whereType<String>().join(' • '),
                                      style: const TextStyle(color: Color(0xFF667085))),
                                  if (medicine.stockQuantity != null) ...[
                                    const SizedBox(height: 12),
                                    Text('Stock',
                                        style: TextStyle(
                                            color: Theme.of(context).colorScheme.outline,
                                            fontSize: 12,
                                            fontWeight: FontWeight.w700)),
                                    const SizedBox(height: 5),
                                    ClipRRect(
                                      borderRadius: BorderRadius.circular(8),
                                      child: LinearProgressIndicator(
                                        value: 0.5,
                                        minHeight: 7,
                                        color: Theme.of(context).colorScheme.primary,
                                        backgroundColor: const Color(0xFFE5EAF2),
                                      ),
                                    ),
                                    const SizedBox(height: 4),
                                    Text('${medicine.stockQuantity!.toStringAsFixed(medicine.stockQuantity! % 1 == 0 ? 0 : 1)} ${medicine.stockUnit ?? ''} remaining',
                                        style: const TextStyle(fontSize: 12)),
                                  ],
                                ],
                              ),
                            ),
                          ),
                        )),
                ],
              ),
            );
          },
        ),
        floatingActionButton: FloatingActionButton.extended(onPressed: _openForm, icon: const Icon(Icons.add), label: const Text('Add medicine')),
      );
}

class _MedicineTab extends StatelessWidget {
  const _MedicineTab({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final int count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(10),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(
          color: selected ? const Color(0xFFEAF1FF) : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(label,
                style: TextStyle(
                  color: selected ? const Color(0xFF2459A9) : const Color(0xFF667085),
                  fontWeight: FontWeight.w700,
                )),
            const SizedBox(width: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
              decoration: BoxDecoration(
                color: selected ? const Color(0xFFDDE8FF) : const Color(0xFFF1F3F7),
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text('$count', style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800)),
            ),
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
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
            Icon(Icons.medication_outlined, size: 64, color: Theme.of(context).colorScheme.primary),
            const SizedBox(height: 16),
            Text('No medicines yet', style: Theme.of(context).textTheme.headlineSmall),
            const SizedBox(height: 8),
            const Text('Add your first medicine and its reminder times.'),
            const SizedBox(height: 20),
            FilledButton.icon(onPressed: onAdd, icon: const Icon(Icons.add), label: const Text('Add medicine')),
          ]),
        ),
      );
}

class _ErrorState extends StatelessWidget {
  const _ErrorState({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Center(child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
        Text(message),
        const SizedBox(height: 12),
        OutlinedButton(onPressed: onRetry, child: const Text('Retry')),
      ]));
}
