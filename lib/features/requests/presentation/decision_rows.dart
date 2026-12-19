import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sunaa_ui.dart';
import '../../attendance/domain/leave.dart';
import '../../documents/domain/document.dart';

const _arMonths = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو', //
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];
const _arDays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// «الخميس، 18 ديسمبر» — Arabic names, Western digits as elsewhere in the app.
String arabicDayLine(DateTime d) =>
    '${_arDays[d.weekday - 1]}، ${d.day} ${_arMonths[d.month - 1]}';

/// «18 ديسمبر».
String arabicShortDate(DateTime d) => '${d.day} ${_arMonths[d.month - 1]}';

/// «اليوم 09:12», «أمس», or a short date — how old an item is.
String relativeWhen(DateTime when, DateTime now) {
  final w = when.toLocal();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(w.year, w.month, w.day);
  final hm =
      '${w.hour.toString().padLeft(2, '0')}:${w.minute.toString().padLeft(2, '0')}';
  if (day == today) return 'اليوم ${ltr(hm)}';
  if (day == today.subtract(const Duration(days: 1))) return 'أمس ${ltr(hm)}';
  return arabicShortDate(w);
}

/// Arabic count of days: «يوم واحد», «يومان», «3 أيام», «11 يوماً».
String arabicDays(int n) {
  if (n == 1) return 'يوم واحد';
  if (n == 2) return 'يومان';
  if (n >= 3 && n <= 10) return '$n أيام';
  return '$n يوماً';
}

/// How long an item has waited, in calendar days: «وصل اليوم», «منذ أمس»,
/// «منذ يومين», «منذ 3 أيام», «منذ 12 يوماً».
String waitingLabel(DateTime since, DateTime now) {
  final s = since.toLocal();
  final days = DateTime(now.year, now.month, now.day)
      .difference(DateTime(s.year, s.month, s.day))
      .inDays;
  if (days <= 0) return 'وصل اليوم';
  if (days == 1) return 'منذ أمس';
  if (days == 2) return 'منذ يومين';
  if (days <= 10) return 'منذ $days أيام';
  return 'منذ $days يوماً';
}

/// When [d] reached [userId]: in a sequential chain, the latest signature
/// before their step; otherwise (first step, parallel, unknown) when it was
/// created.
DateTime documentWaitingSince(Document d, int? userId) {
  if (d.workflowMode == WorkflowMode.parallel || userId == null) {
    return d.createdAt;
  }
  final mine = d.workflows.where((w) => w.userId == userId).toList();
  if (mine.isEmpty) return d.createdAt;
  final myOrder = mine.map((w) => w.order).reduce((a, b) => a < b ? a : b);
  DateTime? latest;
  for (final w in d.workflows) {
    final at = w.signedAt;
    if (w.order < myOrder &&
        at != null &&
        (latest == null || at.isAfter(latest))) {
      latest = at;
    }
  }
  return latest ?? d.createdAt;
}

/// When [r] reached the reviewer: the latest earlier approval, else when it
/// was submitted.
DateTime? leaveWaitingSince(LeaveRequest r) {
  DateTime? latest;
  for (final step in r.approvals) {
    final at = step.reviewedAt;
    if (at != null && (latest == null || at.isAfter(latest))) latest = at;
  }
  return latest ?? r.createdAt;
}

/// A document awaiting the user's decision.
class DocumentDecisionRow extends StatelessWidget {
  const DocumentDecisionRow({
    required this.document,
    this.waitingSince,
    super.key,
  });

  final Document document;

  /// When it reached the user; shown as how long it has waited.
  final DateTime? waitingSince;

  @override
  Widget build(BuildContext context) {
    final d = document;
    final meta = [
      if (d.creator.name.isNotEmpty) 'من ${d.creator.name}',
      if (d.documentNumber != null) ltr(d.documentNumber!),
      waitingSince != null
          ? waitingLabel(waitingSince!, DateTime.now())
          : relativeWhen(d.createdAt, DateTime.now()),
    ].join(' · ');
    return _DecisionRow(
      key: Key('decision-doc-${d.id}'),
      icon: Icons.description_outlined,
      tint: SunaaTint.sky,
      title: d.title,
      subtitle: meta,
      trailing: d.workflowMode == WorkflowMode.parallel ? 'متوازي' : null,
      onTap: () => context.push('/documents/${d.id}'),
    );
  }
}

/// A leave request awaiting the user's review.
class LeaveDecisionRow extends StatelessWidget {
  const LeaveDecisionRow({
    required this.request,
    this.onApprove,
    this.approving = false,
    super.key,
  });

  final LeaveRequest request;

  /// Approve straight from the list (after a confirmation). Null hides it.
  final VoidCallback? onApprove;
  final bool approving;

  @override
  Widget build(BuildContext context) {
    final r = request;
    final kind = r.isExcuse ? 'استئذان' : (r.leaveType ?? 'إجازة');
    final since = leaveWaitingSince(r);
    final meta = [
      kind,
      arabicDays(r.days),
      'من ${arabicShortDate(r.startDate)}',
      if (since != null) waitingLabel(since, DateTime.now()),
    ].join(' · ');
    return _DecisionRow(
      key: Key('decision-leave-${r.id}'),
      icon: Icons.event_outlined,
      tint: SunaaTint.wheat,
      title: r.requesterName ?? 'طلب إجازة',
      subtitle: meta,
      onTap: () => context.push('/attendance/leave/requests/${r.id}'),
      action: onApprove == null && !approving
          ? null
          : _QuickApproveButton(
              key: Key('decision-leave-approve-${r.id}'),
              loading: approving,
              onPressed: onApprove,
            ),
    );
  }
}

class _DecisionRow extends StatelessWidget {
  const _DecisionRow({
    required this.icon,
    required this.tint,
    required this.title,
    required this.subtitle,
    required this.onTap,
    this.trailing,
    this.action,
    super.key,
  });

  final IconData icon;
  final SunaaTint tint;
  final String title;
  final String subtitle;
  final String? trailing;
  final VoidCallback onTap;

  /// A compact button before the chevron (quick approve).
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        child: Row(
          children: [
            SunaaIconBox(icon: icon, tint: tint),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  Text(
                    subtitle,
                    // Two lines: a quick-approve button narrows the row, and
                    // the waiting age at the end must stay readable.
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11,
                      color: AppColors.text2,
                    ),
                  ),
                ],
              ),
            ),
            if (trailing != null) ...[
              const SizedBox(width: 6),
              SunaaPill(
                label: trailing!,
                foreground: AppColors.skyText,
                background: AppColors.skyBg,
              ),
            ],
            if (action != null) ...[
              const SizedBox(width: 6),
              action!,
            ],
            const SizedBox(width: 4),
            Icon(
              Icons.chevron_right_rounded,
              size: 20,
              color: AppColors.pick(
                  const Color(0xFF678071), const Color(0xFF8D9C92)),
            ),
          ],
        ),
      ),
    );
  }
}

/// The pending-decisions list body: loading, honest errors, empty and rows.
class PendingDecisionsList extends StatelessWidget {
  const PendingDecisionsList({
    required this.documents,
    required this.leaves,
    this.userId,
    this.limit,
    this.onApproveLeave,
    this.approvingLeaveIds = const {},
    super.key,
  });

  final List<Document> documents;
  final List<LeaveRequest> leaves;

  /// The viewer, to work out when each document reached them.
  final int? userId;

  /// Show at most this many rows. Items are ordered by how long they have
  /// waited, longest first, across documents and leave requests.
  final int? limit;

  /// Offers quick approval on leave rows the viewer may approve.
  final void Function(LeaveRequest)? onApproveLeave;
  final Set<int> approvingLeaveIds;

  @override
  Widget build(BuildContext context) {
    final items = <(DateTime, Widget)>[
      for (final d in documents)
        () {
          final since = documentWaitingSince(d, userId);
          return (since, DocumentDecisionRow(document: d, waitingSince: since));
        }(),
      for (final r in leaves)
        (
          leaveWaitingSince(r) ?? r.startDate,
          LeaveDecisionRow(
            request: r,
            approving: approvingLeaveIds.contains(r.id),
            onApprove: onApproveLeave == null ||
                    !canQuickApprove(r, userId) ||
                    approvingLeaveIds.contains(r.id)
                ? null
                : () => onApproveLeave!(r),
          ),
        ),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    final rows = [for (final i in items) i.$2];
    final shown = limit == null ? rows : rows.take(limit!).toList();
    return SunaaCardList(children: shown);
  }
}

/// A quiet one-line card for empty and error states inside a section.
class SunaaNote extends StatelessWidget {
  const SunaaNote({
    required this.icon,
    required this.text,
    this.actionLabel,
    this.onAction,
    super.key,
  });

  final IconData icon;
  final String text;
  final String? actionLabel;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) {
    return SunaaCard(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      child: Row(
        children: [
          Icon(icon, size: 20, color: AppColors.text2),
          const SizedBox(width: 10),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 12.5, color: AppColors.text2),
            ),
          ),
          if (actionLabel != null)
            TextButton(onPressed: onAction, child: Text(actionLabel!)),
        ],
      ),
    );
  }
}

/// Whether [r] may be approved from a list by [userId]: it is their turn, and
/// it is not a legacy row naming its own author as approver (the server
/// refuses to approve those; the detail screen offers reject only).
bool canQuickApprove(LeaveRequest r, int? userId) =>
    r.isPending &&
    r.canBeReviewedBy(userId) &&
    !(r.requesterId != null && r.requesterId == r.managerId);

class _QuickApproveButton extends StatelessWidget {
  const _QuickApproveButton({
    required this.onPressed,
    this.loading = false,
    super.key,
  });

  final VoidCallback? onPressed;
  final bool loading;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      label: 'اعتماد سريع',
      child: Material(
        color: AppColors.sage,
        borderRadius: BorderRadius.circular(10),
        child: InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: loading ? null : onPressed,
          child: ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 34, minWidth: 64),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 10),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  if (loading)
                    SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: AppColors.sageText,
                      ),
                    )
                  else
                    Icon(Icons.check_rounded,
                        size: 16, color: AppColors.sageText),
                  const SizedBox(width: 4),
                  Text(
                    'اعتماد',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.sageText,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
