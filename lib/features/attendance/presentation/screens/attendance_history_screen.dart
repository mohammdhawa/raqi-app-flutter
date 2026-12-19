import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../../core/theme/app_colors.dart';
import '../../../../core/errors/api_failure.dart';
import '../../../../shared/widgets/state_views.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_tab_brand_bar.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../../requests/presentation/decision_rows.dart' show arabicDayLine, arabicShortDate;
import '../../domain/attendance_record.dart';
import '../providers/attendance_history_controller.dart';

/// Full attendance history: paginated `/attendance/my-records`, grouped by
/// day (اليوم / أمس / date) with a date-range filter and a refused-only
/// filter — mirrors the notifications screen's grouped-list layout and
/// AppBar pattern.
///
/// Open to every employee: `my-records` is auth-only, and an employee whose
/// attendance HR refused has to be able to look up what was refused and why.
class AttendanceHistoryScreen extends ConsumerStatefulWidget {
  const AttendanceHistoryScreen({
    super.key,
    this.initialDate,
    this.asTab = false,
  });

  /// Shown as the employee's «سجلّي» tab: a tab root, so no back action,
  /// and bottom padding that clears the floating navbar.
  final bool asTab;

  /// Opens the listing narrowed to this single day — used when an
  /// `attendance_rejected` notification is about an earlier date.
  final DateTime? initialDate;

  @override
  ConsumerState<AttendanceHistoryScreen> createState() =>
      _AttendanceHistoryScreenState();
}

class _AttendanceHistoryScreenState
    extends ConsumerState<AttendanceHistoryScreen> {
  final _scrollController = ScrollController();

  /// The listing is keyed by the day the screen was opened on, so a
  /// notification tap gets its own (pre-filtered) controller.
  AutoDisposeStateNotifierProvider<AttendanceHistoryController,
          AttendanceHistoryState>
      get _provider => attendanceHistoryProvider(widget.initialDate);

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
  }

  @override
  void dispose() {
    _scrollController
      ..removeListener(_onScroll)
      ..dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      ref.read(_provider.notifier).loadMore();
    }
  }

  Future<void> _pickDateRange() async {
    final current = ref.read(_provider);
    final now = DateTime.now();
    final initial = (current.from != null && current.to != null)
        ? DateTimeRange(start: current.from!, end: current.to!)
        : null;

    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(now.year - 3),
      lastDate: now,
      initialDateRange: initial,
      locale: const Locale('ar'),
      builder: (ctx, child) =>
          Directionality(textDirection: TextDirection.rtl, child: child!),
    );
    if (picked == null || !mounted) return;
    await ref
        .read(_provider.notifier)
        .applyDateRange(from: picked.start, to: picked.end);
  }

  Future<void> _lastSevenDays() async {
    final state = ref.read(_provider);
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final from = today.subtract(const Duration(days: 6));
    final on = state.from == from && state.to == today;
    await ref
        .read(_provider.notifier)
        .applyDateRange(from: on ? null : from, to: on ? null : today);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(_provider);

    final header = widget.asTab ? const SunaaTabBrandBar() : null;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              if (header != null)
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 19),
                  child: header,
                )
              else
                const SunaaSubnav(context: 'الحضور'),
              Expanded(child: _buildBody(state)),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _topSlivers(AttendanceHistoryState state) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final week = state.from == today.subtract(const Duration(days: 6)) &&
        state.to == today;
    final range = state.hasDateFilter
        ? '${arabicShortDate(state.from!)} — ${arabicShortDate(state.to!)} ${state.to!.year}'
        : 'كل التواريخ';
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(19, 6, 19, 0),
        sliver: SliverToBoxAdapter(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              SunaaPageIntro(
                title: widget.asTab ? 'سجلّي' : 'سجل الحضور والانصراف',
                subtitle: widget.asTab
                    ? 'أوقات الحضور والانصراف'
                    : 'تسجيلاتك حسب اليوم والموقع',
              ),
              const SizedBox(height: 14),
              SunaaChipWrap(
                children: [
                  SunaaChip(
                    key: const Key('history-filter-week'),
                    label: 'آخر 7 أيام',
                    selected: week,
                    onTap: _lastSevenDays,
                  ),
                  SunaaChip(
                    key: const Key('history-filter-rejected'),
                    label: 'المرفوضة فقط',
                    selected: state.rejectedOnly,
                    onTap: () =>
                        ref.read(_provider.notifier).toggleRejectedOnly(),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              _RangeControl(
                text: range,
                active: state.hasDateFilter,
                onTap: _pickDateRange,
                onClear: () => ref.read(_provider.notifier).applyDateRange(),
              ),
            ],
          ),
        ),
      ),
    ];
  }

  Widget _buildBody(AttendanceHistoryState state) {
    if (state.isRefreshing && state.records.isEmpty) {
      return const AlraqiLoading();
    }

    final bottom = 16 + MediaQuery.paddingOf(context).bottom;

    Widget centre(Widget child) => CustomScrollView(
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            ..._topSlivers(state),
            SliverPadding(
              padding: const EdgeInsets.fromLTRB(19, 36, 19, 0),
              sliver: SliverToBoxAdapter(child: child),
            ),
            SliverToBoxAdapter(child: SizedBox(height: bottom)),
          ],
        );

    if (state.error != null && state.records.isEmpty) {
      if (state.error!.code == ApiErrorCode.forbidden) {
        return centre(const SunaaCentreState(
          icon: Icons.lock_outline,
          title: 'غير مصرح',
          message: 'ليس لديك صلاحية لعرض سجلات الحضور.',
          compact: true,
        ));
      }
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.read(_provider.notifier).refresh(),
        child: centre(SunaaCentreState(
          icon: Icons.cloud_off_outlined,
          title: 'تعذّر التحميل',
          message: arabicMessageFor(state.error!.code,
              fallback: state.error!.message),
          tint: SunaaTint.rose,
          compact: true,
          action: SunaaButton.outline(
            label: 'إعادة المحاولة',
            icon: Icons.refresh,
            onPressed: () => ref.read(_provider.notifier).refresh(),
          ),
        )),
      );
    }

    if (state.isEmpty) {
      return RefreshIndicator(
        color: AppColors.primary,
        onRefresh: () => ref.read(_provider.notifier).refresh(),
        child: centre(SunaaCentreState(
          icon: Icons.event_busy_outlined,
          title: state.rejectedOnly
              ? 'لا توجد تسجيلات مرفوضة'
              : state.hasDateFilter
                  ? 'لا توجد سجلات ضمن هذا النطاق'
                  : 'لا توجد سجلات حتى الآن',
          message: state.hasFilter
              ? 'جرّب تغيير عوامل التصفية المحددة.'
              : 'ستظهر هنا سجلات الحضور والانصراف بعد أول تسجيل.',
          tint: SunaaTint.sage,
          compact: true,
          action: state.hasFilter
              ? SunaaButton.outline(
                  label: 'إزالة عوامل التصفية',
                  onPressed: () =>
                      ref.read(_provider.notifier).clearFilter(),
                )
              : null,
        )),
      );
    }

    final grouped = _groupByDate(state.records);

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.read(_provider.notifier).refresh(),
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          ..._topSlivers(state),
          for (final entry in grouped.entries)
            SliverPadding(
              padding: const EdgeInsets.symmetric(horizontal: 19),
              sliver: SliverToBoxAdapter(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SunaaSubhead(entry.key, top: 20),
                    SunaaCardList(
                      children: [
                        for (final r in entry.value)
                          _HistoryRecordTile(record: r),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          if (state.isLoadingMore)
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: CircularProgressIndicator(
                      strokeWidth: 2.5,
                      color: AppColors.primary,
                    ),
                  ),
                ),
              ),
            ),
          // Clears the floating navbar when shown as a tab (its height is
          // the shell body's bottom padding); a plain margin otherwise.
          SliverToBoxAdapter(child: SizedBox(height: bottom)),
        ],
      ),
    );
  }

  /// Groups records into labelled buckets: اليوم / أمس / date string —
  /// mirrors `_groupByDate` in notifications_screen.dart.
  Map<String, List<AttendanceRecord>> _groupByDate(
    List<AttendanceRecord> items,
  ) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(const Duration(days: 1));

    final Map<String, List<AttendanceRecord>> groups = {};
    for (final r in items) {
      final date = DateTime(
        r.recordedAt.year,
        r.recordedAt.month,
        r.recordedAt.day,
      );
      String label;
      if (date == today) {
        label = 'اليوم';
      } else if (date == yesterday) {
        label = 'أمس';
      } else {
        label = arabicDayLine(date);
      }
      groups.putIfAbsent(label, () => []).add(r);
    }
    return groups;
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  FILTER CONTROLS
// ═══════════════════════════════════════════════════════════════════════

/// «نطاق التاريخ · 13 — 17 ديسمبر 2026», opening the range picker.
class _RangeControl extends StatelessWidget {
  const _RangeControl({
    required this.text,
    required this.active,
    required this.onTap,
    required this.onClear,
  });

  final String text;
  final bool active;
  final VoidCallback onTap;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: const Key('history-date-range'),
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: AppColors.border),
      ),
      child: InkWell(
        customBorder:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsetsDirectional.fromSTEB(14, 4, 6, 4),
          child: Row(
            children: [
              Text(
                'نطاق التاريخ',
                style: TextStyle(fontSize: 12.5, color: AppColors.text2),
              ),
              const Spacer(),
              Flexible(
                flex: 3,
                child: Text(
                  text,
                  textAlign: TextAlign.end,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
              if (active)
                IconButton(
                  tooltip: 'إزالة النطاق',
                  onPressed: onClear,
                  visualDensity: VisualDensity.compact,
                  icon: Icon(Icons.close_rounded,
                      size: 18, color: AppColors.text2),
                )
              else
                Padding(
                  padding: const EdgeInsets.all(10),
                  child: Icon(Icons.date_range_outlined,
                      size: 20, color: AppColors.text2),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

// ═══════════════════════════════════════════════════════════════════════
//  RECORD TILE
// ═══════════════════════════════════════════════════════════════════════

class _HistoryRecordTile extends StatelessWidget {
  const _HistoryRecordTile({required this.record});

  final AttendanceRecord record;

  @override
  Widget build(BuildContext context) {
    final isCheckIn = record.type == AttendanceType.checkIn;
    final selfieUrl = record.selfieUrl;
    final workHours = record.workHours;
    // A refusal outranks every other tint — the day did not count, whatever
    // else is true of the row.
    final (IconData icon, SunaaTint tint) = record.isRejected
        ? (Icons.location_off_outlined, SunaaTint.rose)
        : record.isMissingCheckout
            ? (Icons.timelapse_rounded, SunaaTint.wheat)
            : isCheckIn
                ? (Icons.login_rounded, SunaaTint.sage)
                : (Icons.logout_rounded, SunaaTint.sky);

    final lines = <String>[
      if (record.isRejected) record.rejectionReasonLabel,
      // HR's note, when they left one — often the only thing that tells the
      // employee what to do differently next time.
      if (record.isRejected && (record.rejectionNote?.isNotEmpty ?? false))
        'ملاحظة: ${record.rejectionNote}',
      if (!record.isRejected && record.isMissingCheckout) 'بدون انصراف',
      // Worked hours are carried on the checkout row — a refused one
      // contributed none.
      if (!isCheckIn && workHours != null && !record.isRejected)
        'ساعات العمل: ${formatWorkHours(workHours)}',
    ];

    return SunaaRow(
      key: ValueKey('history-record-${record.id}'),
      title: record.isRejected
          ? '${record.type.arabicLabel} · غير مقبول'
          : 'تسجيل ${record.type.arabicLabel}',
      subtitle: lines.isEmpty ? null : lines.join(' · '),
      leading: selfieUrl != null
          ? ClipRRect(
              borderRadius: BorderRadius.circular(12),
              child: SizedBox(
                width: 37,
                height: 37,
                child: CachedNetworkImage(
                  imageUrl: selfieUrl,
                  fit: BoxFit.cover,
                  placeholder: (_, __) => SunaaRowIcon(icon, tint: tint),
                  errorWidget: (_, __, ___) => SunaaRowIcon(icon, tint: tint),
                ),
              ),
            )
          : SunaaRowIcon(icon, tint: tint),
      trailing: Text(
        DateFormat('HH:mm', 'en').format(record.recordedAt),
        textDirection: TextDirection.ltr,
        style: TextStyle(
          fontFamily: 'Inter',
          fontSize: 15,
          color: record.isRejected ? AppColors.text3 : AppColors.text,
          decoration: record.isRejected ? TextDecoration.lineThrough : null,
        ),
      ),
    );
  }
}
