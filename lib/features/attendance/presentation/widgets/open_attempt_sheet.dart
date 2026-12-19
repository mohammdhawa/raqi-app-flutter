import 'package:flutter/material.dart';

import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart' show ltr;
import '../../../today/today_situations.dart' show attemptDayLabel;
import '../../domain/attendance_record.dart';
import '../../domain/open_attempt.dart';

/// What the employee chose to do with the day's open attempt.
enum OpenAttemptChoice { justify, withdraw }

/// Shown instead of a capture while the day already has an open attempt of
/// the same type: the server would refuse a new one until this one is
/// justified, reviewed or withdrawn. Pops an [OpenAttemptChoice], or null.
class OpenAttemptSheet extends StatelessWidget {
  const OpenAttemptSheet({required this.open, required this.now, super.key});

  final OpenAttempt open;
  final DateTime now;

  @override
  Widget build(BuildContext context) {
    final checkIn = open.type == AttendanceType.checkIn;
    final event = checkIn ? 'حضور' : 'انصراف';
    final hm = '${open.attemptedAt.hour.toString().padLeft(2, '0')}:'
        '${open.attemptedAt.minute.toString().padLeft(2, '0')}';
    final when = '${attemptDayLabel(open.attemptedAt, now)} ${ltr(hm)}';

    final String title;
    final String subtitle;
    if (open.underReview) {
      title = checkIn ? 'تبرير حضورك قيد المراجعة' : 'تبرير انصرافك قيد المراجعة';
      subtitle = 'أرسلت تبريراً لمحاولة $event $when، وهو بانتظار الموارد '
          'البشرية. إن سحبته تُسحب المحاولة معه، ويمكنك التسجيل من جديد.';
    } else {
      title = checkIn ? 'لديك محاولة حضور لم تُقبل' : 'لديك محاولة انصراف لم تُقبل';
      subtitle = [
        'محاولة $event $when',
        if (open.reasonLabel != null) open.reasonLabel!,
      ].join(' · ');
    }

    return SunaaSheet(
      key: const Key('open-attempt-sheet'),
      title: title,
      subtitle: subtitle,
      actions: [
        if (open.canJustify)
          SunaaButton(
            key: const Key('open-attempt-justify'),
            label: 'إرسال تبرير',
            icon: Icons.edit_note_rounded,
            onPressed: () => Navigator.of(context).pop(OpenAttemptChoice.justify),
          ),
        if (open.canWithdraw)
          (open.canJustify ? SunaaButton.outline : SunaaButton.new)(
            key: const Key('open-attempt-withdraw'),
            label: open.underReview
                ? 'سحب التبرير والتسجيل من جديد'
                : 'سحبها والتسجيل من جديد',
            icon: Icons.undo_rounded,
            onPressed: () =>
                Navigator.of(context).pop(OpenAttemptChoice.withdraw),
          ),
        SunaaButton.outline(
          label: 'إلغاء',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
      children: [
        if (!open.underReview)
          const SunaaNote(
            'لا يمكنك التسجيل من جديد قبل أن ترسل تبريراً لهذه المحاولة '
            'أو تسحبها.',
          ),
        if (open.canWithdraw)
          const Padding(
            padding: EdgeInsets.only(top: 10),
            child: SunaaNote(
              'المحاولة المسحوبة تبقى محفوظة لدى الموارد البشرية بحالة '
              '«مسحوب».',
            ),
          ),
      ],
    );
  }
}
