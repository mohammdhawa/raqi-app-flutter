import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/sunaa_page.dart';
import '../../../../shared/widgets/sunaa_ui.dart';
import '../../data/my_team_repository.dart';
import '../../domain/my_team.dart';

/// «فريقي»: the reporting directory — everyone the signed-in manager
/// supervises, their whole unit and every unit below it. Direct reports come
/// first; the rest show whom they report to.
///
/// Not the attendance board: that is the الفريق tab.
class MyTeamScreen extends ConsumerWidget {
  const MyTeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(myTeamProvider);
    final unit = team.valueOrNull?.unitName;

    Widget centred(Widget child) => SizedBox(
          height: 320,
          child: Center(child: child),
        );

    return SunaaPushedPage(
      context: 'الحساب',
      title: 'فريقي',
      subtitle: unit,
      onRefresh: () => ref.refresh(myTeamProvider.future),
      children: [
        team.when(
          loading: () => centred(const CircularProgressIndicator()),
          error: (error, _) => centred(
            SunaaCentreState(
              compact: true,
              icon: Icons.cloud_off_outlined,
              tint: SunaaTint.rose,
              title: error is ApiFailure ? error.message : 'تعذّر تحميل الفريق.',
              action: SizedBox(
                width: 200,
                child: SunaaButton.outline(
                  label: 'إعادة المحاولة',
                  icon: Icons.refresh_rounded,
                  onPressed: () => ref.invalidate(myTeamProvider),
                ),
              ),
            ),
          ),
          data: (team) => team.members.isEmpty
              ? centred(
                  SunaaCentreState(
                    compact: true,
                    icon: Icons.groups_outlined,
                    tint: SunaaTint.sage,
                    title: team.unitName == null
                        ? 'لست المدير المعتمد لأي وحدة تنظيمية، فلا يتبعك أحد.'
                        : 'لا يوجد أحد ضمن نطاق إشرافك حالياً.',
                  ),
                )
              : _TeamDirectory(team: team),
        ),
      ],
    );
  }
}

/// «موظفان يتبعانك مباشرةً».
String directReportsLine(int n) => switch (n) {
      0 => 'لا أحد يتبعك مباشرةً',
      1 => 'موظف واحد يتبعك مباشرةً',
      2 => 'موظفان يتبعانك مباشرةً',
      >= 3 && <= 10 => '$n موظفين يتبعونك مباشرةً',
      _ => '$n موظفاً يتبعونك مباشرةً',
    };

/// «موظفان», «5 موظفين».
String employeesCount(int n) => switch (n) {
      1 => 'موظف واحد',
      2 => 'موظفان',
      >= 3 && <= 10 => '$n موظفين',
      _ => '$n موظفاً',
    };

class _TeamDirectory extends StatefulWidget {
  const _TeamDirectory({required this.team});

  final MyTeam team;

  @override
  State<_TeamDirectory> createState() => _TeamDirectoryState();
}

class _TeamDirectoryState extends State<_TeamDirectory> {
  String _query = '';
  bool _directOnly = false;

  @override
  Widget build(BuildContext context) {
    final team = widget.team;
    final q = _query.trim().toLowerCase();
    bool matches(MyTeamMember m) => q.isEmpty || m.searchText.contains(q);
    final direct = team.directReports.where(matches).toList();
    final indirect =
        _directOnly ? <MyTeamMember>[] : team.indirect.where(matches).toList();
    final scope = team.indirect.isEmpty
        ? team.unitName
        : '${team.unitName ?? ''} · ${employeesCount(team.members.length)} '
            'ضمن نطاق إشرافك';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SunaaHeroMini(
          eyebrow: 'نطاق الإشراف',
          title: directReportsLine(team.directReports.length),
          subtitle: scope,
          minHeight: 116,
          art: const _OrgGlyph(),
        ),
        const SizedBox(height: 12),
        SunaaSearchField(
          fieldKey: const Key('team-search'),
          hint: 'ابحث بالاسم أو البريد أو الوحدة',
          onChanged: (v) => setState(() => _query = v),
        ),
        SunaaChipWrap(
          children: [
            SunaaChip(
              key: const Key('team-filter-all'),
              label: 'الجميع',
              selected: !_directOnly,
              onTap: () => setState(() => _directOnly = false),
            ),
            SunaaChip(
              key: const Key('team-filter-direct'),
              label: 'المباشرون فقط',
              selected: _directOnly,
              onTap: () => setState(() => _directOnly = true),
            ),
          ],
        ),
        if (direct.isEmpty && indirect.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              'لا نتائج مطابقة.',
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 13, color: AppColors.text2),
            ),
          ),
        if (direct.isNotEmpty) ...[
          SunaaSubhead(
            'يتبعونك مباشرةً',
            top: 8,
            meta: employeesCount(direct.length),
          ),
          SunaaCardList(
            children: [for (final m in direct) _MemberRow(member: m)],
          ),
        ],
        if (indirect.isNotEmpty) ...[
          SunaaSubhead(
            'ضمن نطاق إشرافك',
            meta: employeesCount(indirect.length),
          ),
          SunaaCardList(
            children: [for (final m in indirect) _MemberRow(member: m)],
          ),
        ],
      ],
    );
  }
}

class _MemberRow extends StatelessWidget {
  const _MemberRow({required this.member});

  final MyTeamMember member;

  @override
  Widget build(BuildContext context) {
    final placement = member.placement;
    final reportsTo = member.isDirectReport ? null : member.directManagerName;
    final muted = TextStyle(fontSize: 12, height: 1.6, color: AppColors.text2);
    return SunaaRow(
      key: ValueKey('team-member-${member.id}'),
      leading: _InitialAvatar(name: member.name),
      title: member.name,
      subtitleWidget: placement.isEmpty && reportsTo == null
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (placement.isNotEmpty)
                  Text(
                    placement,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
                if (reportsTo != null)
                  Text(
                    'يتبع: $reportsTo',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: muted.copyWith(color: AppColors.text3),
                  ),
              ],
            ),
    );
  }
}

/// One initial on a tint, as the directory shows people.
class _InitialAvatar extends StatelessWidget {
  const _InitialAvatar({required this.name});

  final String name;

  @override
  Widget build(BuildContext context) {
    final tint = SunaaTintAvatar.tintFor(name);
    final trimmed = name.trim();
    final initial = trimmed.isEmpty ? '؟' : trimmed.characters.first;
    return Container(
      width: 37,
      height: 37,
      alignment: Alignment.center,
      decoration: BoxDecoration(color: tint.background, shape: BoxShape.circle),
      child: Text(
        initial,
        textScaler: TextScaler.noScaling,
        style: TextStyle(
          fontSize: 15,
          fontWeight: FontWeight.w700,
          color: tint.foreground,
          height: 1.1,
        ),
      ),
    );
  }
}

/// The small org-chart drawing on the hero: a gold head and two reports.
class _OrgGlyph extends StatelessWidget {
  const _OrgGlyph();

  @override
  Widget build(BuildContext context) => const ExcludeSemantics(
        child: SizedBox(
          width: 58,
          height: 58,
          child: Opacity(
            opacity: 0.6,
            child: CustomPaint(painter: _OrgPainter()),
          ),
        ),
      );
}

class _OrgPainter extends CustomPainter {
  const _OrgPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    final line = Paint()
      ..color = AppColors.pick(const Color(0xFFA1BCA2), const Color(0xFF4F6B57))
      ..strokeWidth = 1;
    final top = Offset(w * .5, h * .15);
    final left = Offset(w * .14, h * .83);
    final right = Offset(w * .86, h * .83);
    canvas
      ..drawLine(top, Offset(w * .5, h * .5), line)
      ..drawLine(Offset(w * .135, h * .5), Offset(w * .865, h * .5), line)
      ..drawLine(Offset(left.dx, h * .5), left, line)
      ..drawLine(Offset(right.dx, h * .5), right, line)
      ..drawCircle(top, 5.5, Paint()..color = const Color(0xFFE4CB95))
      ..drawCircle(left, 5.5, Paint()..color = AppColors.pick(const Color(0xFFCCDFC8), const Color(0xFF4F7A5C)))
      ..drawCircle(right, 5.5, Paint()..color = AppColors.pick(const Color(0xFFCCDFC8), const Color(0xFF4F7A5C)));
  }

  @override
  bool shouldRepaint(covariant CustomPainter oldDelegate) => false;
}
