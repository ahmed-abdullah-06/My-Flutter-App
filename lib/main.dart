import 'package:material_ui/material_ui.dart';

import 'routes/app_routes.dart';
import 'screens/add_medicine_screen.dart';
import 'screens/appointments_screen.dart';
import 'screens/doctors_screen.dart';
import 'screens/emergency_card_screen.dart';
import 'screens/history_screen.dart';
import 'screens/home_screen.dart';
import 'screens/interaction_checker_screen.dart';
import 'screens/medicines_screen.dart';
import 'screens/profile_manager_screen.dart';
import 'screens/profile_screen.dart';
import 'screens/profile_setup_screen.dart';
import 'screens/refill_overview_screen.dart';
import 'screens/report_screen.dart';
import 'screens/splash_screen.dart';
import 'screens/statistics_screen.dart';
import 'screens/symptoms_screen.dart';
import 'screens/vitals_charts_screen.dart';
import 'screens/vitals_screen.dart';
import 'utils/app_colors.dart';
import 'utils/app_theme.dart';
import 'widgets/app_drawer.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const MedTimePlusApp());
}

class MedTimePlusApp extends StatelessWidget {
  const MedTimePlusApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'MedTime Plus',
      debugShowCheckedModeBanner: false,
      theme: AppTheme.light,
      home: const SplashScreen(),
      routes: {
        AppRoutes.profileSetup: (_) => const ProfileSetupScreen(),
        AppRoutes.addMedicine: (_) => const AddMedicineScreen(),
        AppRoutes.profileManager: (_) => const ProfileManagerScreen(),
        AppRoutes.refillOverview: (_) => const RefillOverviewScreen(),
        AppRoutes.vitals: (_) => const VitalsScreen(),
        AppRoutes.vitalsCharts: (_) => const VitalsChartsScreen(),
        AppRoutes.symptoms: (_) => const SymptomsScreen(),
        AppRoutes.doctors: (_) => const DoctorsScreen(),
        AppRoutes.appointments: (_) => const AppointmentsScreen(),
        AppRoutes.interactionChecker: (_) => const InteractionCheckerScreen(),
        AppRoutes.report: (_) => const ReportScreen(),
        AppRoutes.emergencyCard: (_) => const EmergencyCardScreen(),
      },
    );
  }
}

/// The five-destination shell. Screens are kept alive in an IndexedStack so
/// scrolling position and loaded data survive tab changes.
class AppShell extends StatefulWidget {
  const AppShell({super.key, this.enableHomeData = true});

  final bool enableHomeData;

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int _selectedIndex = 0;
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  void _navigate(int index) => setState(() => _selectedIndex = index);

  @override
  Widget build(BuildContext context) {
    final screens = <Widget>[
      HomeScreen(enableData: widget.enableHomeData),
      const MedicinesScreen(),
      const HistoryScreen(),
      const StatisticsScreen(),
      const ProfileScreen(),
    ];
    return AppNavigationScope(
      openMenu: () => _scaffoldKey.currentState?.openDrawer(),
      navigate: _navigate,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: AppDrawer(onNavigate: _navigate),
        body: IndexedStack(index: _selectedIndex, children: screens),
        bottomNavigationBar: _BottomNavigationBar(
          selectedIndex: _selectedIndex,
          onSelected: _navigate,
        ),
      ),
    );
  }
}

class _BottomNavigationBar extends StatelessWidget {
  const _BottomNavigationBar({
    required this.selectedIndex,
    required this.onSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onSelected;

  static const _items = [
    (Icons.home_outlined, Icons.home, 'Home'),
    (Icons.medication_outlined, Icons.medication, 'Medicines'),
    (Icons.history_outlined, Icons.history, 'History'),
    (Icons.show_chart_outlined, Icons.show_chart, 'Statistics'),
    (Icons.person_outline, Icons.person, 'Profile'),
  ];

  @override
  Widget build(BuildContext context) {
    return SafeArea(
      top: false,
      child: Container(
        height: 56,
        decoration: const BoxDecoration(
          color: Colors.white,
          border: Border(top: BorderSide(color: Color(0xFFE7ECF4))),
        ),
        child: Row(
          children: [
            for (var index = 0; index < _items.length; index++)
              Expanded(
                child: InkWell(
                  onTap: () => onSelected(index),
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(
                        selectedIndex == index
                            ? _items[index].$2
                            : _items[index].$1,
                        color: selectedIndex == index
                            ? AppColors.primaryStrong
                            : const Color(0xFF9AA9C1),
                        size: 18,
                      ),
                      const SizedBox(height: 2),
                      Text(
                        _items[index].$3,
                        style: TextStyle(
                          color: selectedIndex == index
                              ? AppColors.primaryStrong
                              : const Color(0xFF9AA9C1),
                          fontSize: 8,
                          fontWeight: selectedIndex == index
                              ? FontWeight.w800
                              : FontWeight.w600,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Lets any screen (via AppHeader) open the drawer or switch destination.
class AppNavigationScope extends InheritedWidget {
  const AppNavigationScope({
    super.key,
    required this.openMenu,
    required this.navigate,
    required super.child,
  });

  final VoidCallback openMenu;
  final ValueChanged<int> navigate;

  static AppNavigationScope? of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppNavigationScope>();

  @override
  bool updateShouldNotify(AppNavigationScope oldWidget) =>
      openMenu != oldWidget.openMenu || navigate != oldWidget.navigate;
}
