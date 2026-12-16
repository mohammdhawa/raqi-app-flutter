import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/attendance_repository.dart';
import '../../domain/attendance_justification.dart';

/// «تبريراتي» — the employee's justifications and HR's decisions. Read-only:
/// a justification is sent once and never edited.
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

  @override
  Widget build(BuildContext context) {
    final topPadding = MediaQuery.of(context).padding.top;
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Column(
          children: [
            Container(
              padding: EdgeInsets.fromLTRB(16, topPadding + 10, 16, 14),
              color: AppColors.primary,
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => context.pop(),
                    child: Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: Colors.white.withValues(alpha: 0.08),
                        borderRadius: BorderRadius.circular(4),
                      ),
                      child: const Icon(Icons.chevron_right,
                          color: Colors.white, size: 24),
                    ),
                  ),
                  const SizedBox(width: 12),
                  const Text('تبريراتي',
                      style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                          color: Colors.white)),
                ],
              ),
            ),
            Expanded(
              child: RefreshIndicator(
                onRefresh: _refresh,
                child: NotificationListener<ScrollNotification>(
                  onNotification: (n) {
                    if (n.metrics.extentAfter < 300) _loadMore();
                    return false;
                  },
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 40),
                    children: [
                      for (final j in _items) ...[
                        JustificationTile(justification: j),
                        const SizedBox(height: 10),
                      ],
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.all(24),
                          child: Center(child: CircularProgressIndicator()),
                        ),
                      if (_error != null)
                        Padding(
                          padding: const EdgeInsets.all(24),
                          child: Column(
                            children: [
                              Text(_error!,
                                  style:
                                      AppTheme.body(color: AppColors.rejected)),
                              TextButton(
                                  onPressed: _loadMore,
                                  child: const Text('إعادة المحاولة')),
                            ],
                          ),
                        ),
                      if (!_loading && _error == null && _items.isEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 80),
                          child: Center(
                            child: Text('لم ترسل أي تبرير بعد.',
                                style: AppTheme.body(color: AppColors.text3)),
                          ),
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class JustificationTile extends StatelessWidget {
  const JustificationTile({super.key, required this.justification});
  final AttendanceJustification justification;

  static final _time = DateFormat('yyyy/MM/dd  HH:mm');

  @override
  Widget build(BuildContext context) {
    final j = justification;
    final (fg, bg) = switch (j.status) {
      JustificationStatus.approved => (
          AppColors.approvedText,
          AppColors.approvedBg
        ),
      JustificationStatus.rejected => (
          AppColors.rejectedText,
          AppColors.rejectedBg
        ),
      JustificationStatus.pending => (
          AppColors.pendingText,
          AppColors.pendingBg
        ),
    };
    return Container(
      key: Key('justification-${j.id}'),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                child: Text(
                  '${j.isCheckIn ? 'حضور' : 'انصراف'} · ${j.categoryLabel}',
                  style: AppTheme.title(),
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 3),
                decoration: BoxDecoration(
                    color: bg, borderRadius: BorderRadius.circular(2)),
                child: Text(j.statusLabel,
                    style: TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w800, color: fg)),
              ),
            ],
          ),
          if (j.attemptedAt != null) ...[
            const SizedBox(height: 4),
            Text(_time.format(j.attemptedAt!),
                style: AppTheme.body(color: AppColors.text2)),
          ],
          if (j.geoStatusLabel != null)
            Text(j.geoStatusLabel!,
                style: AppTheme.body(color: AppColors.text3)),
          const SizedBox(height: 8),
          Text(j.explanation, style: AppTheme.body()),
          if (j.hasAttachment) ...[
            const SizedBox(height: 6),
            Row(
              children: [
                const Icon(Icons.attach_file, size: 14, color: AppColors.text3),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(j.attachmentName ?? 'مرفق',
                      overflow: TextOverflow.ellipsis,
                      style: AppTheme.body(color: AppColors.text3)),
                ),
              ],
            ),
          ],
          if (j.reviewNote != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.bg,
                borderRadius: BorderRadius.circular(6),
              ),
              child: Text('ملاحظة الموارد البشرية: ${j.reviewNote}',
                  style: AppTheme.body(color: AppColors.text2)),
            ),
          ],
        ],
      ),
    );
  }
}
