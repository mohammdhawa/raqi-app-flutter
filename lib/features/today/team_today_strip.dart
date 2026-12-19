import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/sunaa_ui.dart';
import '../requests/presentation/decision_rows.dart' show SunaaNote;
import '../team/data/team_repository.dart';
import '../team/domain/team_day.dart';
import '../team/presentation/team_screen.dart';

/// Today's date as the Team board keys it, so the strip and the board share
/// one request.
DateTime teamToday() {
  final now = DateTime.now();
  return DateTime(now.year, now.month, now.day);
}

/// «فريقي اليوم»: the team's day in four numbers — present, absent, on leave,
/// needing a second look — each opening that list on the Team tab. Shown
/// only to users who may see team attendance (the caller decides).
class TeamTodayStrip extends ConsumerWidget {
  const TeamTodayStrip({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(teamDayProvider(teamToday()));
    final day = async.valueOrNull;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaSectionHeader(
          title: 'فريقي اليوم',
          linkLabel: 'الفريق',
          linkKey: const Key('today-team-open'),
          onLink: () => context.go('/team'),
        ),
        if (day == null && async.hasError)
          SunaaNote(
            icon: Icons.cloud_off_outlined,
            text: 'تعذّر تحميل حضور الفريق.',
            actionLabel: 'إعادة المحاولة',
            onAction: () => ref.invalidate(teamDayProvider(teamToday())),
          )
        else
          _Counts(day: day),
        if (day != null && !day.workingDay)
          Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Text(
              'يوم عطلة — لا يُتوقع حضور أحد، فلا يُحسب أحد غائباً.',
              style: TextStyle(fontSize: 11, color: AppColors.text2),
            ),
          ),
      ],
    );
  }
}

class _Counts extends StatelessWidget {
  const _Counts({required this.day});

  /// Null while loading: the numbers show as dashes.
  final TeamDay? day;

  @override
  Widget build(BuildContext context) {
    final d = day;
    final cells = [
      (TeamView.present, 'حاضرون', d?.present.length, AppColors.approved),
      (TeamView.absent, 'غائبون', d?.absentTotal, AppColors.rejected),
      (TeamView.away, 'في إجازة', d?.away.length, AppColors.accentText),
      (TeamView.flagged, 'تنبيه', d?.flagged.length, AppColors.pending),
    ];
    return SunaaCard(
      key: const Key('today-team-strip'),
      padding: EdgeInsets.zero,
      child: IntrinsicHeight(
        child: Row(
          children: [
            for (var i = 0; i < cells.length; i++) ...[
              if (i > 0)
                VerticalDivider(
                    width: 1, thickness: 1, color: AppColors.border),
              Expanded(
                child: _Cell(
                  view: cells[i].$1,
                  label: cells[i].$2,
                  count: cells[i].$3,
                  tint: cells[i].$4,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({
    required this.view,
    required this.label,
    required this.count,
    required this.tint,
  });

  final TeamView view;
  final String label;
  final int? count;
  final Color tint;

  @override
  Widget build(BuildContext context) {
    final n = count;
    // Zero is good news for three of the four and plain for «حاضرون»: only
    // a number worth acting on keeps its colour.
    final color = n == null || n == 0 ? AppColors.text3 : tint;
    return Semantics(
      button: true,
      label: n == null ? label : '$label: $n',
      excludeSemantics: true,
      child: InkWell(
        key: Key('today-team-${view.name}'),
        onTap: () => context.go(TeamFocus.location(view)),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 6),
          child: Column(
            children: [
              Text(
                n?.toString() ?? '—',
                textDirection: TextDirection.ltr,
                style: AppTheme.latin(
                  size: 20,
                  weight: FontWeight.w600,
                  color: color,
                  height: 1.15,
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
                    color: AppColors.text2,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
