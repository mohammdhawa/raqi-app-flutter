import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_theme.dart';
import '../../../shared/widgets/state_views.dart';
import '../../../shared/widgets/sunaa_page.dart';
import '../../../shared/widgets/sunaa_ui.dart';
import '../../requests/presentation/decision_rows.dart' show arabicShortDate;
import '../data/devices_repository.dart';
import '../domain/device_session.dart';

/// Every device signed in to this account, with a way to sign any other one
/// out — for a lost phone, or a session the user doesn't recognise.
class DevicesScreen extends ConsumerStatefulWidget {
  const DevicesScreen({super.key});

  @override
  ConsumerState<DevicesScreen> createState() => _DevicesScreenState();
}

class _DevicesScreenState extends ConsumerState<DevicesScreen> {
  /// Sessions being signed out right now (spinners on their rows).
  final Set<int> _busy = {};
  bool _busyAll = false;

  void _snack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  Future<bool> _confirm({
    required String title,
    required String body,
    required String action,
  }) async {
    final result = await showSunaaConfirmSheet(
      context,
      title: title,
      subtitle: body,
      confirmLabel: action,
      confirmIcon: Icons.logout_rounded,
      danger: true,
      confirmKey: const Key('devices-confirm'),
    );
    return result != null;
  }

  Future<void> _revoke(DeviceSession device) async {
    final ok = await _confirm(
      title: 'تسجيل الخروج من الجهاز؟',
      body: 'سيُسجَّل الخروج من «${device.displayName}» وسيحتاج إلى إدخال '
          'كلمة المرور من جديد.',
      action: 'تسجيل الخروج',
    );
    if (!ok || !mounted) return;

    setState(() => _busy.add(device.id));
    try {
      await ref.read(devicesRepositoryProvider).revoke(device.id);
      if (mounted) _snack('تم تسجيل الخروج من الجهاز');
    } on ApiFailure catch (f) {
      // Already signed out elsewhere — the list refresh below shows it gone.
      if (mounted && f.statusCode != 404) {
        _snack(arabicMessageFor(f.code, fallback: f.message));
      }
    } finally {
      if (mounted) {
        setState(() => _busy.remove(device.id));
        ref.invalidate(devicesProvider);
      }
    }
  }

  Future<void> _revokeOthers(List<DeviceSession> devices) async {
    final others = devices.where((d) => !d.isCurrent).length;
    final ok = await _confirm(
      title: 'تسجيل الخروج من الأجهزة الأخرى؟',
      body: 'سيُسجَّل الخروج من ${_devicesCount(others)} ويبقى هذا الجهاز '
          'مسجّل الدخول.',
      action: 'تسجيل خروج الأجهزة الأخرى',
    );
    if (!ok || !mounted) return;

    setState(() => _busyAll = true);
    final failed =
        await ref.read(devicesRepositoryProvider).revokeOthers(devices);
    if (!mounted) return;
    setState(() => _busyAll = false);
    ref.invalidate(devicesProvider);
    _snack(failed == 0
        ? 'تم تسجيل الخروج من الأجهزة الأخرى'
        : 'تعذّر تسجيل الخروج من ${_devicesCount(failed)}. حاول مرة أخرى.');
  }

  @override
  Widget build(BuildContext context) {
    final async = ref.watch(devicesProvider);
    final devices = async.valueOrNull;
    final hasOthers = devices?.any((d) => !d.isCurrent) ?? false;

    const title = 'الأجهزة المسجّل دخولها';
    const subtitle = 'راجع الأجهزة التي تستخدم حسابك الآن.';

    return async.when(
      loading: () => const SunaaPushedPage(
        context: 'الحساب',
        title: title,
        subtitle: subtitle,
        children: [SizedBox(height: 160, child: AlraqiLoading())],
      ),
      error: (e, _) => SunaaPushedPage(
        context: 'الحساب',
        title: title,
        subtitle: subtitle,
        children: [
          ErrorStateView(
            failure: e is ApiFailure
                ? e
                : ApiFailure(
                    code: ApiErrorCode.unknown,
                    message: arabicMessageFor(ApiErrorCode.unknown),
                  ),
            onRetry: () => ref.invalidate(devicesProvider),
          ),
        ],
      ),
      data: (devices) {
        final current = devices.where((d) => d.isCurrent).toList();
        final others = devices.where((d) => !d.isCurrent).toList();
        return SunaaPushedPage(
          context: 'الحساب',
          title: title,
          subtitle: subtitle,
          onRefresh: () => ref.refresh(devicesProvider.future),
          bottomBar: hasOthers
              ? SunaaActionBar(
                  children: [
                    SunaaButton.danger(
                      key: const Key('devices-revoke-all'),
                      label: 'تسجيل الخروج من كل الأجهزة الأخرى',
                      icon: Icons.logout_rounded,
                      loading: _busyAll,
                      onPressed:
                          _busyAll ? null : () => _revokeOthers(devices),
                    ),
                  ],
                )
              : null,
          children: [
            if (current.isNotEmpty) _CurrentDeviceHero(device: current.first),
            SunaaSubhead(
              'الأجهزة الأخرى',
              top: 18,
              meta: others.isEmpty ? null : _otherCount(others.length),
            ),
            if (others.isEmpty)
              SunaaCard(
                padding: const EdgeInsets.all(16),
                child: Text(
                  'لا يوجد جهاز آخر مسجّل الدخول بحسابك.',
                  style: TextStyle(fontSize: 13, color: AppColors.text2),
                ),
              )
            else
              SunaaCardList(
                children: [
                  for (final d in others)
                    _DeviceRow(
                      device: d,
                      busy: _busy.contains(d.id) || _busyAll,
                      onRevoke: _busyAll ? null : () => _revoke(d),
                    ),
                ],
              ),
            const SizedBox(height: 12),
            const SunaaNote(
              'إذا رأيت جهازاً لا تعرفه، سجّل خروجه ثم غيّر كلمة المرور عبر '
              'الإدارة.',
            ),
          ],
        );
      },
    );
  }

  static String _otherCount(int n) => switch (n) {
        1 => 'جهاز واحد',
        2 => 'جهازان',
        >= 3 && <= 10 => '$n أجهزة',
        _ => '$n جهازاً',
      };
}

class _CurrentDeviceHero extends StatelessWidget {
  const _CurrentDeviceHero({required this.device});

  final DeviceSession device;

  @override
  Widget build(BuildContext context) {
    final name = device.displayName;
    final latin = RegExp(r'^[\x00-\x7F]+$').hasMatch(name);
    final parts = ['نشط الآن'];
    if (device.createdAt != null) {
      parts.add('تسجيل الدخول ${_when(device.createdAt!)}');
    }
    return SunaaHeroMini(
      key: Key('device-${device.id}'),
      eyebrow: 'الجهاز الحالي',
      title: name,
      titleStyle: latin
          ? AppTheme.latin(
              size: 19,
              weight: FontWeight.w700,
              color: AppColors.textOnDark,
              height: 1.5,
            )
          : null,
      subtitle: parts.join(' · '),
    );
  }
}

class _DeviceRow extends StatelessWidget {
  const _DeviceRow({
    required this.device,
    required this.busy,
    required this.onRevoke,
  });

  final DeviceSession device;
  final bool busy;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final icon =
        device.isWeb ? Icons.computer_outlined : Icons.smartphone_outlined;
    return SunaaRow(
      key: Key('device-${device.id}'),
      minHeight: 74,
      leading: SunaaRowIcon(icon, tint: SunaaTint.sky),
      title: device.displayName,
      subtitle: _subtitle(device),
      trailing: busy
          ? const Padding(
              padding: EdgeInsets.all(12),
              child: SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(strokeWidth: 2),
              ),
            )
          : IconButton(
              tooltip: 'تسجيل الخروج من هذا الجهاز',
              icon: Icon(
                Icons.logout_rounded,
                color: SunaaInk.dangerIcon,
                size: 21,
              ),
              onPressed: onRevoke,
            ),
    );
  }

  static String _subtitle(DeviceSession d) {
    final parts = <String>[];
    final active = d.lastUsedAt;
    if (active != null) parts.add('آخر استخدام ${_when(active)}');
    if (d.createdAt != null) parts.add('دخول ${_when(d.createdAt!)}');
    return parts.join(' · ');
  }
}

/// «اليوم 04:26», «أمس 18:30», «8 نوفمبر», or «8 نوفمبر 2025» for an
/// earlier year.
String _when(DateTime when) {
  final now = DateTime.now();
  final today = DateTime(now.year, now.month, now.day);
  final day = DateTime(when.year, when.month, when.day);
  final diff = today.difference(day).inDays;
  if (diff == 0 || diff == 1) return formatWhen(when, now: now);
  final short = arabicShortDate(when);
  return when.year == now.year ? short : '$short ${when.year}';
}

/// Arabic count of *other* devices: 1 → singular, 2 → dual, 3–10 → plural,
/// 11+ → singular accusative.
@visibleForTesting
String devicesCount(int n) => switch (n) {
      1 => 'جهاز واحد آخر',
      2 => 'جهازين آخرين',
      >= 3 && <= 10 => '$n أجهزة أخرى',
      _ => '$n جهازاً آخر',
    };

String _devicesCount(int n) => devicesCount(n);

/// "اليوم 14:05" / "أمس 09:30" / "2026/11/03".
@visibleForTesting
String formatWhen(DateTime when, {DateTime? now}) {
  final ref = now ?? DateTime.now();
  final today = DateTime(ref.year, ref.month, ref.day);
  final day = DateTime(when.year, when.month, when.day);
  final diff = today.difference(day).inDays;
  final time = DateFormat('HH:mm').format(when);
  if (diff == 0) return 'اليوم $time';
  if (diff == 1) return 'أمس $time';
  return DateFormat('yyyy/MM/dd').format(when);
}
