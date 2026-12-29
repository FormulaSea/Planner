import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../dates.dart';
import '../subjects.dart';
import 'school_data.dart';

/// e-Okul data kept on the phone. Nothing here leaves the phone unless the
/// user turns on [share], and then only [summary] (no TC, no name, no raw pages).
class SchoolStore extends ChangeNotifier {
  static const _kData = 'school';
  static const _kTc = 'eokulTc';
  static const _kNo = 'eokulNo';
  static const eokulUrl = 'https://e-okul.meb.gov.tr/';

  /// The page the official VBS app opens: e-Devlet's student list, from which
  /// "Veli Bilgilendirme Sistemine Bağlan" leads into e-Okul. The e-Devlet
  /// session lives in the WebView's cookies, so it survives app restarts.
  static const edevletUrl = 'https://www.turkiye.gov.tr/ogrenci-bilgi-sistemi';

  SharedPreferences? _prefs;
  FlutterSecureStorage? _secure;

  final Map<String, SPage> pages = {};
  DateTime? lastRefresh;
  bool share = false;
  int limitUnexcused = 10;
  int limitTotal = 30;
  String? tc;
  String? schoolNo;

  /// 'edevlet' (default: session kept, automatic refresh) or 'eokul' (TC + school no + code).
  String method = 'edevlet';
  bool autoSync = true;

  /// Current lesson and time left as a Live Update (Samsung Now Bar).
  bool lockScreenLessons = true;

  /// The school number of the student picked on the e-Devlet list.
  String? studentNo;

  /// Links found in the e-Okul VBS menu on the last refresh: {'text', 'path'}.
  List<Map<String, String>> menu = const [];

  /// Timetable written by Claude (data/timetable.json); wins over e-Okul's.
  Map<int, List<Lesson>> manualTimetable = const {};
  String? _manualRaw;

  /// Weekly hours set by hand in settings, by norm(subject).
  Map<String, int> hourOverrides = {};

  /// Weekly hours from data/timetable.json "hours", by subject name.
  Map<String, int> _jsonHours = {};

  /// What the last automatic refresh visited: {'label', 'path', 'result'}.
  List<Map<String, String>> lastReport = const [];

  DateTime? lastSyncAt;
  String? lastSyncError;
  bool loginNeeded = false;

  String get startUrl => method == 'eokul' ? eokulUrl : edevletUrl;
  bool get connectedOnce => lastSyncAt != null || studentNo != null;

  /// Called after anything changes; [pushNeeded] when progress.json should be rewritten.
  void Function(bool pushNeeded)? onChanged;

  Future<void> load(SharedPreferences prefs, FlutterSecureStorage secure) async {
    _prefs = prefs;
    _secure = secure;
    final raw = prefs.getString(_kData);
    if (raw != null) {
      try {
        final j = jsonDecode(raw) as Map<String, dynamic>;
        for (final p in (j['pages'] as List? ?? const [])) {
          final page = SPage.fromJson(Map<String, dynamic>.from(p as Map));
          pages[page.key] = page;
        }
        lastRefresh = DateTime.tryParse('${j['lastRefresh']}');
        share = j['share'] == true;
        limitUnexcused = (j['limitUnexcused'] as num?)?.toInt() ?? 10;
        limitTotal = (j['limitTotal'] as num?)?.toInt() ?? 30;
        method = (j['method'] as String?) ?? 'edevlet';
        autoSync = j['autoSync'] != false;
        lockScreenLessons = j['lockScreenLessons'] != false;
        studentNo = j['studentNo'] as String?;
        menu = [
          for (final m in (j['menu'] as List? ?? const []))
            {for (final e in (m as Map).entries) '${e.key}': '${e.value}'}
        ];
        hourOverrides = {
          for (final e in ((j['hourOverrides'] as Map?) ?? const {}).entries) '${e.key}': (e.value as num).toInt()
        };
        lastReport = [
          for (final m in (j['lastReport'] as List? ?? const []))
            {for (final e in (m as Map).entries) '${e.key}': '${e.value}'}
        ];
        lastSyncAt = DateTime.tryParse('${j['lastSyncAt']}');
        lastSyncError = j['lastSyncError'] as String?;
        loginNeeded = j['loginNeeded'] == true;
      } catch (_) {
        pages.clear();
      }
    }
    final tt = prefs.getString('schoolTimetable');
    if (tt != null) _applyTimetable(tt);
    try {
      tc = await secure.read(key: _kTc);
      schoolNo = await secure.read(key: _kNo);
    } catch (_) {}
    _recompute();
    _syncLessons();
  }

  static const _lessons = MethodChannel('planner/lessons');

  /// Hands the timetable (with bell times) to the native Live Update.
  Future<void> _syncLessons() async {
    try {
      await _lessons.invokeMethod<void>('sync', {
        'json': _manualRaw ?? '',
        'keys': jsonEncode({
          for (final day in (jsonDecode(_manualRaw ?? '{}') as Map)['days']?.values ?? const [])
            for (final n in day as List) '$n'.trim(): subjectKey('$n'),
        }),
        'enabled': lockScreenLessons && manualTimetable.isNotEmpty && hasBells,
      });
    } catch (_) {}
  }

  /// Whether data/timetable.json has bell times ("bells"), which the lock screen needs.
  bool get hasBells {
    try {
      final b = (jsonDecode(_manualRaw ?? '{}') as Map)['bells'];
      return b is Map && b.isNotEmpty;
    } catch (_) {
      return false;
    }
  }

  /// The lessons of a day with their bell times; empty when the bells are not known.
  List<TimedLesson> timedLessonsOn(DateTime day) {
    try {
      final j = jsonDecode(_manualRaw ?? '{}') as Map;
      final bells = j['bells'] as Map?;
      final b = (bells?['${day.weekday}'] ?? bells?['default']) as List?;
      final names = (j['days'] as Map?)?['${day.weekday}'] as List?;
      if (b == null || names == null) return const [];
      int at(Object? v) {
        final p = '$v'.split(':');
        return int.parse(p[0]) * 60 + int.parse(p[1]);
      }

      return [
        for (var i = 0; i < names.length && i < b.length; i++)
          if ('${names[i]}'.trim().isNotEmpty && '${names[i]}'.trim() != '-')
            TimedLesson(i + 1, '${names[i]}'.trim(), at((b[i] as List)[0]), at((b[i] as List)[1])),
      ];
    } catch (_) {
      return const [];
    }
  }

  void setLockScreenLessons(bool v) {
    lockScreenLessons = v;
    _changed();
    _syncLessons();
  }

  Future<void> openLockScreenTimetable() async {
    try {
      await _lessons.invokeMethod<void>('open');
    } catch (_) {}
  }

  Future<void> testLockScreen() async {
    try {
      await _lessons.invokeMethod<void>('test');
    } catch (_) {}
  }

  Future<void> openPromotionSettings() async {
    try {
      await _lessons.invokeMethod<void>('promotionSettings');
    } catch (_) {}
  }

  Future<bool> notificationsAllowed() async {
    try {
      return await _lessons.invokeMethod<bool>('notificationsAllowed') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<bool> canPromote() async {
    try {
      return await _lessons.invokeMethod<bool>('canPromote') ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> _save() async {
    await _prefs?.setString(
      _kData,
      jsonEncode({
        'pages': pages.values.map((p) => p.toJson()).toList(),
        'lastRefresh': lastRefresh?.toIso8601String(),
        'share': share,
        'limitUnexcused': limitUnexcused,
        'limitTotal': limitTotal,
        'method': method,
        'autoSync': autoSync,
        'lockScreenLessons': lockScreenLessons,
        'studentNo': studentNo,
        'menu': menu,
        'hourOverrides': hourOverrides,
        'lastReport': lastReport,
        'lastSyncAt': lastSyncAt?.toIso8601String(),
        'lastSyncError': lastSyncError,
        'loginNeeded': loginNeeded,
      }),
    );
  }

  void _changed({bool push = false}) {
    _recompute();
    notifyListeners();
    _save();
    onChanged?.call(push);
  }

  // ---------------------------------------------------------------- derived

  List<SubjectGrades> grades = const [];
  Absence? absence;
  Map<int, List<Lesson>> _parsedTimetable = const {};
  Map<int, List<Lesson>> get timetable => manualTimetable.isNotEmpty ? manualTimetable : _parsedTimetable;
  bool get timetableIsManual => manualTimetable.isNotEmpty;
  List<Exam> exams = const [];
  List<YearAverage> years = const [];

  void _recompute() {
    final ps = pages.values.toList()..sort((a, b) => a.at.compareTo(b.at));
    try {
      grades = readGrades(ps);
      absence = readAbsence(ps.reversed);
      _parsedTimetable = readTimetable(ps.reversed);
      exams = readExams(ps);
      years = readYearAverages(ps.reversed);
    } catch (e) {
      debugPrint('SCHOOL_PARSE: $e');
    }
  }

  bool get hasData => pages.isNotEmpty;
  bool get hasLogin => (tc ?? '').isNotEmpty;

  List<Lesson> lessonsOn(DateTime day) => timetable[day.weekday] ?? const [];

  List<Exam> upcomingExams({int days = 60}) {
    final today = dateOnly(clock());
    return exams.where((e) {
      final d = daysBetween(today, parseYmd(e.date));
      return d >= 0 && d <= days;
    }).toList();
  }

  int get freshCount => pages.values.fold(0, (n, p) => n + p.fresh.length);

  // ---------------------------------------------------------------- capture

  /// Saves a page the capture script sent. Returns the saved page, or null if
  /// nothing was kept (login screen, no tables, or the same content as before).
  SPage? capture(Map<String, dynamic> msg) {
    final probe = pageFromMessage(msg);
    if (probe == null) return null;
    final prev = pages[probe.key];
    if (prev != null && setEquals(prev.signatures, probe.signatures)) {
      // Same content: just note that it was checked now, keep the "new" marks.
      pages[probe.key] = SPage(
          key: prev.key, title: prev.title, url: prev.url, at: clock(), tables: prev.tables, fresh: prev.fresh);
      lastRefresh = clock();
      _changed();
      return null;
    }
    final page = pageFromMessage(msg, previous: prev)!;
    pages[page.key] = page;
    lastRefresh = clock();
    _changed(push: share);
    return page;
  }

  void removePage(String key) {
    pages.remove(key);
    _changed(push: share);
  }

  void clearFresh() {
    for (final k in pages.keys.toList()) {
      final p = pages[k]!;
      pages[k] = SPage(key: p.key, title: p.title, url: p.url, at: p.at, tables: p.tables);
    }
    _changed();
  }

  void clearAll() {
    pages.clear();
    lastRefresh = null;
    _changed(push: share);
  }

  // ---------------------------------------------------------------- settings

  Future<void> setLogin(String? newTc, String? newNo) async {
    tc = (newTc ?? '').trim().isEmpty ? null : newTc!.trim();
    schoolNo = (newNo ?? '').trim().isEmpty ? null : newNo!.trim();
    try {
      if (tc == null) {
        await _secure?.delete(key: _kTc);
      } else {
        await _secure?.write(key: _kTc, value: tc);
      }
      if (schoolNo == null) {
        await _secure?.delete(key: _kNo);
      } else {
        await _secure?.write(key: _kNo, value: schoolNo);
      }
    } catch (_) {}
    notifyListeners();
  }

  void setShare(bool v) {
    share = v;
    _changed(push: true);
  }

  void setLimits({int? unexcused, int? total}) {
    if (unexcused != null) limitUnexcused = unexcused.clamp(0, 200);
    if (total != null) limitTotal = total.clamp(0, 200);
    _changed();
  }

  void setMethod(String m) {
    method = m == 'eokul' ? 'eokul' : 'edevlet';
    _changed();
  }

  void setAutoSync(bool v) {
    autoSync = v;
    _changed();
  }

  void setStudent(String? no) {
    studentNo = (no ?? '').trim().isEmpty ? null : no!.trim();
    _changed();
  }

  // ---------------------------------------------------------------- timetable + weights

  void _applyTimetable(String raw) {
    try {
      final j = jsonDecode(raw) as Map<String, dynamic>;
      manualTimetable = timetableFromJson(j);
      _jsonHours = {
        for (final e in ((j['hours'] as Map?) ?? const {}).entries)
          if (e.value is num) '${e.key}': (e.value as num).toInt()
      };
      _manualRaw = raw;
    } catch (_) {}
  }

  /// Called with the text of data/timetable.json after each plan pull.
  void setTimetableJson(String raw) {
    if (raw == _manualRaw) return;
    _applyTimetable(raw);
    _prefs?.setString('schoolTimetable', raw);
    _changed(push: share);
    _syncLessons();
  }

  /// Weekly hours of an e-Okul subject: set by hand > timetable.json "hours" > counted in the timetable.
  int hoursOf(String subject) {
    final o = hourOverrides[norm(subject)];
    if (o != null) return o;
    for (final e in _jsonHours.entries) {
      if (norm(e.key) == norm(subject) || subjectMatches(e.key, subject)) return e.value;
    }
    return weeklyHours(subject, timetable);
  }

  void setHours(String subject, int? hours) {
    if (hours == null) {
      hourOverrides.remove(norm(subject));
    } else {
      hourOverrides[norm(subject)] = hours.clamp(0, 20);
    }
    _changed(push: share);
  }

  ({double? value, bool weighted, int hours}) get mean => weightedMean(grades, (g) => hoursOf(g.subject));

  void setReport(List<Map<String, String>> r) {
    lastReport = r;
    _save();
  }

  void setMenu(List<Map<String, String>> links) {
    menu = links;
    _save();
  }

  /// Outcome of an automatic refresh.
  void syncResult({bool ok = false, bool needLogin = false, String? error}) {
    if (ok) {
      lastSyncAt = clock();
      lastSyncError = null;
      loginNeeded = false;
    } else {
      loginNeeded = needLogin;
      lastSyncError = error;
    }
    _changed();
  }

  /// Whether Planner should refresh by itself now (on open / resume).
  bool get autoDue {
    if (!autoSync || method != 'edevlet' || loginNeeded || !connectedOnce) return false;
    final last = lastSyncAt;
    return last == null || clock().difference(last) > const Duration(hours: 2);
  }

  /// What goes to progress.json when sharing is on: no TC, no name, no raw pages.
  Map<String, dynamic> summary() => {
        'updated': lastRefresh?.toIso8601String(),
        if (mean.value != null) 'mean': {'value': double.parse(mean.value!.toStringAsFixed(2)), 'weighted': mean.weighted},
        'averages': {for (final g in grades) g.subject: g.average == null ? null : double.parse(g.average!.toStringAsFixed(1))},
        if (absence != null)
          'absence': {'excused': absence!.excused, 'unexcused': absence!.unexcused},
        'exams': upcomingExams(days: 120).map((e) => e.toJson()).toList(),
        if (years.isNotEmpty) 'years': {for (final y in years) y.year.isEmpty ? y.grade : y.year: y.value},
      };

  String exportText() => const JsonEncoder.withIndent(' ').convert({
        'exported': clock().toIso8601String(),
        'menu': menu,
        'lastReport': lastReport,
        'pages': redactedExport(pages.values, schoolNo: schoolNo ?? studentNo),
      });
}

/// A lesson with its bell times, in minutes after midnight.
class TimedLesson {
  final int period;
  final String name;
  final int start;
  final int end;
  const TimedLesson(this.period, this.name, this.start, this.end);
}

/// The in-app browser only goes to MEB and e-Devlet, and only there are the
/// saved login details typed in.
bool isAllowedHost(String host) {
  final h = host.toLowerCase();
  return h == 'meb.gov.tr' || h.endsWith('.meb.gov.tr') || h == 'turkiye.gov.tr' || h.endsWith('.turkiye.gov.tr');
}

bool isMebHost(String host) {
  final h = host.toLowerCase();
  return h == 'meb.gov.tr' || h.endsWith('.meb.gov.tr');
}
