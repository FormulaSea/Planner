import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_store.dart';
import '../state.dart';
import '../subjects.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'sheets.dart';

class WeekScreen extends StatefulWidget {
  const WeekScreen({super.key});
  @override
  State<WeekScreen> createState() => _WeekScreenState();
}

class _WeekScreenState extends State<WeekScreen> {
  int _offset = 0; // weeks from this week

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<SchoolStore>();
    final c = PC.of(context);
    final monday = addDays(mondayOf(clock()), 7 * _offset);
    final dates = [for (var i = 0; i < 7; i++) ymd(addDays(monday, i))];

    var tasks = 0, tasksDone = 0, minDays = 0, asked = 0, target = 0;
    for (final d in dates) {
      final ts = s.tasksFor(d);
      tasks += ts.length;
      tasksDone += ts.where((t) => t.done).length;
      if (s.minimumMet(d)) minDays++;
      for (final g in s.settings.goals) {
        asked += s.countFor(g, d);
        target += s.targetFor(g, d);
      }
    }
    final sunday = addDays(monday, 6);

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        PageHeader(
          kicker: _range(monday, sunday),
          title: switch (_offset) { 1 => 'Gelecek hafta', -1 => 'Geçen hafta', _ => 'Hafta' },
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              BoxButton(icon: 'left', label: 'Önceki hafta', onTap: () => setState(() => _offset--)),
              const SizedBox(width: 6),
              BoxButton(icon: 'right', label: 'Sonraki hafta', onTap: () => setState(() => _offset++)),
            ],
          ),
        ),
        Paper(
          padding: const EdgeInsets.fromLTRB(14, 18, 14, 14),
          child: Column(
            children: [
              LanternRope(dates: dates),
              const SizedBox(height: 10),
              Text('İşleri ve minimumu biten günün feneri yanar.',
                  textAlign: TextAlign.center, style: T.body(context, size: 12, color: c.muted)),
              const SizedBox(height: 12),
              const Divider(),
              const SizedBox(height: 12),
              StatRow([
                ('$tasksDone', '$tasks', 'iş'),
                ('$minDays', '7', 'gün minimum'),
                ('$asked', '$target', 'soru'),
              ]),
            ],
          ),
        ),
        Paper(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2),
          child: HairList(children: [for (final d in dates) _DayRow(date: d)]),
        ),
        _NextWeek(monday: addDays(monday, 7)),
      ],
    );
  }

  static String _range(DateTime a, DateTime b) =>
      a.month == b.month ? '${a.day} – ${dayMonth(b)}' : '${dayMonth(a)} – ${dayMonth(b)}';
}

/// Seven lanterns on a cord, one per day.
class LanternRope extends StatelessWidget {
  final List<String> dates;
  const LanternRope({super.key, required this.dates});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final today = todayYmd();
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          left: 0,
          right: 0,
          top: -6,
          height: 12,
          child: CustomPaint(painter: _CordPainter(c.sl)),
        ),
        Row(
          children: [
            for (final d in dates)
              Expanded(
                child: InkWell(
                  borderRadius: BorderRadius.circular(12),
                  onTap: () => showDaySheet(context, d),
                  child: Column(
                    children: [
                      Lamp(lit: s.dayLit(d), width: 28),
                      const SizedBox(height: 2),
                      Text(kDayShort[parseYmd(d).weekday - 1],
                          style: T.body(context,
                              size: 12,
                              color: d == today ? c.accent : c.muted,
                              weight: d == today ? FontWeight.w600 : FontWeight.w400)),
                      Text('${parseYmd(d).day}',
                          style: T.body(context, weight: d == today ? FontWeight.w600 : FontWeight.w400)),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class _CordPainter extends CustomPainter {
  final Color color;
  _CordPainter(this.color);

  @override
  void paint(Canvas canvas, Size size) {
    final x = size.width / 700, y = size.height / 16;
    final p = Path()
      ..moveTo(0, 2 * y)
      ..quadraticBezierTo(25 * x, 5 * y, 50 * x, 8 * y);
    for (var i = 1; i < 7; i++) {
      p.quadraticBezierTo(i * 100 * x, 15 * y, (i * 100 + 50) * x, 8 * y);
    }
    p.quadraticBezierTo(675 * x, 5 * y, 700 * x, 2 * y);
    canvas.drawPath(
        p,
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1.2);
  }

  @override
  bool shouldRepaint(covariant _CordPainter old) => old.color != color;
}

/// Figures side by side: "1 / 7 gün minimum".
class StatRow extends StatelessWidget {
  final List<(String, String, String)> items;
  const StatRow(this.items, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return IntrinsicHeight(
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (var i = 0; i < items.length; i++)
            Expanded(
              child: Container(
                padding: EdgeInsets.only(left: i == 0 ? 2 : 14, right: 4),
                decoration: BoxDecoration(border: i == 0 ? null : Border(left: BorderSide(color: c.line))),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text.rich(TextSpan(children: [
                        TextSpan(text: items[i].$1, style: T.display(context, size: 20)),
                        if (items[i].$2.isNotEmpty)
                          TextSpan(text: ' / ${items[i].$2}', style: T.body(context, color: c.muted)),
                      ])),
                    ),
                    Text(items[i].$3, style: T.body(context, size: 12, color: c.muted)),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final String date;
  const _DayRow({required this.date});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final d = parseYmd(date);
    final today = date == todayYmd();
    final tasks = s.tasksFor(date);
    var note = s.noteFor(date);
    if (note.endsWith('.')) note = note.substring(0, note.length - 1);
    if (tasks.isEmpty && note.isEmpty) note = 'Yalnızca minimum';
    return InkWell(
      onTap: () => showDaySheet(context, date),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 13),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 40,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(kDayShort[d.weekday - 1],
                      style: T.body(context,
                          size: 12,
                          height: 1.3,
                          color: today ? c.accent : c.muted,
                          weight: today ? FontWeight.w600 : FontWeight.w400)),
                  Text('${d.day}',
                      style: T.display(context,
                          size: 20,
                          color: today ? c.accent : c.ink,
                          weight: today ? FontWeight.w600 : FontWeight.w500)),
                ],
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(top: 2),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: 7,
                  children: [
                    for (final t in tasks)
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Padding(
                            padding: const EdgeInsets.only(top: 2),
                            child: SubjectIcon('${t.task.subject} ${t.task.title}', size: 17),
                          ),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Text(
                              t.task.title,
                              style: T.body(context,
                                      weight: today ? FontWeight.w500 : FontWeight.w400,
                                      color: t.done ? c.muted : c.ink)
                                  .copyWith(
                                      decoration: t.done ? TextDecoration.lineThrough : null,
                                      decorationColor: c.muted),
                            ),
                          ),
                        ],
                      ),
                    if (note.isNotEmpty) Text(note, style: T.body(context, size: 12, color: c.muted)),
                  ],
                ),
              ),
            ),
            Padding(padding: const EdgeInsets.only(top: 10), child: SIcon('right', size: 16, color: c.muted)),
          ],
        ),
      ),
    );
  }
}

/// Exams and deadlines of the week after the one shown.
class _NextWeek extends StatelessWidget {
  final DateTime monday;
  const _NextWeek({required this.monday});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final from = ymd(monday), to = ymd(addDays(monday, 6));
    bool inWeek(String d) => d.compareTo(from) >= 0 && d.compareTo(to) <= 0;
    final items = <(String, String, String)>[
      for (final e in s.examsAhead(days: 400))
        if (inWeek(e.date)) (e.date, e.name, e.key),
      for (final d in s.plan.deadlines)
        if (d.start != null && inWeek(d.start!) && !AppState.isExam(d) && !AppState.isExamPeriod(d))
          (d.start!, d.title, subjectKey(d.title)),
    ]..sort((a, b) => a.$1.compareTo(b.$1));
    if (items.isEmpty) return const SizedBox.shrink();
    return Section(
      title: 'Haftaya',
      aside: _WeekScreenState._range(monday, addDays(monday, 6)),
      child: HairList(children: [
        for (final (date, title, key) in items)
          ConstrainedBox(
            constraints: const BoxConstraints(minHeight: 46),
            child: Row(
              children: [
                SubjectIcon(key),
                const SizedBox(width: 10),
                Expanded(child: Text(title, style: T.body(context, weight: FontWeight.w500))),
                Text(dateWithDay(parseYmd(date)), style: T.body(context, size: 12, color: c.muted)),
              ],
            ),
          ),
      ]),
    );
  }
}
