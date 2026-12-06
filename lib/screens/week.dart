import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../state.dart';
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
    final c = PC.of(context);
    final monday = addDays(mondayOf(DateTime.now()), 7 * _offset);
    final dates = [for (var i = 0; i < 7; i++) ymd(addDays(monday, i))];
    final today = todayYmd();

    var taskTotal = 0, taskDone = 0, minDays = 0, qDone = 0, qTarget = 0;
    for (final d in dates) {
      final ts = s.tasksFor(d);
      taskTotal += ts.length;
      taskDone += ts.where((t) => t.done).length;
      if (s.minimumMet(d)) minDays++;
      for (final g in s.settings.goals) {
        final n = s.countFor(g, d);
        final t = s.targetFor(g, d);
        qDone += n;
        qTarget += t;
      }
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        PageHeader(
          kicker: weekRange(monday),
          title: _offset == 0 ? 'Hafta' : (_offset == 1 ? 'Gelecek hafta' : (_offset == -1 ? 'Geçen hafta' : 'Hafta')),
          trailing: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              IconButton(
                onPressed: () => setState(() => _offset--),
                icon: Icon(Icons.chevron_left_rounded, color: c.sl),
                visualDensity: VisualDensity.compact,
              ),
              IconButton(
                onPressed: () => setState(() => _offset++),
                icon: Icon(Icons.chevron_right_rounded, color: c.sl),
                visualDensity: VisualDensity.compact,
              ),
            ],
          ),
        ),
        _Quick(items: [
          ('Gün işi', '$taskDone / $taskTotal'),
          ('Minimum', '$minDays / 7'),
          ('Soru', '$qDone / $qTarget'),
        ]),
        const SizedBox(height: 18),
        HairList(
          children: [
            for (final d in dates) _DayRow(date: d, isToday: d == today),
          ],
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            _Legend(color: c.ok, label: 'tamam'),
            const SizedBox(width: 14),
            _Legend(color: c.warn, label: 'kaydı'),
            const SizedBox(width: 14),
            _Legend(color: c.line2, label: 'bekliyor'),
            const Spacer(),
            GhostButton(
              label: '+ İş ekle',
              onTap: () => showTaskSheet(context, date: dates.contains(today) ? today : dates.first),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text('Plan GitHub\'dan gelir. Bir güne dokunup işini değiştirebilir ya da yeni iş ekleyebilirsin.',
            style: T.body(context, size: 12.5, color: c.muted)),
      ],
    );
  }
}

class _Quick extends StatelessWidget {
  final List<(String, String)> items;
  const _Quick({required this.items});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      decoration: BoxDecoration(
        border: Border(top: BorderSide(color: c.ink), bottom: BorderSide(color: c.line)),
      ),
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < items.length; i++)
              Expanded(
                child: Container(
                  padding: EdgeInsets.fromLTRB(i == 0 ? 0 : 12, 12, 8, 12),
                  decoration: BoxDecoration(
                    border: i == items.length - 1 ? null : Border(right: BorderSide(color: c.line)),
                  ),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(items[i].$1, style: T.body(context, size: 12.5, color: c.muted)),
                      const SizedBox(height: 4),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(items[i].$2, style: T.display(context, size: 22)),
                      ),
                    ],
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

class _DayRow extends StatelessWidget {
  final String date;
  final bool isToday;
  const _DayRow({required this.date, required this.isToday});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final d = parseYmd(date);
    final tasks = s.tasksFor(date);
    final status = s.statusFor(date);
    final (label, dot) = switch (status) {
      DayStatus.done => ('tamam', c.ok),
      DayStatus.late => ('kaydı', c.warn),
      DayStatus.today => ('bugün', c.accent),
      DayStatus.upcoming => ('bekliyor', c.line2),
      DayStatus.minimum => ('minimum', c.line),
    };
    final quiet = tasks.isEmpty;
    return InkWell(
      onTap: () => showDaySheet(context, date),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 62,
              child: Text(
                '${isToday ? '* ' : ''}${shortDay(d)}',
                style: T.mono(context, size: 12, color: isToday ? c.accent : c.muted),
              ),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (quiet)
                    Text(s.noteFor(date).isEmpty ? 'Yalnızca minimum' : s.noteFor(date),
                        style: T.body(context, color: c.muted))
                  else
                    for (final t in tasks)
                      Text(
                        t.task.title,
                        style: T.body(context, weight: isToday ? FontWeight.w600 : FontWeight.w400).copyWith(
                              decoration: t.done ? TextDecoration.lineThrough : null,
                              color: t.done ? c.muted : c.ink,
                            ),
                      ),
                ],
              ),
            ),
            const SizedBox(width: 8),
            StatusPill(label: label, dot: dot, strong: isToday),
          ],
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final String label;
  const _Legend({required this.color, required this.label});

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 7, height: 7, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
          const SizedBox(width: 5),
          Text(label, style: T.body(context, size: 12, color: PC.of(context).muted)),
        ],
      );
}
