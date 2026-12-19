import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../domain/leave.dart';
import '../providers/leave_providers.dart';
import 'leave_status_chip.dart';

/// A single leave request row used by both the "my requests" and the
/// "approvals" lists. When [showRequester] is true the requester's name is
/// shown (approvals view); otherwise the approving manager is shown.
///
/// Nothing here switches on the raw `leave_type` string: it holds the Arabic
/// label on rows filed since types existed and raw free text (`annual`,
/// `sick`) on older ones, so it is safe to *display* and useless to reason
/// with. Icons, colours and the balance badge come from [LeaveRequest.leaveTypeId]
/// and [LeaveRequest.deductsBalance] instead.
class LeaveRequestTile extends ConsumerWidget {
  const LeaveRequestTile({
    super.key,
    required this.request,
    required this.onTap,
    this.showRequester = false,
  });

  final LeaveRequest request;
  final VoidCallback onTap;
  final bool showRequester;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // An excuse has no approving manager — HR filed it already approved, on
    // the employee's behalf. Naming the (null) approver "المعتمد" made a row
    // the employee never submitted look like an ordinary request of theirs.
    final isExcuse = request.isExcuse;
    final counterpartLabel = showRequester
        ? (request.requesterName ?? 'مقدم الطلب')
        : isExcuse
            ? 'عذر مسجّل من الموارد البشرية'
            : (request.managerName ?? 'المعتمد');
    final counterpartIcon = showRequester
        ? Icons.person_outline_rounded
        : isExcuse
            ? Icons.assignment_ind_outlined
            : Icons.verified_user_outlined;
    // The stored label, falling back to the cached vocabulary when the row
    // carries an id but no text.
    final typeLabel = (request.leaveType?.isNotEmpty ?? false)
        ? request.leaveType
        : ref.watch(leaveTypeByIdProvider(request.leaveTypeId))?.label;
    final chainProgress = _chainProgressLabel(request);

    final range = request.startDate == request.endDate
        ? _shortDate(request.startDate)
        : '${_shortDate(request.startDate)} — ${_shortDate(request.endDate)}';

    return InkWell(
      key: ValueKey('leave-request-${request.id}'),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsetsDirectional.fromSTEB(14, 12, 12, 12),
        child: Row(
          children: [
            _DateTile(date: request.startDate, excuse: isExcuse),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    [
                      if (typeLabel != null) typeLabel,
                      _daysLabel(request.days),
                    ].join(' · '),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w700,
                      color: AppColors.text,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    range,
                    style: TextStyle(fontSize: 11.5, color: AppColors.text2),
                  ),
                  Row(
                    children: [
                      Icon(counterpartIcon, size: 13, color: AppColors.text3),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          showRequester || isExcuse
                              ? counterpartLabel
                              : 'لدى $counterpartLabel',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: 11.5,
                            color: AppColors.text2,
                          ),
                        ),
                      ),
                      if (!request.deductsBalance) ...[
                        const SizedBox(width: 6),
                        const _NonDeductingBadge(),
                      ],
                    ],
                  ),
                  if (chainProgress != null) ...[
                    const SizedBox(height: 3),
                    Text(
                      chainProgress,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.pendingText,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            LeaveStatusChip(status: request.status),
          ],
        ),
      ),
    );
  }

  static const _months = [
    'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
    'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
  ];

  static String _shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';

  String _daysLabel(int days) {
    if (days == 1) return 'يوم واحد';
    if (days == 2) return 'يومان';
    if (days <= 10) return '$days أيام';
    return '$days يوماً';
  }

  /// Pending rows name the current approver and expose the chain position at a
  /// glance. Legacy single-approver rows have no chain and retain the compact
  /// one-line layout they had before this field existed.
  String? _chainProgressLabel(LeaveRequest request) {
    if (!request.isPending || request.approvals.isEmpty) return null;
    final currentId = request.currentApproverId ?? request.managerId;
    LeaveApprovalStep? current;
    for (final step in request.approvals) {
      if (step.userId == currentId) {
        current = step;
        break;
      }
    }
    if (current == null) return null;
    final progress =
        '${request.stepNumberOf(current)} / ${request.approvals.length}';
    return current.hasName
        ? 'بانتظار: ${current.userName} · $progress'
        : 'سلسلة الموافقة: $progress';
  }
}

/// Marks a row whose days were NOT charged to the annual balance. Driven by
/// the snapshot the request carries, so a type whose policy changed later
/// still reads the way it was actually charged.
/// The calendar-leaf date: month on a sage band, the day below in Latin
/// digits.
class _DateTile extends StatelessWidget {
  const _DateTile({required this.date, required this.excuse});

  final DateTime date;
  final bool excuse;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 40,
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(9),
        border: Border.all(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            width: double.infinity,
            color: excuse ? AppColors.accentSoft : AppColors.sage,
            padding: const EdgeInsets.symmetric(vertical: 1),
            child: Text(
              LeaveRequestTile._months[date.month - 1],
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.clip,
              style: TextStyle(fontSize: 8.5, color: AppColors.text2),
            ),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 2),
            child: Text(
              date.day.toString().padLeft(2, '0'),
              style: TextStyle(
                fontFamily: 'Inter',
                fontSize: 16,
                fontWeight: FontWeight.w700,
                color: AppColors.text,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _NonDeductingBadge extends StatelessWidget {
  const _NonDeductingBadge();

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(
        color: AppColors.approvedBg,
        borderRadius: BorderRadius.circular(AppColors.rSm),
      ),
      child: Text(
        'لا تُخصم',
        style: TextStyle(
          fontSize: 10,
          height: 1.4,
          fontWeight: FontWeight.w700,
          color: AppColors.approvedText,
        ),
      ),
    );
  }
}
