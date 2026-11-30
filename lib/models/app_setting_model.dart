class AppSetting {
  const AppSetting({
    required this.key,
    this.value,
    required this.updatedAt,
  });

  final String key;
  final String? value;
  final DateTime updatedAt;

  Map<String, Object?> toMap() => {
        'key': key,
        'value': value,
        'updated_at': updatedAt.toIso8601String(),
      };

  factory AppSetting.fromMap(Map<String, Object?> map) => AppSetting(
        key: map['key'] as String,
        value: map['value'] as String?,
        updatedAt: DateTime.parse(map['updated_at'] as String),
      );
}
