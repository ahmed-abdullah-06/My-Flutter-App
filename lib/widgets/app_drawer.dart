import 'package:material_ui/material_ui.dart';

import '../routes/app_routes.dart';

class AppDrawer extends StatelessWidget {
  const AppDrawer({super.key, required this.onNavigate});

  final ValueChanged<int> onNavigate;

  static const destinations = [
    (
      icon: Icons.home_outlined,
      activeIcon: Icons.home,
      label: 'Home',
      index: 0,
    ),
    (
      icon: Icons.medication_outlined,
      activeIcon: Icons.medication,
      label: 'Medicines',
      index: 1,
    ),
    (
      icon: Icons.history_outlined,
      activeIcon: Icons.history,
      label: 'History',
      index: 2,
    ),
    (
      icon: Icons.show_chart,
      activeIcon: Icons.show_chart,
      label: 'Statistics',
      index: 3,
    ),
    (
      icon: Icons.person_outline,
      activeIcon: Icons.person,
      label: 'Profile',
      index: 4,
    ),
  ];

  @override
  Widget build(BuildContext context) {
    return Drawer(
      width: MediaQuery.sizeOf(context).width * 0.82,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.horizontal(right: Radius.circular(28)),
      ),
      child: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 12, 12, 16),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: const Color(0xFF2459A9),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: const Icon(
                      Icons.favorite_outline,
                      color: Colors.white,
                      size: 20,
                    ),
                  ),
                  const SizedBox(width: 10),
                  const Expanded(
                    child: Text(
                      'MedTime Plus',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 16,
                      ),
                    ),
                  ),
                  IconButton(
                    onPressed: () => Navigator.pop(context),
                    icon: const Icon(Icons.close),
                  ),
                ],
              ),
            ),
            Expanded(
              child: ListView(
                padding: EdgeInsets.zero,
                children: [
                  ...destinations.map(
                    (destination) => Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 12),
                      child: ListTile(
                        leading: Icon(destination.icon),
                        title: Text(destination.label),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10),
                        ),
                        onTap: () {
                          Navigator.pop(context);
                          onNavigate(destination.index);
                        },
                      ),
                    ),
                  ),
                  const Divider(height: 18),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.monitor_heart_outlined),
                      title: const Text('Vitals'),
                      subtitle: const Text('Add and review readings'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.vitals);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.insights_outlined),
                      title: const Text('Vitals charts'),
                      subtitle: const Text('7, 30 and 90 day trends'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.vitalsCharts);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.healing_outlined),
                      title: const Text('Symptom journal'),
                      subtitle: const Text('Symptoms and side effects'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.symptoms);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.badge_outlined),
                      title: const Text('Doctors'),
                      subtitle: const Text('Saved doctor contacts'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.doctors);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.event_note_outlined),
                      title: const Text('Appointments'),
                      subtitle: const Text('Visits and local reminders'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.appointments);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.warning_amber_rounded),
                      title: const Text('Interaction checker'),
                      subtitle: const Text('Warnings for active medicines'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.interactionChecker);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.picture_as_pdf_outlined),
                      title: const Text('Health report'),
                      subtitle: const Text('PDF summary to share or save'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.report);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.medical_information_outlined),
                      title: const Text('Emergency medical ID'),
                      subtitle: const Text(
                        'Name, medicines and emergency contact',
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.emergencyCard);
                      },
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 12),
                    child: ListTile(
                      leading: const Icon(Icons.inventory_2_outlined),
                      title: const Text('Refill overview'),
                      subtitle: const Text('Estimated run-out dates'),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                      onTap: () {
                        final navigator = Navigator.of(context);
                        navigator.pop();
                        navigator.pushNamed(AppRoutes.refillOverview);
                      },
                    ),
                  ),
                  const Padding(
                    padding: EdgeInsets.all(20),
                    child: Text('MedTime Plus'),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
