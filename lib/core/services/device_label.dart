import 'dart:io' show Platform;

import 'package:device_info_plus/device_info_plus.dart';

/// A human-readable name for this phone, sent as `device_name` at login so
/// the devices screen can tell one session from another — e.g.
/// "Samsung SM-A515F" rather than the bare "Flutter android" older builds sent.
///
/// Never throws: any failure (tests, missing plugin) falls back to the old
/// generic label.
Future<String> currentDeviceLabel() async {
  final fallback = 'Flutter ${Platform.operatingSystem}';
  try {
    final plugin = DeviceInfoPlugin();
    if (Platform.isAndroid) {
      final info = await plugin.androidInfo
          .timeout(const Duration(seconds: 2));
      return _limit(_join(_capitalize(info.manufacturer), info.model)) ??
          fallback;
    }
    if (Platform.isIOS) {
      final info = await plugin.iosInfo.timeout(const Duration(seconds: 2));
      return _limit(info.name.isNotEmpty ? info.name : info.model) ?? fallback;
    }
  } catch (_) {
    // Fall through to the generic label.
  }
  return fallback;
}

/// "Samsung" + "SM-A515F" → "Samsung SM-A515F"; avoids "Google Google Pixel 7"
/// when the model already starts with the brand.
String _join(String brand, String model) {
  final b = brand.trim();
  final m = model.trim();
  if (b.isEmpty) return m;
  if (m.toLowerCase().startsWith(b.toLowerCase())) return m;
  return '$b $m';
}

String _capitalize(String s) =>
    s.isEmpty ? s : s[0].toUpperCase() + s.substring(1);

/// The backend caps `device_name` at 255 characters.
String? _limit(String s) {
  final t = s.trim();
  if (t.isEmpty) return null;
  return t.length > 255 ? t.substring(0, 255) : t;
}
