import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../domain/leave.dart';
import '../providers/leave_providers.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';

/// Detail view for a single leave request. Opened from the lists and from
/// notification taps (`leave_request_id`). The server's `can_review` decides
/// whether actions are live in a sequential chain; old/cached rows fall back
/// to the legacy current-manager equality.
class LeaveRequestDetailScreen extends ConsumerStatefulWidget {
  const LeaveRequestDetailScreen({super.key, required this.leaveRequestId});

  final int leaveRequestId;

  @override
  ConsumerState<LeaveRequestDetailScreen> createState() =>
      _LeaveRequestDetailScreenState();
}

class _LeaveRequestDetailScreenState
    extends ConsumerState<LeaveRequestDetailScreen> {
  Future<void> _review(LeaveStatus status) async {
    final messenger = ScaffoldMessenger.of(context);
    try {
      final updated = await ref
          .read(leaveApprovalsProvider.notifier)
          .review(widget.leaveRequestId, status);
      // Keep the requester-facing list consistent too.
      ref.read(myLeaveRequestsProvider.notifier).refresh();
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: status == LeaveStatus.approved
              ? AppColors.approved
              : AppColors.rejected,
          content: Text(leaveReviewOutcomeMessage(status, updated)),
        ),
      );
      // The reviewed request may drop out of the (filtered) approvals list,
      // so return to it rather than leaving a stale detail view behind.
      if (context.canPop()) context.pop();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      messenger.showSnackBar(
        SnackBar(
          backgroundColor: AppColors.rejected,
          content: Text(
            arabicLeaveReviewMessage(failure.message) ??
                arabicMessageFor(failure.code, fallback: failure.message),
          ),
        ),
      );
    }
  }

  Future<void> _confirmAndReview(LeaveStatus status) async {
    final isApprove = status == LeaveStatus.approved;
    // The leave review endpoint takes no note, so the sheet only confirms.
    final ok = await showSunaaConfirmSheet(
      context,
      title: isApprove ? 'اعتماد الطلب' : 'رفض الطلب',
      subtitle: isApprove
          ? 'هل أنت متأكد من اعتماد طلب الإجازة؟'
          : 'هل أنت متأكد من رفض طلب الإجازة؟',
      confirmLabel: isApprove ? 'اعتماد' : 'تأكيد الرفض',
      confirmIcon: isApprove ? Icons.check_rounded : Icons.close_rounded,
      danger: !isApprove,
      confirmKey: const Key('leave-review-confirm'),
    );
    if (ok != null) await _review(status);
  }

  @override
  Widget build(BuildContext context) {
    // Resolved independently of the lists' status filters — a notification
    // must open its request whatever the user last filtered by.
    final requestAsync =
        ref.watch(leaveRequestDetailProvider(widget.leaveRequestId));
    final request = requestAsync.valueOrNull;
    final user = ref.watch(currentUserProvider);
    final isReviewing = ref.watch(leaveApprovalsProvider
        .select((s) => s.reviewingIds.contains(widget.leaveRequestId)));

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const SunaaSubnav(context: 'طلبات الإجازة'),
              Expanded(child: _buildBody(requestAsync, user?.id)),
            ],
          ),
        ),
        bottomNavigationBar: _buildActions(request, user?.id, isReviewing),
      ),
    );
  }

  Widget _buildBody(
    AsyncValue<LeaveRequest?> requestAsync,
    int? currentUserId,
  ) {
    final request = requestAsync.valueOrNull;

    if (request == null) {
      if (requestAsync.isLoading) {
        return Center(
          child: CircularProgressIndicator(color: AppColors.primary),
        );
      }
      // A lookup that failed (offline) is not the same as one that found
      // nothing — offering a retry on the first and not the second is the
      // difference between "try again" and "stop trying".
      final failure = requestAsync.error;
      return Padding(
        padding: const EdgeInsets.fromLTRB(19, 48, 19, 0),
        child: SunaaCentreState(
          icon: failure == null
              ? Icons.search_off_rounded
              : Icons.cloud_off_outlined,
          title: failure is ApiFailure
              ? arabicMessageFor(failure.code, fallback: failure.message)
              : failure != null
                  ? 'تعذّر تحميل طلب الإجازة.'
                  : 'تعذّر العثور على طلب الإجازة.',
          tint: failure == null ? SunaaTint.sage : SunaaTint.rose,
          compact: true,
          action: SunaaButton.outline(
            label: 'إعادة المحاولة',
            icon: Icons.refresh_rounded,
            onPressed: () => ref
                .invalidate(leaveRequestDetailProvider(widget.leaveRequestId)),
          ),
        ),
      );
    }

    // The stored label, falling back to the cached vocabulary when the row
    // carries an id but no text. Never parsed for meaning — see LeaveRequestTile.
    final typeLabel = (request.leaveType?.isNotEmpty ?? false)
        ? request.leaveType
        : ref.watch(leaveTypeByIdProvider(request.leaveTypeId))?.label;
    final currentApproverName = _currentApproverName(request);
    final viewerCanReview = request.canBeReviewedBy(currentUserId);
    // The action bar already names the current approver to a viewer who is
    // waiting for their turn. Showing the same sentence twice on one screen
    // reads as a rendering fault, so the banner steps aside for it and covers
    // the viewers the bar does not: the requester, and an approver who has
    // already acted.
    final waitingBarWillShow =
        !viewerCanReview && (request.stepFor(currentUserId)?.isPending ?? false);

    final range = request.startDate == request.endDate
        ? 'يوم ${_longDate(request.startDate)}'
        : 'من ${_shortDate(request.startDate)} إلى ${_longDate(request.endDate)}';
    final rows = <(String, String)>[
      (
        'أيام العمل المحسوبة',
        switch (request.days) {
          1 => 'يوم واحد',
          2 => 'يومان',
          <= 10 => '${request.days} أيام',
          _ => '${request.days} يوماً',
        },
      ),
      (
        'أثر الرصيد',
        request.deductsBalance ? 'تُخصم من الرصيد' : 'لا تُخصم من الرصيد',
      ),
      if (currentApproverName != null)
        (
          request.isPending ? 'المعتمد الحالي' : 'صاحب القرار النهائي',
          currentApproverName,
        ),
      if (request.requesterName != null) ('مقدم الطلب', request.requesterName!),
    ];

    return ListView(
      padding: const EdgeInsets.fromLTRB(19, 6, 19, 28),
      children: [
        SunaaPageIntro(
          title: 'تفاصيل طلب الإجازة',
          subtitle: request.requesterName,
        ),
        const SizedBox(height: 16),
        SunaaHeroMini(
          key: const Key('leave-detail-hero'),
          eyebrow: request.isPending && viewerCanReview
              ? 'بانتظار موافقتك'
              : request.status.arabicLabel,
          title: typeLabel ?? 'طلب إجازة',
          subtitle: range,
        ),
        // An approved leave the employee never submitted needs an explanation
        // on the screen they land on from the notification, not just a status
        // chip that reads like any other approval.
        if (request.isExcuse) ...[
          const SizedBox(height: 14),
          const _ExcuseBanner(),
        ],
        const SunaaSubhead('بيانات الطلب', top: 20),
        SunaaPaddedCard(
          child: Column(
            children: [
              for (var i = 0; i < rows.length; i++)
                SunaaKeyValue(
                  label: rows[i].$1,
                  value: rows[i].$2,
                  last: i == rows.length - 1 &&
                      (request.reason == null || request.reason!.isEmpty),
                ),
              if (request.reason != null && request.reason!.isNotEmpty)
                SunaaKeyValue(label: 'السبب', value: request.reason!, last: true),
            ],
          ),
        ),
        if (request.isPending &&
            !viewerCanReview &&
            !waitingBarWillShow &&
            currentApproverName != null) ...[
          const SizedBox(height: 12),
          _WaitingForApproverBanner(name: currentApproverName),
        ],
        if (request.approvals.isNotEmpty) ...[
          const SunaaSubhead('سلسلة الموافقة', top: 20),
          _LeaveApprovalChain(request: request, viewerId: currentUserId),
        ],
      ],
    );
  }

  Widget? _buildActions(
      LeaveRequest? request, int? currentUserId, bool isReviewing) {
    if (request == null || !request.isPending) return null;
    if (!request.canBeReviewedBy(currentUserId)) {
      // Every approver can see a pending chain before their turn. Keep the
      // controls visible but disabled so the screen explains that the action
      // exists and what must happen before it becomes available.
      //
      // Only while their own step is still PENDING, though. The approvals
      // queue returns a request to EVERY approver on it, so an approver who
      // has already approved — or whose step was skipped by someone else's
      // rejection, or reassigned away — keeps reaching this screen with the
      // request still pending on somebody after them. Promising them the
      // actions "when the request reaches you" describes a hand-off that will
      // never happen: their step is closed. They get the chain and the waiting
      // banner in the body instead, as does an employee viewing their own
      // request, who holds no step at all.
      if (!(request.stepFor(currentUserId)?.isPending ?? false)) return null;
      return _WaitingActionBar(
        currentApproverName: _currentApproverName(request),
      );
    }

    // A legacy row that names its own author as approver. Submission-side
    // enforcement only covers rows created after it shipped, so requests
    // stored before it still exist and still reach this screen — and the
    // review gate is a bare `manager_id == caller` equality that they pass.
    //
    // The backend refuses to APPROVE them (ReviewLeaveRequest's status rule)
    // but deliberately leaves REJECT open, so the person holding the row can
    // still close it out rather than being stranded behind a gate nobody can
    // pass. The UI mirrors exactly that: reject stays, approve goes.
    final isSelfAssigned =
        request.requesterId != null && request.requesterId == request.managerId;

    return SunaaActionBar(
      top: isSelfAssigned
          ? Container(
              key: const Key('leave-self-approval-notice'),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: AppColors.rejectedBg,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Text(
                'لا يمكن اعتماد طلب إجازة مقدَّمه هو نفسه معتمِده. '
                'يمكن رفض الطلب فقط.',
                style: TextStyle(
                  fontSize: 12,
                  color: AppColors.rejected,
                  fontWeight: FontWeight.w600,
                  height: 1.5,
                ),
              ),
            )
          : null,
      children: [
        // Approve leads (the right in RTL, as designed). It is dropped entirely
        // rather than disabled: a greyed-out
        // button invites tapping it to find out why, and the notice above
        // already gives the reason.
        if (!isSelfAssigned)
          SunaaButton(
            key: const Key('leave-approve-button'),
            label: 'اعتماد الطلب',
            icon: Icons.check_rounded,
            loading: isReviewing,
            onPressed: isReviewing
                ? null
                : () => _confirmAndReview(LeaveStatus.approved),
          ),
        SunaaButton.danger(
          key: const Key('leave-reject-button'),
          label: 'رفض',
          onPressed: isReviewing
              ? null
              : () => _confirmAndReview(LeaveStatus.rejected),
        ),
      ],
    );
  }
}

/// Confirms what actually happened, which an approval part-way down a chain
/// does not settle.
///
/// The server answers an intermediate approval with the request still
/// `pending` on the next approver, so telling this one their request "has been
/// approved" claims a decision the people after them have yet to make. The
/// review call hands back exactly that updated request; this reads it instead
/// of assuming the tapped button was the last word.
String leaveReviewOutcomeMessage(LeaveStatus status, LeaveRequest updated) {
  if (status != LeaveStatus.approved) return 'تم رفض طلب الإجازة.';
  if (!updated.isPending) return 'تم اعتماد طلب الإجازة.';
  // Named from `current_approver_id` alone — deliberately NOT through
  // [_currentApproverName], whose legacy `manager_id` fallback is exactly the
  // wrong thing to consult one instant after an approval: that field is
  // updated lazily, so a response that has not moved it on yet still names the
  // approver who just acted, and "waiting for approval from <you>" is worse
  // than naming nobody. Unnamed is always true; wrongly named is not.
  final next = _chainNameFor(updated, updated.currentApproverId);
  return next == null
      ? 'تم تسجيل موافقتك — الطلب بانتظار المعتمد التالي.'
      : 'تم تسجيل موافقتك — الطلب بانتظار موافقة $next.';
}

/// The chain's own name for [userId], or null when no step names them or the
/// step carried no usable name.
String? _chainNameFor(LeaveRequest request, int? userId) {
  if (userId == null) return null;
  for (final step in request.approvals) {
    if (step.userId == userId && step.hasName) return step.userName;
  }
  return null;
}

/// Resolves the display name from the chain first because that is the durable
/// workflow history. [LeaveRequest.managerName] is retained as the fallback
/// for legacy rows and partial list projections.
///
/// The id is resolved the way [_LeaveApprovalChain] and LeaveRequestTile
/// resolve it — `current_approver_id` when the payload carries one, else the
/// legacy `manager_id`, which on a pending row still names whoever must act
/// and afterwards names whoever decided. Reading only `current_approver_id`
/// left a list projection (which omits it, and omits the nested `manager` that
/// [LeaveRequest.managerName] is parsed from) with no name at all, while the
/// chain rendered directly above named the approver correctly.
String? _currentApproverName(LeaveRequest request) {
  final fromChain =
      _chainNameFor(request, request.currentApproverId ?? request.managerId);
  if (fromChain != null) return fromChain;
  final managerName = request.managerName;
  return managerName == null || managerName.isEmpty ? null : managerName;
}

/// The same pending state is useful to the requester and to a later approver:
/// it names the person who must act now instead of leaving a generic pending
/// chip to imply that anybody in the chain can review.
class _WaitingForApproverBanner extends StatelessWidget {
  const _WaitingForApproverBanner({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pendingBg,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Row(
        children: [
          Icon(Icons.hourglass_top_rounded,
              size: 18, color: AppColors.pendingText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'بانتظار موافقة $name',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.pendingText,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Ordered, request-specific workflow. A skipped step is intentionally gray
/// and uses a dash icon — never the pending gold/hourglass treatment — because
/// a rejection means no work will ever be requested from that approver.
class _LeaveApprovalChain extends StatelessWidget {
  const _LeaveApprovalChain({required this.request, required this.viewerId});

  final LeaveRequest request;
  final int? viewerId;

  @override
  Widget build(BuildContext context) {
    final ordered = request.orderedApprovals;
    // `current_approver_id` whenever the payload carries one; on a pending
    // legacy row `manager_id` still names whoever must act. After a final
    // decision that field names the decider instead, which is no longer a
    // current step, so it is deliberately not consulted then.
    final effectiveCurrentId = request.currentApproverId ??
        (request.isPending ? request.managerId : null);
    return SunaaPaddedCard(
      key: const Key('leave-approval-chain'),
      padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
      child: Column(
        children: [
          for (final step in ordered)
            _LeaveApprovalStepRow(
              step: step,
              number: request.stepNumberOf(step),
              isCurrent: step.userId == effectiveCurrentId &&
                  step.status == LeaveApprovalStatus.pending,
              isViewer: step.userId == viewerId,
            ),
        ],
      ),
    );
  }
}

/// A skipped step is intentionally gray — never the pending treatment —
/// because a rejection means no work will ever be requested from that
/// approver.
class _LeaveApprovalStepRow extends StatelessWidget {
  const _LeaveApprovalStepRow({
    required this.step,
    required this.number,
    required this.isCurrent,
    required this.isViewer,
  });

  final LeaveApprovalStep step;

  /// The step's 1-based position, from [LeaveRequest.stepNumberOf] — not
  /// `step.approvalOrder`, which a projection that omitted the field leaves
  /// at 0.
  final int number;
  final bool isCurrent;
  final bool isViewer;

  @override
  Widget build(BuildContext context) {
    final state = switch (step.status) {
      LeaveApprovalStatus.approved => SunaaStageState.done,
      LeaveApprovalStatus.rejected => SunaaStageState.rejected,
      LeaveApprovalStatus.pending when isCurrent => SunaaStageState.current,
      _ => SunaaStageState.waiting,
    };
    final reviewed = step.reviewedAt == null
        ? null
        : DateFormat('yyyy/MM/dd · HH:mm', 'en').format(step.reviewedAt!);
    final label = isCurrent
        ? (isViewer ? 'المعتمد الحالي · دورك الآن' : 'المعتمد الحالي')
        : step.status.arabicLabel;
    return SunaaStageRow(
      key: ValueKey('leave-step-${step.userId}'),
      index: number,
      title: step.userName,
      subtitle: reviewed == null ? label : '$label · $reviewed',
      state: state,
      subtitleColor: state == SunaaStageState.rejected
          ? AppColors.rejected
          : isCurrent
              ? AppColors.pendingText
              : null,
    );
  }
}

/// A later approver has access to the request but cannot act early. Disabled
/// controls make that capability boundary explicit, while the message names
/// the current predecessor so the screen never looks broken.
class _WaitingActionBar extends StatelessWidget {
  const _WaitingActionBar({this.currentApproverName});

  final String? currentApproverName;

  @override
  Widget build(BuildContext context) {
    final name = currentApproverName;
    return SunaaActionBar(
      key: const Key('leave-waiting-action-bar'),
      top: Text(
        name == null
            ? 'لم يحن دورك بعد. ستتاح الإجراءات عند وصول الطلب إليك.'
            : 'بانتظار موافقة $name. ستتاح الإجراءات عند وصول الطلب إليك.',
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: 12,
          color: AppColors.text2,
          fontWeight: FontWeight.w600,
        ),
      ),
      children: const [
        SunaaButton(
          key: Key('leave-approve-button-disabled'),
          label: 'اعتماد الطلب',
          icon: Icons.check_rounded,
          onPressed: null,
        ),
        SunaaButton.danger(
          key: Key('leave-reject-button-disabled'),
          label: 'رفض',
          onPressed: null,
        ),
      ],
    );
  }
}

/// Explains an approved leave the employee never asked for: HR recorded it to
/// justify a day they were marked absent. There is no review step on one of
/// these, so the approve/reject bar never appears either.
class _ExcuseBanner extends StatelessWidget {
  const _ExcuseBanner();

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.accentTint,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.accent.withValues(alpha: 0.35)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.assignment_ind_outlined,
              size: 20, color: AppColors.accent),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('عذر مسجّل من الموارد البشرية', style: AppTheme.label()),
                const SizedBox(height: 4),
                Text(
                  'سُجّل هذا العذر نيابةً عنك لتبرير غياب، ولم يُقدَّم كطلب '
                  'إجازة، لذلك لا يحتاج إلى موافقة.',
                  style: AppTheme.bodyS(color: AppColors.text2),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

const _months = [
  'يناير', 'فبراير', 'مارس', 'أبريل', 'مايو', 'يونيو',
  'يوليو', 'أغسطس', 'سبتمبر', 'أكتوبر', 'نوفمبر', 'ديسمبر',
];

String _shortDate(DateTime d) => '${d.day} ${_months[d.month - 1]}';
String _longDate(DateTime d) => '${_shortDate(d)} ${d.year}';
