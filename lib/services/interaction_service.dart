import '../database/database_helper.dart';
import '../database/database_tables.dart';
import '../models/interaction_rule_model.dart';
import '../models/interaction_warning_model.dart';
import '../models/medicine_model.dart';
import '../utils/interaction_matcher.dart';
import 'medicine_service.dart';
import 'profile_session.dart';

/// Offline interaction checker.
///
/// The rules live locally in `interaction_rules`; nothing is sent anywhere and
/// no online drug database is used. Warnings are informational only and never
/// change a medicine, reminder or dose.
class InteractionService {
  InteractionService({
    DatabaseHelper? databaseHelper,
    MedicineService? medicineService,
  }) : _databaseHelper = databaseHelper ?? DatabaseHelper.instance,
       _medicineService = medicineService ?? MedicineService();

  static final InteractionService instance = InteractionService();

  final DatabaseHelper _databaseHelper;
  final MedicineService _medicineService;
  bool _catalogReady = false;

  /// Active rules from the built-in list.
  Future<List<InteractionRule>> getActiveRules() async {
    await _ensureCatalog();
    final db = await _databaseHelper.database;
    final rows = await db.query(
      DatabaseTables.interactionRules,
      where: 'is_active = 1',
      orderBy: 'id ASC',
    );
    return rows.map(InteractionRule.fromMap).toList();
  }

  /// Checks the active medicines of one profile (the active profile by
  /// default) against the built-in reference list.
  Future<List<InteractionWarning>> checkProfile({int? profileId}) async {
    final medicines = await _medicineService.getMedicines(
      profileId: profileId,
    );
    final rules = await getActiveRules();
    return InteractionMatcher.findWarnings(medicines: medicines, rules: rules);
  }

  /// Checks a medicine that is about to be saved against the profile's other
  /// active medicines.
  ///
  /// [excludeMedicineId] leaves the medicine being edited out of the
  /// comparison so it cannot conflict with itself.
  Future<List<InteractionWarning>> checkCandidate(
    String candidateName, {
    int? profileId,
    int? excludeMedicineId,
  }) async {
    final trimmed = candidateName.trim();
    if (trimmed.isEmpty) return const <InteractionWarning>[];

    final medicines = (await _medicineService.getMedicines(
      profileId: profileId,
    )).where((medicine) => medicine.id != excludeMedicineId).toList();
    if (medicines.isEmpty) return const <InteractionWarning>[];

    final rules = await getActiveRules();
    const candidateId = -1;
    final candidate = Medicine(
      id: candidateId,
      profileId: profileId ?? ProfileSession.instance.activeId,
      name: trimmed,
      createdAt: DateTime.now(),
    );

    return InteractionMatcher.findWarnings(
      medicines: [...medicines, candidate],
      rules: rules,
    ).where((warning) => warning.involvesMedicineId(candidateId)).toList();
  }

  Future<void> _ensureCatalog() async {
    if (_catalogReady) return;
    await _databaseHelper.ensureInteractionCatalogSeeded();
    _catalogReady = true;
  }
}
