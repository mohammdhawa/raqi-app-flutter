import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_info_provider.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/sunaa_page.dart';
import '../../../shared/widgets/sunaa_ui.dart';
import '../domain/app_release.dart';
import 'app_update_providers.dart';

/// Full-screen block shown when this build is below the server's `min_build`.
///
/// The only way forward is the download page; "check again" re-reads the
/// manifest in case the minimum was lowered or the update just installed.
class UpdateRequiredScreen extends ConsumerWidget {
  const UpdateRequiredScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final status = ref.watch(appUpdateStatusProvider).valueOrNull;
    final release = switch (status) {
      AppUpdateRequired(:final release) => release,
      AppUpdateAvailable(:final release) => release,
      _ => null,
    };
    final checking = ref.watch(appUpdateStatusProvider).isLoading;

    final installed = ref.watch(appVersionProvider);

    return PopScope(
      canPop: false,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.bg,
          bottomNavigationBar: SunaaActionBar(
            children: [
              SunaaButton(
                key: const Key('update-download'),
                label: 'تنزيل التحديث',
                icon: Icons.download_rounded,
                onPressed: release == null
                    ? null
                    : () => openDownloadPageOrShowLink(
                          context,
                          release.downloadPageUrl,
                        ),
              ),
              SunaaButton.outline(
                key: const Key('update-recheck'),
                label: checking ? 'جارٍ التحقق…' : 'تحقّق مرة أخرى',
                icon: Icons.sync_rounded,
                onPressed: checking
                    ? null
                    : () => ref.invalidate(appUpdateStatusProvider),
              ),
            ],
          ),
          body: SafeArea(
            bottom: false,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(19, 0, 19, 28),
              children: [
                const SunaaBrandBar(),
                const SizedBox(height: 56),
                SunaaCentreState(
                  icon: Icons.download_rounded,
                  title: 'يلزم تحديث التطبيق',
                  message: 'هذا الإصدار ($installed) لم يعد مدعوماً. '
                      'نزّل الإصدار ${release?.latestVersion ?? 'الأحدث'} '
                      'للمتابعة — بياناتك وتسجيل دخولك يبقيان كما هما.',
                  tint: SunaaTint.sage,
                ),
                const SunaaSubhead('الإصدار المتاح', top: 26),
                SunaaPaddedCard(
                  child: Column(
                    children: [
                      SunaaKeyValue(label: 'الإصدار المثبّت', value: installed),
                      SunaaKeyValue(
                        label: 'الإصدار الجديد',
                        value: release?.latestVersion ?? '—',
                        last: true,
                      ),
                    ],
                  ),
                ),
                if (release != null && release.notes.isNotEmpty) ...[
                  const SunaaSubhead('ما الجديد', top: 20),
                  _Notes(notes: release.notes),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Notes extends StatelessWidget {
  const _Notes({required this.notes});

  final List<String> notes;

  @override
  Widget build(BuildContext context) {
    return SunaaCardList(
      children: [
        for (final note in notes)
          SunaaRow(
            title: note,
            titleMaxLines: 3,
            leading: const SunaaRowIcon(Icons.auto_awesome_outlined),
          ),
      ],
    );
  }
}

Future<void> openDownloadPageOrShowLink(BuildContext context, String url) async {
  final opened = await openDownloadPage(url);
  if (opened || !context.mounted) return;

  await showDialog<void>(
    context: context,
    builder: (ctx) => Directionality(
      textDirection: TextDirection.rtl,
      child: AlertDialog(
        title: const Text('افتح رابط التحديث'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('تعذّر فتح المتصفح. انسخ الرابط وافتحه في المتصفح:'),
            const SizedBox(height: 10),
            SelectableText(url, textDirection: TextDirection.ltr),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Clipboard.setData(ClipboardData(text: url));
              Navigator.of(ctx).pop();
              ScaffoldMessenger.maybeOf(context)?.showSnackBar(
                const SnackBar(content: Text('تم نسخ الرابط')),
              );
            },
            child: const Text('نسخ الرابط'),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('إغلاق'),
          ),
        ],
      ),
    ),
  );
}
