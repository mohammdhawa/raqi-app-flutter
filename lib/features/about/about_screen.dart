import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/providers/app_info_provider.dart';

import '../../core/theme/app_colors.dart';
import '../../core/theme/app_theme.dart';
import '../app_update/domain/app_release.dart';
import '../app_update/presentation/app_update_providers.dart';
import '../app_update/presentation/update_required_screen.dart'
    show openDownloadPageOrShowLink;

/// ──────────────────────────────────────────────────────────────────────────────
/// About Screen — SESSION 8
/// ──────────────────────────────────────────────────────────────────────────────
class AboutScreen extends ConsumerWidget {
  const AboutScreen({super.key});

  // ── Constants ──────────────────────────────────────────────────────────────
  static const Color _primary = AppColors.primary;
  static const Color _primary700 = AppColors.primary700;
  static const Color _accent = AppColors.accent;
  static const Color _surface = AppColors.surface;
  static const Color _border = AppColors.border;
  static const Color _text = AppColors.text;
  static const Color _text2 = AppColors.text2;
  static const Color _text3 = AppColors.text3;
  static const Color _white = AppColors.white;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: _white,
        body: Column(
          children: [
            _buildAppBar(context, ref.watch(appVersionProvider)),
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Column(
                  children: [
                    _buildCompanySection(context),
                    const SizedBox(height: 22),
                    _buildInfoTiles(),
                    const SizedBox(height: 22),
                    const _UpdateCheckCard(),
                    const SizedBox(height: 10),
                    const _DevicesEntry(),
                    const SizedBox(height: 24),
                    _buildVersionLegal(ref.watch(appVersionProvider)),
                    const SizedBox(height: 24),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── App Bar ────────────────────────────────────────────────────────────────
  Widget _buildAppBar(BuildContext context, String version) {
    return Container(
      width: double.infinity,
      padding: EdgeInsets.only(
        top: MediaQuery.of(context).padding.top + 8,
        bottom: 14,
        left: 16,
        right: 16,
      ),
      decoration: const BoxDecoration(
        gradient: LinearGradient(
          colors: [_primary, _primary700],
          begin: Alignment.topCenter,
          end: Alignment.bottomCenter,
        ),
      ),
      child: Row(
        children: [
          // Back button
          GestureDetector(
            onTap: () => Navigator.of(context).maybePop(),
            child: Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: _white.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(4),
              ),
              child: const Icon(Icons.arrow_forward_ios, color: _white, size: 16),
            ),
          ),
          const Spacer(),
          // Title column
          Column(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              const Text(
                'من نحن',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w700,
                  color: _white,
                ),
              ),
              Text(
                'الإصدار $version',
                style: TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w400,
                  color: _white.withValues(alpha: 0.78),
                ),
              ),
            ],
          ),
          const Spacer(),
          // Invisible spacer to balance back button
          const SizedBox(width: 36),
        ],
      ),
    );
  }

  // ── 1. Company Section ─────────────────────────────────────────────────────
  Widget _buildCompanySection(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 24),
      child: Column(
        children: [
          // Logo
          Image.asset(
            'assets/sunaa-lockup.png',
            width: MediaQuery.of(context).size.width * 0.38,
          ),
          const SizedBox(height: 14),
          // Gold rule
          Container(width: 40, height: 2, color: _accent),
          const SizedBox(height: 12),
          // Company name, as the brand writes it: Arabic | Latin.
          Text.rich(
            TextSpan(
              children: [
                const TextSpan(
                  text: 'صُنع للإنشاءات',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: _text,
                  ),
                ),
                const TextSpan(
                  text: '  |  ',
                  style: TextStyle(fontSize: 14, color: _accent),
                ),
                TextSpan(
                  text: 'SUNAA CONSTRUCTION',
                  style: AppTheme.latin(
                    size: 12,
                    weight: FontWeight.w600,
                    color: _text,
                    letterSpacing: 1,
                  ),
                ),
              ],
            ),
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 14),
          // About the company
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 340),
            child: Column(
              children: [
                for (final paragraph in _aboutCompany)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 12),
                    child: Text(
                      paragraph,
                      textAlign: TextAlign.justify,
                      style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w400,
                        color: _text2,
                        height: 1.8,
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// The company profile, as SUNAA supplied it.
  static const _aboutCompany = [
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

  // ── 2. Info Tiles ──────────────────────────────────────────────────────────
  Widget _buildInfoTiles() {
    final tiles = [
      _TileData(Icons.description_outlined, 'إدارة المستندات', 'رقمية وفعّالة'),
      _TileData(Icons.verified, 'الاعتماد الرسمي', 'بتوقيع رقمي'),
      _TileData(Icons.shield_outlined, 'أمان البيانات', 'حماية كاملة'),
    ];

    return Row(
      children: List.generate(tiles.length * 2 - 1, (i) {
        if (i.isOdd) return const SizedBox(width: 10);
        final tile = tiles[i ~/ 2];
        return Expanded(child: _buildTile(tile));
      }),
    );
  }

  Widget _buildTile(_TileData data) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 8),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(4),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Icon container
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: _white,
              borderRadius: BorderRadius.circular(4),
              border: Border.all(color: _border, width: 1),
            ),
            child: Icon(data.icon, size: 20, color: _primary),
          ),
          const SizedBox(height: 8),
          Container(width: 16, height: 2, color: _accent),
          const SizedBox(height: 6),
          Text(
            data.label,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w700,
              color: _text,
            ),
          ),
          const SizedBox(height: 2),
          Text(
            data.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w400,
              color: _text2,
            ),
          ),
        ],
      ),
    );
  }

  // ── 3. Version & Legal ─────────────────────────────────────────────────────
  Widget _buildVersionLegal(String version) {
    return Column(
      children: [
        Center(child: Container(width: 24, height: 2, color: _accent)),
        const SizedBox(height: 12),
        Text(
          'الإصدار $version',
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w400,
            color: _text2,
          ),
        ),
        const SizedBox(height: 4),
        const Text(
          'جميع الحقوق محفوظة © 2026 · صُنع للإنشاءات',
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 10,
            fontWeight: FontWeight.w400,
            color: _text3,
          ),
        ),
      ],
    );
  }
}

// ── Update check ─────────────────────────────────────────────────────────────
class _UpdateCheckCard extends ConsumerWidget {
  const _UpdateCheckCard();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final async = ref.watch(appUpdateStatusProvider);
    final checking = async.isLoading;
    final status = async.valueOrNull;

    final (String label, IconData icon, Color color, AppRelease? release) =
        switch (status) {
      AppUpdateRequired(:final release) =>
        ('يلزم التحديث إلى ${release.latestVersion}', Icons.error_outline,
            AppColors.rejected, release),
      AppUpdateAvailable(:final release) =>
        ('إصدار جديد متاح: ${release.latestVersion}',
            Icons.system_update_alt_rounded, AppColors.accent, release),
      _ => ('لديك أحدث إصدار متاح', Icons.check_circle_outline,
          AppColors.approved, null),
    };

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Icon(checking ? Icons.sync : icon, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  checking ? 'جارٍ التحقق من التحديثات…' : label,
                  style: const TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w600,
                    color: AppColors.text,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          if (release != null && !checking)
            FilledButton.icon(
              icon: const Icon(Icons.system_update_alt_rounded, size: 18),
              label: const Text('تنزيل التحديث'),
              onPressed: () =>
                  openDownloadPageOrShowLink(context, release.downloadPageUrl),
            )
          else
            OutlinedButton.icon(
              icon: const Icon(Icons.refresh, size: 18),
              label: const Text('التحقق من التحديثات'),
              onPressed:
                  checking ? null : () => ref.invalidate(appUpdateStatusProvider),
            ),
        ],
      ),
    );
  }
}

// ── Signed-in devices entry ──────────────────────────────────────────────────
class _DevicesEntry extends StatelessWidget {
  const _DevicesEntry();

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(4),
        side: const BorderSide(color: AppColors.border),
      ),
      child: ListTile(
        key: const Key('about-devices-entry'),
        leading: const Icon(Icons.devices_outlined, color: AppColors.primary),
        title: const Text(
          'الأجهزة المسجّل دخولها',
          style: TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: AppColors.text,
          ),
        ),
        subtitle: const Text(
          'راجع أجهزتك وسجّل الخروج من أي جهاز آخر',
          style: TextStyle(fontSize: 11, color: AppColors.text3),
        ),
        trailing: const Icon(Icons.chevron_left, color: AppColors.text3),
        onTap: () => context.push('/devices'),
      ),
    );
  }
}

// ── Data class for tiles ─────────────────────────────────────────────────────
class _TileData {
  final IconData icon;
  final String label;
  final String subtitle;
  const _TileData(this.icon, this.label, this.subtitle);
}