import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/errors/api_failure.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../core/theme/app_theme.dart';
import '../../data/my_team_repository.dart';
import '../../domain/my_team.dart';

/// «فريقي»: everyone the signed-in manager supervises — their whole unit and
/// every unit below it. Direct reports come first; the rest show whom they
/// report to.
class MyTeamScreen extends ConsumerWidget {
  const MyTeamScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(myTeamProvider);
    final topPadding = MediaQuery.of(context).padding.top;

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: Column(
          children: [
            _Header(topPadding: topPadding, team: team.valueOrNull),
            Expanded(
              child: RefreshIndicator(
                color: AppColors.primary,
                onRefresh: () => ref.refresh(myTeamProvider.future),
                child: team.when(
                  loading: () => const Center(
                    child: CircularProgressIndicator(color: AppColors.primary),
                  ),
                  error: (error, _) => _Message(
                    icon: Icons.cloud_off_outlined,
                    text: error is ApiFailure
                        ? error.message
                        : 'تعذّر تحميل الفريق.',
                    action: TextButton(
                      onPressed: () => ref.invalidate(myTeamProvider),
                      child: const Text('إعادة المحاولة'),
                    ),
                  ),
                  data: (team) => team.members.isEmpty
                      ? _Message(
                          icon: Icons.groups_outlined,
                          text: team.unitName == null
                              ? 'لست المدير المعتمد لأي وحدة تنظيمية، فلا يتبعك أحد.'
                              : 'لا يوجد أحد ضمن نطاق إشرافك حالياً.',
                        )
                      : _TeamList(team: team),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Header extends StatelessWidget {
  const _Header({required this.topPadding, this.team});

  final double topPadding;
  final MyTeam? team;

  @override
  Widget build(BuildContext context) {
    final unit = team?.unitName;
    return Container(
      color: AppColors.primary,
      padding: EdgeInsets.fromLTRB(12, topPadding + 10, 12, 14),
      child: Row(
        children: [
          const SizedBox(width: 36),
          const Spacer(),
          Column(
            children: [
              const Text(
                'فريقي',
                style: TextStyle(
                  fontFamily: 'Cairo',
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: Colors.white,
                ),
              ),
              if (unit != null)
                Text(
                  unit,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textOnDark2,
                  ),
                ),
            ],
          ),
          const Spacer(),
          GestureDetector(
            onTap: () => context.pop(),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(10),
              ),
              child: const Icon(
                Icons.chevron_right,
                color: Colors.white,
                size: 24,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _TeamList extends StatefulWidget {
  const _TeamList({required this.team});

  final MyTeam team;

  @override
  State<_TeamList> createState() => _TeamListState();
}

class _TeamListState extends State<_TeamList> {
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

    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 32),
      children: [
        Text(
          '${team.members.length} ضمن نطاق إشرافك · ${team.directReports.length} يتبعونك مباشرة',
          style: AppTheme.captionS(color: AppColors.text2),
        ),
        const SizedBox(height: 10),
        TextField(
          key: const Key('team-search'),
          onChanged: (v) => setState(() => _query = v),
          decoration: InputDecoration(
            hintText: 'ابحث بالاسم أو البريد أو الوحدة…',
            prefixIcon: const Icon(Icons.search, size: 20),
            isDense: true,
            filled: true,
            fillColor: AppColors.surface,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppColors.rMd),
              borderSide: const BorderSide(color: AppColors.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(AppColors.rMd),
              borderSide: const BorderSide(color: AppColors.border),
            ),
          ),
        ),
        const SizedBox(height: 10),
        Wrap(
          spacing: 8,
          children: [
            ChoiceChip(
              key: const Key('team-filter-all'),
              label: const Text('الجميع'),
              selected: !_directOnly,
              onSelected: (_) => setState(() => _directOnly = false),
            ),
            ChoiceChip(
              key: const Key('team-filter-direct'),
              label: const Text('المباشرون فقط'),
              selected: _directOnly,
              onSelected: (_) => setState(() => _directOnly = true),
            ),
          ],
        ),
        if (direct.isEmpty && indirect.isEmpty)
          Padding(
            padding: const EdgeInsets.only(top: 24),
            child: Text(
              'لا نتائج مطابقة.',
              textAlign: TextAlign.center,
              style: AppTheme.body(color: AppColors.text2),
            ),
          ),
        if (direct.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text('يتبعونك مباشرة (${direct.length})', style: AppTheme.heading3()),
          const SizedBox(height: 8),
          for (final m in direct) _MemberTile(member: m),
        ],
        if (indirect.isNotEmpty) ...[
          const SizedBox(height: 14),
          Text(
            'ضمن نطاق إشرافك (${indirect.length})',
            style: AppTheme.heading3(),
          ),
          const SizedBox(height: 8),
          for (final m in indirect) _MemberTile(member: m),
        ],
      ],
    );
  }
}

class _MemberTile extends StatelessWidget {
  const _MemberTile({required this.member});

  final MyTeamMember member;

  @override
  Widget build(BuildContext context) {
    final subtitle = member.placement;
    final reportsTo = member.isDirectReport ? null : member.directManagerName;
    final initial = member.name.trim().isEmpty ? '؟' : member.name.trim()[0];
    return Container(
      key: ValueKey('team-member-${member.id}'),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppColors.rLg),
        border: Border.all(color: AppColors.border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 18,
            backgroundColor:
                member.isManager ? AppColors.accentSoft : AppColors.surface2,
            child: Text(
              initial,
              style: const TextStyle(
                fontWeight: FontWeight.w800,
                color: AppColors.primary,
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(member.name, style: AppTheme.title()),
                if (subtitle.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      subtitle,
                      style: AppTheme.captionS(color: AppColors.text2),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                if (reportsTo != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 2),
                    child: Text(
                      'يتبع: $reportsTo',
                      style: AppTheme.captionS(color: AppColors.text3),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Message extends StatelessWidget {
  const _Message({required this.icon, required this.text, this.action});

  final IconData icon;
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    // A ListView so pull-to-refresh still works on an empty or failed list.
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.fromLTRB(32, 80, 32, 32),
      children: [
        Icon(icon, size: 44, color: AppColors.text3),
        const SizedBox(height: 12),
        Text(
          text,
          textAlign: TextAlign.center,
          style: AppTheme.body(color: AppColors.text2),
        ),
        if (action != null) Center(child: action),
      ],
    );
  }
}
