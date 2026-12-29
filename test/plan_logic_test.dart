import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:planner/dates.dart';
import 'package:planner/models.dart';
import 'package:planner/subjects.dart';
import 'package:planner/updater.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  tearDown(() => clock = DateTime.now);

  test('Turkish endings after a time', () {
    int at(int h, int m) => h * 60 + m;
    expect(timeDative(at(10, 30)), '10:30’a');
    expect(timeDative(at(16, 20)), '16:20’ye');
    expect(timeDative(at(14, 10)), '14:10’a');
    expect(timeDative(at(15, 0)), '15:00’e');
    expect(timeLocative(at(8, 10)), '08:10’da');
    expect(timeLocative(at(9, 40)), '09:40’ta');
    expect(timeLocative(at(10, 50)), '10:50’de');
  });

  test('subject keys and drawings', () {
    expect(subjectKey('Matematik AA'), 'mat');
    expect(subjectKey('Kurs · Fizik'), 'fizik');
    expect(subjectKey('Türk Dili ve Edebiyatı'), 'tr');
    expect(subjectKey('İngilizce'), 'en');
    expect(subjectKey('Hitabet'), 'diger');
    expect(artFor('Fizik', 'Fizik D.4 · İndüksiyon'), 'physics-d4');
    for (final t in ['Lab: 25 ve 30 °C', 'Kimya R3 tekrarı', 'L\'Hôpital', 'Tarih']) {
      expect(File(artAsset(artFor('Kimya', t))).existsSync(), isTrue, reason: t);
    }
  });

  test('daily items come out of a note', () {
    final d = dailyItems('Yılbaşı akşamı boş. Her gün 20 dk integral (12 Ocak\'a kadar).');
    expect(d.single.name, '20 dk integral');
    expect(dailyItems('Tatil'), isEmpty);
  });

  test('a moved task leaves its day and comes back', () async {
    final s = await planner();
    final t = s.tasksFor('2026-12-29').first;
    s.moveTask(t, '2026-12-30');
    expect(s.tasksFor('2026-12-29').any((x) => x.id == t.id), isFalse);
    expect(s.tasksFor('2026-12-30').any((x) => x.id == t.id), isTrue);
    // It survives saving and loading, as on another phone.
    final again = Progress.fromJson(jsonDecode(jsonEncode(s.progress.toJson())) as Map<String, dynamic>);
    expect(again.taskEdits[t.id]!.fields['date'], '2026-12-30');
  });

  test('taps from the Now Bar and the widgets', () async {
    final s = await planner();
    const day = '2026-12-29';
    final id = s.tasksFor(day).first.id;
    final before = s.minItems(day).first.count;
    s.applyAction({'type': 'count', 'date': day, 'id': 'TYT mat', 'n': 10});
    s.applyAction({'type': 'done', 'date': day, 'id': id});
    s.applyAction({'type': 'review', 'date': day});
    s.applyAction({'type': 'done', 'date': 'x', 'id': id}); // ignored
    expect(s.minItems(day).first.count, before + 10);
    expect(s.tasksFor(day).firstWhere((t) => t.id == id).done, isTrue);
    final second = s.tasksFor(day).firstWhere((t) => !t.done).id;
    s.applyAction({'type': 'tomorrow', 'date': day, 'id': second});
    expect(s.tasksFor('2026-12-30').any((t) => t.id == second), isTrue);
  });

  group('updater', () {
    const ch = MethodChannel('planner/update');
    final apk = List<int>.generate(5000, (i) => i % 251);
    late Directory dir;
    late List<MethodCall> calls;

    String latest(String tag, {int? size}) => jsonEncode({
          'tag_name': tag,
          'assets': [
            {
              'name': 'Planner.apk',
              'browser_download_url': 'https://github.com/x/Planner.apk',
              'size': size ?? apk.length,
              'digest': 'sha256:${sha256.convert(apk)}',
            }
          ],
        });

    Updater make(String body, {bool silent = false}) {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger.setMockMethodCallHandler(ch, (c) async {
        calls.add(c);
        return c.method == 'info' ? {'version': '0.7.0', 'build': 700, 'silent': silent, 'dir': dir.path} : null;
      });
      return Updater(
        repo: () => 'FormulaSea/Planner',
        beforeInstall: () async => calls.add(const MethodCall('saved')),
        client: () => MockClient((r) async =>
            r.url.host == 'api.github.com' ? http.Response(body, 200) : http.Response.bytes(apk, 200)),
      );
    }

    setUp(() {
      SharedPreferences.setMockInitialValues({});
      dir = Directory('${Directory.systemTemp.createTempSync('planner').path}/update');
      calls = [];
    });

    test('downloads a newer version and installs it after saving', () async {
      final u = make(latest('v0.7.1'));
      await u.maybeCheck();
      expect(u.phase, UpdatePhase.ready);
      expect(u.release!.build, 701);
      expect(File('${dir.path}/Planner-0.7.1.apk').lengthSync(), apk.length);
      await u.onBackground(); // Android would have to ask: not in the background
      expect(calls.where((c) => c.method == 'install'), isEmpty);
      await u.install();
      expect(calls.map((c) => c.method), containsAllInOrder(['saved', 'install']));
      expect(calls.last.arguments['sha256'], '${sha256.convert(apk)}');
      expect(calls.last.arguments['byHand'], isTrue);
    });

    test('installs by itself in the background once Android allows it', () async {
      final u = make(latest('v0.8.0'), silent: true);
      await u.maybeCheck();
      await u.onBackground();
      expect(calls.last.method, 'install');
      expect(calls.last.arguments['byHand'], isFalse);
    });

    test('same version, a cut download and a strange answer do nothing', () async {
      final same = make(latest('v0.7.0'));
      await same.maybeCheck();
      expect(same.phase, UpdatePhase.idle);
      final cut = make(latest('v0.7.1', size: apk.length + 1));
      await cut.check(byHand: true);
      expect(cut.phase, UpdatePhase.idle);
      expect(cut.error, 'İndirme yarım kaldı');
      final odd = make('{"message": "x"}');
      await odd.check(byHand: true);
      expect(odd.error, 'Sürüm okunamadı');
    });
  });
}
