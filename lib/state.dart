import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dates.dart';
import 'eokul/school_store.dart';
import 'live.dart';
import 'models.dart';
import 'reminders.dart';
import 'subjects.dart';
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
    await takeNativeActions();
    LiveBridge.listen(takeNativeActions);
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
      lastPull = clock();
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
        'updated': clock().toIso8601String(),
        'planUpdated': plan.updated,
        ...progress.toJson(),
        'settings': settings.toJson(),
        if (school.share) 'school': school.summary(),
      });
      await _files.write('data/progress.json', '$body\n', 'Planner: ilerleme ${todayYmd()}');
      _dirty = false;
      lastPush = clock();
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

  /// Back in the app: takes taps from the Now Bar and the widgets, then the plan.
  Future<void> onResume() async {
    if (!ready) return;
    await takeNativeActions();
    notifyListeners(); // the day may have changed
    await pull();
  }

  /// Applies what was tapped in the Now Bar or on a widget while the app was away.
  /// Done before every snapshot, so the snapshot never undoes such a tap.
  Future<void> takeNativeActions() async {
    final list = await LiveBridge.takeActions();
    if (list.isEmpty) return;
    for (final a in list) {
      applyAction(a);
    }
    await _saveLocal();
    notifyListeners();
    _schedulePush();
  }

  /// One tap from the Now Bar or a widget: done, tomorrow, count, tick or review.
  void applyAction(Map<String, dynamic> a) {
    final date = '${a['date'] ?? ''}';
    if (!RegExp(r'^\d{4}-\d\d-\d\d$').hasMatch(date)) return;
    final id = '${a['id'] ?? ''}';
    TaskView? task() {
      for (final t in tasksFor(date)) {
        if (t.id == id) return t;
      }
      return null;
    }

    switch (a['type']) {
      case 'done':
        if (task() != null) progress.done[id] = date;
      case 'tomorrow':
        final t = task();
        if (t != null) _move(t, ymd(addDays(parseYmd(date), 1)));
      case 'count':
        final d = progress.day(date);
        final n = (d.counts[id] ?? 0) + ((a['n'] as num?)?.toInt() ?? 0);
        d.counts[id] = n < 0 ? 0 : n;
      case 'tick':
        progress.day(date).ticks.add(id);
      case 'review':
        progress.day(date).review = true;
    }
  }

  void _changed({bool push = true}) {
    notifyListeners();
    unawaited(_saveLocal());
    unawaited(_refreshWidgets());
    if (push) _schedulePush();
  }

  Future<void> _refreshWidgets() async {
    _remTimer?.cancel();
    _remTimer = Timer(const Duration(seconds: 2), () => ReminderService.reschedule(this));
    await takeNativeActions();
    await WidgetBridge.update(this);
  }

  Timer? _remTimer;

  // ---------------------------------------------------------------- tasks

  bool _editWins(String at) {
    final t = DateTime.tryParse(at);
    return t != null && t.isAfter(plan.updatedAt);
  }

  /// The day a plan task was moved to in the app, or null when it stays where the plan put it.
  String? _movedTo(String id) {
    final e = progress.taskEdits[id];
    if (e == null || !_editWins(e.at)) return null;
    final d = e.fields['date'];
    return d is String && d.isNotEmpty ? d : null;
  }

  TaskView? _view(PlanTask t, String date) {
    final rm = progress.removedAt[t.id];
    if (rm != null && _editWins(rm)) return null;
    var task = t;
    final e = progress.taskEdits[t.id];
    if (e != null && _editWins(e.at)) {
      task = t.copyWith(
        title: e.fields['title'] as String?,
        detail: e.fields['detail'] as String?,
        subject: e.fields['subject'] as String?,
      );
    }
    return TaskView(task, date, done: progress.done.containsKey(t.id));
  }

  List<TaskView> tasksFor(String date) {
    final out = <TaskView>[];
    for (final t in plan.days[date]?.tasks ?? const <PlanTask>[]) {
      final to = _movedTo(t.id);
      if (to != null && to != date) continue;
      final v = _view(t, date);
      if (v != null) out.add(v);
    }
    // Tasks moved here from another day.
    for (final id in progress.taskEdits.keys) {
      if (_movedTo(id) != date) continue;
      for (final day in plan.days.values) {
        if (day.date == date) continue;
        for (final t in day.tasks) {
          if (t.id != id) continue;
          final v = _view(t, date);
          if (v != null) out.add(v);
        }
      }
    }
    for (final a in progress.added) {
      if (a.date == date && !a.deleted) {
        out.add(TaskView(a.task, date, added: true, done: progress.done.containsKey(a.id)));
      }
    }
    final first = progress.focus[date];
    if (first != null) {
      final i = out.indexWhere((t) => t.id == first);
      if (i > 0) out.insert(0, out.removeAt(i));
    }
    return out;
  }

  /// Puts a task first on its day.
  void putFirst(TaskView t) {
    progress.focus[t.date] = t.id;
    _changed();
  }

  void moveTask(TaskView t, String date) {
    if (date == t.date) return;
    _move(t, date);
    _changed();
  }

  /// Undo of a move: finds the task on the day it went to and puts it back.
  void moveBack(String id, String on, String to) {
    for (final t in tasksFor(on)) {
      if (t.id == id) {
        moveTask(t, to);
        return;
      }
    }
  }

  /// Undo of a finished task.
  void reopen(String id) {
    if (progress.done.remove(id) != null) _changed();
  }

  void _move(TaskView t, String date) {
    final now = clock().toIso8601String();
    if (progress.focus[t.date] == t.id) progress.focus.remove(t.date);
    if (t.added) {
      final a = progress.added.firstWhere((x) => x.id == t.id);
      a.date = date;
      a.at = now;
      return;
    }
    progress.taskEdits[t.id] =
        Edit({'title': t.task.title, 'detail': t.task.detail, 'subject': t.task.subject, 'date': date}, now);
  }

  /// The day's note without its daily items, which are part of the minimum.
  String noteFor(String date) => plainNote(plan.days[date]?.note ?? '');

  List<DailyItem> dailyFor(String date) => dailyItems(plan.days[date]?.note ?? '');

  /// Unfinished tasks from the last two weeks that carry into today.
  List<TaskView> carried() {
    if (!settings.carryOver) return const [];
    final today = dateOnly(clock());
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

  void editTask(TaskView t,
      {required String title, required String detail, required String subject, String? date}) {
    final now = clock().toIso8601String();
    if (t.added) {
      final a = progress.added.firstWhere((x) => x.id == t.id);
      a.task = a.task.copyWith(title: title, detail: detail, subject: subject);
      if (date != null) a.date = date;
      a.at = now;
    } else {
      final to = date != null && date != t.date ? date : _movedTo(t.id);
      progress.taskEdits[t.id] =
          Edit({'title': title, 'detail': detail, 'subject': subject, if (to != null) 'date': to}, now);
    }
    _changed();
  }

  void addTask(String date, {required String title, String detail = '', String subject = ''}) {
    final id = '$date#a${clock().millisecondsSinceEpoch}';
    progress.added.add(AddedTask(
      id: id,
      date: date,
      task: PlanTask(id: id, title: title, detail: detail, subject: subject),
      at: clock().toIso8601String(),
    ));
    _changed();
  }

  void deleteTask(TaskView t) {
    final now = clock().toIso8601String();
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

  /// Brings back a task removed by [deleteTask].
  void restoreTask(TaskView t) {
    if (t.added) {
      progress.added.firstWhere((x) => x.id == t.id)
        ..deleted = false
        ..at = clock().toIso8601String();
    } else {
      progress.removedAt.remove(t.id);
    }
    _changed();
  }

  // ---------------------------------------------------------------- minimums

  int targetFor(Goal g, String date) => g.targets[dayGroup(parseYmd(date))] ?? 0;

  int countFor(Goal g, String date) => progress.days[date]?.counts[g.name] ?? 0;

  bool reviewDone(String date) => progress.days[date]?.review ?? false;

  bool tickDone(String date, String name) => progress.days[date]?.ticks.contains(name) ?? false;

  /// The day's minimum, line by line: question goals, daily items, the review.
  List<MinItem> minItems(String date) => [
        for (final g in settings.goals)
          if (targetFor(g, date) > 0 || countFor(g, date) > 0)
            MinItem(
              kind: 'goal',
              name: g.name,
              count: countFor(g, date),
              target: targetFor(g, date),
              done: countFor(g, date) >= targetFor(g, date),
            ),
        for (final d in dailyFor(date))
          MinItem(
            kind: 'tick',
            name: d.name,
            note: d.until.isEmpty ? 'Her gün' : '${d.until} her gün',
            done: tickDone(date, d.name),
          ),
        if (settings.reviewMinutes > 0)
          MinItem(
            kind: 'review',
            name: '${settings.reviewMinutes} dk konu tekrarı',
            note: 'Günün matematik ya da fizik konusu',
            done: reviewDone(date),
          ),
      ];

  bool minimumMet(String date) => minItems(date).every((m) => m.done);

  /// Tasks and minimum both finished: the day's lantern is lit.
  bool dayLit(String date) =>
      date.compareTo(todayYmd()) <= 0 && minimumMet(date) && tasksFor(date).every((t) => t.done);

  void toggleTick(String date, String name) {
    final d = progress.day(date);
    if (!d.ticks.remove(name)) d.ticks.add(name);
    _changed();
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

  // ---------------------------------------------------------------- exams

  static bool isExam(Deadline d) =>
      d.start != null && (d.id.startsWith('exam') || (d.title.toLowerCase().contains('yazılı') && d.start == (d.end ?? d.start)));

  /// A stretch of exam days ("2. yazılılar"), not one exam.
  static bool isExamPeriod(Deadline d) => !isExam(d) && d.title.toLowerCase().contains('yazılı');

  /// Exams still ahead, from the plan and from e-Okul, nearest first. The plan's entry
  /// wins when both have the same subject on the same day.
  List<ExamItem> examsAhead({int days = 45}) {
    final today = dateOnly(clock());
    final out = <ExamItem>[];
    for (final d in plan.deadlines.where(isExam)) {
      final left = daysBetween(today, parseYmd(d.start!));
      if (left < 0 || left > days) continue;
      final m = RegExp(r'^(.*?)\s*(?:\((.*)\))?$').firstMatch(d.title)!;
      final name = m.group(1)!.trim();
      out.add(ExamItem(key: subjectKey(name), name: name, detail: (m.group(2) ?? '').trim(), date: d.start!));
    }
    for (final e in school.upcomingExams(days: days)) {
      final k = subjectKey(e.title);
      if (out.any((x) => x.date == e.date && x.key == k)) continue;
      out.add(ExamItem(key: k, name: k == 'diger' ? e.title : '${subjectNames[k]} yazılı', detail: 'e-Okul', date: e.date));
    }
    out.sort((a, b) => a.date.compareTo(b.date));
    return out;
  }

  /// The next deadline of an IA or the EE, found by its name in the calendar.
  Deadline? deadlineOf(Piece p) {
    final today = todayYmd();
    final names = {p.name, p.name.replaceFirst('Matematik', 'Mat')};
    final list = plan.deadlines
        .where((d) =>
            d.start != null &&
            (d.end ?? d.start!).compareTo(today) >= 0 &&
            names.any((n) => RegExp('(^|[^A-Za-zÇĞİÖŞÜçğıöşü])${RegExp.escape(n)}(\$|[^A-Za-zÇĞİÖŞÜçğıöşü])').hasMatch(d.title)))
        .toList()
      ..sort((a, b) => a.start!.compareTo(b.start!));
    return list.isEmpty ? null : list.first;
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
    progress.pieceEdits[p.id] = Edit({'state': state, 'next': next}, clock().toIso8601String());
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

  void setName(String v) {
    settings.name = v.trim();
    _changed(push: false);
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
