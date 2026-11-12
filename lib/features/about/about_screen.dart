import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/providers/app_info_provider.dart';

import '../../core/theme/app_colors.dart';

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
          // Mission text
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 300),
            child: const Text(
              'صنع للإنشاءات هي شركة متخصصة في الإنشاءات والمقاولات، تأسست عام 2020 في إدلب ثم انتقلت إلى حلب بعد التحرير. تميزت منذ انطلاقها بتقديم خدمات عالية الجودة قائمة على الثقة والمصداقية، تحت شعار: «نبني الثقة قبل الحجر».\n\nتسعى الشركة إلى التوسع في مختلف المدن السورية للمساهمة في إعادة الإعمار والتنمية العمرانية.\n\nنُمكِّن المؤسسات من إدارة سير اعتماد المستندات بكفاءة وشفافية، عبر منظومة رقمية تحترم تسلسل المسؤوليات وتضمن خصوصية البيانات في كل خطوة من خطوات القرار.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w400,
                color: _text2,
                height: 1.8,
              ),
            ),
          ),
        ],
      ),
    );
  }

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
          'جميع الحقوق محفوظة © 2026 · صنع للإنشاءات',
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

// ── Data class for tiles ─────────────────────────────────────────────────────
class _TileData {
  final IconData icon;
  final String label;
  final String subtitle;
  const _TileData(this.icon, this.label, this.subtitle);
}