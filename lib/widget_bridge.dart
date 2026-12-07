import 'dart:convert';

import 'package:home_widget/home_widget.dart';

import 'dates.dart';
import 'state.dart';

/// Hands a snapshot to the home-screen widgets. The widgets pick "today"
/// themselves, so they stay right after midnight without the app running.
class WidgetBridge {
  static const _pkg = 'com.formulasea.planner';
  static const providers = ['TodayWidget', 'CountdownWidget', 'TytWidget', 'WeekWidget', 'NextWidget'];

  static Future<void> update(AppState s) async {
    try {
      final today = dateOnly(DateTime.now());
      final monday = mondayOf(today);
      final days = <String, dynamic>{};
      for (var i = -7; i < 21; i++) {
        final d = addDays(monday, i);
        final key = ymd(d);
        final tasks = s.tasksFor(key);
        days[key] = {
          'tasks': tasks.map((t) => {'title': t.task.title, 'subject': t.task.subject, 'done': t.done}).toList(),
          'note': s.noteFor(key),
          'goals': s.settings.goals
              .map((g) => {'name': g.name, 'target': s.targetFor(g, key), 'count': s.countFor(g, key)})
              .toList(),
          'review': s.reviewDone(key),
          'minMet': s.minimumMet(key),
        };
      }
      final snapshot = {
        'generated': DateTime.now().toIso8601String(),
        'theme': s.widgetThemeName,
        'reviewMinutes': s.settings.reviewMinutes,
        'carry': s.settings.carryOver,
        'days': days,
        'deadlines': s.plan.deadlines
            .where((d) => d.start != null)
            .map((d) => {
                  'title': d.title,
                  'start': d.start,
                  'end': d.end ?? d.start,
                  'label': d.label.isNotEmpty ? d.label : rangeLabel(d.start, d.end),
                })
            .toList(),
      };
      await HomeWidget.saveWidgetData<String>('snapshot', jsonEncode(snapshot));
      for (final p in providers) {
        await HomeWidget.updateWidget(qualifiedAndroidName: '$_pkg.$p');
      }
    } catch (_) {
      // Widgets are a nice-to-have; never let them break the app.
    }
  }
}
