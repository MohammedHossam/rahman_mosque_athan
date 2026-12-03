import 'dart:async';
import 'package:material_ui/material_ui.dart';

import 'models/prayer_schedule.dart';
import 'services/notification_service.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await NotificationService.instance.init();
  runApp(const KewserPrayersApp());
}

class KewserPrayersApp extends StatelessWidget {
  const KewserPrayersApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Kewser Linz',
      debugShowCheckedModeBanner: false,
      theme: ThemeData(
        useMaterial3: true,
        brightness: Brightness.dark,
        colorScheme: ColorScheme.fromSeed(
          seedColor: const Color(0xFF0E6B50),
          brightness: Brightness.dark,
          surface: const Color(0xFF0C1714),
        ),
        scaffoldBackgroundColor: const Color(0xFF08110E),
      ),
      home: const PrayerTimesScreen(),
    );
  }
}

class PrayerTimesScreen extends StatefulWidget {
  const PrayerTimesScreen({super.key});

  @override
  State<PrayerTimesScreen> createState() => _PrayerTimesScreenState();
}

class _PrayerTimesScreenState extends State<PrayerTimesScreen> {
  PrayerSchedule? _schedule;
  Map<PrayerName, bool> _enabledMap = {};
  DateTime _selectedDate = DateTime.now();
  Timer? _ticker;
  int _scheduledCount = 0;

  @override
  void initState() {
    super.initState();
    _bootstrap();
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  Future<void> _bootstrap() async {
    final schedule = await PrayerSchedule.load();
    await NotificationService.instance.requestPermissions();
    final enabled = await NotificationService.instance.loadEnabledMap();
    final count = await NotificationService.instance.scheduleUpcoming(schedule, enabled);

    if (!mounted) return;
    setState(() {
      _schedule = schedule;
      _enabledMap = enabled;
      _selectedDate = schedule.nowInVienna();
      _scheduledCount = count;
    });
  }

  Future<void> _togglePrayer(PrayerName prayer) async {
    final schedule = _schedule;
    if (schedule == null) return;
    final next = !(_enabledMap[prayer] ?? false);
    setState(() => _enabledMap[prayer] = next);
    await NotificationService.instance.setPrayerEnabled(prayer, next);
    final count = await NotificationService.instance.scheduleUpcoming(schedule, _enabledMap);
    if (mounted) {
      setState(() => _scheduledCount = count);
    }
  }

  String _formatCountdown(Duration d) {
    final totalSeconds = d.inSeconds.clamp(0, 86400 * 2);
    final h = (totalSeconds ~/ 3600).toString().padLeft(2, '0');
    final m = ((totalSeconds % 3600) ~/ 60).toString().padLeft(2, '0');
    final s = (totalSeconds % 60).toString().padLeft(2, '0');
    return '$h:$m:$s';
  }

  String _formatDateLabel(DateTime d) {
    const weekdays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${weekdays[d.weekday - 1]}, ${d.day} ${months[d.month - 1]} ${d.year}';
  }

  @override
  Widget build(BuildContext context) {
    final schedule = _schedule;
    if (schedule == null) {
      return const Scaffold(
        body: Center(child: CircularProgressIndicator()),
      );
    }

    final now = schedule.nowInVienna();
    final entries = schedule.getTimesForDate(_selectedDate);
    final nextPrayer = schedule.getNextPrayer();
    final isToday = _selectedDate.year == now.year &&
        _selectedDate.month == now.month &&
        _selectedDate.day == now.day;

    return Scaffold(
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Kewser Moschee',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 20),
            ),
            Text(
              'Linz, Austria',
              style: TextStyle(fontSize: 12, color: Color(0xFF9AB8AD)),
            ),
          ],
        ),
        actions: [
          IconButton(
            tooltip: 'Test Athan Notification',
            icon: const Icon(Icons.notifications_active_outlined, color: Color(0xFFD9B45B)),
            onPressed: () async {
              await NotificationService.instance.showTestAthan();
              if (!context.mounted) return;
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(content: Text('Sent test Athan notification')),
              );
            },
          ),
        ],
      ),
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(
            children: [
              if (nextPrayer != null)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      colors: [Color(0xFF104B3A), Color(0xFF0A2E24)],
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                    ),
                    borderRadius: BorderRadius.circular(20),
                    border: Border.all(color: const Color(0xFF1F6A53)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Text(
                        'NEXT PRAYER',
                        style: TextStyle(
                          fontSize: 11,
                          letterSpacing: 1.4,
                          color: Color(0xFFD9B45B),
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            nextPrayer.prayer.label,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          Text(
                            nextPrayer.formattedTime,
                            style: const TextStyle(
                              fontSize: 28,
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFD9B45B),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Text(
                        'In ${_formatCountdown(nextPrayer.time.difference(now))} · $_scheduledCount Athan alerts scheduled',
                        style: const TextStyle(fontSize: 13, color: Color(0xFFB5CEC4)),
                      ),
                    ],
                  ),
                ),
              const SizedBox(height: 14),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  IconButton(
                    icon: const Icon(Icons.chevron_left),
                    onPressed: () => setState(() {
                      _selectedDate = _selectedDate.subtract(const Duration(days: 1));
                    }),
                  ),
                  GestureDetector(
                    onTap: () => setState(() => _selectedDate = now),
                    child: Column(
                      children: [
                        Text(
                          _formatDateLabel(_selectedDate),
                          style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 15),
                        ),
                        if (!isToday)
                          const Text(
                            'Tap to return to today',
                            style: TextStyle(fontSize: 11, color: Color(0xFFD9B45B)),
                          ),
                      ],
                    ),
                  ),
                  IconButton(
                    icon: const Icon(Icons.chevron_right),
                    onPressed: () => setState(() {
                      _selectedDate = _selectedDate.add(const Duration(days: 1));
                    }),
                  ),
                ],
              ),
              const SizedBox(height: 8),
              Expanded(
                child: ListView.separated(
                  itemCount: entries.length,
                  separatorBuilder: (_, _) => const SizedBox(height: 10),
                  itemBuilder: (context, index) {
                    final entry = entries[index];
                    final isNext = nextPrayer != null &&
                        entry.prayer == nextPrayer.prayer &&
                        entry.time == nextPrayer.time;
                    final athanOn = _enabledMap[entry.prayer] ?? false;

                    return Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                      decoration: BoxDecoration(
                        color: isNext ? const Color(0xFF12362B) : const Color(0xFF0F1D19),
                        borderRadius: BorderRadius.circular(14),
                        border: Border.all(
                          color: isNext ? const Color(0xFFD9B45B) : const Color(0xFF1A2E27),
                        ),
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  entry.prayer.label,
                                  style: TextStyle(
                                    fontSize: 17,
                                    fontWeight: FontWeight.w600,
                                    color: isNext ? const Color(0xFFD9B45B) : Colors.white,
                                  ),
                                ),
                                Text(
                                  entry.prayer.germanLabel,
                                  style: const TextStyle(fontSize: 12, color: Color(0xFF8AA59B)),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            entry.formattedTime,
                            style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: isNext ? const Color(0xFFD9B45B) : Colors.white,
                            ),
                          ),
                          const SizedBox(width: 12),
                          IconButton(
                            tooltip: athanOn ? 'Athan enabled' : 'Athan muted',
                            icon: Icon(
                              athanOn ? Icons.volume_up_rounded : Icons.volume_off_rounded,
                              color: athanOn ? const Color(0xFFD9B45B) : const Color(0xFF566E66),
                            ),
                            onPressed: () => _togglePrayer(entry.prayer),
                          ),
                        ],
                      ),
                    );
                  },
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
