import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sunaa_page.dart';
import '../../attendance/domain/leave.dart';
import '../../attendance/presentation/providers/leave_providers.dart';
import '../../attendance/presentation/screens/leave_request_detail_screen.dart'
    show leaveReviewOutcomeMessage;
import 'pending_decisions_provider.dart';

/// Approves [request] from a list, after the same confirmation the detail
/// screen asks for. Rejection stays on the detail screen, where the request
/// can be read in full first.
Future<void> quickApproveLeave(
  BuildContext context,
  WidgetRef ref,
  LeaveRequest request,
) async {
  final who = request.requesterName;
  final ok = await showSunaaConfirmSheet(
    context,
    title: 'اعتماد الطلب',
    subtitle: who == null
        ? 'هل أنت متأكد من اعتماد طلب الإجازة؟'
        : 'هل أنت متأكد من اعتماد طلب إجازة $who؟',
    confirmLabel: 'اعتماد',
    confirmIcon: Icons.check_rounded,
    confirmKey: const Key('quick-approve-confirm'),
  );
  if (ok == null || !context.mounted) return;

  final messenger = ScaffoldMessenger.of(context);
  try {
    final updated = await ref
        .read(leaveApprovalsProvider.notifier)
        .review(request.id, LeaveStatus.approved);
    ref.invalidate(pendingDecisionsProvider);
    if (ref.exists(myLeaveRequestsProvider)) {
      ref.read(myLeaveRequestsProvider.notifier).refresh();
    }
    messenger.showSnackBar(SnackBar(
      backgroundColor: AppColors.approved,
      content: Text(leaveReviewOutcomeMessage(LeaveStatus.approved, updated)),
    ));
  } on ApiFailure catch (failure) {
    messenger.showSnackBar(SnackBar(
      backgroundColor: AppColors.rejected,
      content: Text(
        arabicLeaveReviewMessage(failure.message) ??
            arabicMessageFor(failure.code, fallback: failure.message),
      ),
    ));
    // Whatever the server said, the list may be stale now.
    ref.invalidate(pendingDecisionsProvider);
  }
}
