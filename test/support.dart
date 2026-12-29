import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:planner/dates.dart';
import 'package:planner/eokul/school_data.dart';
import 'package:planner/eokul/school_store.dart';
import 'package:planner/eokul/sync.dart';
import 'package:planner/state.dart';
import 'package:planner/theme.dart';
import 'package:planner/updater.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// A ready AppState with the plan and the timetable of test/fixtures, at a fixed time.
/// Set PLANNER_SHOTS to a folder to also get pictures of the screens.
Future<AppState> planner({DateTime? now, Map<String, dynamic>? progress}) async {
  final at = now ?? DateTime(2026, 12, 29, 9, 58);
  clock = () => at;
  SharedPreferences.setMockInitialValues({
    'plan': File('test/fixtures/plan.json').readAsStringSync(),
    'schoolTimetable': File('test/fixtures/timetable.json').readAsStringSync(),
    'progress': jsonEncode(progress ?? {}),
    'settings': jsonEncode({'theme': 'light', 'reminders': {'enabled': false}}),
  });
  final s = AppState();
  await s.init();
  return s;
}

/// Four subjects with averages, as e-Okul gives them (made-up numbers).
void addGrades(SchoolStore s) {
  s.lastSyncAt = clock().subtract(const Duration(hours: 2));
  s.grades = [
    for (final (n, a) in const [('MATEMATİK', 88.0), ('FİZİK', 84.0), ('KİMYA', 91.0), ('TARİH', 79.0)])
      SubjectGrades(n, [GradeItem('S1', a)], a),
  ];
  s.pages['x'] = SPage(key: 'x', title: 'Notlar', url: '', at: clock(), tables: const []);
  // ignore: invalid_use_of_protected_member, invalid_use_of_visible_for_testing_member
  s.notifyListeners();
}

Widget app(AppState s, Widget child, {Updater? updater}) => MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: s),
        ChangeNotifierProvider.value(value: s.school),
        ChangeNotifierProvider(create: (_) => SchoolSync(s.school)),
        ChangeNotifierProvider(
            create: (_) => updater ?? Updater(repo: () => s.settings.repo, beforeInstall: () async {})),
      ],
      child: Builder(
        builder: (context) => MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: buildTheme(PC.byName(context.select<AppState, String>((x) => x.settings.theme))),
          home: child,
        ),
      ),
    );

Future<void> loadFonts() async {
  for (final (family, files) in const [
    ('Inter', ['Inter-Regular', 'Inter-Medium', 'Inter-SemiBold']),
    ('JetBrainsMono', ['JetBrainsMono-Medium', 'JetBrainsMono-SemiBold']),
  ]) {
    final l = FontLoader(family);
    for (final f in files) {
      l.addFont(Future.value(ByteData.sublistView(File('assets/fonts/$f.ttf').readAsBytesSync())));
    }
    await l.load();
  }
}

/// A phone-sized window, 390 wide.
void phone(WidgetTester t, {double height = 844}) {
  t.view.devicePixelRatio = 2;
  t.view.physicalSize = Size(780, height * 2);
  addTearDown(t.view.reset);
}

/// Lets pictures and icons load.
Future<void> settle(WidgetTester t) async {
  await t.pump();
  await t.runAsync(() async {
    for (final e in find.byType(Image).evaluate()) {
      await precacheImage((e.widget as Image).image, e);
    }
    await Future<void>.delayed(const Duration(milliseconds: 60));
  });
  await t.pump(const Duration(milliseconds: 600));
  await t.pump(const Duration(milliseconds: 600));
}

Future<void> shot(WidgetTester t, String name) async {
  final dir = Platform.environment['PLANNER_SHOTS'];
  if (dir == null) return;
  await expectLater(find.byType(MaterialApp), matchesGoldenFile('$dir/$name.png'));
}
