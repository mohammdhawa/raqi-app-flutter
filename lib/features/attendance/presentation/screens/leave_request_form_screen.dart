import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/validation/approver_validation.dart';
import '../../../../core/widgets/approver_picker_sheet.dart';
import '../../../../core/widgets/reorderable_approver_list.dart';
import '../../../auth/presentation/providers/auth_controller.dart';
import '../../../auth/domain/user.dart';
import '../../../auth/presentation/widgets/direct_manager_card.dart';
import '../../data/leave_repository.dart';
import '../../domain/leave.dart';
import '../providers/leave_providers.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';

/// Mirrors `StoreLeaveRequest::MAX_APPROVERS`. Named once so the disabled add
/// button, the submit guard, the over-limit message and the hint text cannot
/// drift apart from each other, or quietly from the server's `approver_ids`
/// bound.
const int _maxApprovers = 10;

/// Form for submitting a leave request. Start/end dates, the leave type
/// (picked from the HR vocabulary), a reason, and an ordered approval chain
/// (loaded from `/attendance/leave-managers`, which includes chiefs).
///
/// The type carries `deducts_balance`, which decides whether the days cost
/// the employee anything — so the balance warning below is gated on it, and
/// the type is never sent as free text (see [LeaveRepository.create]).
class LeaveRequestFormScreen extends ConsumerStatefulWidget {
  const LeaveRequestFormScreen({super.key});

  @override
  ConsumerState<LeaveRequestFormScreen> createState() =>
      _LeaveRequestFormScreenState();
}

class _LeaveRequestFormScreenState
    extends ConsumerState<LeaveRequestFormScreen> {
  final _reasonController = TextEditingController();

  DateTime? _startDate;
  DateTime? _endDate;
  LeaveType? _leaveType;
  final List<LeaveManager> _approvers = [];

  /// The fixed chain, in order: the direct manager and, when they are below
  /// department level, then the department's manager. The employee cannot
  /// change it (the server refuses any other chain). Empty means the employee
  /// picks the chain.
  List<DirectManager> _lockedApprovers = const [];

  bool _isSubmitting = false;
  String? _formError;

  /// Whether [_formError] is about the approver chain, and so stops applying
  /// the moment the chain is edited. A date range or a balance rule does not,
  /// and must survive a drag — see [_clearApproverErrors].
  bool _formErrorIsAboutApprovers = false;
  Map<String, List<String>>? _fieldErrors;

  @override
  void initState() {
    super.initState();
    // The chain is fixed by the server: the direct manager, then the
    // department's manager when the direct manager is below department level.
    // Only without a direct manager who can approve leave does the employee
    // choose.
    final chain =
        ref.read(currentUserProvider)?.fixedLeaveApprovers ?? const [];
    if (chain.isNotEmpty) {
      _lockedApprovers = chain;
      _approvers.addAll([
        for (final approver in chain)
          LeaveManager(id: approver.id, name: approver.name),
      ]);
    }
  }

  @override
  void dispose() {
    _reasonController.dispose();
    super.dispose();
  }

  /// Working days in the selected span — the number the backend counts.
  /// `null` until both ends are picked and ordered. A preview: the server's
  /// `requested_days` on the response is what actually applies.
  int? get _requestedDays {
    if (_startDate == null || _endDate == null) return null;
    if (_endDate!.isBefore(_startDate!)) return null;
    return workingDaysBetween(_startDate!, _endDate!);
  }

  /// The types on offer — from the network, or from the local cache when the
  /// network read failed. Empty while they load and after a failure with
  /// nothing cached.
  List<LeaveType> get _availableTypes =>
      ref.read(leaveTypesProvider).valueOrNull ?? const [];

  /// Whether the form is at a dead end: no vocabulary, so no type can be
  /// picked and therefore nothing can be submitted.
  ///
  /// Submitting untyped is NOT the fallback. The backend files a request with
  /// no `leave_type_id` as balance-deducting and skips the type's
  /// required-reason rule, so an employee filing sick leave here would silently
  /// be charged annual days. Failing loudly and letting them retry is the only
  /// safe behaviour: the request can wait, the balance cannot be un-spent.
  bool get _typesUnavailable => _availableTypes.isEmpty;

  Future<void> _pickDate({required bool isStart}) async {
    final now = DateTime.now();
    final initial =
        isStart ? (_startDate ?? now) : (_endDate ?? _startDate ?? now);
    final first = isStart ? now : (_startDate ?? now);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(first) ? first : initial,
      firstDate: first,
      lastDate: DateTime(now.year + 2, 12, 31),
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
    );
    if (picked == null) return;
    setState(() {
      if (isStart) {
        _startDate = picked;
        // Keep end ≥ start.
        if (_endDate != null && _endDate!.isBefore(picked)) {
          _endDate = picked;
        }
      } else {
        _endDate = picked;
      }
    });
  }

  Future<void> _pickLeaveType() async {
    final types = _availableTypes;
    if (types.isEmpty) {
      // Nothing to offer — trigger a (re)load so the user can retry.
      ref.invalidate(leaveTypesProvider);
      return;
    }
    final selected = await showSunaaSheet<LeaveType>(
      context,
      builder: (_) => _LeaveTypePickerSheet(
        types: types,
        selectedId: _leaveType?.id,
      ),
    );
    if (selected == null) return;
    setState(() {
      _leaveType = selected;
      // The previous type's errors no longer describe anything on screen.
      _fieldErrors = null;
      _setFormError(null);
    });
  }

  /// Opens the shared approver picker on the current chain.
  ///
  /// The sheet edits the whole selection at once rather than appending one
  /// name per visit, which is what the document forms do and what makes a
  /// chain of several approvers bearable to assemble. Selection order becomes
  /// the initial chain order; the list below reorders it afterwards.
  ///
  /// The roster is re-read on every open — deliberately. It is the only
  /// refresh point the form has, and it is what lets a rejected approver be
  /// replaced after a 422 (see [resolveStaleApprovers]).
  Future<void> _pickApprovers() async {
    final selected = await ApproverPickerSheet.show<LeaveManager>(
      context,
      initial: _approvers,
      loadCandidates: () => ref.refresh(leaveManagersProvider.future),
      idOf: (approver) => approver.id,
      nameOf: _approverName,
      departmentOf: (approver) => approver.departmentName,
      sectionOf: (approver) => approver.sectionName,
      maxSelection: _maxApprovers,
    );
    // Dismissed without confirming — leave the chain exactly as it was.
    if (selected == null) return;
    setState(() {
      _approvers
        ..clear()
        ..addAll(selected);
      _clearApproverErrors();
    });
  }

  /// Records a form-level message together with whether the approver chain is
  /// what it is about, which is what lets [_clearApproverErrors] retire it at
  /// the right moment and leave every other message alone.
  void _setFormError(String? message, {bool aboutApprovers = false}) {
    _formError = message;
    _formErrorIsAboutApprovers = message != null && aboutApprovers;
  }

  /// Retires everything the chain's current arrangement made true, because any
  /// local edit to it — an addition, a removal, a drag — invalidates both
  /// halves at once: the indexed 422s belong to positions that have moved, and
  /// a form-level complaint about the chain describes a chain that no longer
  /// exists.
  ///
  /// Both halves have to be cleared unconditionally and independently. Bailing
  /// out early when there were no field errors used to strand "choose at least
  /// one approver" on screen with an approver listed under it; clearing the
  /// form message whenever there *were* field errors used to erase a balance
  /// rule the user was still reading, just because they dragged a row.
  void _clearApproverErrors() {
    if (_formErrorIsAboutApprovers) _setFormError(null);
    _fieldErrors = _withoutApproverErrors(_fieldErrors);
  }

  /// [errors] without any `approver_ids…` entry, preserving unrelated fields
  /// such as `reason` or `leave_type_id`. Null when nothing is left.
  Map<String, List<String>>? _withoutApproverErrors(
      Map<String, List<String>>? errors) {
    if (errors == null) return null;
    final remaining = Map<String, List<String>>.from(errors)
      ..removeWhere(
          (key, _) => key == 'approver_ids' || key.startsWith('approver_ids.'));
    return remaining.isEmpty ? null : remaining;
  }

  void _reorderApprovers(int oldIndex, int newIndex) {
    setState(() {
      final approver = _approvers.removeAt(oldIndex);
      _approvers.insert(newIndex, approver);
      _clearApproverErrors();
    });
  }

  void _removeApprover(int index) {
    setState(() {
      _approvers.removeAt(index);
      _clearApproverErrors();
    });
  }

  Future<void> _submit() async {
    setState(() {
      _setFormError(null);
      _fieldErrors = null;
    });

    if (_startDate == null || _endDate == null) {
      setState(() => _setFormError('الرجاء تحديد تاريخ البداية والنهاية.'));
      return;
    }
    if (_endDate!.isBefore(_startDate!)) {
      setState(() => _setFormError(
          'تاريخ النهاية يجب أن يكون بعد تاريخ البداية أو مساوياً له.'));
      return;
    }
    if ((_requestedDays ?? 0) < 1) {
      setState(() => _setFormError(
          'الفترة المحددة لا تتضمن أي يوم عمل. يُرجى اختيار فترة تشمل يوم عمل واحداً على الأقل.'));
      return;
    }
    // Never submit without a type. See [_typesUnavailable]: an untyped request
    // is filed as deducting, so letting one through would charge annual days
    // for what the employee meant to take as sick or unpaid leave.
    if (_leaveType == null) {
      setState(() => _setFormError(_typesUnavailable
          ? 'تعذّر تحميل أنواع الإجازات، ولا يمكن إرسال الطلب دون تحديد النوع '
              '(وإلا احتُسب من رصيدك). تحقّق من الاتصال ثم أعد المحاولة.'
          : 'الرجاء اختيار نوع الإجازة.'));
      return;
    }
    // Mirrors the type's `requires_reason`, which the backend enforces with a
    // 422 on `reason`. Asking here saves a round trip on a field the user is
    // already looking at.
    if (_leaveType?.requiresReason == true &&
        _reasonController.text.trim().isEmpty) {
      setState(() {
        _fieldErrors = {
          'reason': ['نوع الإجازة (${_leaveType!.label}) يتطلب ذكر السبب.'],
        };
      });
      return;
    }
    if (_approvers.isEmpty) {
      setState(() => _setFormError('الرجاء اختيار معتمد واحد على الأقل.',
          aboutApprovers: true));
      return;
    }
    if (_approvers.length > _maxApprovers) {
      setState(() => _setFormError(
          'يمكن اختيار $_maxApprovers معتمدين كحد أقصى.',
          aboutApprovers: true));
      return;
    }
    final approverIds = _approvers.map((approver) => approver.id).toList();
    if (approverIds.toSet().length != approverIds.length) {
      setState(() => _setFormError('لا يمكن تكرار المعتمد في سلسلة الموافقة.',
          aboutApprovers: true));
      return;
    }
    // Segregation of duties. The picker no longer offers the current user
    // (see leaveManagersProvider), but a selection made before that list
    // resolved — or restored state — must not slip past: the backend answers
    // 422 on the matching `approver_ids.N`, and saying so here beats a round
    // trip while also naming exactly which row must be changed.
    final currentUserId = ref.read(currentUserProvider)?.id;
    final selfIndex = currentUserId == null
        ? -1
        : _approvers.indexWhere((approver) => approver.id == currentUserId);
    if (selfIndex >= 0) {
      setState(() {
        _fieldErrors = {
          'approver_ids.$selfIndex': [
            'لا يمكنك اعتماد إجازتك بنفسك. اختر مديراً أو رئيساً آخر.'
          ],
        };
      });
      return;
    }

    setState(() => _isSubmitting = true);
    try {
      await ref.read(leaveRepositoryProvider).create(
            startDate: _startDate!,
            endDate: _endDate!,
            approverIds: approverIds,
            leaveTypeId: _leaveType!.id,
            reason: _reasonController.text.trim(),
          );

      // Refresh the dependent surfaces.
      ref.read(myLeaveRequestsProvider.notifier).refresh();
      ref.invalidate(leaveBalanceProvider);
      ref.invalidate(approvedLeaveTodayProvider);

      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: AppColors.approved,
          content: const Text('تم إرسال طلب الإجازة بنجاح — بدأت سلسلة الموافقة.'),
        ),
      );
      context.pop();
    } on ApiFailure catch (failure) {
      if (!mounted) return;
      // A 422 naming the type means this device's vocabulary is stale — the
      // type was retired, or is no longer offered to employees. Refetch so
      // the picker stops offering something the server rejects.
      final typeRejected =
          failure.fieldErrors?.containsKey('leave_type') == true ||
              failure.fieldErrors?.containsKey('leave_type_id') == true;
      if (typeRejected) {
        setState(() => _leaveType = null);
        ref.invalidate(leaveTypesProvider);
      }
      // The same reconciliation the two document forms do, through the same
      // helper: a rejected index names somebody soft-deleted or demoted out of
      // the manager/chief roles since the roster was fetched. Those entries are
      // dropped rather than left selected — resubmitting the identical list
      // fails identically every time — and the roster is refetched for the
      // same reason the rejected *type* refetches its vocabulary: the picker
      // must stop offering a choice the server has already refused.
      final stale = resolveStaleApprovers(
        failure,
        _approvers,
        nameOf: (approver) => approver.hasName ? approver.name : '',
      );
      if (stale != null) ref.invalidate(leaveManagersProvider);
      // The balance the warning was based on may be out of date — refresh it
      // so the card and the next preview agree with the server.
      ref.invalidate(leaveBalanceProvider);
      setState(() {
        // This endpoint's business rules come back in English with no `error`
        // code, so translate the known ones before the generic fallback.
        final ruleMessage = arabicLeaveRuleMessage(failure.message);
        if (stale == null) {
          _fieldErrors = failure.fieldErrors;
        } else {
          _approvers
            ..clear()
            ..addAll(stale.remaining);
          // Every approver error is now said once, in the banner. Keeping the
          // indexed ones as well would key them to positions the removal has
          // shifted, and echo a bare `approver_ids` message under the picker
          // that the banner is already showing word for word.
          _fieldErrors = _withoutApproverErrors(failure.fieldErrors);
        }
        _setFormError(
          ruleMessage ??
              stale?.message ??
              arabicMessageFor(failure.code, fallback: failure.message),
          aboutApprovers: ruleMessage == null && stale != null,
        );
      });
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final balance = ref.watch(leaveBalanceProvider).valueOrNull;
    // Watched (not just read) so the picker and its hint rebuild when the
    // vocabulary loads, fails, or is refetched after a rejected type.
    final typesAsync = ref.watch(leaveTypesProvider);
    final requested = _requestedDays;
    // A span the calendar resolves to 0 working days is one the backend
    // rejects, so block submission client-side. Unreachable for an ordered
    // span while every day is a working day — kept as the guard for a
    // calendar that skips days again, and harmless meanwhile.
    final hasNoWorkingDays = requested != null && requested < 1;
    // Only a deducting type can exceed the balance. A sick, unpaid or
    // bereavement request is never blocked by an exhausted allocation — the
    // backend stopped checking it, and warning here would talk the employee
    // out of leave they are entitled to. Until a type is picked, assume
    // deducting: that is what an untyped request is filed as.
    final deducts = _leaveType?.deductsBalance ?? true;
    final exceedsBalance = deducts &&
        balance != null &&
        requested != null &&
        requested > balance.remainingDays;
    final typeError = _fieldErrors?['leave_type']?.first ??
        _fieldErrors?['leave_type_id']?.first;

    // The consequence the employee actually cares about: whether these days
    // come out of their balance. Read off the type, never off its name.
    final validSpan = requested != null && !hasNoWorkingDays;
    final String? impact = _leaveType == null
        ? null
        : !_leaveType!.deductsBalance
            ? 'لا تُخصم من الرصيد'
            : (validSpan && balance != null)
                ? '${balance.remainingDays} ← '
                    '${_daysLabel((balance.remainingDays - requested).clamp(0, 1 << 30))}'
                : 'تُخصم من الرصيد';

    return SunaaPushedPage(
      context: 'الإجازات',
      title: 'طلب إجازة جديد',
      subtitle: 'حدّد نوع الإجازة والفترة المطلوبة.',
      bottomBar: SunaaActionBar(
        children: [
          SunaaButton(
            key: const Key('leave-submit'),
            label: 'إرسال الطلب',
            icon: Icons.check_rounded,
            loading: _isSubmitting,
            // Disabled with no vocabulary: there is no type to pick, and a
            // request sent without one would be charged to the balance. The
            // hint under the picker carries the retry.
            onPressed: (_isSubmitting || hasNoWorkingDays || _typesUnavailable)
                ? null
                : _submit,
          ),
        ],
      ),
      children: [
        // ── Leave type ──
        SunaaField(
          label: 'نوع الإجازة',
          child: Opacity(
            // Reads as unavailable while the vocabulary is loading or after
            // it failed, instead of opening an empty sheet.
            opacity: (typesAsync.valueOrNull?.isNotEmpty ?? false) ? 1 : 0.6,
            child: SunaaControl(
              key: const Key('leave-type-field'),
              text: _leaveType?.label ?? 'اختر نوع الإجازة',
              placeholder: _leaveType == null,
              icon: Icons.keyboard_arrow_down_rounded,
              error: typeError != null,
              onTap: _pickLeaveType,
            ),
          ),
        ),
        _LeaveTypeHint(errorText: typeError),

        // ── Dates ──
        const SizedBox(height: 4),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: SunaaField(
                label: 'من تاريخ',
                child: SunaaControl(
                  key: const Key('leave-start-date'),
                  text: _startDate == null
                      ? 'اختر التاريخ'
                      : _arabicDate(_startDate!),
                  placeholder: _startDate == null,
                  icon: Icons.calendar_month_outlined,
                  onTap: () => _pickDate(isStart: true),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: SunaaField(
                label: 'إلى تاريخ',
                child: SunaaControl(
                  key: const Key('leave-end-date'),
                  text: _endDate == null
                      ? 'اختر التاريخ'
                      : _arabicDate(_endDate!),
                  placeholder: _endDate == null,
                  icon: Icons.calendar_month_outlined,
                  onTap: () => _pickDate(isStart: false),
                ),
              ),
            ),
          ],
        ),
        if (validSpan || impact != null) ...[
          const SizedBox(height: 12),
          SunaaPaddedCard(
            key: const Key('leave-summary'),
            child: Column(
              children: [
                if (validSpan)
                  SunaaKeyValue(
                    label: 'أيام العمل المحسوبة',
                    value: _daysLabel(requested),
                    last: impact == null,
                  ),
                if (impact != null)
                  SunaaKeyValue(label: 'أثر الرصيد', value: impact, last: true),
              ],
            ),
          ),
        ],
        if (hasNoWorkingDays) ...[
          const SizedBox(height: 10),
          const _WarningBanner(
            text: 'الفترة المحددة لا تتضمن أي يوم عمل. '
                'اختر فترة تشمل يوم عمل واحداً على الأقل.',
          ),
        ],
        if (exceedsBalance) ...[
          const SizedBox(height: 10),
          _WarningBanner(
            text: 'المدة المطلوبة ($requested يوم) تتجاوز رصيدك المتبقي '
                '(${balance.remainingDays} يوم). يمكنك المتابعة، لكن قد '
                'يرفض الطلب من قبل النظام.',
          ),
        ],

        // ── Reason (required for some types) ──
        SunaaField(
          label:
              _leaveType?.requiresReason == true ? 'السبب' : 'السبب (اختياري)',
          top: 16,
          child: TextField(
            key: const Key('leave-reason'),
            controller: _reasonController,
            minLines: 1,
            maxLines: 5,
            decoration: InputDecoration(
              hintText: 'اكتب سبب طلب الإجازة…',
              errorText: _fieldErrors?['reason']?.first,
            ),
          ),
        ),

        // ── Ordered approval chain ──
        const SunaaSubhead('سلسلة الموافقة', meta: 'حسب الترتيب', top: 18),
        if (_lockedApprovers.isNotEmpty)
          _LockedApprovers(
            managers: _lockedApprovers,
            errorText: _fieldErrors?['approver_ids']?.first,
          )
        else ...[
          _ApproversField(
            approvers: _approvers,
            fieldErrors: _fieldErrors,
            onEdit: _pickApprovers,
            onRemove: _removeApprover,
            onReorder: _reorderApprovers,
          ),
          _ManagersHint(
            errorText: _fieldErrors?['approver_ids']?.first,
          ),
          const SizedBox(height: 10),
          const DirectManagerCard(compact: true),
        ],

        if (_formError != null) ...[
          const SizedBox(height: 16),
          _ErrorBanner(text: _formError!),
        ],
      ],
    );
  }
}

const _arMonths = [
  'يناير',
  'فبراير',
  'مارس',
  'أبريل',
  'مايو',
  'يونيو',
  'يوليو',
  'أغسطس',
  'سبتمبر',
  'أكتوبر',
  'نوفمبر',
  'ديسمبر',
];

String _arabicDate(DateTime d) =>
    '${d.day} ${_arMonths[d.month - 1]} ${d.year}';

String _daysLabel(int n) => switch (n) {
      1 => 'يوم واحد',
      2 => 'يومان',
      <= 10 => '$n أيام',
      _ => '$n يوماً',
    };

// ═══════════════════════════════════════════════════════════════════════
//  FIELDS
// ═══════════════════════════════════════════════════════════════════════

/// Loading / error / validation hint under the type picker — mirrors
/// [_ManagersHint].
///
/// When the vocabulary can't be reached the hint says the request cannot be
/// sent and offers a retry, rather than offering to send it untyped: the
/// backend would file that as balance-deducting and skip the type's
/// required-reason rule, which is precisely the outcome the picker exists to
/// prevent.
class _LeaveTypeHint extends ConsumerWidget {
  const _LeaveTypeHint({this.errorText});

  final String? errorText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final typesAsync = ref.watch(leaveTypesProvider);
    return typesAsync.when(
      data: (types) {
        if (errorText != null) return _hint(errorText!, AppColors.rejected);
        if (types.isEmpty) return _retry(ref, 'لا توجد أنواع إجازات متاحة');
        return const SizedBox.shrink();
      },
      loading: () => _hint('جارٍ تحميل أنواع الإجازات…', AppColors.text3),
      error: (_, __) => _retry(ref, 'تعذّر تحميل أنواع الإجازات'),
    );
  }

  Widget _retry(WidgetRef ref, String reason) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: GestureDetector(
          onTap: () => ref.invalidate(leaveTypesProvider),
          child: Text(
            '$reason — اضغط لإعادة المحاولة. لا يمكن إرسال الطلب قبل تحديد '
            'نوع الإجازة.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.rejected,
              fontWeight: FontWeight.w600,
              height: 1.5,
            ),
          ),
        ),
      );

  Widget _hint(String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: TextStyle(fontSize: 12, color: color)),
      );
}

/// Ordered selection shown inline so the employee sees the decision order
/// before submitting. The drag handle and the move buttons change that order;
/// removal and selection keep ids distinct, while the submit guard repeats all
/// invariants in case stale/restored state bypasses the controls.
class _ApproversField extends StatelessWidget {
  const _ApproversField({
    required this.approvers,
    required this.fieldErrors,
    required this.onEdit,
    required this.onRemove,
    required this.onReorder,
  });

  final List<LeaveManager> approvers;
  final Map<String, List<String>>? fieldErrors;

  /// Opens the picker on the whole current selection. Never disabled: at the
  /// maximum the user still needs a way in to swap somebody out, and the sheet
  /// enforces the ceiling itself.
  final VoidCallback onEdit;
  final ValueChanged<int> onRemove;
  final void Function(int oldIndex, int newIndex) onReorder;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (approvers.isNotEmpty)
          ReorderableApproverList(
            itemCount: approvers.length,
            itemKey: (index) =>
                ValueKey('leave-approver-${approvers[index].id}'),
            onReorder: onReorder,
            itemBuilder: (context, index, reorder) {
              final approver = approvers[index];
              final rowError = fieldErrors?['approver_ids.$index']?.first;
              final unit = [
                if (approver.sectionName?.isNotEmpty ?? false)
                  approver.sectionName!,
                if (approver.departmentName?.isNotEmpty ?? false)
                  approver.departmentName!,
              ].join(' · ');
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsetsDirectional.fromSTEB(12, 10, 6, 10),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(16),
                  border: Border.all(
                    color: rowError == null
                        ? AppColors.border
                        : AppColors.rejected,
                    width: rowError == null ? 1 : 1.5,
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        _StepCircle(index + 1),
                        const SizedBox(width: 11),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                _approverName(approver),
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.text,
                                ),
                              ),
                              Text(
                                index == 0
                                    ? (unit.isEmpty
                                        ? 'المعتمد الأول'
                                        : 'المعتمد الأول · $unit')
                                    : (unit.isEmpty
                                        ? 'المعتمد التالي'
                                        : 'المعتمد التالي · $unit'),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 11,
                                  color: AppColors.text2,
                                ),
                              ),
                            ],
                          ),
                        ),
                        reorder.handle(
                          Padding(
                            padding: const EdgeInsets.all(6),
                            child: Icon(
                              Icons.drag_handle,
                              size: 20,
                              color: AppColors.text3,
                            ),
                          ),
                        ),
                        IconButton(
                          key: ValueKey('remove-leave-approver-$index'),
                          tooltip: 'إزالة',
                          visualDensity: VisualDensity.compact,
                          onPressed: () => onRemove(index),
                          icon: Icon(
                            Icons.close_rounded,
                            size: 18,
                            color: AppColors.text3,
                          ),
                        ),
                      ],
                    ),
                    if (rowError != null)
                      Padding(
                        padding: const EdgeInsets.only(top: 8),
                        child: Text(
                          rowError,
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.rejected,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                  ],
                ),
              );
            },
          ),
        SunaaPillButton(
          key: const Key('add-leave-approver'),
          onPressed: onEdit,
          icon: approvers.isEmpty
              ? Icons.person_add_alt_1_outlined
              : Icons.edit_outlined,
          label:
              approvers.isEmpty ? 'اختيار المعتمدين' : 'تعديل قائمة المعتمدين',
        ),
        const SizedBox(height: 6),
        Text(
          approvers.isEmpty
              ? 'اختر من 1 إلى $_maxApprovers معتمدين. يبدأ الطلب بالأول ثم '
                  'ينتقل بالترتيب.'
              : '${approvers.length} من $_maxApprovers — اسحب المقبض لتغيير '
                  'ترتيب الموافقة.',
          style: TextStyle(fontSize: 11, color: AppColors.text2),
        ),
      ],
    );
  }
}

/// The sage numbered circle of a chain step.
class _StepCircle extends StatelessWidget {
  const _StepCircle(this.number);

  final int number;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 30,
      height: 30,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: AppColors.sage,
        shape: BoxShape.circle,
      ),
      child: Text(
        '$number',
        style: TextStyle(
          color: AppColors.sageText,
          fontWeight: FontWeight.w700,
          fontSize: 12,
        ),
      ),
    );
  }
}

/// The chain when it is fixed: each approver in order, with no handle,
/// remove or edit control, and a line saying why it cannot be changed.
class _LockedApprovers extends StatelessWidget {
  const _LockedApprovers({required this.managers, this.errorText});

  final List<DirectManager> managers;
  final String? errorText;

  String get _explanation => managers.length == 1
      ? 'يُرسل الطلب إلى مديرك المباشر للموافقة، ولا يمكن تغيير المعتمد.'
      : 'يُرسل الطلب إلى مديرك المباشر ثم إلى ${managers[1].title} للموافقة، '
          'ولا يمكن تغيير المعتمدين.';

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 15, vertical: 6),
          decoration: BoxDecoration(
            color: AppColors.surface,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: errorText != null ? AppColors.rejected : AppColors.border,
              width: errorText != null ? 1.5 : 1,
            ),
          ),
          child: Column(
            children: [
              for (final (index, manager) in managers.indexed)
                _LockedApproverRow(manager: manager, step: index + 1),
            ],
          ),
        ),
        const SizedBox(height: 10),
        if (errorText != null)
          Text(
            errorText!,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.rejected,
              fontWeight: FontWeight.w600,
            ),
          )
        else
          SunaaNote(_explanation),
      ],
    );
  }
}

class _LockedApproverRow extends StatelessWidget {
  const _LockedApproverRow({required this.manager, required this.step});

  final DirectManager manager;
  final int step;

  @override
  Widget build(BuildContext context) {
    final unit = manager.unitName;
    final subtitle =
        unit == null || unit.isEmpty || manager.unitType == 'general_management'
            ? manager.title
            : '${manager.title} · $unit';
    return Padding(
      key: ValueKey('leave-approver-${manager.id}'),
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          _StepCircle(step),
          const SizedBox(width: 11),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  manager.name,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                Text(
                  subtitle,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.text2,
                  ),
                ),
              ],
            ),
          ),
          Icon(Icons.lock_outline, size: 17, color: AppColors.text3),
        ],
      ),
    );
  }
}

/// What to print for an approver the roster named. A payload that carried no
/// name parses to a neutral placeholder, and showing that glyph where a name
/// belongs reads as a rendering fault rather than as missing data — so say so
/// in words, and keep the id-based selection working either way.
String _approverName(LeaveManager approver) =>
    approver.hasName ? approver.name : 'معتمد بدون اسم';

/// Shows a hint / load-error for the managers list under the picker.
class _ManagersHint extends ConsumerWidget {
  const _ManagersHint({this.errorText});

  final String? errorText;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final managersAsync = ref.watch(leaveManagersProvider);
    return managersAsync.when(
      data: (managers) {
        if (errorText != null) {
          return _hint(errorText!, AppColors.rejected);
        }
        if (managers.isEmpty) {
          return _hint(
              'لا يوجد مدراء متاحون للاعتماد حالياً.', AppColors.text3);
        }
        return const SizedBox.shrink();
      },
      loading: () => _hint('جارٍ تحميل المدراء…', AppColors.text3),
      error: (_, __) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: GestureDetector(
          onTap: () => ref.invalidate(leaveManagersProvider),
          child: Text(
            'تعذّر تحميل المدراء — اضغط لإعادة المحاولة.',
            style: TextStyle(
              fontSize: 12,
              color: AppColors.rejected,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
    );
  }

  Widget _hint(String text, Color color) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Text(text, style: TextStyle(fontSize: 12, color: color)),
      );
}

// ═══════════════════════════════════════════════════════════════════════
//  LEAVE TYPE PICKER SHEET
// ═══════════════════════════════════════════════════════════════════════

/// The type picker. [types] arrives in the backend's creation order, which is
/// the intended display order — it is rendered as given and never re-sorted
/// locally (there is no `sort_order` to sort by, and re-ordering would put a
/// newly added type somewhere HR did not choose).
class _LeaveTypePickerSheet extends StatelessWidget {
  const _LeaveTypePickerSheet({required this.types, this.selectedId});

  final List<LeaveType> types;
  final int? selectedId;

  @override
  Widget build(BuildContext context) {
    return SunaaSheet(
      title: 'نوع الإجازة',
      subtitle: 'اختر النوع المناسب لطلبك.',
      children: [
        SunaaCardList(
          children: [
            for (final t in types)
              SunaaRow(
                key: ValueKey('leave-type-${t.id}'),
                title: t.label,
                subtitle: [
                  t.deductsBalance
                      ? 'تُخصم من رصيدك السنوي'
                      : 'لا تُخصم من رصيد الإجازة السنوية',
                  if (t.requiresReason) 'يتطلب توضيح السبب',
                ].join(' · '),
                leading: SunaaRowIcon(
                  t.deductsBalance
                      ? Icons.calendar_month_outlined
                      : Icons.verified_user_outlined,
                  tint: t.deductsBalance ? SunaaTint.sage : SunaaTint.sky,
                ),
                trailing: t.id == selectedId
                    ? Icon(Icons.check_rounded,
                        size: 20, color: AppColors.primary)
                    : const SunaaChevron(),
                onTap: () => Navigator.pop(context, t),
              ),
          ],
        ),
        SizedBox(height: 20 + MediaQuery.viewPaddingOf(context).bottom),
      ],
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  BANNERS & BOTTOM BAR
// ═══════════════════════════════════════════════════════════════════════

class _WarningBanner extends StatelessWidget {
  const _WarningBanner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.pendingBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.warning_amber_rounded,
              size: 20, color: AppColors.pendingText),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.pendingText,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _ErrorBanner extends StatelessWidget {
  const _ErrorBanner({required this.text});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.rejectedBg,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(Icons.error_outline, size: 20, color: AppColors.rejected),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(
                fontSize: 12,
                color: AppColors.rejected,
                fontWeight: FontWeight.w600,
                height: 1.5,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
