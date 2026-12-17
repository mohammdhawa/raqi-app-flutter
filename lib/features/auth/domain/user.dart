/// Who a user reports to, as the server works it out from where they sit:
/// the manager of their office, else their section, else their department.
/// A unit's own manager reports to the manager of the unit above it.
class DirectManager {
  const DirectManager({
    required this.id,
    required this.name,
    this.unitType,
    this.unitName,
    this.canApproveLeave = false,
  });

  final int id;
  final String name;

  /// Whether the leave rules accept this person as an approver (the manager
  /// and chief roles). Only then is a new leave request pre-filled with them.
  final bool canApproveLeave;

  /// `office`, `section`, `department` or `general_management`: the unit
  /// whose manager this is.
  final String? unitType;
  final String? unitName;

  /// «مدير القسم», «مدير المكتب»… — what this person is to the user.
  String get title => switch (unitType) {
        'office' => 'مدير المكتب',
        'section' => 'مدير القسم',
        'department' => 'مدير الإدارة',
        'general_management' => 'المدير العام',
        _ => 'المدير المباشر',
      };

  static DirectManager? fromJson(Object? json) {
    if (json is! Map) return null;
    final id = json['id'];
    final name = json['name'];
    if (id is! int || name is! String) return null;
    final unit = json['unit'];
    return DirectManager(
      id: id,
      name: name,
      unitType: unit is Map ? unit['type'] as String? : null,
      unitName: unit is Map ? unit['name'] as String? : null,
      canApproveLeave: json['can_approve_leave'] == true,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'unit': {'type': unitType, 'name': unitName},
        'can_approve_leave': canApproveLeave,
      };
}

/// Authenticated user. Returned by the login endpoint and embedded in
/// document/workflow responses.
class User {
  const User({
    required this.id,
    required this.name,
    this.email,
    this.role,
    this.departmentId,
    this.sectionId,
    this.departmentName,
    this.sectionName,
    this.officeName,
    this.managedUnitLabel,
    this.managedUnitName,
    this.directManager,
    this.leaveApprovers,
    this.attendanceCheck = false,
    this.canViewAttendance = false,
    this.permissions,
    this.sessionStale = false,
  });

  final int id;
  final String name;
  final String? email;
  final String? role; // 'admin', 'manager', 'chief', or 'employee'
  final int? departmentId;
  final int? sectionId;
  final String? departmentName;
  final String? sectionName;

  /// The office (المكتب) within the section, when the user sits in one.
  final String? officeName;

  /// The organizational unit this user is the designated manager of —
  /// «الإدارة العامة», «الإدارة», «القسم» or «المكتب» — and its name. Only a
  /// designated manager may approve or reject, with that unit's stamp.
  final String? managedUnitLabel;
  final String? managedUnitName;

  bool get isDesignatedUnitManager => managedUnitName != null;

  /// Who this user reports to; null for the General Manager, or when the
  /// server has no one above them (or is older than `direct_manager`).
  final DirectManager? directManager;

  /// The fixed approval chain of this user's leave requests, in order, as
  /// the server works it out (`leave_approvers`): the direct manager and,
  /// when they are below department level, the department's manager. Empty
  /// when the user picks the chain; null when the server is older than the
  /// field — see [fixedLeaveApprovers].
  final List<DirectManager>? leaveApprovers;

  /// The approvers a new leave request goes to, unchangeably; empty when the
  /// user picks them. A server older than `leave_approvers` fixed the chain
  /// to the direct manager alone, when the leave rules accepted them.
  List<DirectManager> get fixedLeaveApprovers {
    final chain = leaveApprovers;
    if (chain != null) return chain;
    final manager = directManager;
    return manager != null && manager.canApproveLeave ? [manager] : const [];
  }

  /// Whether this user is gated into the attendance check-in/out flow
  /// (`attendance_check` on the backend — required for `/api/attendance/*`).
  final bool attendanceCheck;

  /// Whether this user may view attendance records (`can_view_attendance`).
  /// Gates access to `GET /attendance/records` and the history screen.
  final bool canViewAttendance;

  /// Effective permission keys from `GET /me` (e.g. `attendance.report.view`).
  /// Null when the profile came from somewhere that does not carry them — the
  /// login response, or a session cached by an older build — in which case
  /// the role-based fallbacks below apply. The server stays the final say.
  final Set<String>? permissions;

  /// True only when startup could not refresh this cached profile from `/me`.
  /// The cached token remains usable for the offline attendance queue, but
  /// role-dependent UI must make the stale state visible to the user.
  final bool sessionStale;

  bool get isAdmin => role == 'admin';
  bool get isChief => role == 'chief';
  bool get isEmployee => role == 'employee';

  /// Only managers may approve leave requests (approvals tab / review flow).
  /// Anyone may *submit* a request — that gate was removed on the backend.
  bool get isManager => role == 'manager';

  /// The legacy document workflow is available only to a known document role.
  /// Null or unrecognised roles deliberately get no document affordances.
  bool get canUseDocumentWorkflow => isAdmin || isManager || isChief;

  /// The roles the backend's legacy gates let into the attendance reports and
  /// the HR leave actions — used only when [permissions] is unknown.
  bool get _legacyAttendanceReach =>
      isAdmin || isManager || isChief || canViewAttendance;

  /// Team screen: the day's attendance board (`attendance.report.view`).
  bool get canViewTeam =>
      permissions?.contains('attendance.report.view') ?? _legacyAttendanceReach;

  /// Cutting an approved leave short when the employee is back at work
  /// (`leave.excuse`, the same capability that files an excuse).
  bool get canRecordReturnToWork =>
      permissions?.contains('leave.excuse') ?? _legacyAttendanceReach;

  factory User.empty() => const User(
        id: 0,
        name: '',
        email: '',
      );

  factory User.fromJson(Map<String, dynamic> json) {
    final dept = json['department'] as Map<String, dynamic>?;
    final sect = json['section'] as Map<String, dynamic>?;
    final office = json['office'] as Map<String, dynamic>?;
    final managed = json['managed_unit'] as Map<String, dynamic>?;
    return User(
      id: json['id'] as int,
      name: json['name'] as String,
      email: json['email'] as String?,
      role: json['role'] as String?,
      departmentId: json['department_id'] as int?,
      sectionId: json['section_id'] as int?,
      departmentName: dept?['name'] as String?,
      sectionName: sect?['name'] as String?,
      officeName: office?['name'] as String?,
      managedUnitLabel: managed?['label'] as String?,
      managedUnitName: managed?['name'] as String?,
      directManager: DirectManager.fromJson(json['direct_manager']),
      leaveApprovers: json['leave_approvers'] is List
          ? [
              for (final entry in json['leave_approvers'] as List)
                if (DirectManager.fromJson(entry) case final approver?)
                  approver,
            ]
          : null,
      attendanceCheck: (json['attendance_check'] as bool?) ?? false,
      canViewAttendance: (json['can_view_attendance'] as bool?) ?? false,
      permissions: json['permissions'] is List
          ? (json['permissions'] as List).map((e) => e.toString()).toSet()
          : null,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'email': email,
        'role': role,
        'department_id': departmentId,
        'section_id': sectionId,
        if (departmentName != null) 'department': {'name': departmentName},
        if (sectionName != null) 'section': {'name': sectionName},
        if (officeName != null) 'office': {'name': officeName},
        if (managedUnitName != null)
          'managed_unit': {'label': managedUnitLabel, 'name': managedUnitName},
        if (directManager != null) 'direct_manager': directManager!.toJson(),
        if (leaveApprovers != null)
          'leave_approvers': [for (final a in leaveApprovers!) a.toJson()],
        'attendance_check': attendanceCheck,
        'can_view_attendance': canViewAttendance,
        if (permissions != null) 'permissions': permissions!.toList()..sort(),
      };

  User copyWith({bool? sessionStale}) => User(
        id: id,
        name: name,
        email: email,
        role: role,
        departmentId: departmentId,
        sectionId: sectionId,
        departmentName: departmentName,
        sectionName: sectionName,
        officeName: officeName,
        managedUnitLabel: managedUnitLabel,
        managedUnitName: managedUnitName,
        directManager: directManager,
        leaveApprovers: leaveApprovers,
        attendanceCheck: attendanceCheck,
        canViewAttendance: canViewAttendance,
        permissions: permissions,
        sessionStale: sessionStale ?? this.sessionStale,
      );
}
