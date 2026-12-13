/// One built-in interaction entry.
///
/// [medicine] and [interactingMedicine] are pipe-separated alias lists, for
/// example `paracetamol|acetaminophen|panadol`. The checker splits them and
/// matches whole words in the medicine name the user typed, so brand-name
/// aliases can be included without extra columns.
typedef InteractionSeed = ({
  String medicine,
  String interactingMedicine,
  String severity,
  String description,
});

/// Built-in interaction reference list, inserted once into `interaction_rules`
/// with `is_seeded = 1`.
///
/// The list is intentionally small and general. It is informational only and
/// is not a complete interaction database, a diagnosis or medical advice.
const List<InteractionSeed> interactionSeedData = <InteractionSeed>[
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'aspirin|asa',
    severity: 'major',
    description:
        'Both reduce clotting, so using them together can increase the risk '
        'of bleeding.',
  ),
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'ibuprofen|advil|brufen',
    severity: 'major',
    description:
        'NSAIDs can increase the risk of bleeding when taken with warfarin.',
  ),
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'naproxen|aleve',
    severity: 'major',
    description: "Naproxen can add to warfarin's bleeding risk.",
  ),
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'amiodarone',
    severity: 'major',
    description:
        'Amiodarone can increase the effect of warfarin; prescribers commonly '
        'check INR when these are used together.',
  ),
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'metronidazole|flagyl',
    severity: 'major',
    description: 'Metronidazole can increase the effect of warfarin.',
  ),
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'fluconazole|diflucan',
    severity: 'major',
    description: 'Fluconazole can increase the effect of warfarin.',
  ),
  (
    medicine: 'warfarin|coumadin',
    interactingMedicine: 'paracetamol|acetaminophen|panadol|tylenol',
    severity: 'moderate',
    description:
        'Regular use of paracetamol at higher doses may increase INR in some '
        'people.',
  ),
  (
    medicine: 'aspirin|asa',
    interactingMedicine: 'ibuprofen|advil|brufen',
    severity: 'moderate',
    description:
        'Ibuprofen may reduce the antiplatelet effect of aspirin and increase '
        'stomach irritation.',
  ),
  (
    medicine: 'aspirin|asa',
    interactingMedicine: 'clopidogrel|plavix',
    severity: 'moderate',
    description:
        'Both affect platelets, so combined use can increase bleeding risk.',
  ),
  (
    medicine: 'ibuprofen|advil|brufen',
    interactingMedicine: 'lisinopril|zestril',
    severity: 'moderate',
    description:
        'NSAIDs may reduce blood-pressure control and add strain on the '
        'kidneys.',
  ),
  (
    medicine: 'ibuprofen|advil|brufen',
    interactingMedicine: 'lithium',
    severity: 'major',
    description: 'NSAIDs can raise lithium levels.',
  ),
  (
    medicine: 'ibuprofen|advil|brufen',
    interactingMedicine: 'methotrexate',
    severity: 'major',
    description:
        'NSAIDs can reduce how quickly methotrexate is cleared from the body.',
  ),
  (
    medicine: 'lisinopril|zestril',
    interactingMedicine: 'spironolactone|aldactone',
    severity: 'major',
    description: 'Both can raise potassium levels.',
  ),
  (
    medicine: 'lisinopril|zestril',
    interactingMedicine: 'potassium chloride',
    severity: 'moderate',
    description: 'Combined use can raise potassium levels.',
  ),
  (
    medicine: 'simvastatin|zocor',
    interactingMedicine: 'clarithromycin|klacid|biaxin',
    severity: 'major',
    description:
        'Clarithromycin can raise simvastatin levels and increase the risk of '
        'muscle side effects.',
  ),
  (
    medicine: 'simvastatin|zocor',
    interactingMedicine: 'amlodipine|norvasc',
    severity: 'moderate',
    description:
        'Amlodipine can raise simvastatin levels; prescribers often review '
        'this combination.',
  ),
  (
    medicine: 'simvastatin|zocor',
    interactingMedicine: 'amiodarone',
    severity: 'major',
    description:
        'Amiodarone can raise simvastatin levels and increase the risk of '
        'muscle side effects.',
  ),
  (
    medicine: 'ciprofloxacin|cipro',
    interactingMedicine: 'calcium carbonate|calcium|tums|antacid',
    severity: 'moderate',
    description:
        'Calcium and antacids can reduce how much ciprofloxacin is absorbed.',
  ),
  (
    medicine: 'ciprofloxacin|cipro',
    interactingMedicine: 'theophylline',
    severity: 'major',
    description: 'Ciprofloxacin can raise theophylline levels.',
  ),
  (
    medicine: 'doxycycline|vibramycin',
    interactingMedicine: 'ferrous sulfate|iron',
    severity: 'moderate',
    description: 'Iron can reduce how much doxycycline is absorbed.',
  ),
  (
    medicine: 'levothyroxine|synthroid|eltroxin',
    interactingMedicine: 'calcium carbonate|calcium|tums',
    severity: 'moderate',
    description: 'Calcium can reduce how much levothyroxine is absorbed.',
  ),
  (
    medicine: 'levothyroxine|synthroid|eltroxin',
    interactingMedicine: 'ferrous sulfate|iron',
    severity: 'moderate',
    description: 'Iron can reduce how much levothyroxine is absorbed.',
  ),
  (
    medicine: 'levothyroxine|synthroid|eltroxin',
    interactingMedicine: 'omeprazole|prilosec',
    severity: 'moderate',
    description:
        'Acid-reducing medicines can reduce how much levothyroxine is '
        'absorbed.',
  ),
  (
    medicine: 'omeprazole|prilosec',
    interactingMedicine: 'clopidogrel|plavix',
    severity: 'major',
    description: 'Omeprazole may reduce the activation of clopidogrel.',
  ),
  (
    medicine: 'sertraline|zoloft',
    interactingMedicine: 'tramadol|tramal',
    severity: 'major',
    description:
        'Both affect serotonin; together they can increase serotonin-related '
        'effects and seizure risk.',
  ),
  (
    medicine: 'fluoxetine|prozac',
    interactingMedicine: 'tramadol|tramal',
    severity: 'major',
    description:
        'Both affect serotonin; together they can increase serotonin-related '
        'effects and seizure risk.',
  ),
  (
    medicine: 'sertraline|zoloft',
    interactingMedicine: 'aspirin|asa',
    severity: 'moderate',
    description:
        'SSRIs with aspirin can increase the risk of gastrointestinal '
        'bleeding.',
  ),
  (
    medicine: 'digoxin|lanoxin',
    interactingMedicine: 'amiodarone',
    severity: 'major',
    description: 'Amiodarone can raise digoxin levels.',
  ),
  (
    medicine: 'digoxin|lanoxin',
    interactingMedicine: 'verapamil|isoptin',
    severity: 'major',
    description: 'Verapamil can raise digoxin levels.',
  ),
  (
    medicine: 'nitroglycerin|nitrostat',
    interactingMedicine: 'sildenafil|viagra',
    severity: 'major',
    description:
        'Both widen blood vessels; together they can cause a severe drop in '
        'blood pressure.',
  ),
  (
    medicine: 'allopurinol|zyloric',
    interactingMedicine: 'azathioprine|imuran',
    severity: 'major',
    description:
        'Allopurinol can raise azathioprine levels and increase bone-marrow '
        'effects.',
  ),
  (
    medicine: 'lithium',
    interactingMedicine: 'lisinopril|zestril',
    severity: 'major',
    description: 'ACE inhibitors can raise lithium levels.',
  ),
  (
    medicine: 'methotrexate',
    interactingMedicine: 'trimethoprim',
    severity: 'major',
    description:
        'Both affect folate; combined use can increase bone-marrow effects.',
  ),
  (
    medicine: 'allopurinol|zyloric',
    interactingMedicine: 'amoxicillin|amoxil',
    severity: 'minor',
    description:
        'Allopurinol with amoxicillin has been linked to a higher chance of a '
        'skin rash.',
  ),
];
