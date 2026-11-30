class Doctor {
  const Doctor({
    this.id,
    this.profileId = 1,
    required this.name,
    this.specialty,
    this.phone,
    this.email,
    this.clinic,
    this.address,
    this.note,
    this.isActive = true,
    required this.createdAt,
  });

  final int? id;
  final int profileId;
  final String name;
  final String? specialty;
  final String? phone;
  final String? email;
  final String? clinic;
  final String? address;
  final String? note;
  final bool isActive;
  final DateTime createdAt;

  Map<String, Object?> toMap() => {
        'id': id,
        'profile_id': profileId,
        'name': name,
        'specialty': specialty,
        'phone': phone,
        'email': email,
        'clinic': clinic,
        'address': address,
        'note': note,
        'is_active': isActive ? 1 : 0,
        'created_at': createdAt.toIso8601String(),
      };

  factory Doctor.fromMap(Map<String, Object?> map) => Doctor(
        id: map['id'] as int?,
        profileId: (map['profile_id'] as int?) ?? 1,
        name: map['name'] as String,
        specialty: map['specialty'] as String?,
        phone: map['phone'] as String?,
        email: map['email'] as String?,
        clinic: map['clinic'] as String?,
        address: map['address'] as String?,
        note: map['note'] as String?,
        isActive: map['is_active'] == 1,
        createdAt: DateTime.parse(map['created_at'] as String),
      );
}
