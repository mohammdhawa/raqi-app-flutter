import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart' hide TextDirection;

import '../../../core/errors/api_failure.dart';
import '../../../core/theme/app_colors.dart';
import '../../../shared/widgets/state_views.dart';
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

  Future<bool> _confirm(String title, String body, String action) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(title),
          content: Text(body),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: const Text('إلغاء'),
            ),
            TextButton(
              style: TextButton.styleFrom(foregroundColor: AppColors.rejected),
              onPressed: () => Navigator.of(ctx).pop(true),
              child: Text(action),
            ),
          ],
        ),
      ),
    );
    return ok ?? false;
  }

  Future<void> _revoke(DeviceSession device) async {
    final ok = await _confirm(
      'تسجيل الخروج من الجهاز',
      'سيُسجَّل الخروج من «${device.displayName}» وسيحتاج إلى إدخال كلمة المرور من جديد.',
      'تسجيل الخروج',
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
      'تسجيل الخروج من الأجهزة الأخرى',
      'سيُسجَّل الخروج من ${_devicesCount(others)}. '
          'سيبقى هذا الجهاز مسجّل الدخول.',
      'تسجيل الخروج',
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

    return Directionality(
      textDirection: TextDirection.rtl,
      child: Scaffold(
        backgroundColor: AppColors.bg,
        appBar: AppBar(
          title: const Text('الأجهزة المسجّل دخولها'),
          backgroundColor: AppColors.primary,
          foregroundColor: Colors.white,
        ),
        body: async.when(
          loading: () => const AlraqiLoading(),
          error: (e, _) => ErrorStateView(
            failure: e is ApiFailure
                ? e
                : ApiFailure(
                    code: ApiErrorCode.unknown,
                    message: arabicMessageFor(ApiErrorCode.unknown),
                  ),
            onRetry: () => ref.invalidate(devicesProvider),
          ),
          data: (devices) => RefreshIndicator(
            color: AppColors.primary,
            onRefresh: () => ref.refresh(devicesProvider.future),
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: [
                const Text(
                  'هذه الأجهزة مسجّل دخولها بحسابك الآن. إذا رأيت جهازاً لا تعرفه '
                  'سجّل الخروج منه ثم غيّر كلمة المرور عبر الإدارة.',
                  style: TextStyle(
                    fontSize: 13,
                    height: 1.7,
                    color: AppColors.text2,
                  ),
                ),
                const SizedBox(height: 14),
                for (final d in devices)
                  _DeviceTile(
                    device: d,
                    busy: _busy.contains(d.id) || _busyAll,
                    onRevoke: d.isCurrent || _busyAll ? null : () => _revoke(d),
                  ),
                if (devices.any((d) => !d.isCurrent)) ...[
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.rejected,
                      side: const BorderSide(color: AppColors.rejected),
                      padding: const EdgeInsets.symmetric(vertical: 12),
                    ),
                    icon: _busyAll
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          )
                        : const Icon(Icons.logout, size: 18),
                    label: const Text('تسجيل الخروج من كل الأجهزة الأخرى'),
                    onPressed: _busyAll ? null : () => _revokeOthers(devices),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _DeviceTile extends StatelessWidget {
  const _DeviceTile({
    required this.device,
    required this.busy,
    required this.onRevoke,
  });

  final DeviceSession device;
  final bool busy;
  final VoidCallback? onRevoke;

  @override
  Widget build(BuildContext context) {
    final icon = device.isWeb
        ? Icons.computer_outlined
        : Icons.phone_android_outlined;

    return Container(
      key: Key('device-${device.id}'),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.fromLTRB(12, 12, 12, 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(4),
        border: Border.all(
          color: device.isCurrent ? AppColors.primary : AppColors.border,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 40,
            height: 40,
            decoration: BoxDecoration(
              color: AppColors.accentSoft,
              borderRadius: BorderRadius.circular(4),
            ),
            child: Icon(icon, color: AppColors.accent),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(
                        device.displayName,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          color: AppColors.text,
                        ),
                      ),
                    ),
                    if (device.isCurrent) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 6,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: AppColors.approvedBg,
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'هذا الجهاز',
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: AppColors.approved,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  _subtitle(device),
                  style: const TextStyle(fontSize: 12, color: AppColors.text3),
                ),
              ],
            ),
          ),
          if (!device.isCurrent)
            busy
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
                    icon: const Icon(Icons.logout, color: AppColors.rejected),
                    onPressed: onRevoke,
                  ),
        ],
      ),
    );
  }

  static String _subtitle(DeviceSession d) {
    final parts = <String>[];
    final active = d.lastUsedAt;
    if (d.isCurrent) {
      parts.add('نشط الآن');
    } else if (active != null) {
      parts.add('آخر استخدام ${formatWhen(active)}');
    }
    if (d.createdAt != null) {
      parts.add('سجّل الدخول ${formatWhen(d.createdAt!)}');
    }
    return parts.join(' · ');
  }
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
