import 'dart:ui' show Color;

import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/data/latest_10y.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import 'dates.dart';
import 'state.dart';

/// Schedules the next week of reminders as one-off notifications, with their
/// text worked out now. Rescheduled on every change, so a finished task or a
/// met minimum cancels its own reminder.
class ReminderService {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static const _channel = AndroidNotificationDetails(
    'planner_reminders',
    'Hatırlatmalar',
    channelDescription: 'Günün işi, minimum, teslimler ve pazar planlaması',
    importance: Importance.defaultImportance,
    priority: Priority.defaultPriority,
    icon: 'ic_notification',
    color: Color(0xFFF0894A),
  );

  static Future<void> init() async {
    if (_ready) return;
    tzdata.initializeTimeZones();
    tz.setLocalLocation(tz.getLocation('Europe/Istanbul'));
    await _plugin.initialize(
      const InitializationSettings(android: AndroidInitializationSettings('ic_notification')),
    );
    _ready = true;
  }

  /// Asks for the Android 13+ notification permission. Returns false if refused.
  static Future<bool> requestPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? false;
  }

  static Future<void> test() async {
    await init();
    await _plugin.show(
      9999,
      'Planner',
      'Bildirimler çalışıyor.',
      const NotificationDetails(android: _channel),
    );
  }

  static Future<void> reschedule(AppState s) async {
    try {
      await init();
      await _plugin.cancelAllPendingNotifications(); // not cancelAll: that would take the Now Bar card away
      final r = s.settings.reminders;
      if (!r.enabled) return;
      final now = tz.TZDateTime.now(tz.local);
      final today = DateTime(now.year, now.month, now.day);

      Future<void> at(int id, DateTime day, int minutes, String title, String body) async {
        final when = tz.TZDateTime(tz.local, day.year, day.month, day.day, minutes ~/ 60, minutes % 60);
        if (!when.isAfter(now)) return;
        await _plugin.zonedSchedule(
          id,
          title,
          body,
          when,
          const NotificationDetails(android: _channel),
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
        );
      }

      for (var i = 0; i < 8; i++) {
        final day = addDays(today, i);
        final key = ymd(day);
        final base = i * 10;

        // The evening's task and minimum are Now Bar cards when that is on (LessonLive.kt).
        final live = r.nowBar;

        // 1. Today's task
        final open = s.tasksFor(key).where((t) => !t.done).toList();
        final carried = i == 0 ? s.carried().length : 0;
        if (open.isNotEmpty && live) {
          // shown as a card
        } else if (open.isNotEmpty) {
          final more = open.length > 1 ? ' (+${open.length - 1})' : '';
          await at(base + 1, day, r.taskTimes[dayGroup(day)] ?? 1050, 'Günün işi',
              '${open.first.task.title}$more${carried > 0 ? ' · dünden $carried iş' : ''}');
        } else if (s.tasksFor(key).isEmpty) {
          final note = s.noteFor(key);
          await at(base + 1, day, r.taskTimes[dayGroup(day)] ?? 1050, 'Bugün yalnızca minimum',
              note.isNotEmpty ? note : _minimumText(s, key));
        }

        // 2. Evening minimum check, only while it is not met
        if (r.minimum && !live && !s.minimumMet(key)) {
          await at(base + 2, day, r.minimumTime, 'Minimum bitmedi', 'Kalan: ${_minimumText(s, key)}');
        }

        // 3. Sunday planning
        if (r.sunday && day.weekday == DateTime.sunday) {
          await at(base + 3, day, r.sundayTime, 'Haftayı planla',
              'Claude ile gelecek haftanın planını yap; uygulama yeni planı çeker.');
        }
      }

      // 4. School exams from e-Okul: the evening before, at 19:00
      if (r.deadlines) {
        var id = 400;
        for (final e in s.school.upcomingExams(days: 30)) {
          final day = addDays(parseYmd(e.date), -1);
          if (daysBetween(today, day) < 0) continue;
          await at(id++, day, 19 * 60, 'Yarın sınav', e.title);
          if (id > 460) break;
        }
      }

      // 5. Deadlines: 7 days and 1 day before the start, at 09:00
      if (r.deadlines) {
        var id = 200;
        for (final d in s.plan.deadlines) {
          if (d.start == null) continue;
          final start = parseYmd(d.start!);
          for (final before in const [7, 1]) {
            final day = addDays(start, -before);
            if (daysBetween(today, day) < 0 || daysBetween(today, day) > 30) continue;
            await at(id++, day, 9 * 60, before == 1 ? 'Yarın teslim' : '1 hafta kaldı',
                '${d.title} · ${d.label.isNotEmpty ? d.label : rangeLabel(d.start, d.end)}');
          }
        }
      }
    } catch (_) {
      // Reminders must never break the app.
    }
  }

  static String _minimumText(AppState s, String key) {
    final parts = [
      for (final m in s.minItems(key))
        if (!m.done) m.kind == 'goal' ? '${m.name} ${m.target - m.count}' : m.name,
    ];
    return parts.isEmpty ? 'tamam' : parts.join(', ');
  }
}
