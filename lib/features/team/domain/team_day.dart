/// One day of the team's attendance, as a manager or HR sees it: who is in,
/// who is missing, who is on leave. Built from `GET /attendance/report` and
/// `GET /attendance/absent-today` for the same date; the backend scopes both
/// to the viewer's reach: admins, HR and the General Manager see everyone,
/// other managers the unit they run and every unit below it, plus any unit an
/// administrator granted them tracking over (view only: see `canManage`).
class TeamDay {
  const TeamDay({
    required this.date,
    required this.workingDay,
    this.present = const [],
    this.absent = const [],
    this.absentTotal = 0,
    this.onLeave = const [],
    this.excused = const [],
    this.missingCheckout = const [],
    this.rejected = const [],
  });

  final DateTime date;

  /// False on a weekend or holiday: nobody is expected, so nobody is absent.
  final bool workingDay;

  /// Checked in (still at work or already left).
  final List<TeamAttendanceRow> present;

  /// Expected to attend but no check-in. [absentTotal] is the server's count,
  /// which can exceed [absent] if the list was cut off.
  final List<TeamMember> absent;
  final int absentTotal;

  /// Planned leave covering the day.
  final List<TeamLeaveRow> onLeave;

  /// Absences HR justified after the fact.
  final List<TeamLeaveRow> excused;

  /// Checked in, never checked out, closed by the nightly job.
  final List<TeamAttendanceRow> missingCheckout;

  /// Days HR refused (wrong place or wrong selfie); they count as absent.
  final List<TeamAttendanceRow> rejected;

  /// Everything that needs a second look, in one list.
  List<TeamAttendanceRow> get flagged => [...missingCheckout, ...rejected];

  List<TeamLeaveRow> get away => [...onLeave, ...excused];
}

/// Someone on the team — the shape `/absent-today` lists.
class TeamMember {
  const TeamMember({
    required this.id,
    required this.name,
    this.department,
    this.section,
    this.canManage = true,
  });

  final int id;
  final String name;
  final String? department;
  final String? section;

  /// See [TeamAttendanceRow.canManage].
  final bool canManage;

  factory TeamMember.fromJson(Map<String, dynamic> json) => TeamMember(
        id: _int(json['id']),
        name: json['name']?.toString() ?? '',
        department: _name(json['department']),
        section: _name(json['section']),
        canManage: _canManage(json),
      );
}

/// An attendance row from the daily report.
class TeamAttendanceRow {
  const TeamAttendanceRow({
    required this.userId,
    required this.name,
    required this.status,
    this.department,
    this.section,
    this.checkIn,
    this.checkOut,
    this.workHours,
    this.rejectionReason,
    this.canManage = true,
  });

  final int userId;
  final String name;

  /// `checked_in`, `checked_out`, `missing_checkout` or `rejected`.
  final String status;
  final String? department;
  final String? section;
  final DateTime? checkIn;
  final DateTime? checkOut;

  /// Hours worked (checked-out rows only), e.g. 8.5.
  final double? workHours;
  final String? rejectionReason;

  /// Whether the viewer may act on this person, or only watch them through a
  /// unit an administrator granted them tracking over. The server refuses
  /// excuses, corrections and returns to work outside the viewer's own team.
  final bool canManage;

  bool get stillAtWork => status == 'checked_in';

  factory TeamAttendanceRow.fromJson(
    Map<String, dynamic> json, {
    String? statusOverride,
  }) {
    final rejection = json['rejection'];
    return TeamAttendanceRow(
      userId: _int(json['user_id']),
      name: json['name']?.toString() ?? '',
      status: statusOverride ?? json['status']?.toString() ?? '',
      department: json['department']?.toString(),
      section: json['section']?.toString(),
      checkIn: _date(json['check_in_time']),
      checkOut: _date(json['check_out_time']),
      workHours: (json['work_hours'] as num?)?.toDouble(),
      // reason_label is the human-readable form of the reason code.
      rejectionReason: rejection is Map
          ? (rejection['reason_label'] ?? rejection['reason'])?.toString()
          : null,
      canManage: _canManage(json),
    );
  }
}

/// Approved leave (or an HR excuse) covering the day.
class TeamLeaveRow {
  const TeamLeaveRow({
    required this.leaveRequestId,
    required this.userId,
    required this.name,
    required this.isExcuse,
    this.department,
    this.section,
    this.leaveTypeName,
    this.startDate,
    this.endDate,
    this.approvedBy,
    this.canManage = true,
  });

  final int leaveRequestId;
  final int userId;
  final String name;

  /// An HR-filed excuse for an absence that already happened. It can be
  /// retracted, but not cut short — there is nothing left of it to give back.
  final bool isExcuse;
  final String? department;
  final String? section;
  final String? leaveTypeName;
  final DateTime? startDate;
  final DateTime? endDate;
  final String? approvedBy;

  /// See [TeamAttendanceRow.canManage].
  final bool canManage;

  factory TeamLeaveRow.fromJson(Map<String, dynamic> json) => TeamLeaveRow(
        leaveRequestId: _int(json['leave_request_id']),
        userId: _int(json['user_id']),
        name: json['name']?.toString() ?? '',
        isExcuse: json['is_excuse'] == true,
        department: json['department']?.toString(),
        section: json['section']?.toString(),
        leaveTypeName: json['leave_type_name']?.toString(),
        startDate: _date(json['start_date']),
        endDate: _date(json['end_date']),
        approvedBy: json['approved_by']?.toString(),
        canManage: _canManage(json),
      );
}

/// What `POST .../return-to-work` did.
class ReturnToWorkResult {
  const ReturnToWorkResult({
    required this.cancelled,
    required this.daysReturned,
  });

  /// True when the employee was back on the leave's first day, so the whole
  /// leave was cancelled rather than shortened.
  final bool cancelled;

  /// Balance days handed back (0 for a leave type that doesn't deduct).
  final int daysReturned;

  factory ReturnToWorkResult.fromJson(Map<String, dynamic> json) =>
      ReturnToWorkResult(
        cancelled: json['cancelled'] == true,
        daysReturned: _int(json['days_returned']),
      );
}

/// `can_manage` from the server; a backend that predates the flag sends none,
/// and every row it lists is the viewer's own team.
bool _canManage(Map<String, dynamic> json) => json['can_manage'] != false;

int _int(Object? v) => v is int ? v : int.tryParse('${v ?? ''}') ?? 0;

DateTime? _date(Object? v) =>
    v == null ? null : DateTime.tryParse(v.toString().replaceFirst(' ', 'T'));

/// `{"id": 1, "name": "..."}` or a bare string.
String? _name(Object? v) {
  if (v is Map) return v['name']?.toString();
  return v?.toString();
}
