import 'dart:convert';

import 'package:home_widget/home_widget.dart';

import 'dates.dart';
import 'live.dart';
import 'state.dart';
import 'subjects.dart';

/// Hands a snapshot to the home-screen widgets. The widgets pick "today"
/// themselves, so they stay right after midnight without the app running.
class WidgetBridge {
  static const _pkg = 'com.formulasea.planner';
  static const providers = ['TodayWidget', 'CountdownWidget', 'TytWidget', 'WeekWidget', 'NextWidget'];

  static Future<void> update(AppState s) async {
    try {
      final today = dateOnly(clock());
      final monday = mondayOf(today);
      final days = <String, dynamic>{};
      for (var i = -7; i < 21; i++) {
        final d = addDays(monday, i);
        final key = ymd(d);
        final tasks = s.tasksFor(key);
        days[key] = {
          'tasks': tasks
              .map((t) => {
                    'id': t.id,
                    'title': t.task.title,
                    'subject': t.task.subject,
                    'key': subjectKey('${t.task.subject} ${t.task.title}'),
                    'art': artFor(t.task.subject, t.task.title),
                    'done': t.done,
                  })
              .toList(),
          'note': s.noteFor(key),
          'min': s.minItems(key).map((m) => m.toJson()).toList(),
        };
      }
      final r = s.settings.reminders;
      final snapshot = {
        'generated': clock().toIso8601String(),
        'theme': s.widgetThemeName,
        'nowBar': r.enabled && r.nowBar,
        'minimumOn': r.minimum,
        'minimumTime': r.minimumTime,
        'taskTimes': r.taskTimes,
        'carry': s.settings.carryOver,
        'days': days,
        'exams': s
            .examsAhead(days: 200)
            .map((e) => {'name': e.name, 'date': e.date, 'key': e.key, 'art': subjectArt(e.key)})
            .toList(),
        'deadlines': s.plan.deadlines
            .where((d) => d.start != null)
            .map((d) => {'title': d.title, 'start': d.start, 'end': d.end ?? d.start})
            .toList(),
      };
      await HomeWidget.saveWidgetData<String>('snapshot', jsonEncode(snapshot));
      for (final p in providers) {
        await HomeWidget.updateWidget(qualifiedAndroidName: '$_pkg.$p');
      }
      await LiveBridge.refresh();
    } catch (_) {
      // Widgets are a nice-to-have; never let them break the app.
    }
  }
}
