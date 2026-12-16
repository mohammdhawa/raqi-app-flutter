/// «فريقي» (`GET /me/team`): everyone the signed-in manager supervises — the
/// whole unit they manage and every unit below it — each marked as a direct
/// report or not. Direct management itself (one direct manager per person)
/// is unchanged; this is the wider supervisory scope.
class MyTeam {
  const MyTeam({this.unitType, this.unitName, this.members = const []});

  /// The unit the caller manages; null when they manage none (no team).
  final String? unitType;
  final String? unitName;
  final List<MyTeamMember> members;

  List<MyTeamMember> get directReports =>
      members.where((m) => m.isDirectReport).toList();

  List<MyTeamMember> get indirect =>
      members.where((m) => !m.isDirectReport).toList();

  factory MyTeam.fromJson(Map<String, dynamic> json) {
    final unit = json['unit'];
    final members = json['members'];
    return MyTeam(
      unitType: unit is Map ? unit['type'] as String? : null,
      unitName: unit is Map ? unit['name'] as String? : null,
      members: members is List
          ? members
              .whereType<Map>()
              .map((m) => MyTeamMember.fromJson(Map<String, dynamic>.from(m)))
              .where((m) => m.id != 0)
              .toList()
          : const [],
    );
  }
}

class MyTeamMember {
  const MyTeamMember({
    required this.id,
    required this.name,
    this.email,
    this.role,
    this.departmentName,
    this.sectionName,
    this.officeName,
    this.managedUnitType,
    this.managedUnitName,
    this.isDirectReport = false,
    this.directManagerName,
  });

  final int id;
  final String name;
  final String? email;
  final String? role;
  final String? departmentName;
  final String? sectionName;
  final String? officeName;

  /// Set when this member manages a unit within the caller's scope.
  final String? managedUnitType;
  final String? managedUnitName;

  /// Whether this member's direct manager is the caller.
  final bool isDirectReport;

  /// Who this member reports to — shown for the indirect ones.
  final String? directManagerName;

  bool get isManager => managedUnitName != null;

  /// «مدير القسم · قسم النقدية» for a unit manager; otherwise where they
  /// sit, lowest unit first: «مكتب … · قسم …».
  String get placement {
    if (managedUnitName != null) {
      final title = switch (managedUnitType) {
        'office' => 'مدير المكتب',
        'section' => 'مدير القسم',
        'department' => 'مدير الإدارة',
        _ => 'مدير',
      };
      return '$title · $managedUnitName';
    }
    return [officeName, sectionName, departmentName]
        .whereType<String>()
        .where((s) => s.isNotEmpty)
        .take(2)
        .join(' · ');
  }

  /// For search: name, email and every unit name.
  String get searchText => [
        name,
        email,
        departmentName,
        sectionName,
        officeName,
        managedUnitName,
      ].whereType<String>().join(' ').toLowerCase();

  factory MyTeamMember.fromJson(Map<String, dynamic> json) {
    String? nameOf(Object? unit) =>
        unit is Map ? unit['name'] as String? : null;
    final managed = json['managed_unit'];
    final id = json['id'];
    return MyTeamMember(
      id: id is int ? id : int.tryParse('$id') ?? 0,
      name: (json['name'] as String?) ?? '—',
      email: json['email'] as String?,
      role: json['role'] as String?,
      departmentName: nameOf(json['department']),
      sectionName: nameOf(json['section']),
      officeName: nameOf(json['office']),
      managedUnitType: managed is Map ? managed['type'] as String? : null,
      managedUnitName: nameOf(managed),
      isDirectReport: json['direct_report'] == true,
      directManagerName: nameOf(json['direct_manager']),
    );
  }
}
