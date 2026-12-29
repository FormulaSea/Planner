// Data model for Planner. Plain JSON in and out; no code generation.

Map<String, dynamic> _map(dynamic v) => v is Map ? Map<String, dynamic>.from(v) : <String, dynamic>{};
List<dynamic> _list(dynamic v) => v is List ? v : const [];
String _str(dynamic v, [String d = '']) => v is String ? v : d;
int _int(dynamic v, [int d = 0]) => v is int ? v : (v is num ? v.toInt() : (int.tryParse('$v') ?? d));
bool _bool(dynamic v, [bool d = false]) => v is bool ? v : d;

class PlanTask {
  final String id;
  final String title;
  final String detail;
  final String subject;
  const PlanTask({required this.id, required this.title, this.detail = '', this.subject = ''});

  factory PlanTask.fromJson(Map<String, dynamic> j) => PlanTask(
        id: _str(j['id']),
        title: _str(j['title']),
        detail: _str(j['detail']),
        subject: _str(j['subject']),
      );

  Map<String, dynamic> toJson() => {'id': id, 'title': title, 'detail': detail, 'subject': subject};

  PlanTask copyWith({String? title, String? detail, String? subject}) =>
      PlanTask(id: id, title: title ?? this.title, detail: detail ?? this.detail, subject: subject ?? this.subject);
}

class PlanDay {
  final String date;
  final List<PlanTask> tasks;
  final String note;
  const PlanDay({required this.date, this.tasks = const [], this.note = ''});

  factory PlanDay.fromJson(Map<String, dynamic> j) => PlanDay(
        date: _str(j['date']),
        tasks: _list(j['tasks']).map((e) => PlanTask.fromJson(_map(e))).toList(),
        note: _str(j['note']),
      );

  Map<String, dynamic> toJson() => {'date': date, 'tasks': tasks.map((t) => t.toJson()).toList(), 'note': note};
}

class Piece {
  final String id;
  final String name;
  final String subject;
  final String icon;
  final String state;
  final String next;
  final bool parked;
  const Piece({
    required this.id,
    required this.name,
    this.subject = '',
    this.icon = '',
    this.state = '',
    this.next = '',
    this.parked = false,
  });

  factory Piece.fromJson(Map<String, dynamic> j) => Piece(
        id: _str(j['id']),
        name: _str(j['name']),
        subject: _str(j['subject']),
        icon: _str(j['icon']),
        state: _str(j['state']),
        next: _str(j['next']),
        parked: _bool(j['parked']),
      );

  Piece copyWith({String? state, String? next}) => Piece(
        id: id,
        name: name,
        subject: subject,
        icon: icon,
        state: state ?? this.state,
        next: next ?? this.next,
        parked: parked,
      );
}

class Deadline {
  final String id;
  final String title;
  final String? start;
  final String? end;
  final String label;
  final bool hot;
  const Deadline({required this.id, required this.title, this.start, this.end, this.label = '', this.hot = false});

  factory Deadline.fromJson(Map<String, dynamic> j) => Deadline(
        id: _str(j['id']),
        title: _str(j['title']),
        start: j['start'] is String ? j['start'] as String : null,
        end: j['end'] is String ? j['end'] as String : null,
        label: _str(j['label']),
        hot: _bool(j['hot']),
      );

  Map<String, dynamic> toJson() =>
      {'id': id, 'title': title, 'start': start, 'end': end, 'label': label, 'hot': hot};
}

class Plan {
  final String updated;
  final Map<String, PlanDay> days;
  final List<Piece> pieces;
  final List<Deadline> deadlines;
  const Plan({this.updated = '', this.days = const {}, this.pieces = const [], this.deadlines = const []});

  factory Plan.fromJson(Map<String, dynamic> j) {
    final days = <String, PlanDay>{};
    for (final d in _list(j['days'])) {
      final day = PlanDay.fromJson(_map(d));
      if (day.date.isNotEmpty) days[day.date] = day;
    }
    return Plan(
      updated: _str(j['updated']),
      days: days,
      pieces: _list(j['pieces']).map((e) => Piece.fromJson(_map(e))).toList(),
      deadlines: _list(j['deadlines']).map((e) => Deadline.fromJson(_map(e))).toList(),
    );
  }

  DateTime get updatedAt => DateTime.tryParse(updated) ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// One subject with a daily question target per day group.
/// Day groups: `mw` Mon–Wed, `tf` Thu–Fri, `we` Sat–Sun.
class Goal {
  String name;
  Map<String, int> targets;
  Goal(this.name, this.targets);

  factory Goal.fromJson(Map<String, dynamic> j) {
    final t = _map(j['targets']);
    return Goal(_str(j['name']), {for (final k in const ['mw', 'tf', 'we']) k: _int(t[k])});
  }

  Map<String, dynamic> toJson() => {'name': name, 'targets': targets};
}

class Subject {
  String name;
  String level; // 'HL', 'SL' or ''
  Subject(this.name, [this.level = '']);

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(_str(j['name']), _str(j['level']));
  Map<String, dynamic> toJson() => {'name': name, 'level': level};
}

/// Reminder notifications. Times are minutes after midnight.
class Reminders {
  bool enabled;
  Map<String, int> taskTimes; // day group -> time of the "today's task" reminder
  bool minimum;
  int minimumTime;
  bool deadlines;
  bool sunday;
  int sundayTime;

  /// Shows the evening's task and minimum in the Now Bar instead of plain reminders.
  bool nowBar;

  Reminders({
    this.enabled = true,
    this.nowBar = true,
    Map<String, int>? taskTimes,
    this.minimum = true,
    this.minimumTime = 21 * 60 + 30,
    this.deadlines = true,
    this.sunday = true,
    this.sundayTime = 20 * 60,
  }) : taskTimes = taskTimes ?? {'mw': 17 * 60 + 30, 'tf': 18 * 60 + 30, 'we': 11 * 60};

  factory Reminders.fromJson(Map<String, dynamic> j) {
    final d = Reminders();
    final t = _map(j['taskTimes']);
    return Reminders(
      enabled: _bool(j['enabled'], d.enabled),
      nowBar: _bool(j['nowBar'], d.nowBar),
      taskTimes: {for (final k in const ['mw', 'tf', 'we']) k: _int(t[k], d.taskTimes[k]!)},
      minimum: _bool(j['minimum'], d.minimum),
      minimumTime: _int(j['minimumTime'], d.minimumTime),
      deadlines: _bool(j['deadlines'], d.deadlines),
      sunday: _bool(j['sunday'], d.sunday),
      sundayTime: _int(j['sundayTime'], d.sundayTime),
    );
  }

  Map<String, dynamic> toJson() => {
        'enabled': enabled,
        'nowBar': nowBar,
        'taskTimes': taskTimes,
        'minimum': minimum,
        'minimumTime': minimumTime,
        'deadlines': deadlines,
        'sunday': sunday,
        'sundayTime': sundayTime,
      };
}

class Settings {
  String name; // used in the greeting; empty = no name
  List<Goal> goals;
  List<Subject> subjects;
  int reviewMinutes;
  bool carryOver;
  String theme; // light | ivory | midnight | plum
  String widgetTheme; // 'app' or a theme name
  String accent; // clay | crimson | blue | violet | teal | amber
  Reminders reminders;
  String repo;
  String branch;

  Settings({
    required this.goals,
    required this.subjects,
    this.name = 'Kerem',
    this.reviewMinutes = 20,
    this.carryOver = true,
    this.theme = 'midnight',
    this.widgetTheme = 'app',
    this.accent = 'clay',
    Reminders? reminders,
    this.repo = 'FormulaSea/Planner',
    this.branch = 'main',
  }) : reminders = reminders ?? Reminders();

  static const maxGoals = 3;

  factory Settings.defaults() => Settings(
        goals: [
          Goal('TYT mat', {'mw': 30, 'tf': 15, 'we': 40}),
          Goal('Geometri', {'mw': 10, 'tf': 5, 'we': 20}),
        ],
        subjects: [
          Subject('Matematik AA', 'HL'),
          Subject('Fizik', 'HL'),
          Subject('Kimya', 'SL'),
          Subject('Global Politics', 'SL'),
          Subject('English B', 'HL'),
          Subject('Turkish A', 'SL'),
          Subject('TOK'),
          Subject('EE'),
          Subject('TYT'),
        ],
      );

  factory Settings.fromJson(Map<String, dynamic> j) {
    final d = Settings.defaults();
    final goals = _list(j['goals']).map((e) => Goal.fromJson(_map(e))).where((g) => g.name.isNotEmpty).toList();
    final subjects =
        _list(j['subjects']).map((e) => Subject.fromJson(_map(e))).where((s) => s.name.isNotEmpty).toList();
    return Settings(
      goals: j.containsKey('goals') ? goals.take(maxGoals).toList() : d.goals,
      name: _str(j['name'], d.name),
      subjects: j.containsKey('subjects') ? subjects : d.subjects,
      reviewMinutes: _int(j['reviewMinutes'], d.reviewMinutes),
      carryOver: _bool(j['carryOver'], d.carryOver),
      theme: _str(j['theme'], d.theme),
      widgetTheme: _str(j['widgetTheme'], d.widgetTheme),
      accent: _str(j['accent'], d.accent),
      reminders: j['reminders'] is Map ? Reminders.fromJson(_map(j['reminders'])) : Reminders(),
      repo: _str(j['repo'], d.repo),
      branch: _str(j['branch'], d.branch),
    );
  }

  Map<String, dynamic> toJson() => {
        'name': name,
        'goals': goals.map((g) => g.toJson()).toList(),
        'subjects': subjects.map((s) => s.toJson()).toList(),
        'reviewMinutes': reviewMinutes,
        'carryOver': carryOver,
        'theme': theme,
        'widgetTheme': widgetTheme,
        'accent': accent,
        'reminders': reminders.toJson(),
        'repo': repo,
        'branch': branch,
      };
}

class DayProgress {
  Map<String, int> counts;
  bool review;
  Set<String> ticks; // daily items from the plan's note that are done, by name
  DayProgress({Map<String, int>? counts, this.review = false, Set<String>? ticks})
      : counts = counts ?? {},
        ticks = ticks ?? {};

  factory DayProgress.fromJson(Map<String, dynamic> j) {
    final c = _map(j['counts']);
    return DayProgress(counts: {for (final e in c.entries) e.key: _int(e.value)}, review: _bool(j['review']),
        ticks: {for (final t in _list(j['ticks'])) if (t is String) t});
  }

  Map<String, dynamic> toJson() => {'counts': counts, 'review': review, if (ticks.isNotEmpty) 'ticks': ticks.toList()};
}

/// A change made in the app. It wins over the plan only if made after the plan was written.
class Edit {
  Map<String, dynamic> fields;
  String at;
  Edit(this.fields, this.at);

  factory Edit.fromJson(Map<String, dynamic> j) => Edit(_map(j['fields']), _str(j['at']));
  Map<String, dynamic> toJson() => {'fields': fields, 'at': at};
  DateTime get atTime => DateTime.tryParse(at) ?? DateTime.fromMillisecondsSinceEpoch(0);
}

class AddedTask {
  final String id;
  String date;
  PlanTask task;
  bool deleted;
  String at;
  AddedTask({required this.id, required this.date, required this.task, this.deleted = false, required this.at});

  factory AddedTask.fromJson(Map<String, dynamic> j) => AddedTask(
        id: _str(j['id']),
        date: _str(j['date']),
        task: PlanTask.fromJson(_map(j['task'])),
        deleted: _bool(j['deleted']),
        at: _str(j['at']),
      );

  Map<String, dynamic> toJson() => {'id': id, 'date': date, 'task': task.toJson(), 'deleted': deleted, 'at': at};
}

class Progress {
  Map<String, DayProgress> days;
  Map<String, String> done; // task id -> date it was finished
  Map<String, Edit> taskEdits; // task id -> edit
  List<AddedTask> added;
  Map<String, Edit> pieceEdits; // piece id -> edit
  Map<String, String> removedAt; // plan task id removed in the app -> when
  Map<String, String> focus; // date -> id of the task put first in the app

  Progress({
    Map<String, DayProgress>? days,
    Map<String, String>? done,
    Map<String, Edit>? taskEdits,
    List<AddedTask>? added,
    Map<String, Edit>? pieceEdits,
    Map<String, String>? removedAt,
    Map<String, String>? focus,
  })  : days = days ?? {},
        done = done ?? {},
        taskEdits = taskEdits ?? {},
        added = added ?? [],
        pieceEdits = pieceEdits ?? {},
        removedAt = removedAt ?? {},
        focus = focus ?? {};

  factory Progress.fromJson(Map<String, dynamic> j) => Progress(
        days: {for (final e in _map(j['days']).entries) e.key: DayProgress.fromJson(_map(e.value))},
        done: {for (final e in _map(j['done']).entries) e.key: _str(e.value)},
        taskEdits: {for (final e in _map(j['taskEdits']).entries) e.key: Edit.fromJson(_map(e.value))},
        added: _list(j['added']).map((e) => AddedTask.fromJson(_map(e))).toList(),
        pieceEdits: {for (final e in _map(j['pieceEdits']).entries) e.key: Edit.fromJson(_map(e.value))},
        removedAt: {for (final e in _map(j['removed']).entries) e.key: _str(e.value)},
        focus: {for (final e in _map(j['focus']).entries) e.key: _str(e.value)},
      );

  Map<String, dynamic> toJson() => {
        'days': {for (final e in days.entries) e.key: e.value.toJson()},
        'done': done,
        'taskEdits': {for (final e in taskEdits.entries) e.key: e.value.toJson()},
        'added': added.map((a) => a.toJson()).toList(),
        'pieceEdits': {for (final e in pieceEdits.entries) e.key: e.value.toJson()},
        'removed': removedAt,
        if (focus.isNotEmpty) 'focus': focus,
      };

  DayProgress day(String date) => days.putIfAbsent(date, () => DayProgress());
}

/// One line of the day's minimum: a question goal, a daily item from the plan's note, or the review.
class MinItem {
  final String kind; // goal | tick | review
  final String name;
  final String note;
  final int count;
  final int target;
  final bool done;
  const MinItem({required this.kind, required this.name, this.note = '', this.count = 0, this.target = 0, required this.done});

  Map<String, dynamic> toJson() => {'kind': kind, 'name': name, 'count': count, 'target': target, 'done': done};
}

/// A daily item written in a day's note ("Her gün 20 dk integral (12 Ocak'a kadar).").
class DailyItem {
  final String name;
  final String until;
  const DailyItem(this.name, this.until);
}

final _daily = RegExp(r'[Hh]er gün\s+([^.(]+?)\s*(?:\(([^)]*)\))?\s*(?:\.|$)');

List<DailyItem> dailyItems(String note) =>
    [for (final m in _daily.allMatches(note)) DailyItem(m.group(1)!.trim(), (m.group(2) ?? '').trim())];

/// The note without its daily items.
String plainNote(String note) => note.replaceAll(_daily, '').replaceAll(RegExp(r'\s+'), ' ').trim();

/// An exam from the plan or from e-Okul.
class ExamItem {
  final String key; // subject key, see subjects.dart
  final String name;
  final String detail;
  final String date;
  const ExamItem({required this.key, required this.name, this.detail = '', required this.date});
}
