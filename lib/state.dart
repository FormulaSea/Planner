import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dates.dart';
import 'eokul/school_store.dart';
import 'models.dart';
import 'reminders.dart';
import 'sync.dart';
import 'widget_bridge.dart';

enum DayStatus { done, late, today, upcoming, minimum }

/// A task as shown in the app: the plan's task with app edits applied.
class TaskView {
  final PlanTask task;
  final String date;
  final bool added;
  final bool done;
  const TaskView(this.task, this.date, {this.added = false, this.done = false});
  String get id => task.id;
}

class AppState extends ChangeNotifier {
  static const _kPlan = 'plan';
  static const _kSettings = 'settings';
  static const _kProgress = 'progress';
  static const _kLastPull = 'lastPull';
  static const _kLastPush = 'lastPush';
  static const _kToken = 'githubToken';

  final _secure = const FlutterSecureStorage();
  late SharedPreferences _prefs;

  /// e-Okul data, kept on the phone (see SchoolStore).
  final school = SchoolStore();

  Plan plan = const Plan();
  Settings settings = Settings.defaults();
  Progress progress = Progress();
  String? token;
  bool ready = false;
  bool syncing = false;
  String? syncError;
  DateTime? lastPull;
  DateTime? lastPush;
  Timer? _pushTimer;
  bool _dirty = false;

  // ---------------------------------------------------------------- loading

  /// Set when start-up fails, so the app shows the reason instead of a blank screen.
  String? initError;

  Future<void> init() async {
    try {
      await _init();
    } catch (e, st) {
      initError = '$e\n\n$st';
      ready = true;
      notifyListeners();
    }
  }

  Future<void> _init() async {
    _prefs = await SharedPreferences.getInstance();
    final planText = _prefs.getString(_kPlan) ?? await rootBundle.loadString('data/plan.json');
    plan = Plan.fromJson(jsonDecode(planText) as Map<String, dynamic>);
    final s = _prefs.getString(_kSettings);
    if (s != null) settings = Settings.fromJson(jsonDecode(s) as Map<String, dynamic>);
    final p = _prefs.getString(_kProgress);
    if (p != null) progress = Progress.fromJson(jsonDecode(p) as Map<String, dynamic>);
    lastPull = DateTime.tryParse(_prefs.getString(_kLastPull) ?? '');
    lastPush = DateTime.tryParse(_prefs.getString(_kLastPush) ?? '');
    try {
      token = await _secure.read(key: _kToken);
    } catch (_) {
      token = null;
    }
    await school.load(_prefs, _secure);
    school.onChanged = (pushNeeded) {
      unawaited(_refreshWidgets());
      if (pushNeeded) _schedulePush();
    };
    ready = true;
    notifyListeners();
    unawaited(_refreshWidgets());
    unawaited(pull());
    if (settings.reminders.enabled) {
      // Android 13+ asks once; a refusal turns reminders off so the switch tells the truth.
      unawaited(ReminderService.requestPermission().then((ok) {
        if (!ok) {
          settings.reminders.enabled = false;
          _changed(push: false);
        }
      }));
    }
  }

  GitHubFiles get _files => GitHubFiles(repo: settings.repo, branch: settings.branch, token: token);

  // ---------------------------------------------------------------- sync

  /// Fetches plan.json. Also restores progress from the repo the first time
  /// (a fresh install keeps its history).
  Future<void> pull() async {
    if (syncing) return;
    syncing = true;
    syncError = null;
    notifyListeners();
    try {
      final f = await _files.read('data/plan.json');
      if (f != null) {
        final fresh = Plan.fromJson(jsonDecode(f.$1) as Map<String, dynamic>);
        plan = fresh;
        await _prefs.setString(_kPlan, f.$1);
      }
      try {
        final tt = await _files.read('data/timetable.json');
        if (tt != null) school.setTimetableJson(tt.$1);
      } catch (_) {}
      if (_prefs.getString(_kProgress) == null) {
        final pr = await _files.read('data/progress.json');
        if (pr != null) {
          final j = jsonDecode(pr.$1) as Map<String, dynamic>;
          progress = Progress.fromJson(j);
          if (j['settings'] is Map) {
            final remote = Settings.fromJson(Map<String, dynamic>.from(j['settings'] as Map));
            remote.repo = settings.repo;
            remote.branch = settings.branch;
            settings = remote;
          }
          await _saveLocal();
        }
      }
      lastPull = DateTime.now();
      await _prefs.setString(_kLastPull, lastPull!.toIso8601String());
    } catch (e) {
      syncError = e is SyncException ? e.message : 'Bağlantı yok';
    } finally {
      syncing = false;
      notifyListeners();
      unawaited(_refreshWidgets());
    }
    if (_dirty) unawaited(push());
  }

  Future<void> push() async {
    _pushTimer?.cancel();
    if (token == null || token!.isEmpty) return;
    try {
      final body = const JsonEncoder.withIndent('  ').convert({
        'updated': DateTime.now().toIso8601String(),
        'planUpdated': plan.updated,
        ...progress.toJson(),
        'settings': settings.toJson(),
        if (school.share) 'school': school.summary(),
      });
      await _files.write('data/progress.json', '$body\n', 'Planner: ilerleme ${todayYmd()}');
      _dirty = false;
      lastPush = DateTime.now();
      await _prefs.setString(_kLastPush, lastPush!.toIso8601String());
      if (syncError != null) {
        syncError = null;
        notifyListeners();
      }
    } catch (e) {
      syncError = e is SyncException ? e.message : 'İlerleme gönderilemedi';
      notifyListeners();
    }
  }

  void _schedulePush() {
    _dirty = true;
    _pushTimer?.cancel();
    _pushTimer = Timer(const Duration(seconds: 5), push);
  }

  Future<void> flush() async {
    if (_dirty) await push();
  }

  Future<void> setToken(String? value) async {
    token = (value == null || value.trim().isEmpty) ? null : value.trim();
    if (token == null) {
      await _secure.delete(key: _kToken);
    } else {
      await _secure.write(key: _kToken, value: token);
    }
    notifyListeners();
    await pull();
    _schedulePush();
  }

  Future<void> _saveLocal() async {
    await _prefs.setString(_kSettings, jsonEncode(settings.toJson()));
    await _prefs.setString(_kProgress, jsonEncode(progress.toJson()));
  }

  void _changed({bool push = true}) {
    notifyListeners();
    unawaited(_saveLocal());
    unawaited(_refreshWidgets());
    if (push) _schedulePush();
  }

  Future<void> _refreshWidgets() {
    _remTimer?.cancel();
    _remTimer = Timer(const Duration(seconds: 2), () => ReminderService.reschedule(this));
    return WidgetBridge.update(this);
  }

  Timer? _remTimer;

  // ---------------------------------------------------------------- tasks

  bool _editWins(String at) {
    final t = DateTime.tryParse(at);
    return t != null && t.isAfter(plan.updatedAt);
  }

  List<TaskView> tasksFor(String date) {
    final out = <TaskView>[];
    final day = plan.days[date];
    if (day != null) {
      for (final t in day.tasks) {
        final rm = progress.removedAt[t.id];
        if (rm != null && _editWins(rm)) continue;
        var task = t;
        final e = progress.taskEdits[t.id];
        if (e != null && _editWins(e.at)) {
          task = t.copyWith(
            title: e.fields['title'] as String?,
            detail: e.fields['detail'] as String?,
            subject: e.fields['subject'] as String?,
          );
        }
        out.add(TaskView(task, date, done: progress.done.containsKey(t.id)));
      }
    }
    for (final a in progress.added) {
      if (a.date == date && !a.deleted) {
        out.add(TaskView(a.task, date, added: true, done: progress.done.containsKey(a.id)));
      }
    }
    return out;
  }

  String noteFor(String date) => plan.days[date]?.note ?? '';

  /// Unfinished tasks from the last two weeks that carry into today.
  List<TaskView> carried() {
    if (!settings.carryOver) return const [];
    final today = dateOnly(DateTime.now());
    final out = <TaskView>[];
    for (var i = 14; i >= 1; i--) {
      final d = ymd(addDays(today, -i));
      out.addAll(tasksFor(d).where((t) => !t.done));
    }
    return out;
  }

  void toggleDone(TaskView t) {
    if (progress.done.containsKey(t.id)) {
      progress.done.remove(t.id);
    } else {
      progress.done[t.id] = todayYmd();
    }
    _changed();
  }

  void editTask(TaskView t, {required String title, required String detail, required String subject}) {
    final now = DateTime.now().toIso8601String();
    if (t.added) {
      final a = progress.added.firstWhere((x) => x.id == t.id);
      a.task = a.task.copyWith(title: title, detail: detail, subject: subject);
      a.at = now;
    } else {
      progress.taskEdits[t.id] = Edit({'title': title, 'detail': detail, 'subject': subject}, now);
    }
    _changed();
  }

  void addTask(String date, {required String title, String detail = '', String subject = ''}) {
    final id = '$date#a${DateTime.now().millisecondsSinceEpoch}';
    progress.added.add(AddedTask(
      id: id,
      date: date,
      task: PlanTask(id: id, title: title, detail: detail, subject: subject),
      at: DateTime.now().toIso8601String(),
    ));
    _changed();
  }

  void deleteTask(TaskView t) {
    final now = DateTime.now().toIso8601String();
    if (t.added) {
      final a = progress.added.firstWhere((x) => x.id == t.id);
      a.deleted = true;
      a.at = now;
    } else {
      progress.removedAt[t.id] = now;
    }
    progress.done.remove(t.id);
    _changed();
  }

  // ---------------------------------------------------------------- minimums

  int targetFor(Goal g, String date) => g.targets[dayGroup(parseYmd(date))] ?? 0;

  int countFor(Goal g, String date) => progress.days[date]?.counts[g.name] ?? 0;

  bool reviewDone(String date) => progress.days[date]?.review ?? false;

  bool minimumMet(String date) {
    if (!reviewDone(date)) return false;
    for (final g in settings.goals) {
      if (countFor(g, date) < targetFor(g, date)) return false;
    }
    return true;
  }

  void setCount(String date, Goal g, int n) {
    progress.day(date).counts[g.name] = n < 0 ? 0 : n;
    _changed();
  }

  void toggleReview(String date) {
    final d = progress.day(date);
    d.review = !d.review;
    _changed();
  }

  DayStatus statusFor(String date) {
    final today = todayYmd();
    final tasks = tasksFor(date);
    if (tasks.isEmpty) {
      if (date.compareTo(today) <= 0 && minimumMet(date)) return DayStatus.done;
      return date == today ? DayStatus.today : DayStatus.minimum;
    }
    final allDone = tasks.every((t) => t.done);
    if (allDone) return DayStatus.done;
    if (date == today) return DayStatus.today;
    return date.compareTo(today) < 0 ? DayStatus.late : DayStatus.upcoming;
  }

  // ---------------------------------------------------------------- pieces

  List<Piece> get pieces => plan.pieces.map((p) {
        final e = progress.pieceEdits[p.id];
        if (e != null && _editWins(e.at)) {
          return p.copyWith(state: e.fields['state'] as String?, next: e.fields['next'] as String?);
        }
        return p;
      }).toList();

  void editPiece(Piece p, {required String state, required String next}) {
    progress.pieceEdits[p.id] = Edit({'state': state, 'next': next}, DateTime.now().toIso8601String());
    _changed();
  }

  // ---------------------------------------------------------------- settings

  void setGoalTarget(Goal g, String group, int value) {
    g.targets[group] = value < 0 ? 0 : value;
    _changed();
  }

  bool addGoal(String name) {
    if (settings.goals.length >= Settings.maxGoals || name.trim().isEmpty) return false;
    settings.goals.add(Goal(name.trim(), {'mw': 10, 'tf': 5, 'we': 10}));
    _changed();
    return true;
  }

  void renameGoal(Goal g, String name) {
    final n = name.trim();
    if (n.isEmpty || n == g.name) return;
    for (final d in progress.days.values) {
      final v = d.counts.remove(g.name);
      if (v != null) d.counts[n] = v;
    }
    g.name = n;
    _changed();
  }

  void removeGoal(Goal g) {
    settings.goals.remove(g);
    _changed();
  }

  void setReviewMinutes(int m) {
    settings.reviewMinutes = m < 0 ? 0 : m;
    _changed();
  }

  void addSubject(String name, String level) {
    if (name.trim().isEmpty) return;
    settings.subjects.add(Subject(name.trim(), level));
    _changed();
  }

  void updateSubject(Subject s, String name, String level) {
    if (name.trim().isEmpty) return;
    s.name = name.trim();
    s.level = level;
    _changed();
  }

  void removeSubject(Subject s) {
    settings.subjects.remove(s);
    _changed();
  }

  String levelOf(String subject) {
    for (final s in settings.subjects) {
      if (s.name == subject) return s.level;
    }
    return '';
  }

  void setCarryOver(bool v) {
    settings.carryOver = v;
    _changed();
  }

  void setTheme(String v) {
    settings.theme = v;
    _changed(push: false);
  }

  void setAccent(String v) {
    settings.accent = v;
    _changed(push: false);
  }

  void setWidgetTheme(String v) {
    settings.widgetTheme = v;
    _changed(push: false);
  }

  /// Resolved theme name the widgets draw with.
  String get widgetThemeName => settings.widgetTheme == 'app' ? settings.theme : settings.widgetTheme;

  void updateReminders(void Function(Reminders r) change) {
    change(settings.reminders);
    _changed();
  }

  Future<bool> enableReminders(bool on) async {
    var granted = true;
    if (on) granted = await ReminderService.requestPermission();
    settings.reminders.enabled = on && granted;
    _changed();
    return granted;
  }

  void setRepo(String repo) {
    final r = repo.trim();
    if (!RegExp(r'^[\w.-]+/[\w.-]+$').hasMatch(r)) return;
    settings.repo = r;
    _changed(push: false);
    unawaited(pull());
  }
}
