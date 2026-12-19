import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_info_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../core/theme/theme_preference.dart';
import '../../shared/widgets/sunaa_page.dart';
import '../../shared/widgets/sunaa_tab_brand_bar.dart';
import '../../shared/widgets/sunaa_ui.dart';
import '../auth/domain/user.dart';
import '../auth/presentation/providers/auth_controller.dart';
import '../auth/presentation/widgets/direct_manager_card.dart';
import '../auth/presentation/widgets/session_staleness_notice.dart';

String roleLabel(String? role) => switch (role) {
      'admin' => 'مدير النظام',
      'chief' => 'الرئيس',
      'manager' => 'مدير',
      'employee' => 'موظف',
      _ => 'صلاحيات محدودة',
    };

/// An account action on the أنا tab.
class MeEntry {
  const MeEntry(
    this.id,
    this.label,
    this.icon,
    this.route,
    this.tint, {
    this.subtitle,
    this.work = false,
  });

  final String id;
  final String label;
  final IconData icon;
  final String route;
  final SunaaTint tint;
  final String? subtitle;

  /// «العمل» group when true, «الحساب» otherwise.
  final bool work;
}

/// The rows of «أنا», by capability. Attendance opens the attendance screen
/// for users who record attendance (history and justifications hang off
/// it); everyone else gets their history directly.
List<MeEntry> meEntries(User? user) => [
      if (user?.attendanceCheck == true)
        const MeEntry('attendance', 'الحضور وسجل الدوام',
            Icons.schedule_rounded, '/attendance', SunaaTint.sage,
            subtitle: 'تسجيلات الحضور والتبريرات', work: true)
      else
        const MeEntry('history', 'سجل الحضور', Icons.history_rounded,
            '/attendance/history', SunaaTint.sage,
            subtitle: 'تسجيلات الحضور والانصراف', work: true),
      const MeEntry('leave', 'الإجازات والرصيد', Icons.calendar_month_outlined,
          '/attendance/leave', SunaaTint.wheat,
          subtitle: 'الطلبات وموافقات الإجازات', work: true),
      if (user?.isDesignatedUnitManager == true)
        const MeEntry('my-team', 'فريقي', Icons.groups_2_outlined, '/my-team',
            SunaaTint.sky,
            subtitle: 'الهيكل الإشرافي', work: true),
      if (user?.canUseDocumentWorkflow == true)
        const MeEntry('documents', 'المستندات الواردة والصادرة',
            Icons.description_outlined, '/documents', SunaaTint.sage,
            work: true),
      const MeEntry('notifications', 'الإشعارات',
          Icons.notifications_none_rounded, '/notifications', SunaaTint.wheat),
      const MeEntry('devices', 'الأجهزة المتصلة', Icons.smartphone_rounded,
          '/devices', SunaaTint.sky),
      const MeEntry('about', 'عن التطبيق والتحديثات', Icons.info_outline,
          '/about', SunaaTint.sage),
    ];

class MeScreen extends ConsumerWidget {
  const MeScreen({super.key});

  Future<void> _confirmLogout(BuildContext context, WidgetRef ref) async {
    final ok = await showSunaaConfirmSheet(
      context,
      title: 'تسجيل الخروج',
      subtitle: 'هل أنت متأكد من تسجيل الخروج؟',
      confirmLabel: 'خروج',
      confirmIcon: Icons.logout_rounded,
      danger: true,
      confirmKey: const Key('confirm-logout'),
    );
    if (ok != null) {
      await ref.read(authControllerProvider.notifier).logout();
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final user = ref.watch(currentUserProvider);
    final bottom = MediaQuery.paddingOf(context).bottom;
    String version;
    try {
      version = ref.watch(appVersionProvider);
    } catch (_) {
      version = '';
    }
    final unit = [
      user?.departmentName,
      user?.sectionName,
      user?.officeName,
    ].whereType<String>().where((s) => s.isNotEmpty).join(' · ');

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        body: SafeArea(
          bottom: false,
          child: ListView(
            key: const PageStorageKey('me-list'),
            padding: EdgeInsets.fromLTRB(19, 0, 19, bottom + 16),
            children: [
              const SunaaTabBrandBar(linkToMe: false),
              const SunaaPageTitle(title: 'أنا', subtitle: 'حسابك وإعداداتك'),
              const SizedBox(height: 10),
              const SessionStalenessNotice(),
              Container(
                key: const Key('me-profile'),
                padding: const EdgeInsets.all(15),
                decoration: BoxDecoration(
                  color: AppColors.sage,
                  borderRadius: BorderRadius.circular(18),
                ),
                child: Row(
                  children: [
                    SunaaAvatar(name: user?.name ?? '', size: 52, strong: true),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            user?.name ?? '',
                            style: AppTheme.title().copyWith(fontSize: 17),
                          ),
                          Text(
                            [
                              roleLabel(user?.role),
                              if (user?.managedUnitName != null)
                                user!.managedUnitName!
                              else if (unit.isNotEmpty)
                                unit,
                            ].join(' · '),
                            style: TextStyle(
                              fontSize: 12,
                              color: AppColors.text2,
                            ),
                          ),
                          if ((user?.email ?? '').isNotEmpty)
                            Text(
                              user!.email!,
                              textDirection: TextDirection.ltr,
                              style: AppTheme.latin(
                                size: 11.5,
                                color: AppColors.text2,
                              ),
                            ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              if (user?.directManager != null) ...[
                const SizedBox(height: 12),
                const DirectManagerCard(),
              ],
              for (final (title, work) in const [
                ('العمل', true),
                ('الحساب', false),
              ]) ...[
                SunaaSectionHeader(title: title),
                SunaaCardList(
                  children: [
                    for (final e
                        in meEntries(user).where((e) => e.work == work))
                      _EntryRow(
                        key: Key('me-${e.id}'),
                        entry: e,
                        onTap: () => context.push(e.route),
                      ),
                    if (!work)
                      SunaaRow(
                        key: const Key('me-appearance'),
                        title: 'المظهر',
                        subtitle: ref.watch(themePreferenceProvider).label,
                        leading: SunaaRowIcon(
                          AppColors.isDark
                              ? Icons.dark_mode_outlined
                              : Icons.light_mode_outlined,
                          tint: SunaaTint.lav,
                        ),
                        trailing: const SunaaChevron(),
                        onTap: () => showAppearanceSheet(context),
                      ),
                  ],
                ),
              ],
              const SizedBox(height: 12),
              SunaaButton.danger(
                key: const Key('me-logout'),
                label: 'تسجيل الخروج',
                icon: Icons.logout_rounded,
                onPressed: () => _confirmLogout(context, ref),
              ),
              if (version.isNotEmpty) ...[
                const SizedBox(height: 14),
                Center(
                  child: Text(
                    'SUNAA v$version',
                    textDirection: TextDirection.ltr,
                    style: AppTheme.latin(size: 11, color: AppColors.text3),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _EntryRow extends StatelessWidget {
  const _EntryRow({required this.entry, required this.onTap, super.key});

  final MeEntry entry;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return SunaaRow(
      title: entry.label,
      subtitle: entry.subtitle,
      leading: SunaaRowIcon(entry.icon, tint: entry.tint),
      trailing: const SunaaChevron(),
      onTap: onTap,
    );
  }
}

/// «المظهر»: follow the phone, or keep light or dark.
Future<void> showAppearanceSheet(BuildContext context) {
  return showSunaaSheet<void>(
    context,
    builder: (_) => const _AppearanceSheet(),
  );
}

class _AppearanceSheet extends ConsumerWidget {
  const _AppearanceSheet();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final current = ref.watch(themePreferenceProvider);
    return SunaaSheet(
      key: const Key('appearance-sheet'),
      title: 'المظهر',
      subtitle: 'اختر مظهر التطبيق.',
      children: [
        SunaaCardList(
          children: [
            for (final p in ThemePreference.values)
              SunaaRow(
                key: Key('appearance-${p.name}'),
                title: p.label,
                subtitle: p.description,
                leading: SunaaRowIcon(
                  switch (p) {
                    ThemePreference.system => Icons.brightness_auto_outlined,
                    ThemePreference.light => Icons.light_mode_outlined,
                    ThemePreference.dark => Icons.dark_mode_outlined,
                  },
                  tint: p == current ? SunaaTint.sage : SunaaTint.sky,
                ),
                trailing: p == current
                    ? Icon(Icons.check_rounded, color: AppColors.primary)
                    : null,
                onTap: () {
                  ref.read(themePreferenceProvider.notifier).set(p);
                  Navigator.of(context).pop();
                },
              ),
          ],
        ),
      ],
    );
  }
}
