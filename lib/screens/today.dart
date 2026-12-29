import 'dart:async';

import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_store.dart';
import '../models.dart';
import '../state.dart';
import '../subjects.dart';
import '../theme.dart';
import '../ui/common.dart';
import '../updater.dart';
import 'school.dart';
import 'sheets.dart';

String greeting(DateTime now, String name) {
  final h = now.hour;
  final g = h >= 5 && h < 11
      ? 'Günaydın'
      : h >= 11 && h < 18
          ? 'İyi günler'
          : h >= 18 && h < 23
              ? 'İyi akşamlar'
              : 'İyi geceler';
  return name.isEmpty ? g : '$g, $name';
}

/// "4 gün", "yarın", "bugün".
String daysLeft(int d) => d <= 0 ? 'bugün' : (d == 1 ? 'yarın' : '$d gün');

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final now = clock();
    final today = ymd(now);
    final tasks = s.tasksFor(today);
    final open = tasks.where((t) => !t.done).toList();
    final done = tasks.where((t) => t.done).toList();
    final carried = s.carried();
    final finished = carried.isEmpty && s.dayLit(today);

    return RefreshIndicator(
      onRefresh: s.pull,
      color: c.accent,
      backgroundColor: c.paper,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
        children: [
          PageHeader(
            kicker: '${dayMonth(now)} ${kDayLong[now.weekday - 1]}',
            title: finished ? 'Bugün bitti' : greeting(now, s.settings.name),
            trailing: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (s.syncError != null && !s.syncing)
                  Tooltip(
                    message: s.syncError!,
                    triggerMode: TooltipTriggerMode.longPress,
                    child: IconButton(
                      onPressed: s.pull,
                      icon: SIcon('sync', size: 18, color: c.warn),
                    ),
                  ),
                if (!finished) Lamp(lit: false, width: 30),
              ],
            ),
          ),
          const UpdateCard(),
          if (finished) ...[
            _FinishedCard(tasks: tasks.length),
            const _TomorrowCard(),
            if (done.isNotEmpty)
              Section(
                title: 'Bitenler',
                aside: '${done.length} iş',
                child: HairList(children: [for (final t in done) _TaskRow(t)]),
              ),
            MinimumCard(date: today),
          ] else ...[
            if (carried.isNotEmpty) _CarriedCard(carried, today: today),
            if (open.isNotEmpty) _NextCard(open.first) else _NothingLeftCard(note: s.noteFor(today), any: tasks.isNotEmpty),
            Section(
              title: open.isEmpty && done.isNotEmpty ? 'Bitenler' : 'Sonra',
              aside: open.length > 1 ? '${open.length - 1} iş' : null,
              action: LinkButton('+ İş ekle', onTap: () => showTaskSheet(context, date: today)),
              child: open.length < 2 && done.isEmpty
                  ? const SizedBox.shrink()
                  : HairList(children: [
                      for (final t in open.skip(1)) _TaskRow(t, first: true),
                      for (final t in done) _TaskRow(t),
                    ]),
            ),
            const _ExamsCard(),
            MinimumCard(date: today),
            const SchoolNowCard(),
          ],
          if (s.noteFor(today).isNotEmpty && tasks.isNotEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 2),
              child: Text(s.noteFor(today), style: T.body(context, size: 12, color: c.muted)),
            ),
        ],
      ),
    );
  }
}

/// The task of the day: its topic's drawing, what to do, and three ways on.
class _NextCard extends StatelessWidget {
  final TaskView t;
  const _NextCard(this.t);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    final key = subjectKey('${t.task.subject} ${t.task.title}');
    return Paper(
      padding: EdgeInsets.zero,
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ArtBanner(artFor(t.task.subject, t.task.title)),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 10, 12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text('Günün işi', style: T.body(context, color: c.accent, weight: FontWeight.w600)),
                    const Spacer(),
                    if (t.task.subject.isNotEmpty || key != 'diger') ...[
                      SubjectIcon(key, size: 17),
                      const SizedBox(width: 6),
                      Text(t.task.subject.isEmpty ? subjectNames[key]! : t.task.subject,
                          style: T.body(context, color: c.muted, weight: FontWeight.w500)),
                      const SizedBox(width: 8),
                    ],
                  ],
                ),
                const SizedBox(height: 8),
                Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: Text(t.task.title, style: T.display(context, size: 28)),
                ),
                if (t.task.detail.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: Text(t.task.detail, style: T.body(context, color: c.muted, height: 1.5)),
                  ),
                ],
                const SizedBox(height: 14),
                Row(
                  children: [
                    PrimaryButton('Bitti', onTap: () {
                      s.toggleDone(t);
                      showUndo(context, 'Bitti: ${t.task.title}', () => s.reopen(t.id));
                    }),
                    const SizedBox(width: 6),
                    LinkButton('Yarına at', onTap: () {
                      final from = t.date;
                      final to = ymd(addDays(parseYmd(from), 1));
                      s.moveTask(t, to);
                      showUndo(context, 'Yarına taşındı', () => s.moveBack(t.id, to, from));
                    }),
                    const Spacer(),
                    BoxButton(
                      icon: 'more',
                      label: 'Düzenle, taşı ya da sil',
                      border: false,
                      onTap: () => showTaskSheet(context, date: t.date, existing: t),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// No open task: either a minimum-only day or everything on the list is done.
class _NothingLeftCard extends StatelessWidget {
  final String note;
  final bool any;
  const _NothingLeftCard({required this.note, required this.any});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Paper(
      padding: EdgeInsets.zero,
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const ArtBanner('default', height: 150),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(any ? 'İşler bitti, minimum kaldı' : (note.isEmpty ? 'Yalnızca minimum' : note),
                    style: T.display(context, size: 20)),
                const SizedBox(height: 6),
                Text(any ? 'O da bitince günün feneri yanar.' : 'Bugün tek iş minimum. Bitince dur.',
                    style: T.body(context, color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TaskRow extends StatelessWidget {
  final TaskView t;
  final bool first; // offers to put it first
  const _TaskRow(this.t, {this.first = false});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    return InkWell(
      onTap: () => showTaskSheet(context, date: t.date, existing: t),
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 58),
        child: Row(
          children: [
            SubjectIcon('${t.task.subject} ${t.task.title}'),
            const SizedBox(width: 10),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      t.task.title,
                      style: T.body(context, weight: FontWeight.w500, color: t.done ? c.muted : c.ink)
                          .copyWith(decoration: t.done ? TextDecoration.lineThrough : null, decorationColor: c.muted),
                    ),
                    if (!t.done && t.task.detail.isNotEmpty)
                      Text(t.task.detail,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: T.body(context, size: 12, color: c.muted)),
                  ],
                ),
              ),
            ),
            if (first) LinkButton('Öne al', icon: 'up', size: 12, onTap: () => s.putFirst(t)),
            Transform.translate(
              offset: const Offset(9, 0),
              child: RoundCheck(value: t.done, label: t.task.title, onTap: () => s.toggleDone(t)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Unfinished work from earlier days, with one decision each.
class _CarriedCard extends StatelessWidget {
  final List<TaskView> tasks;
  final String today;
  const _CarriedCard(this.tasks, {required this.today});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    final yesterday = ymd(addDays(parseYmd(today), -1));
    final onlyYesterday = tasks.every((t) => t.date == yesterday);
    return Section(
      title: 'Kalan',
      aside: '${onlyYesterday ? 'dünden ' : ''}${tasks.length} iş',
      child: HairList(children: [
        for (final t in tasks)
          Padding(
            padding: const EdgeInsets.only(top: 4, bottom: 6),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    SubjectIcon('${t.task.subject} ${t.task.title}'),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(t.task.title, style: T.body(context, weight: FontWeight.w500)),
                          if (!onlyYesterday)
                            Text(dateWithDay(parseYmd(t.date)), style: T.body(context, size: 12, color: c.muted)),
                        ],
                      ),
                    ),
                    Transform.translate(
                      offset: const Offset(9, 0),
                      child: RoundCheck(value: false, label: '${t.task.title} bitti', onTap: () => s.toggleDone(t)),
                    ),
                  ],
                ),
                Wrap(
                  spacing: 4,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    PrimaryButton('Bugüne al', outlined: true, onTap: () {
                      final from = t.date;
                      s.moveTask(t, today);
                      showUndo(context, 'Bugüne alındı', () => s.moveBack(t.id, today, from));
                    }),
                    LinkButton('Başka güne', onTap: () => showTaskSheet(context, date: today, existing: t)),
                    LinkButton('Bırak', onTap: () {
                      s.deleteTask(t);
                      showUndo(context, 'Bırakıldı: ${t.task.title}', () => s.restoreTask(t));
                    }),
                  ],
                ),
              ],
            ),
          ),
      ]),
    );
  }
}

class _ExamsCard extends StatelessWidget {
  const _ExamsCard();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<SchoolStore>();
    final c = PC.of(context);
    final today = dateOnly(clock());
    final exams = s.examsAhead().take(3).toList();
    if (exams.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Sınavlara',
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 8),
        child: IntrinsicHeight(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              for (var i = 0; i < exams.length; i++)
                Expanded(
                  child: Container(
                    padding: EdgeInsets.only(left: i == 0 ? 0 : 12, right: 4),
                    decoration: BoxDecoration(border: i == 0 ? null : Border(left: BorderSide(color: c.line))),
                    child: _ExamCell(exams[i], left: daysBetween(today, parseYmd(exams[i].date)), hot: i == 0),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class _ExamCell extends StatelessWidget {
  final ExamItem e;
  final int left;
  final bool hot;
  const _ExamCell(this.e, {required this.left, required this.hot});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final color = hot ? c.accent : c.ink;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            SubjectIcon(e.key, size: 16),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(e.key == 'diger' ? e.name : subjectNames[e.key]!,
                    maxLines: 1, style: T.body(context, weight: FontWeight.w600)),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: left < 2
              ? Text(left <= 0 ? 'Bugün' : 'Yarın', style: T.display(context, size: 28, color: color))
              : Text.rich(TextSpan(children: [
                  TextSpan(text: '$left', style: T.display(context, size: 28, color: color)),
                  TextSpan(text: ' gün', style: T.body(context, color: c.muted)),
                ])),
        ),
        const SizedBox(height: 2),
        FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(dateWithDay(parseYmd(e.date)), style: T.body(context, size: 12, color: c.muted)),
        ),
      ],
    );
  }
}

/// The day's minimum: questions with one-tap steps, daily items and the review as ticks.
class MinimumCard extends StatelessWidget {
  final String date;
  const MinimumCard({super.key, required this.date});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final items = s.minItems(date);
    if (items.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Minimum',
      aside: '${items.where((m) => m.done).length} / ${items.length} tamam',
      child: HairList(children: [
        for (final m in items)
          if (m.kind == 'goal')
            _GoalRow(m, date: date, goal: s.settings.goals.firstWhere((g) => g.name == m.name))
          else
            _TickRow(m, onTap: () => m.kind == 'tick' ? s.toggleTick(date, m.name) : s.toggleReview(date)),
      ]),
    );
  }
}

class _GoalRow extends StatelessWidget {
  final MinItem m;
  final Goal goal;
  final String date;
  const _GoalRow(this.m, {required this.date, required this.goal});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    void add(int n) => s.setCount(date, goal, (m.count + n).clamp(0, 999));
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 62),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(10),
              // Tapping the name sets the exact number.
              onTap: () async {
                final v = await askText(context,
                    title: '${m.name}, kaç soru?', initial: '${m.count}', number: true);
                if (v != null) s.setCount(date, goal, int.tryParse(v) ?? 0);
              },
              child: Padding(
                padding: const EdgeInsets.symmetric(vertical: 10),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(m.name, style: T.body(context, weight: FontWeight.w500)),
                        Text('${m.count} / ${m.target}', style: T.mono(context, color: m.done ? c.ok : c.muted)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Track(value: m.target == 0 ? 1 : m.count / m.target, color: m.done ? c.ok : c.ink),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(width: 14),
          if (m.done) ...[
            SIcon('check', size: 18, color: c.ok),
            const SizedBox(width: 6),
            Text('Tamam', style: T.body(context, color: c.ok, weight: FontWeight.w600)),
          ] else ...[
            BoxButton(icon: 'minus', text: '', label: '${m.name} 5 azalt', onTap: m.count == 0 ? null : () => add(-5)),
            const SizedBox(width: 6),
            BoxButton(text: '+5', label: '${m.name} 5 ekle', onTap: () => add(5)),
            const SizedBox(width: 6),
            BoxButton(text: '+10', label: '${m.name} 10 ekle', onTap: () => add(10)),
          ],
        ],
      ),
    );
  }
}

class _TickRow extends StatelessWidget {
  final MinItem m;
  final VoidCallback onTap;
  const _TickRow(this.m, {required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 58),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(m.name, style: T.body(context, weight: FontWeight.w500, color: m.done ? c.muted : c.ink)),
                if (m.note.isNotEmpty) Text(m.note, style: T.body(context, size: 12, color: c.muted)),
              ],
            ),
          ),
          Transform.translate(
            offset: const Offset(9, 0),
            child: RoundCheck(value: m.done, label: m.name, onTap: onTap),
          ),
        ],
      ),
    );
  }
}

/// The school day right now. Hidden after the last lesson.
class SchoolNowCard extends StatefulWidget {
  const SchoolNowCard({super.key});

  @override
  State<SchoolNowCard> createState() => _SchoolNowCardState();
}

class _SchoolNowCardState extends State<SchoolNowCard> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final school = context.watch<SchoolStore>();
    final c = PC.of(context);
    final now = clock();
    final slots = school.timedLessonsOn(now);
    if (slots.isEmpty) {
      final lessons = school.lessonsOn(now);
      if (lessons.isEmpty) return const SizedBox.shrink();
      return Section(
        title: 'Okulda',
        aside: '${lessons.length} ders',
        child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: LessonStrip(lessons)),
      );
    }
    final m = now.hour * 60 + now.minute;
    if (m >= slots.last.end) return const SizedBox.shrink();
    final i = slots.indexWhere((x) => m < x.end); // the lesson now, or the next one
    final inLesson = m >= slots[i].start;
    final next = inLesson ? (i + 1 < slots.length ? slots[i + 1] : null) : slots[i];
    final (head, sub) = inLesson
        ? ('Şimdi ${slots[i].name}', '${timeDative(slots[i].end)} kadar')
        : i == 0
            ? ('Okul ${timeLocative(slots[i].start)}', 'İlk ders ${slots[i].name}')
            : (slots[i].start - slots[i - 1].end >= 30 ? 'Öğle arası' : 'Teneffüs', '${timeDative(slots[i].start)} kadar');

    Widget two(String a, String b, {bool strong = false}) => Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(a,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: T.body(context, weight: strong ? FontWeight.w600 : FontWeight.w500, color: strong ? c.ink : c.ink2)),
              Text(b,
                  maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context, size: 12, color: c.muted)),
            ],
          ),
        );

    return Section(
      title: 'Okulda',
      aside: '${slots.length} ders, ${timeDative(slots.last.end)} kadar',
      child: Padding(
        padding: const EdgeInsets.only(top: 6, bottom: 10),
        child: Column(
          children: [
            Row(
              children: [
                two(head, sub, strong: true),
                if (next != null && (inLesson || i > 0)) ...[
                  const SizedBox(width: 12),
                  two('Sonra ${next.name}', hhmm(next.start)),
                ],
              ],
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                for (var k = 0; k < slots.length; k++)
                  Expanded(
                    child: Container(
                      height: 8,
                      margin: EdgeInsets.only(right: k == slots.length - 1 ? 0 : 4),
                      decoration: BoxDecoration(
                        color: k < i ? c.line2 : (k == i && inLesson ? c.accent : c.surface2),
                        borderRadius: BorderRadius.circular(4),
                      ),
                    ),
                  ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _FinishedCard extends StatelessWidget {
  final int tasks;
  const _FinishedCard({required this.tasks});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final w = countWord(tasks);
    final title = tasks == 0
        ? 'Minimum tamam'
        : tasks == 1
            ? 'İş de, minimum da tamam'
            : '${trUpper(w[0])}${w.substring(1)} iş de, minimum da tamam';
    return Paper(
      padding: EdgeInsets.zero,
      radius: 22,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            height: 300,
            color: kNight,
            child: Image.asset(artAsset('lantern'),
                fit: BoxFit.cover, alignment: const Alignment(0, -0.2), semanticLabel: 'Işık tanelerinden yanan fener'),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(18, 16, 18, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: T.display(context, size: 20)),
                const SizedBox(height: 6),
                Text('Bugünün feneri yandı. Kalanı yarına bırakabilirsin.', style: T.body(context, color: c.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _TomorrowCard extends StatelessWidget {
  const _TomorrowCard();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final d = addDays(dateOnly(clock()), 1);
    final key = ymd(d);
    final tasks = s.tasksFor(key);
    return Section(
      title: 'Yarın',
      aside: '${dayMonth(d)} ${kDayLong[d.weekday - 1]}',
      action: LinkButton('+ İş ekle', onTap: () => showTaskSheet(context, date: key)),
      child: tasks.isEmpty
          ? Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Text(s.noteFor(key).isEmpty ? 'Yalnızca minimum' : s.noteFor(key),
                  style: T.body(context, color: c.muted)),
            )
          : HairList(children: [for (final t in tasks) _TaskRow(t)]),
    );
  }
}
