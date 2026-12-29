import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/main.dart';
import 'package:planner/screens/today.dart';
import 'package:planner/state.dart';

import 'support.dart';

/// Saving and pushing wait a few seconds; lets those timers run out.
void screenTest(String name, Future<void> Function(WidgetTester t) body) => testWidgets(name, (t) async {
      await body(t);
      await t.pump(const Duration(seconds: 7));
    });

void main() {
  setUpAll(loadFonts);

  Future<AppState> open(WidgetTester t, {double height = 844, DateTime? now, Map<String, dynamic>? progress}) async {
    phone(t, height: height);
    final s = (await t.runAsync(() => planner(now: now, progress: progress)))!;
    await t.pumpWidget(app(s, const Shell()));
    await settle(t);
    return s;
  }

  Future<void> tab(WidgetTester t, String name) async {
    await t.tap(find.text(name).last);
    await settle(t);
  }

  screenTest('today: next task, the rest, exams, minimum, lessons', (t) async {
    await open(t, height: 1420);
    expect(find.text('Günaydın, Kerem'), findsOneWidget);
    expect(find.text('Lab: 25 ve 30 °C'), findsOneWidget);
    expect(find.text('Fizik D.4 · İndüksiyon'), findsOneWidget);
    expect(find.text('20 dk integral'), findsOneWidget);
    expect(find.text('12 Ocak’a kadar her gün'), findsNothing); // the plan's own apostrophe is kept
    expect(find.text('0 / 4 tamam'), findsOneWidget);
    expect(find.text('Şimdi Kimya'), findsOneWidget);
    expect(find.text('10:30’a kadar'), findsOneWidget);
    await shot(t, 'today');
  });

  screenTest('today: one tap counts, ticks and moves', (t) async {
    final s = await open(t, height: 1420);
    await t.tap(find.text('+10').first);
    await t.pump();
    expect(find.text('10 / 30'), findsOneWidget);
    await t.tap(find.text('Yarına at'));
    await settle(t);
    expect(s.tasksFor('2026-12-29').map((x) => x.task.title), ['Fizik D.4 · İndüksiyon']);
    expect(s.tasksFor('2026-12-30').length, 2);
    await t.tap(find.text('Geri al'));
    await settle(t);
    expect(s.tasksFor('2026-12-29').length, 2);
    await t.tap(find.text('Öne al'));
    await settle(t);
    expect(s.tasksFor('2026-12-29').first.task.title, 'Fizik D.4 · İndüksiyon');
  });

  screenTest('today: everything done lights the lantern', (t) async {
    final s = await open(t, height: 1300, now: DateTime(2026, 12, 29, 22), progress: {
      'days': {
        '2026-12-29': {'counts': {'TYT mat': 30, 'Geometri': 10}, 'review': true, 'ticks': ['20 dk integral']},
      },
      'done': {'2026-12-29#1': '2026-12-29', '2026-12-29#2': '2026-12-29'},
    });
    expect(s.dayLit('2026-12-29'), isTrue);
    expect(find.text('Bugün bitti'), findsOneWidget);
    expect(find.text('İki iş de, minimum da tamam'), findsOneWidget);
    expect(find.text('Lab: 10, 15, 20 °C'), findsOneWidget); // tomorrow
    await shot(t, 'today-done');
  });

  screenTest('today: work left from yesterday, plum', (t) async {
    final s = await open(t, height: 1620, now: DateTime(2026, 12, 30, 9, 58), progress: {
      'done': {'2026-12-29#1': '2026-12-29', '2026-12-07#1': '2026-12-08'},
    });
    s.setTheme('plum');
    await settle(t);
    expect(find.text('dünden 1 iş'), findsOneWidget);
    await shot(t, 'today-plum');
    await t.tap(find.text('Bugüne al'));
    await settle(t);
    expect(s.carried(), isEmpty);
    expect(s.tasksFor('2026-12-30').length, 2);
  });

  screenTest('week, homework, settings', (t) async {
    await open(t, height: 1520, progress: {
      'days': {
        '2026-12-28': {'counts': {'TYT mat': 30, 'Geometri': 10}, 'review': true},
      },
    });
    await tab(t, 'Hafta');
    expect(find.text('28 Aralık – 3 Ocak'), findsOneWidget);
    expect(find.text('Haftaya'), findsOneWidget);
    await shot(t, 'week');
    await tab(t, 'Ödevler');
    expect(find.text('6 gün'), findsOneWidget);
    expect(find.text('Üzerinde çalıştığın'), findsOneWidget);
    expect(find.text('20 gün'), findsOneWidget);
    expect(find.text('2. yazılılar'), findsNothing);
    await shot(t, 'work');
    await tab(t, 'Ayarlar');
    await shot(t, 'settings');
    for (final p in ['Günlük hedefler', 'Dersler', 'Hatırlatmalar', 'Widget’lar', 'Plan ve yedek', 'Güncelleme']) {
      await t.tap(find.text(p));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
      await settle(t);
      await shot(t, 'settings-$p');
      await t.tap(find.bySemanticsLabel('Geri'));
      await t.pump();
      await t.pump(const Duration(seconds: 1));
    }
  });

  screenTest('school', (t) async {
    final s = await open(t, height: 1080);
    addGrades(s.school);
    await tab(t, 'Okul');
    expect(find.text('Bugünkü dersler'), findsOneWidget);
    expect(find.text('Matematik, 2 ders'), findsOneWidget);
    expect(find.text('Ders ortalamaları'), findsOneWidget);
    await shot(t, 'school');
    await t.tap(find.text('Program'));
    await settle(t);
    await shot(t, 'school-program');
  });

  screenTest('edit sheet moves a task to another day', (t) async {
    final s = await open(t);
    await t.tap(find.bySemanticsLabel('Düzenle, taşı ya da sil'));
    await t.pump();
    await t.pump(const Duration(seconds: 1));
    await settle(t);
    await shot(t, 'sheet');
    await t.tap(find.text('31'));
    await t.pump();
    await t.tap(find.text('Kaydet'));
    await t.pump(const Duration(seconds: 1));
    expect(s.tasksFor('2026-12-31').length, 2);
    expect(s.tasksFor('2026-12-29').length, 1);
  });

  screenTest('narrow phone, large text: nothing overflows', (t) async {
    phone(t);
    t.view.physicalSize = const Size(720, 5200);
    t.platformDispatcher.textScaleFactorTestValue = 1.3;
    addTearDown(t.platformDispatcher.clearTextScaleFactorTestValue);
    final s = (await t.runAsync(planner))!;
    await t.pumpWidget(app(s, const Shell()));
    await settle(t);
    await shot(t, 'narrow');
    for (final n in ['Hafta', 'Okul', 'Ödevler', 'Ayarlar']) {
      await tab(t, n);
    }
  });

  test('greeting', () {
    expect(greeting(DateTime(2026, 1, 1, 7), 'Kerem'), 'Günaydın, Kerem');
    expect(greeting(DateTime(2026, 1, 1, 20), ''), 'İyi akşamlar');
  });
}
