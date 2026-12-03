import 'package:flutter_test/flutter_test.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import 'package:kewser_prayers/models/prayer_schedule.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('Loads Kewser Linz prayer schedule and computes DST-aware times', () async {
    tz_data.initializeTimeZones();
    final schedule = await PrayerSchedule.load();

    final nov29 = schedule.getTimesForDate(DateTime(2026, 11, 29));
    expect(nov29.length, 6);
    expect(nov29[0].prayer, PrayerName.fajr);
    expect(nov29[0].formattedTime, '06:05');
    expect(nov29[4].prayer, PrayerName.maghrib);
    expect(nov29[4].formattedTime, '16:15');
    expect(nov29[5].prayer, PrayerName.isha);
    expect(nov29[5].formattedTime, '17:55');
  });
}
