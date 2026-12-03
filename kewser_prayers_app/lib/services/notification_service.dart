import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_all.dart' as tz_data;

import '../models/prayer_schedule.dart';

class NotificationService {
  NotificationService._();
  static final instance = NotificationService._();

  final FlutterLocalNotificationsPlugin _plugin = FlutterLocalNotificationsPlugin();
  bool _initialized = false;

  static const _channelId = 'kewser_athan_channel_v1';
  static const _channelName = 'Athan Notifications';
  static const _channelDesc = 'Prayer time notifications with Athan sound for Kewser Linz';

  Future<void> init() async {
    if (_initialized) return;
    tz_data.initializeTimeZones();

    const androidInit = AndroidInitializationSettings('@mipmap/ic_launcher');
    const iosInit = DarwinInitializationSettings(
      requestAlertPermission: true,
      requestBadgePermission: true,
      requestSoundPermission: true,
    );

    await _plugin.initialize(
      settings: const InitializationSettings(
        android: androidInit,
        iOS: iosInit,
      ),
    );
    _initialized = true;
  }

  Future<void> requestPermissions() async {
    final android = _plugin.resolvePlatformSpecificImplementation<
        AndroidFlutterLocalNotificationsPlugin>();
    if (android != null) {
      await android.requestNotificationsPermission();
      await android.requestExactAlarmsPermission();
    }

    final ios = _plugin.resolvePlatformSpecificImplementation<
        IOSFlutterLocalNotificationsPlugin>();
    if (ios != null) {
      await ios.requestPermissions(alert: true, badge: true, sound: true);
    }
  }

  Future<Map<PrayerName, bool>> loadEnabledMap() async {
    final prefs = await SharedPreferences.getInstance();
    final map = <PrayerName, bool>{};
    for (final p in PrayerName.values) {
      map[p] = prefs.getBool('athan_${p.name}') ?? p.defaultAthanEnabled;
    }
    return map;
  }

  Future<void> setPrayerEnabled(PrayerName prayer, bool enabled) async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool('athan_${prayer.name}', enabled);
  }

  NotificationDetails _athanDetails() {
    const androidDetails = AndroidNotificationDetails(
      _channelId,
      _channelName,
      channelDescription: _channelDesc,
      importance: Importance.max,
      priority: Priority.high,
      sound: RawResourceAndroidNotificationSound('athan'),
      playSound: true,
      audioAttributesUsage: AudioAttributesUsage.alarm,
      category: AndroidNotificationCategory.alarm,
    );

    const iosDetails = DarwinNotificationDetails(
      presentAlert: true,
      presentBadge: true,
      presentSound: true,
      sound: 'athan.wav',
      interruptionLevel: InterruptionLevel.timeSensitive,
    );

    return const NotificationDetails(android: androidDetails, iOS: iosDetails);
  }

  /// Schedules the next 7 days of enabled prayer notifications.
  /// 7 days * up to 6 prayers = max 42 pending notifications (within iOS 64 limit).
  Future<int> scheduleUpcoming(
    PrayerSchedule schedule,
    Map<PrayerName, bool> enabledMap,
  ) async {
    await init();
    await _plugin.cancelAll();

    final now = schedule.nowInVienna();
    final details = _athanDetails();
    int scheduledCount = 0;

    for (int dayOffset = 0; dayOffset < 7; dayOffset++) {
      final date = now.add(Duration(days: dayOffset));
      final entries = schedule.getTimesForDate(date);
      for (final entry in entries) {
        if (!(enabledMap[entry.prayer] ?? false)) continue;
        if (!entry.time.isAfter(now)) continue;

        final id = dayOffset * 10 + entry.prayer.index;
        try {
          await _plugin.zonedSchedule(
            id: id,
            title: '${entry.prayer.label} · Kewser Linz',
            body: 'It is time for ${entry.prayer.label} (${entry.formattedTime})',
            scheduledDate: entry.time,
            notificationDetails: details,
            androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          );
          scheduledCount++;
        } catch (e) {
          debugPrint('Failed to schedule ${entry.prayer.label}: $e');
        }
      }
    }
    return scheduledCount;
  }

  Future<void> showTestAthan() async {
    await init();
    await _plugin.show(
      id: 999,
      title: 'Athan Test · Kewser Linz',
      body: 'Athan notification sound is working.',
      notificationDetails: _athanDetails(),
    );
  }
}
