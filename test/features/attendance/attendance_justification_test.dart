import 'package:doc_approval/features/attendance/domain/attendance_justification.dart';
import 'package:doc_approval/features/notifications/domain/notification_model.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('AttendanceJustification.fromJson', () {
    test('reads the employee shape, attempt included', () {
      final j = AttendanceJustification.fromJson({
        'id': 7,
        'attempt_id': 41,
        'category': 'field_visit',
        'category_label': 'زيارة ميدانية',
        'explanation': 'كنت في زيارة ميدانية لموقع المشروع.',
        'has_attachment': true,
        'attachment_name': 'task.pdf',
        'status': 'rejected',
        'status_label': 'مرفوض',
        'review_note': 'لا يوجد تكليف.',
        'reviewed_at': '2026-06-21T12:30:00+03:00',
        'submitted_at': '2026-06-21T08:10:00+03:00',
        'attempt': {
          'id': 41,
          'type': 'check_out',
          'attempted_at': '2026-06-21T08:05:00+03:00',
          'geo_status_label': 'خارج النطاق',
          'work_location': {'name': 'حلب'},
        },
      });

      expect(j.id, 7);
      expect(j.attemptId, 41);
      expect(j.status, JustificationStatus.rejected);
      expect(j.categoryLabel, 'زيارة ميدانية');
      expect(j.hasAttachment, isTrue);
      expect(j.reviewNote, 'لا يوجد تكليف.');
      expect(j.isCheckIn, isFalse);
      expect(j.attemptedAt, DateTime.parse('2026-06-21T05:05:00Z').toLocal());
      expect(j.workLocationName, 'حلب');
    });

    test('tolerates a missing attempt and unknown status', () {
      final j = AttendanceJustification.fromJson({
        'id': '3',
        'attempt_id': '9',
        'category': 'other',
        'explanation': 'شرح طويل بما يكفي.',
        'status': 'something_new',
      });
      expect(j.id, 3);
      expect(j.attemptId, 9);
      expect(j.status, JustificationStatus.pending);
      expect(j.categoryLabel, 'other');
      expect(j.attemptedAt, isNull);
      expect(j.hasAttachment, isFalse);
    });
  });

  test('JustificationsPage reads the paginator under `justifications`', () {
    final page = JustificationsPage.fromJson({
      'justifications': {
        'current_page': 1,
        'last_page': 2,
        'data': [
          {'id': 1, 'attempt_id': 2, 'category': 'other', 'status': 'pending'},
          'garbage',
        ],
      },
    });
    expect(page.items.map((j) => j.id), [1]);
    expect(page.hasMore, isTrue);
  });

  group('form validation mirrors the server', () {
    test('explanation: 10 to 2000 characters, trimmed', () {
      expect(validateJustificationExplanation('   قصير   '), isNotNull);
      expect(validateJustificationExplanation(null), isNotNull);
      expect(validateJustificationExplanation('شرح كافٍ للمراجعة'), isNull);
      expect(validateJustificationExplanation('ا' * 2001), isNotNull);
    });

    test('attachment: jpg, png or pdf up to 5 MB', () {
      expect(validateJustificationAttachment('a.PDF', 1000), isNull);
      expect(validateJustificationAttachment('a.jpeg', 1000), isNull);
      expect(validateJustificationAttachment('a.docx', 1000), isNotNull);
      expect(validateJustificationAttachment('noext', 1000), isNotNull);
      expect(validateJustificationAttachment('a.png', 5 * 1024 * 1024), isNull);
      expect(validateJustificationAttachment('a.png', 5 * 1024 * 1024 + 1),
          isNotNull);
    });

    test('the categories are the server keys', () {
      expect(justificationCategories.map((c) => c.$1), [
        'official_assignment',
        'field_visit',
        'external_meeting',
        'administrative_assignment',
        'gps_issue',
        'emergency',
        'other',
      ]);
    });
  });

  test('the three justification pushes share one notification type', () {
    for (final raw in [
      'attendance_justification_submitted',
      'attendance_justification_approved',
      'attendance_justification_rejected',
    ]) {
      expect(NotificationType.fromString(raw),
          NotificationType.attendanceJustification);
    }
  });
}
