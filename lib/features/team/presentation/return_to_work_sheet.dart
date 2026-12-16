import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../data/team_repository.dart';
import '../domain/team_day.dart';

/// Arabic count of days: يوم واحد / يومان / 3 أيام / 11 يوماً.
String arabicDays(int n) => switch (n) {
      1 => 'يوم واحد',
      2 => 'يومان',
      >= 3 && <= 10 => '$n أيام',
      _ => '$n يوماً',
    };

/// Asks for the return date (and an optional note), then cuts the leave
/// short. Returns null if the user backed out.
Future<ReturnToWorkResult?> showReturnToWorkSheet(
  BuildContext context, {
  required TeamLeaveRow row,
  required DateTime suggestedDate,
}) {
  return showModalBottomSheet<ReturnToWorkResult>(
    context: context,
    isScrollControlled: true,
    backgroundColor: AppColors.surface,
    shape: const RoundedRectangleBorder(
      borderRadius: BorderRadius.vertical(top: Radius.circular(12)),
    ),
    builder: (_) => _ReturnToWorkSheet(row: row, suggestedDate: suggestedDate),
  );
}

class _ReturnToWorkSheet extends ConsumerStatefulWidget {
  const _ReturnToWorkSheet({required this.row, required this.suggestedDate});

  final TeamLeaveRow row;
  final DateTime suggestedDate;

  @override
  ConsumerState<_ReturnToWorkSheet> createState() => _ReturnToWorkSheetState();
}

class _ReturnToWorkSheetState extends ConsumerState<_ReturnToWorkSheet> {
  late DateTime _returnedOn;
  final _reason = TextEditingController();
  bool _saving = false;
  String? _error;

  static DateTime _day(DateTime d) => DateTime(d.year, d.month, d.day);

  /// The return date must fall inside the leave, and can't be in the future.
  DateTime get _first => _day(widget.row.startDate ?? widget.suggestedDate);
  DateTime get _last {
    final today = _day(DateTime.now());
    final end = widget.row.endDate == null ? today : _day(widget.row.endDate!);
    return end.isAfter(today) ? today : end;
  }

  bool get _wholeLeaveCancelled => _returnedOn == _first;

  @override
  void initState() {
    super.initState();
    final s = _day(widget.suggestedDate);
    _returnedOn = s.isBefore(_first)
        ? _first
        : s.isAfter(_last)
            ? _last
            : s;
  }

  @override
  void dispose() {
    _reason.dispose();
    super.dispose();
  }

  Future<void> _pick() async {
    if (_last.isBefore(_first)) return;
    final picked = await showDatePicker(
      context: context,
      initialDate: _returnedOn,
      firstDate: _first,
      lastDate: _last,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
    );
    if (picked != null) setState(() => _returnedOn = _day(picked));
  }

  Future<void> _submit() async {
    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final result = await ref.read(teamRepositoryProvider).returnToWork(
            widget.row.leaveRequestId,
            returnedOn: _returnedOn,
            reason: _reason.text,
          );
      if (mounted) Navigator.of(context).pop(result);
    } on ApiFailure catch (f) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = returnToWorkErrorMessage(f);
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = arabicMessageFor(ApiErrorCode.unknown);
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final row = widget.row;
    final fmt = DateFormat('yyyy/MM/dd');
    final end = row.endDate == null ? '—' : fmt.format(row.endDate!);

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.of(context).viewInsets.bottom,
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            key: const Key('return-to-work-sheet'),
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              mainAxisSize: MainAxisSize.min,
              children: [
                const Text(
                  'تسجيل العودة للعمل',
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${row.name} عاد قبل انتهاء ${row.leaveTypeName ?? 'إجازته'} '
                  '(حتى $end).',
                  style: const TextStyle(color: AppColors.text2, height: 1.6),
                ),
                const SizedBox(height: 14),
                InkWell(
                  onTap: _saving ? null : _pick,
                  child: InputDecorator(
                    decoration: InputDecoration(
                      labelText: 'تاريخ العودة',
                      suffixIcon: const Icon(Icons.calendar_today_outlined),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                    child: Text(
                      fmt.format(_returnedOn),
                      key: const Key('return-to-work-date'),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _reason,
                  enabled: !_saving,
                  maxLines: 2,
                  maxLength: 2000,
                  decoration: InputDecoration(
                    labelText: 'ملاحظة (اختياري)',
                    hintText: 'تصل إلى الموظف مع الإشعار',
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: AppColors.accentSoft,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: Text(
                    _wholeLeaveCancelled
                        ? 'عاد في أول يوم من الإجازة، لذا ستُلغى الإجازة كاملة '
                            'وتعود أيامها إلى رصيده.'
                        : 'تنتهي الإجازة في اليوم السابق لتاريخ العودة، وتعود '
                            'الأيام المتبقية إلى رصيده. يصله إشعار بذلك، '
                            'ويستطيع تسجيل الحضور مباشرة.',
                    style: const TextStyle(
                      fontSize: 13,
                      height: 1.6,
                      color: AppColors.text,
                    ),
                  ),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: AppColors.rejected),
                  ),
                ],
                const SizedBox(height: 16),
                Row(
                  children: [
                    Expanded(
                      child: FilledButton(
                        onPressed: _saving ? null : _submit,
                        child: _saving
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  strokeWidth: 2,
                                  color: Colors.white,
                                ),
                              )
                            : const Text('تأكيد العودة'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    TextButton(
                      onPressed:
                          _saving ? null : () => Navigator.of(context).pop(),
                      child: const Text('إلغاء'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The backend explains a refusal in English; say it in the app's language.
@visibleForTesting
String returnToWorkErrorMessage(ApiFailure f) {
  switch (f.statusCode) {
    case 403:
      return 'ليست لديك صلاحية على هذا الموظف.';
    case 404:
      return 'لم تعد هذه الإجازة موجودة. حدّث القائمة.';
    case 422:
      return 'لا يمكن إنهاء هذه الإجازة الآن — ربما أُلغيت أو تغيّرت، '
          'أو أن التاريخ خارج فترتها. حدّث القائمة وحاول مجدداً.';
  }
  return arabicMessageFor(f.code, fallback: f.message);
}
