import 'dart:convert';
import 'package:flutter/services.dart' show rootBundle;
import 'package:timezone/timezone.dart' as tz;

enum PrayerName {
  fajr('Fajr', 'Morgengebet', true),
  sunrise('Sunrise', 'Sonnenaufgang', false),
  dhuhr('Dhuhr', 'Mittagsgebet', true),
  asr('Asr', 'Nachmittagsgebet', true),
  maghrib('Maghrib', 'Abendgebet', true),
  isha('Isha', 'Nachtgebet', true);

  const PrayerName(this.label, this.germanLabel, this.defaultAthanEnabled);
  final String label;
  final String germanLabel;
  final bool defaultAthanEnabled;
}

class PrayerTimeEntry {
  const PrayerTimeEntry({
    required this.prayer,
    required this.time,
  });

  final PrayerName prayer;
  final tz.TZDateTime time;

  String get formattedTime {
    final h = time.hour.toString().padLeft(2, '0');
    final m = time.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class PrayerSchedule {
  PrayerSchedule._(this._months, this._vienna);

  final Map<String, List<Map<String, dynamic>>> _months;
  final tz.Location _vienna;

  static const _monthKeys = [
    'january',
    'february',
    'march',
    'april',
    'may',
    'june',
    'july',
    'august',
    'september',
    'october',
    'november',
    'december',
  ];

  /// Months whose base JSON values are stored in CET (UTC+1).
  static const _cetBaseMonths = {1, 2, 3, 11, 12};

  static Future<PrayerSchedule> load() async {
    final raw = await rootBundle.loadString('assets/kewser_linz_prayers.json');
    final decoded = jsonDecode(raw) as Map<String, dynamic>;
    final rawMonths = decoded['months'] as Map<String, dynamic>;

    final months = <String, List<Map<String, dynamic>>>{};
    for (final key in _monthKeys) {
      final list = rawMonths[key] as List<dynamic>;
      months[key] = list.cast<Map<String, dynamic>>();
    }

    final vienna = tz.getLocation('Europe/Vienna');
    return PrayerSchedule._(months, vienna);
  }

  tz.TZDateTime nowInVienna() => tz.TZDateTime.now(_vienna);

  List<PrayerTimeEntry> getTimesForDate(DateTime date) {
    final key = _monthKeys[date.month - 1];
    final days = _months[key]!;
    final index = (date.day - 1).clamp(0, days.length - 1);
    final row = days[index];

    final baseOffsetHours = _cetBaseMonths.contains(date.month) ? 1 : 2;
    final noonVienna = tz.TZDateTime(_vienna, date.year, date.month, date.day, 12);
    final actualOffsetHours = noonVienna.timeZoneOffset.inHours;
    final dstDeltaHours = actualOffsetHours - baseOffsetHours;

    tz.TZDateTime parseTime(String hhmm) {
      final parts = hhmm.split(':');
      final hour = int.parse(parts[0]) + dstDeltaHours;
      final minute = int.parse(parts[1]);
      return tz.TZDateTime(_vienna, date.year, date.month, date.day, hour, minute);
    }

    return [
      PrayerTimeEntry(prayer: PrayerName.fajr, time: parseTime(row['fajr'] as String)),
      PrayerTimeEntry(prayer: PrayerName.sunrise, time: parseTime(row['sunrise'] as String)),
      PrayerTimeEntry(prayer: PrayerName.dhuhr, time: parseTime(row['dhuhr'] as String)),
      PrayerTimeEntry(prayer: PrayerName.asr, time: parseTime(row['asr'] as String)),
      PrayerTimeEntry(prayer: PrayerName.maghrib, time: parseTime(row['maghrib'] as String)),
      PrayerTimeEntry(prayer: PrayerName.isha, time: parseTime(row['isha'] as String)),
    ];
  }

  PrayerTimeEntry? getNextPrayer() {
    final now = nowInVienna();
    for (final entry in getTimesForDate(now)) {
      if (entry.time.isAfter(now)) return entry;
    }
    final tomorrow = now.add(const Duration(days: 1));
    final tomorrowTimes = getTimesForDate(tomorrow);
    return tomorrowTimes.isNotEmpty ? tomorrowTimes.first : null;
  }
}
