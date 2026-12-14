import 'dart:ui';

import 'package:flutter_timezone/flutter_timezone.dart';

import '../config.dart';

class RegionInfo {
  final String country;
  final String language;
  const RegionInfo(this.country, this.language);
}

const _tzCountry = {
  'Europe/Zurich': 'CH',
  'Europe/Vaduz': 'CH',
  'Europe/Berlin': 'DE',
  'Europe/Busingen': 'DE',
  'Europe/Vienna': 'AT',
  'Europe/Paris': 'FR',
  'Europe/Brussels': 'FR',
  'Europe/Rome': 'IT',
  'Europe/Madrid': 'ES',
  'Atlantic/Canary': 'ES',
  'Europe/London': 'GB',
  'Europe/Dublin': 'GB',
  'America/Toronto': 'CA',
  'America/Montreal': 'CA',
  'America/Vancouver': 'CA',
  'America/Edmonton': 'CA',
  'America/Winnipeg': 'CA',
  'America/Halifax': 'CA',
  'America/New_York': 'US',
  'America/Chicago': 'US',
  'America/Denver': 'US',
  'America/Los_Angeles': 'US',
  'America/Phoenix': 'US',
  'Pacific/Honolulu': 'US',
};

String _fallbackCountry(String language, String timezone) {
  switch (language) {
    case 'de':
      return 'DE';
    case 'fr':
      return 'FR';
    case 'it':
      return 'IT';
    case 'es':
      return 'ES';
    default:
      return timezone.startsWith('America/') ? 'US' : 'GB';
  }
}

/// Ermittelt Land und Sprache ohne Standortberechtigung: Die Zeitzone zeigt,
/// wo das Gerät zuhause ist (auch bei aktivem VPN), das Gebietsschema liefert
/// die Sprache und dient als Ersatz, wenn die Zeitzone nicht weiterhilft.
/// Bei unbekannten Regionen fällt die Erkennung international auf Englisch
/// und passende englischsprachige Quellen zurück.
Future<RegionInfo> detectRegion() async {
  final locale = PlatformDispatcher.instance.locale;
  var language = locale.languageCode.toLowerCase();
  if (!kLanguages.containsKey(language)) language = 'en';

  String timezone = '';
  try {
    // Je nach Paketversion kommt ein String oder ein Objekt mit `identifier`.
    final dynamic tz = await FlutterTimezone.getLocalTimezone();
    timezone = tz is String ? tz : (tz.identifier as String);
  } catch (_) {}

  final localeCountry = locale.countryCode?.toUpperCase();
  var country = _tzCountry[timezone] ??
      (localeCountry != null && kCountries.containsKey(localeCountry)
          ? localeCountry
          : null) ??
      _fallbackCountry(language, timezone);
  if (!kCountries.containsKey(country)) {
    country = _fallbackCountry(language, timezone);
  }
  return RegionInfo(country, language);
}
