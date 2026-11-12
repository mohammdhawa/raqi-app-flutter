import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/providers/app_info_provider.dart';
import '../../../core/theme/app_colors.dart';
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

    return PopScope(
      canPop: false,
      child: Directionality(
        textDirection: TextDirection.rtl,
        child: Scaffold(
          backgroundColor: AppColors.bg,
          body: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Image.asset('assets/sunaa-mark.png', width: 72),
                    const SizedBox(height: 20),
                    const Text(
                      'يلزم تحديث التطبيق',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w700,
                        color: AppColors.text,
                      ),
                    ),
                    const SizedBox(height: 10),
                    Text(
                      'هذا الإصدار (${ref.watch(appVersionProvider)}) لم يعد مدعوماً. '
                      'نزّل الإصدار ${release?.latestVersion ?? 'الأحدث'} للمتابعة — '
                      'بياناتك وتسجيل دخولك يبقيان كما هما.',
                      textAlign: TextAlign.center,
                      style: const TextStyle(
                        fontSize: 14,
                        height: 1.7,
                        color: AppColors.text2,
                      ),
                    ),
                    if (release != null && release.notes.isNotEmpty) ...[
                      const SizedBox(height: 20),
                      _Notes(notes: release.notes),
                    ],
                    const SizedBox(height: 24),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        icon: const Icon(Icons.system_update_alt_rounded),
                        label: const Text('تنزيل التحديث'),
                        onPressed: release == null
                            ? null
                            : () => openDownloadPageOrShowLink(
                                  context,
                                  release.downloadPageUrl,
                                ),
                      ),
                    ),
                    const SizedBox(height: 8),
                    TextButton(
                      onPressed: checking
                          ? null
                          : () => ref.invalidate(appUpdateStatusProvider),
                      child: Text(checking ? 'جارٍ التحقق…' : 'تحقّق مرة أخرى'),
                    ),
                  ],
                ),
              ),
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
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text(
            'ما الجديد',
            style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.text),
          ),
          const SizedBox(height: 6),
          for (final note in notes)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 2),
              child: Text(
                '• $note',
                style: const TextStyle(fontSize: 13, color: AppColors.text2),
              ),
            ),
        ],
      ),
    );
  }
}

/// Opens [url] in the browser; when no browser takes it, shows the link with
/// a copy button so the user can still get to the page.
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
