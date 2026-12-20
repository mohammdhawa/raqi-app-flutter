import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/sunaa_tab_brand_bar.dart';
import '../../../shared/widgets/sunaa_ui.dart';
import '../../../shared/widgets/state_views.dart';
import '../../auth/presentation/providers/auth_controller.dart';
import '../data/team_repository.dart';
import '../domain/team_day.dart';
import 'return_to_work_sheet.dart';

/// The day's attendance board for managers and HR: who is in, who is absent,
/// who is on leave, and what needs a second look. Scoped by the server — a
/// manager sees their department, HR and admins everyone.
/// Which list of the board to open on: the four counts, in their order.
enum TeamView { present, absent, away, flagged }

/// A request to show [view] for today, from a link elsewhere (the «فريقي
/// اليوم» strip). [token] differs on every tap, so asking for the same list
/// twice still brings the board back to today.
class TeamFocus {
  const TeamFocus(this.view, this.token);

  final TeamView view;
  final String token;

  /// The `/team?show=…&at=…` link for [view].
  static String location(TeamView view) =>
      '/team?show=${view.name}&at=${DateTime.now().microsecondsSinceEpoch}';

  /// Reads the link's query; null when it names no list.
  static TeamFocus? fromQuery(Map<String, String> query) {
    final name = query['show'];
    for (final v in TeamView.values) {
      if (v.name == name) return TeamFocus(v, query['at'] ?? '');
    }
    return null;
  }

  @override
  bool operator ==(Object other) =>
      other is TeamFocus && other.view == view && other.token == token;

  @override
  int get hashCode => Object.hash(view, token);
}

class TeamScreen extends ConsumerStatefulWidget {
  const TeamScreen({super.key, this.initialDate, this.focus});

  /// Defaults to today. Never later than today.
  final DateTime? initialDate;

  /// Opens today's board on one list; see [TeamFocus].
  final TeamFocus? focus;

  @override
  ConsumerState<TeamScreen> createState() => _TeamScreenState();
}

class _TeamScreenState extends ConsumerState<TeamScreen>
    with SingleTickerProviderStateMixin {
  late DateTime _date;
  late final TabController _tabs;
  final _search = TextEditingController();
  String _query = '';

  static DateTime _dayOf(DateTime d) => DateTime(d.year, d.month, d.day);
  DateTime get _today => _dayOf(DateTime.now());
  bool get _isToday => _date == _today;

  @override
  void initState() {
    super.initState();
    final initial = _dayOf(widget.initialDate ?? DateTime.now());
    _date = initial.isAfter(_today) ? _today : initial;
    _tabs = TabController(
      length: TeamView.values.length,
      vsync: this,
      initialIndex: widget.focus?.view.index ?? 0,
    )..addListener(() {
        if (mounted) setState(() {});
      });
  }

  @override
  void didUpdateWidget(TeamScreen old) {
    super.didUpdateWidget(old);
    final focus = widget.focus;
    // The tab keeps its state between visits; a fresh link moves it back to
    // today and onto the list that was tapped.
    if (focus != null && focus != old.focus) {
      setState(() => _date = _today);
      _tabs.animateTo(focus.view.index);
    }
  }

  @override
  void dispose() {
    _tabs.dispose();
    _search.dispose();
    super.dispose();
  }

  void _setDate(DateTime d) {
    final day = _dayOf(d);
    if (day.isAfter(_today)) return;
    setState(() => _date = day);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(_today.year - 2),
      lastDate: _today,
      builder: (context, child) => Directionality(
        textDirection: TextDirection.rtl,
        child: child!,
      ),
    );
    if (picked != null) _setDate(picked);
  }

  bool _matches(String name, String? department, String? section) {
    if (_query.isEmpty) return true;
    final q = _query.toLowerCase();
    return name.toLowerCase().contains(q) ||
        (department?.toLowerCase().contains(q) ?? false) ||
        (section?.toLowerCase().contains(q) ?? false);
  }

  Future<void> _returnToWork(TeamLeaveRow row) async {
    final result = await showReturnToWorkSheet(
      context,
      row: row,
      // The board's day, which the leave covers by definition. Never future.
      suggestedDate: _date,
    );
    if (result == null || !mounted) return;

    final days = result.daysReturned;
    final back = days > 0 ? ' وأُعيد ${arabicDays(days)} إلى رصيده' : '';
    final message = result.cancelled
        ? 'أُلغيت إجازة ${row.name} لعودته في يومها الأول$back.'
        : 'أُنهيت إجازة ${row.name}$back.';
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
    ref.invalidate(teamDayProvider(_date));
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(teamDayProvider(_date));
    final canReturn = ref.watch(
      currentUserProvider.select((u) => u?.canRecordReturnToWork ?? false),
    );
    final day = async.valueOrNull;
    final user = ref.watch(currentUserProvider);
    final unit = user?.managedUnitName ?? user?.departmentName;
    final headcount = day == null
        ? null
        : day.present.length + day.absentTotal + day.away.length;
    final subtitle = [
      if (unit != null && unit.isNotEmpty) unit,
      if (headcount != null) '$headcount في سجل اليوم',
    ].join(' · ');

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              const Padding(
                padding: EdgeInsets.symmetric(horizontal: 19),
                child: SunaaTabBrandBar(),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(19, 0, 19, 10),
                child: SunaaPageTitle(
                  title: 'الفريق',
                  subtitle: subtitle.isEmpty ? null : subtitle,
                  trailing: IconButton.outlined(
                    tooltip: 'اختيار التاريخ',
                    style: IconButton.styleFrom(
                      backgroundColor: AppColors.surface,
                      side: BorderSide(color: AppColors.border),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    icon: Icon(Icons.calendar_month_outlined,
                        color: AppColors.text, size: 20),
                    onPressed: _pickDate,
                  ),
                ),
              ),
              _DateBar(
                date: _date,
                isToday: _isToday,
                onPrevious: () =>
                    _setDate(_date.subtract(const Duration(days: 1))),
                onNext: _isToday
                    ? null
                    : () => _setDate(_date.add(const Duration(days: 1))),
                onPick: _pickDate,
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(19, 10, 19, 0),
                child: TextField(
                  controller: _search,
                  onChanged: (v) => setState(() => _query = v.trim()),
                  decoration: InputDecoration(
                    hintText: 'ابحث بالاسم أو القسم',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'مسح',
                            icon: const Icon(Icons.close),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                    isDense: true,
                    filled: true,
                    fillColor: AppColors.surface,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: AppColors.border),
                    ),
                  ),
                ),
              ),
              if (day != null && !day.workingDay)
                const _Notice(
                  icon: Icons.weekend_outlined,
                  text: 'يوم عطلة — لا يُتوقع حضور أحد، فلا يُحسب أحد غائباً.',
                ),
              // The day's counts double as the list selector.
              Padding(
                padding: const EdgeInsets.fromLTRB(19, 12, 19, 4),
                child: Row(
                  children: [
                    for (final (i, label, count) in [
                      (0, 'حاضرون', day?.present.length),
                      (1, 'غائبون', day?.absentTotal),
                      (2, 'في إجازة', day?.away.length),
                      (3, 'تنبيه', day?.flagged.length),
                    ]) ...[
                      if (i > 0) const SizedBox(width: 7),
                      Expanded(
                        child: _StatTile(
                          key: Key('team-stat-$i'),
                          label: label,
                          count: count,
                          selected: _tabs.index == i,
                          onTap: () => _tabs.animateTo(i),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
              Expanded(
                child: async.when(
                  skipLoadingOnRefresh: true,
                  loading: () => const AlraqiLoading(),
                  error: (e, _) => ErrorStateView(
                    failure: e is ApiFailure
                        ? e
                        : ApiFailure(
                            code: ApiErrorCode.unknown,
                            message: arabicMessageFor(ApiErrorCode.unknown),
                          ),
                    onRetry: () => ref.invalidate(teamDayProvider(_date)),
                  ),
                  data: (day) => TabBarView(
                    controller: _tabs,
                    children: [
                      _list(
                        day.present
                            .where((r) =>
                                _matches(r.name, r.department, r.section))
                            .map((r) => _PresentTile(row: r))
                            .toList(),
                        empty: 'لم يسجّل أحد حضوره بعد.',
                      ),
                      _list(
                        day.absent
                            .where((m) =>
                                _matches(m.name, m.department, m.section))
                            .map((m) => _AbsentTile(member: m))
                            .toList(),
                        empty: day.workingDay
                            ? 'لا يوجد غياب.'
                            : 'لا غياب في يوم العطلة.',
                        footer: day.absentTotal > day.absent.length
                            ? 'يظهر ${day.absent.length} من ${day.absentTotal}. '
                                'استخدم لوحة التحكم للقائمة الكاملة.'
                            : null,
                      ),
                      _list(
                        day.away
                            .where((r) =>
                                _matches(r.name, r.department, r.section))
                            .map((r) => _AwayTile(
                                  row: r,
                                  // Not on someone seen only through a
                                  // unit granted for tracking: the server
                                  // would refuse it.
                                  onReturnToWork:
                                      canReturn && !r.isExcuse && r.canManage
                                          ? () => _returnToWork(r)
                                          : null,
                                ))
                            .toList(),
                        empty: 'لا أحد في إجازة.',
                      ),
                      _list(
                        day.flagged
                            .where((r) =>
                                _matches(r.name, r.department, r.section))
                            .map((r) => _FlaggedTile(row: r))
                            .toList(),
                        empty: 'لا شيء يحتاج إلى مراجعة.',
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _list(List<Widget> tiles, {required String empty, String? footer}) {
    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: () => ref.refresh(teamDayProvider(_date).future),
      child: tiles.isEmpty
          ? ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Padding(
                  padding: const EdgeInsets.only(top: 80),
                  child: Text(
                    _query.isEmpty ? empty : 'لا نتائج لـ «$_query».',
                    textAlign: TextAlign.center,
                    style: TextStyle(color: AppColors.text3),
                  ),
                ),
              ],
            )
          : ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              // Clears the floating navbar (the shell's bottom padding).
              padding: EdgeInsets.fromLTRB(
                19,
                12,
                19,
                24 + MediaQuery.paddingOf(context).bottom,
              ),
              children: [
                ...tiles,
                if (footer != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(
                      footer,
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.text3,
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}

// ── Date bar ────────────────────────────────────────────────────────────────

const _weekdays = [
  'الاثنين',
  'الثلاثاء',
  'الأربعاء',
  'الخميس',
  'الجمعة',
  'السبت',
  'الأحد',
];

/// "اليوم · الخميس 2026/11/12"
@visibleForTesting
String teamDateLabel(DateTime date, {DateTime? now}) {
  final today = DateTime((now ?? DateTime.now()).year,
      (now ?? DateTime.now()).month, (now ?? DateTime.now()).day);
  final day = DateTime(date.year, date.month, date.day);
  final weekday = _weekdays[day.weekday - 1];
  final formatted = DateFormat('yyyy/MM/dd').format(day);
  final diff = today.difference(day).inDays;
  final prefix = diff == 0
      ? 'اليوم · '
      : diff == 1
          ? 'أمس · '
          : '';
  return '$prefix$weekday $formatted';
}

class _DateBar extends StatelessWidget {
  const _DateBar({
    required this.date,
    required this.isToday,
    required this.onPrevious,
    required this.onNext,
    required this.onPick,
  });

  final DateTime date;
  final bool isToday;
  final VoidCallback onPrevious;
  final VoidCallback? onNext;
  final VoidCallback onPick;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.symmetric(horizontal: 19),
      padding: const EdgeInsets.symmetric(horizontal: 2),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(13),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          // RTL: the start (right) side goes back in time.
          IconButton(
            tooltip: 'اليوم السابق',
            icon: const Icon(Icons.chevron_right),
            onPressed: onPrevious,
          ),
          Expanded(
            child: InkWell(
              onTap: onPick,
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Text(
                  teamDateLabel(date),
                  key: const Key('team-date-label'),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: AppColors.text,
                  ),
                ),
              ),
            ),
          ),
          IconButton(
            tooltip: 'اليوم التالي',
            icon: const Icon(Icons.chevron_left),
            onPressed: onNext,
          ),
        ],
      ),
    );
  }
}

/// One of the day's counts; the selected one is the forest tile.
class _StatTile extends StatelessWidget {
  const _StatTile({
    required this.label,
    required this.count,
    required this.selected,
    required this.onTap,
    super.key,
  });

  final String label;
  final int? count;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final fg = selected ? AppColors.onPrimary : AppColors.text;
    return Semantics(
      button: true,
      selected: selected,
      label: count == null ? label : '$label ($count)',
      excludeSemantics: true,
      child: Material(
        color: selected ? AppColors.primary : AppColors.surface,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side:
              selected ? BorderSide.none : BorderSide(color: AppColors.border),
        ),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(8, 9, 8, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  count?.toString() ?? '—',
                  textDirection: TextDirection.ltr,
                  style: AppTheme.latin(
                    size: 22,
                    weight: FontWeight.w600,
                    color: selected ? AppColors.accentOnDark : fg,
                    height: 1.1,
                  ),
                ),
                const SizedBox(height: 2),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    style: TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w600,
                      color: selected ? AppColors.heroText2 : AppColors.text2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Notice extends StatelessWidget {
  const _Notice({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      margin: const EdgeInsets.fromLTRB(16, 10, 16, 0),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.accentSoft,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Row(
        children: [
          Icon(icon, size: 18, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              text,
              style: TextStyle(fontSize: 13, color: AppColors.text),
            ),
          ),
        ],
      ),
    );
  }
}

// ── Rows ────────────────────────────────────────────────────────────────────

/// 8.5 → "8 س 30 د", 8.0 → "8 س". The server's own label is English ("8h 30m").
@visibleForTesting
String formatWorkHours(double hours) {
  final totalMinutes = (hours * 60).round();
  final h = totalMinutes ~/ 60;
  final m = totalMinutes % 60;
  return m == 0 ? '$h س' : '$h س $m د';
}

String _where(String? department, String? section) => [department, section]
    .whereType<String>()
    .where((s) => s.isNotEmpty)
    .join(' · ');

String _time(DateTime? t) => t == null ? '—' : DateFormat('HH:mm').format(t);

String _date(DateTime? d) =>
    d == null ? '—' : DateFormat('yyyy/MM/dd').format(d);

class _Card extends StatelessWidget {
  const _Card({
    required this.title,
    required this.lines,
    this.trailing,
    this.badge,
    this.cardKey,
  });

  final String title;
  final List<String> lines;
  final Widget? trailing;
  final Widget? badge;
  final Key? cardKey;

  @override
  Widget build(BuildContext context) {
    return Container(
      key: cardKey,
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        title,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    if (badge != null) ...[const SizedBox(width: 6), badge!],
                  ],
                ),
                for (final line in lines.where((l) => l.isNotEmpty))
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      line,
                      style: TextStyle(
                        fontSize: 12,
                        color: AppColors.text3,
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (trailing != null) ...[const SizedBox(width: 8), trailing!],
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge(this.text, {required this.color, required this.background});

  final String text;
  final Color color;
  final Color background;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 1),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 11,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _PresentTile extends StatelessWidget {
  const _PresentTile({required this.row});

  final TeamAttendanceRow row;

  @override
  Widget build(BuildContext context) {
    final times = row.stillAtWork
        ? 'دخول ${_time(row.checkIn)} · ما زال في العمل'
        : 'دخول ${_time(row.checkIn)} · خروج ${_time(row.checkOut)}'
            '${row.workHours == null ? '' : ' · ${formatWorkHours(row.workHours!)}'}';
    return _Card(
      title: row.name,
      lines: [_where(row.department, row.section), times],
      badge: row.stillAtWork
          ? _Badge(
              'في العمل',
              color: AppColors.approved,
              background: AppColors.approvedBg,
            )
          : null,
    );
  }
}

class _AbsentTile extends StatelessWidget {
  const _AbsentTile({required this.member});

  final TeamMember member;

  @override
  Widget build(BuildContext context) {
    return _Card(
      title: member.name,
      lines: [_where(member.department, member.section)],
      badge: _Badge(
        'غائب',
        color: AppColors.rejected,
        background: AppColors.rejectedBg,
      ),
    );
  }
}

class _AwayTile extends StatelessWidget {
  const _AwayTile({required this.row, required this.onReturnToWork});

  final TeamLeaveRow row;
  final VoidCallback? onReturnToWork;

  @override
  Widget build(BuildContext context) {
    return _Card(
      cardKey: Key('away-${row.leaveRequestId}'),
      title: row.name,
      lines: [
        _where(row.department, row.section),
        '${row.leaveTypeName ?? 'إجازة'} · من ${_date(row.startDate)} إلى ${_date(row.endDate)}',
      ],
      badge: row.isExcuse
          ? _Badge(
              'عذر',
              color: AppColors.pending,
              background: AppColors.pendingBg,
            )
          : null,
      trailing: onReturnToWork == null
          ? null
          : OutlinedButton(
              onPressed: onReturnToWork,
              style: OutlinedButton.styleFrom(
                foregroundColor: AppColors.primary,
                side: BorderSide(color: AppColors.primary),
                padding: const EdgeInsets.symmetric(horizontal: 10),
                visualDensity: VisualDensity.compact,
                // The app theme makes buttons full-width, which a button
                // beside text in a row cannot be.
                minimumSize: const Size(0, 36),
              ),
              child: const Text('عاد للعمل'),
            ),
    );
  }
}

class _FlaggedTile extends StatelessWidget {
  const _FlaggedTile({required this.row});

  final TeamAttendanceRow row;

  @override
  Widget build(BuildContext context) {
    final rejected = row.status == 'rejected';
    return _Card(
      title: row.name,
      lines: [
        _where(row.department, row.section),
        rejected
            ? 'رُفض تسجيله${row.rejectionReason == null ? '' : ': ${row.rejectionReason}'}'
            : 'دخل ${_time(row.checkIn)} ولم يسجّل الانصراف',
      ],
      badge: rejected
          ? _Badge(
              'مرفوض',
              color: AppColors.rejected,
              background: AppColors.rejectedBg,
            )
          : _Badge(
              'بلا انصراف',
              color: AppColors.pending,
              background: AppColors.pendingBg,
            ),
    );
  }
}
