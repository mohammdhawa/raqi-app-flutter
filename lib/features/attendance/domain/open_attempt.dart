import 'attendance_record.dart';

/// A refused attendance attempt that is still open: the employee may justify
/// it (`can_justify` — refused, nothing submitted yet, inside the window) or
/// withdraw it (`can_withdraw` — refused, or its justification still pending)
/// to record again. While one is open for a day and type the server refuses
/// another of that type that day.
///
/// A server older than withdrawal sends no `can_withdraw`: only justifiable
/// rows are kept then, exactly as before.
class OpenAttempt {
  const OpenAttempt({
    required this.id,
    required this.type,
    required this.attemptedAt,
    this.deadline,
    this.reasonLabel,
    this.canJustify = false,
    this.canWithdraw = false,
    this.underReview = false,
  });

  final int id;
  final AttendanceType type;
  final DateTime attemptedAt;

  /// The last moment a justification is accepted.
  final DateTime? deadline;

  /// The server's Arabic wording for why it was refused, when shown to the
  /// employee (enforced mode only).
  final String? reasonLabel;

  final bool canJustify;
  final bool canWithdraw;

  /// Its justification is with HR (`pending_review`).
  final bool underReview;

  /// Whether it was made on [day]'s calendar date.
  bool isOn(DateTime day) =>
      attemptedAt.year == day.year &&
      attemptedAt.month == day.month &&
      attemptedAt.day == day.day;

  /// Reads one attempt row (`GET /attendance/my-attempts`, or the `attempt`
  /// of a refusal); null unless it can still be justified or withdrawn.
  static OpenAttempt? fromJson(Map<String, dynamic> json) {
    final canJustify = json['can_justify'] == true;
    final canWithdraw = json['can_withdraw'] == true;
    if (!canJustify && !canWithdraw) return null;
    final id = json['id'];
    final at = DateTime.tryParse(json['attempted_at']?.toString() ?? '');
    if (id is! num || at == null) return null;
    final deadline =
        DateTime.tryParse(json['justify_deadline']?.toString() ?? '');
    final reason = json['geo_reason_label'] ?? json['status_label'];
    return OpenAttempt(
      id: id.toInt(),
      type: AttendanceType.fromString(json['type'] as String?),
      attemptedAt: at.toLocal(),
      deadline: deadline?.toLocal(),
      reasonLabel: reason is String && reason.isNotEmpty ? reason : null,
      canJustify: canJustify,
      canWithdraw: canWithdraw,
      underReview: json['status'] == 'pending_review',
    );
  }
}

/// Today's open attempt of [type] among [open], or null — the one that
/// would make the server refuse a new [type] today.
OpenAttempt? openAttemptToday(
  List<OpenAttempt> open,
  AttendanceType type,
  DateTime now,
) {
  for (final a in open) {
    if (a.type == type && a.canWithdraw && a.isOn(now)) return a;
  }
  return null;
}
