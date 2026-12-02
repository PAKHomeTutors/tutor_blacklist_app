class PersonModel {
  final int? id;
  final String fullName;
  final String? fatherName;
  final String? cnic;
  final String? address;
  final String role;
  final String overallStatus;

  /// Semicolon-separated alternative CNICs / aliases (e.g. "42101-1234567-1;Ali Khan").
  /// Stored as TEXT in SQLite; parse via [aliasList] when needed.
  final String? aliases;

  const PersonModel({
    this.id,
    required this.fullName,
    this.fatherName,
    this.cnic,
    this.address,
    required this.role,
    required this.overallStatus,
    this.aliases,
  });

  List<String> get aliasList {
    if (aliases == null || aliases!.trim().isEmpty) return [];
    return aliases!
        .split(';')
        .map((e) => e.trim())
        .where((e) => e.isNotEmpty)
        .toList();
  }

  Map<String, dynamic> toMap() => {
        'id': id,
        'full_name': fullName,
        'father_name': fatherName,
        'cnic': cnic,
        'address': address,
        'role': role,
        'overall_status': overallStatus,
        'aliases': aliases,
      };

  factory PersonModel.fromMap(Map<String, dynamic> map) => PersonModel(
        id: map['id'] as int?,
        fullName: (map['full_name'] as String?) ?? '',
        fatherName: map['father_name'] as String?,
        cnic: map['cnic'] as String?,
        address: map['address'] as String?,
        role: (map['role'] as String?) ?? 'Tutor',
        overallStatus: (map['overall_status'] as String?) ?? 'Unverified',
        aliases: map['aliases'] as String?,
      );

  PersonModel copyWith({
    int? id,
    String? fullName,
    String? fatherName,
    String? cnic,
    String? address,
    String? role,
    String? overallStatus,
    String? aliases,
  }) =>
      PersonModel(
        id: id ?? this.id,
        fullName: fullName ?? this.fullName,
        fatherName: fatherName ?? this.fatherName,
        cnic: cnic ?? this.cnic,
        address: address ?? this.address,
        role: role ?? this.role,
        overallStatus: overallStatus ?? this.overallStatus,
        aliases: aliases ?? this.aliases,
      );
}