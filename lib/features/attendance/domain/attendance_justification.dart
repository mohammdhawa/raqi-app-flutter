// Attendance justifications: what an employee sends when the geographic
// check did not accept an attempt (outside the work location, or location
// unverified), and what HR decided. HR reviews on the dashboard; the app
// only submits and lists.

/// The server's categories, in the order the form offers them. The server
/// validates the key and sends its own label back in every response, so
/// this list only drives the form's chips.
const justificationCategories = <(String, String)>[
  ('official_assignment', 'مهمة رسمية'),
  ('field_visit', 'زيارة ميدانية'),
  ('external_meeting', 'اجتماع خارجي'),
  ('administrative_assignment', 'تكليف إداري'),
  ('gps_issue', 'مشكلة في تحديد الموقع'),
  ('emergency', 'ظرف طارئ'),
  ('other', 'سبب آخر'),
];

/// The server's explanation bounds (StoreAttendanceJustificationRequest).
const justificationExplanationMin = 10;
const justificationExplanationMax = 2000;

/// The attachment bounds: jpg / png / pdf, at most 5 MB.
const justificationAttachmentExtensions = ['jpg', 'jpeg', 'png', 'pdf'];
const justificationAttachmentMaxBytes = 5 * 1024 * 1024;

enum JustificationStatus {
  pending,
  approved,
  rejected,

  /// The employee took it back, with its attempt, before HR decided.
  withdrawn;

  static JustificationStatus fromApi(Object? raw) => switch (raw) {
        'approved' => JustificationStatus.approved,
        'rejected' => JustificationStatus.rejected,
        'withdrawn' => JustificationStatus.withdrawn,
        _ => JustificationStatus.pending,
      };
}

/// One justification as `GET /attendance/my-justifications` returns it.
class AttendanceJustification {
  const AttendanceJustification({
    required this.id,
    required this.attemptId,
    required this.category,
    required this.categoryLabel,
    required this.explanation,
    required this.status,
    required this.statusLabel,
    required this.hasAttachment,
    this.attachmentName,
    this.reviewNote,
    this.submittedAt,
    this.reviewedAt,
    this.attemptType,
    this.attemptedAt,
    this.geoStatusLabel,
    this.workLocationName,
    this.canWithdraw = false,
  });

  final int id;
  final int attemptId;
  final String category;
  final String categoryLabel;
  final String explanation;
  final JustificationStatus status;
  final String statusLabel;
  final bool hasAttachment;
  final String? attachmentName;
  final String? reviewNote;
  final DateTime? submittedAt;
  final DateTime? reviewedAt;

  /// `check_in` / `check_out` of the attempt it justifies.
  final String? attemptType;
  final DateTime? attemptedAt;
  final String? geoStatusLabel;
  final String? workLocationName;

  /// Still pending, so the employee may withdraw it (with its attempt) —
  /// the attempt's `can_withdraw`. False from a server without withdrawal.
  final bool canWithdraw;

  bool get isCheckIn => attemptType != 'check_out';

  factory AttendanceJustification.fromJson(Map<String, dynamic> json) {
    final attempt = json['attempt'] is Map<String, dynamic>
        ? json['attempt'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final location = attempt['work_location'] is Map<String, dynamic>
        ? attempt['work_location'] as Map<String, dynamic>
        : const <String, dynamic>{};
    final category = '${json['category'] ?? ''}';
    return AttendanceJustification(
      id: _int(json['id']) ?? 0,
      attemptId: _int(json['attempt_id']) ?? _int(attempt['id']) ?? 0,
      category: category,
      categoryLabel: _str(json['category_label']) ?? category,
      explanation: _str(json['explanation']) ?? '',
      status: JustificationStatus.fromApi(json['status']),
      statusLabel: _str(json['status_label']) ?? '',
      hasAttachment: json['has_attachment'] == true,
      attachmentName: _str(json['attachment_name']),
      reviewNote: _str(json['review_note']),
      submittedAt: _date(json['submitted_at']),
      reviewedAt: _date(json['reviewed_at']),
      attemptType: _str(attempt['type']),
      attemptedAt: _date(attempt['attempted_at']),
      geoStatusLabel: _str(attempt['geo_status_label']),
      workLocationName: _str(location['name']),
      canWithdraw: attempt['can_withdraw'] == true,
    );
  }
}

/// One page of `GET /attendance/my-justifications` (Laravel paginator).
class JustificationsPage {
  const JustificationsPage({
    required this.items,
    required this.currentPage,
    required this.lastPage,
  });

  final List<AttendanceJustification> items;
  final int currentPage;
  final int lastPage;

  bool get hasMore => currentPage < lastPage;

  factory JustificationsPage.fromJson(Map<String, dynamic> json) {
    final page = json['justifications'] is Map<String, dynamic>
        ? json['justifications'] as Map<String, dynamic>
        : json;
    final data = page['data'] is List ? page['data'] as List : const [];
    return JustificationsPage(
      items: [
        for (final row in data)
          if (row is Map<String, dynamic>)
            AttendanceJustification.fromJson(row),
      ],
      currentPage: _int(page['current_page']) ?? 1,
      lastPage: _int(page['last_page']) ?? 1,
    );
  }
}

/// The local part of a validation for the form, mirroring the server's so
/// the employee hears about a short explanation before the upload starts.
/// Null when acceptable.
String? validateJustificationExplanation(String? raw) {
  final text = (raw ?? '').trim();
  if (text.length < justificationExplanationMin) {
    return 'اكتب شرحاً لا يقل عن $justificationExplanationMin أحرف.';
  }
  if (text.length > justificationExplanationMax) {
    return 'الشرح أطول من $justificationExplanationMax حرف.';
  }
  return null;
}

/// Null when [name] / [bytes] fit the server's attachment rules; otherwise
/// the message to show.
String? validateJustificationAttachment(String name, int bytes) {
  final dot = name.lastIndexOf('.');
  final ext = dot < 0 ? '' : name.substring(dot + 1).toLowerCase();
  if (!justificationAttachmentExtensions.contains(ext)) {
    return 'المرفق يجب أن يكون صورة (JPG أو PNG) أو ملف PDF.';
  }
  if (bytes > justificationAttachmentMaxBytes) {
    return 'حجم المرفق يجب ألا يتجاوز 5 ميغابايت.';
  }
  return null;
}

int? _int(Object? v) => v is num ? v.toInt() : int.tryParse('${v ?? ''}');

String? _str(Object? v) => v is String && v.isNotEmpty ? v : null;

DateTime? _date(Object? v) =>
    v is String ? DateTime.tryParse(v)?.toLocal() : null;
