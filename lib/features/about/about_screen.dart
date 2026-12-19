import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_info_provider.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../../shared/widgets/sunaa_building_art.dart';
import '../../shared/widgets/sunaa_page.dart';
import '../../shared/widgets/sunaa_ui.dart';
import '../app_update/domain/app_release.dart';
import '../app_update/presentation/app_update_providers.dart';
import '../app_update/presentation/update_required_screen.dart'
    show openDownloadPageOrShowLink;

/// من نحن — the company, what the app does, the installed version with an
/// update check, and the way into the signed-in devices list.
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  /// The company profile, as SUNAA supplied it. Shown whole in the
  /// «نبذة عن صُنع» sheet.
  static const companyProfile = [
    'تُعدّ شركة صُنع للإنشاءات إحدى الشركات التابعة لصرح القابضة، والمتخصصة في '
        'قطاع الإنشاءات والمقاولات وتنفيذ المشاريع الهندسية وأعمال البنية التحتية، '
        'حيث تعمل ضمن رؤية مؤسسية تهدف إلى تطوير القطاع العمراني والمساهمة في بناء '
        'بيئة عمرانية متكاملة ومستدامة.',
    'تستند الشركة في أعمالها إلى الخبرات الهندسية والفنية، وتعتمد منهجيات عمل '
        'منظمة تشمل مختلف مراحل تنفيذ المشاريع، بدءًا من التخطيط والتحضير وصولًا إلى '
        'التنفيذ، وفق المتطلبات الفنية والهندسية المعتمدة.',
    'وتسعى صُنع للإنشاءات، ضمن منظومة شركات صرح القابضة، إلى توسيع نطاق أعمالها '
        'والمشاركة في المشاريع التنموية والاستثمارية، بما يسهم في دعم جهود إعادة '
        'الإعمار وتطوير البنية التحتية في مختلف المناطق السورية.',
  ];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final version = ref.watch(appVersionProvider);
    return SunaaPushedPage(
      context: 'عن التطبيق',
      title: 'من نحن',
      subtitle: 'صُنع للإنشاءات · إحدى شركات صرح القابضة',
      children: [
        const _CompanyHero(),
        const SunaaSubhead('نبذة عن الشركة', top: 18),
        SunaaCard(
          padding: const EdgeInsets.fromLTRB(15, 14, 15, 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                'تتخصص صُنع في تنفيذ المشاريع الهندسية وأعمال البنية التحتية، '
                'وتعمل على تطوير البيئة العمرانية في مختلف المناطق السورية.',
                style: TextStyle(
                  fontSize: 13,
                  height: 1.95,
                  color: SunaaInk.blurb,
                ),
              ),
              const SizedBox(height: 4),
              InkWell(
                key: const Key('about-read-profile'),
                onTap: () => showCompanyProfileSheet(context),
                borderRadius: BorderRadius.circular(8),
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Text(
                        'قراءة النبذة كاملة',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          color: AppColors.primary,
                        ),
                      ),
                      const SizedBox(width: 4),
                      Icon(
                        Icons.chevron_left_rounded,
                        size: 18,
                        color: AppColors.primary,
                        textDirection: TextDirection.ltr,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
        ),
        const SunaaSubhead('خدمات التطبيق', top: 18),
        const _Services(),
        SunaaSubhead(
          'الإصدار والأجهزة',
          top: 18,
          meta: 'الإصدار ${ltr(version)}',
        ),
        SunaaCardList(
          children: [
            const _UpdateCheckRow(),
            SunaaRow(
              key: const Key('about-devices-entry'),
              leading: const SunaaRowIcon(
                Icons.smartphone_outlined,
                tint: SunaaTint.sky,
              ),
              title: 'الأجهزة المسجّل دخولها',
              subtitle: 'إدارة جلسات حسابك',
              trailing: const SunaaChevron(),
              onTap: () => context.push('/devices'),
            ),
          ],
        ),
        const SizedBox(height: 18),
        Center(
          child: Text(
            'جميع الحقوق محفوظة © 2026 · صُنع للإنشاءات',
            style: TextStyle(fontSize: 10, color: AppColors.text3),
          ),
        ),
      ],
    );
  }
}

/// Opens the company profile, in the company's own words.
Future<void> showCompanyProfileSheet(BuildContext context) {
  return showSunaaSheet<void>(
    context,
    builder: (context) => SunaaSheet(
      key: const Key('company-profile-sheet'),
      title: 'نبذة عن صُنع',
      subtitleWidget: Align(
        alignment: AlignmentDirectional.centerStart,
        child: Text(
          'SUNAA CONSTRUCTION',
          textDirection: TextDirection.ltr,
          style: AppTheme.latin(
            size: 12,
            color: AppColors.text2,
            weight: FontWeight.w500,
          ),
        ),
      ),
      children: [
        for (final p in AboutScreen.companyProfile)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Text(
              p,
              style: TextStyle(
                fontSize: 14,
                height: 2,
                color: AppColors.pick(const Color(0xFF496252), const Color(0xFFB1BFB5)),
              ),
            ),
          ),
      ],
      actions: [
        SunaaButton.outline(
          label: 'إغلاق',
          onPressed: () => Navigator.of(context).pop(),
        ),
      ],
    ),
  );
}

class _CompanyHero extends StatelessWidget {
  const _CompanyHero();

  @override
  Widget build(BuildContext context) {
    return SunaaArtHero(
      minHeight: 130,
      padding: const EdgeInsets.fromLTRB(17, 18, 17, 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HeroEyebrow('صُنع للإنشاءات'),
          const SizedBox(height: 8),
          Text(
            'SUNAA',
            textDirection: TextDirection.ltr,
            style: AppTheme.latin(
              size: 27,
              weight: FontWeight.w700,
              letterSpacing: 4,
              color: AppColors.textOnDark,
              height: 1.2,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            'الإنشاءات والمقاولات',
            style: TextStyle(fontSize: 13, color: SunaaInk.heroSub),
          ),
        ],
      ),
    );
  }
}

class _Services extends StatelessWidget {
  const _Services();

  @override
  Widget build(BuildContext context) {
    const items = [
      (Icons.description_outlined, 'إدارة المستندات'),
      (Icons.verified_outlined, 'الاعتماد الرسمي'),
      (Icons.gpp_good_outlined, 'أمان البيانات'),
    ];
    return SunaaCard(
      padding: const EdgeInsets.symmetric(vertical: 16, horizontal: 6),
      child: Row(
        children: [
          for (final (icon, label) in items)
            Expanded(
              child: Column(
                children: [
                  Icon(icon, size: 22, color: AppColors.primary),
                  const SizedBox(height: 6),
                  Text(
                    label,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 12,
                      height: 1.4,
                      color: AppColors.text,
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

/// «التحقق من التحديثات»: the server's answer, a re-check on tap, and the
/// download when a newer build is published.
class _UpdateCheckRow extends ConsumerWidget {
  const _UpdateCheckRow();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appUpdateStatusProvider);
    final checking = async.isLoading;
    final status = async.valueOrNull;

    final (String subtitle, AppRelease? release, bool required) =
        switch (status) {
      AppUpdateRequired(:final release) =>
        ('يلزم التحديث إلى ${ltr(release.latestVersion)}', release, true),
      AppUpdateAvailable(:final release) =>
        ('إصدار جديد متاح: ${ltr(release.latestVersion)}', release, false),
      _ => ('لديك أحدث إصدار متاح', null, false),
    };

    final Widget trailing;
    if (checking) {
      trailing = const SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      );
    } else if (release != null) {
      trailing = Icon(
        Icons.download_rounded,
        size: 20,
        color: required ? AppColors.rejected : AppColors.primary,
      );
    } else {
      trailing = Icon(Icons.check_rounded,
          size: 20, color: AppColors.text2);
    }

    return SunaaRow(
      key: const Key('about-update-check'),
      leading: const SunaaRowIcon(Icons.sync_rounded),
      title: release != null ? 'تنزيل التحديث' : 'التحقق من التحديثات',
      subtitle: checking ? 'جارٍ التحقق من التحديثات…' : subtitle,
      trailing: trailing,
      onTap: checking
          ? null
          : release != null
              ? () => openDownloadPageOrShowLink(
                    context,
                    release.downloadPageUrl,
                  )
              : () => ref.invalidate(appUpdateStatusProvider),
    );
  }
}
