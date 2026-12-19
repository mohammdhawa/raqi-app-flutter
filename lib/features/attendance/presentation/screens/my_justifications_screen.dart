import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart' show arabicShortDate;
import '../../data/attendance_repository.dart';
import '../../domain/attendance_justification.dart';
import '../attendance_action.dart' show withdrawAttempt;

/// «تبريراتي» — the employee's justifications and HR's decisions. A
/// justification is sent once and never edited; while it is pending the
/// employee may withdraw it, with its attempt, to record again.
class MyJustificationsScreen extends ConsumerStatefulWidget {
  const MyJustificationsScreen({super.key});

  @override
  ConsumerState<MyJustificationsScreen> createState() =>
      _MyJustificationsScreenState();
}

class _MyJustificationsScreenState
    extends ConsumerState<MyJustificationsScreen> {
  final List<AttendanceJustification> _items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadMore();
  }

  Future<void> _refresh() async {
    setState(() {
      _items.clear();
      _page = 0;
      _hasMore = true;
    });
    await _loadMore();
  }

  Future<void> _loadMore() async {
    if (_loading || !_hasMore) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final page = await ref
          .read(attendanceRepositoryProvider)
          .myJustifications(page: _page + 1);
      if (!mounted) return;
      setState(() {
        _items.addAll(page.items);
        _page = page.currentPage;
        _hasMore = page.hasMore;
      });
    } on ApiFailure catch (e) {
      if (mounted) setState(() => _error = e.message);
    } catch (_) {
      if (mounted) setState(() => _error = 'تعذّر تحميل التبريرات.');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _withdraw(AttendanceJustification j) async {
    final event = j.isCheckIn ? 'الحضور' : 'الانصراف';
    final ok = await showSunaaConfirmSheet(
      context,
      title: 'سحب التبرير',
      subtitle: 'يُسحب التبرير مع محاولة $event التي أرسلته عنها، ولن '
          'تراجعه الموارد البشرية. إن كانت المحاولة لهذا اليوم يمكنك بعدها '
          'التسجيل من جديد.',
      confirmLabel: 'سحب التبرير',
      confirmIcon: Icons.undo_rounded,
      danger: true,
      confirmKey: const Key('justification-withdraw-confirm'),
    );
    if (ok == null || !mounted) return;
    await withdrawAttempt(context, ref, j.attemptId, announce: true);
    if (mounted) await _refresh();
  }

  @override
  Widget build(BuildContext context) {
    final pending =
        _items.where((j) => j.status == JustificationStatus.pending).toList();
    final reviewed = _items
        .where((j) =>
            j.status == JustificationStatus.approved ||
            j.status == JustificationStatus.rejected)
        .toList();
    final withdrawn = _items
        .where((j) => j.status == JustificationStatus.withdrawn)
        .toList();
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n.metrics.extentAfter < 300) _loadMore();
        return false;
      },
      child: SunaaPushedPage(
        context: 'الحضور',
        title: 'تبريراتي',
        subtitle: 'تابع قرارات الموارد البشرية بشأن محاولات التسجيل.',
        onRefresh: _refresh,
        children: [
          if (pending.isNotEmpty) ...[
            const SunaaSubhead('قيد المراجعة', top: 18),
            for (final j in pending) ...[
              JustificationTile(
                justification: j,
                onWithdraw: j.canWithdraw ? () => _withdraw(j) : null,
              ),
              const SizedBox(height: 10),
            ],
          ],
          if (reviewed.isNotEmpty) ...[
            const SunaaSubhead('تمت مراجعتها', top: 18),
            for (final j in reviewed) ...[
              JustificationTile(justification: j),
              const SizedBox(height: 10),
            ],
          ],
          if (withdrawn.isNotEmpty) ...[
            const SunaaSubhead('مسحوبة', top: 18),
            for (final j in withdrawn) ...[
              JustificationTile(justification: j),
              const SizedBox(height: 10),
            ],
          ],
          if (_loading)
            const Padding(
              padding: EdgeInsets.all(24),
              child: Center(child: CircularProgressIndicator()),
            ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 36),
              child: SunaaCentreState(
                icon: Icons.cloud_off_outlined,
                title: 'تعذّر التحميل',
                message: _error!,
                tint: SunaaTint.rose,
                compact: true,
                action: SunaaButton.outline(
                  label: 'إعادة المحاولة',
                  icon: Icons.refresh,
                  onPressed: _loadMore,
                ),
              ),
            ),
          if (!_loading && _error == null && _items.isEmpty)
            const Padding(
              padding: EdgeInsets.only(top: 48),
              child: SunaaCentreState(
                icon: Icons.chat_outlined,
                title: 'لا توجد تبريرات',
                message: 'لم ترسل أي تبرير بعد.',
                tint: SunaaTint.sage,
                compact: true,
              ),
            ),
        ],
      ),
    );
  }
}

class JustificationTile extends StatelessWidget {
  const JustificationTile({
    super.key,
    required this.justification,
    this.onWithdraw,
  });
  final AttendanceJustification justification;

  /// Offered on a pending justification the server says can be withdrawn.
  final VoidCallback? onWithdraw;

  @override
  Widget build(BuildContext context) {
    final j = justification;
    final (fg, bg, icon, tint) = switch (j.status) {
      JustificationStatus.approved => (
          AppColors.approvedText,
          AppColors.approvedBg,
          Icons.verified_user_outlined,
          SunaaTint.sage,
        ),
      JustificationStatus.rejected => (
          AppColors.rejectedText,
          AppColors.rejectedBg,
          Icons.gpp_bad_outlined,
          SunaaTint.rose,
        ),
      JustificationStatus.pending => (
          AppColors.pendingText,
          AppColors.pendingBg,
          Icons.place_outlined,
          SunaaTint.wheat,
        ),
      JustificationStatus.withdrawn => (
          AppColors.text2,
          AppColors.surface2,
          Icons.undo_rounded,
          SunaaTint.sky,
        ),
    };
    final when = j.attemptedAt;
    final meta = [
      if (when != null) arabicShortDate(when.toLocal()),
      'تسجيل ${j.isCheckIn ? 'حضور' : 'انصراف'}',
      if (j.geoStatusLabel != null) j.geoStatusLabel!,
    ].join(' · ');
    return SunaaCard(
      key: Key('justification-${j.id}'),
      padding: const EdgeInsets.fromLTRB(12, 12, 14, 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              SunaaRowIcon(icon, tint: tint),
              const SizedBox(width: 11),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      j.categoryLabel,
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    Text(
                      meta,
                      style: TextStyle(
                          fontSize: 11, color: AppColors.text2),
                    ),
                  ],
                ),
              ),
              SunaaPill(label: j.statusLabel, foreground: fg, background: bg),
            ],
          ),
          const SizedBox(height: 10),
          Text(
            j.explanation,
            style: TextStyle(
                fontSize: 13, height: 1.6, color: AppColors.text),
          ),
          if (j.hasAttachment) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                Icon(Icons.attach_file_rounded,
                    size: 15, color: AppColors.text2),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    j.attachmentName ?? 'مرفق',
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12, color: AppColors.text2),
                  ),
                ),
              ],
            ),
          ],
          if (j.reviewNote != null) ...[
            const SizedBox(height: 10),
            SunaaNote('ملاحظة الموارد البشرية: ${j.reviewNote}'),
          ],
          if (onWithdraw != null) ...[
            const SizedBox(height: 12),
            SunaaButton.outline(
              key: Key('justification-withdraw-${j.id}'),
              label: 'سحب التبرير',
              icon: Icons.undo_rounded,
              height: 40,
              onPressed: onWithdraw,
            ),
          ],
        ],
      ),
    );
  }
}
