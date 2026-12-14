import 'package:flutter/services.dart';

/// Ein auf dem Gerät installierter Browser.
class BrowserOption {
  final String packageName;
  final String label;
  final bool customTabs;

  const BrowserOption({
    required this.packageName,
    required this.label,
    required this.customTabs,
  });
}

const _channel = MethodChannel('ch.dawisoft.opennews/browser');

/// Liefert alle auf Android installierten Browser-Apps (ohne eigene App).
Future<List<BrowserOption>> listInstalledBrowsers() async {
  try {
    final raw = await _channel.invokeMethod<List<dynamic>>('listBrowsers');
    if (raw == null) return const [];
    final out = <BrowserOption>[];
    for (final item in raw) {
      if (item is! Map) continue;
      final pkg = item['package']?.toString() ?? '';
      final label = item['label']?.toString() ?? '';
      if (pkg.isEmpty || label.isEmpty) continue;
      out.add(BrowserOption(
        packageName: pkg,
        label: label,
        customTabs: item['customTabs'] == true,
      ));
    }
    return out;
  } catch (_) {
    return const [];
  }
}

/// Öffnet [url] gezielt in [packageName] (bevorzugt als Custom Tab).
/// Gibt `true` zurück, wenn der Browser gestartet werden konnte.
Future<bool> openInSpecificBrowser(String url, String packageName) async {
  if (packageName.isEmpty) return false;
  try {
    final ok = await _channel.invokeMethod<bool>('openUrl', {
      'url': url,
      'package': packageName,
    });
    return ok == true;
  } catch (_) {
    return false;
  }
}
