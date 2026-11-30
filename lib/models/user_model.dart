class UserProfile {
  const UserProfile({
    this.id,
    required this.name,
    this.email,
    this.age,
    this.relation,
    this.emergencyContact,
    this.bloodGroup,
    required this.createdAt,
  });

  final int? id;
  final String name;
  final String? email;
  final int? age;

  // v2 profile details. All are optional because upgraded v1 rows start null.
  /// Free-text relationship, e.g. 'self', 'parent' or 'caregiver'.
  final String? relation;

  /// Free-text emergency contact (name and/or phone).
  final String? emergencyContact;

  /// Free-text blood group, e.g. 'A+'.
  final String? bloodGroup;

  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'name': name,
        'email': email,
        'age': age,
        'relation': relation,
        'emergency_contact': emergencyContact,
        'blood_group': bloodGroup,
        'created_at': createdAt.toIso8601String(),
      };

  factory UserProfile.fromMap(Map<String, Object?> map) => UserProfile(
        id: map['id'] as int?,
        name: map['name'] as String,
        email: map['email'] as String?,
        age: map['age'] as int?,
        relation: map['relation'] as String?,
        emergencyContact: map['emergency_contact'] as String?,
        bloodGroup: map['blood_group'] as String?,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
