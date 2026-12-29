import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'today.dart';

Future<void> _sheet(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(16, 0, 16, MediaQuery.of(ctx).viewInsets.bottom + 20),
        child: SafeArea(top: false, child: SingleChildScrollView(child: builder(ctx))),
      ),
    );

/// One day: its tasks, with edit and add, and its minimum when it has come.
Future<void> showDaySheet(BuildContext context, String date) => _sheet(context, (ctx) {
      return Consumer<AppState>(builder: (ctx, s, _) {
        final c = PC.of(ctx);
        final tasks = s.tasksFor(date);
        final d = parseYmd(date);
        final past = date.compareTo(todayYmd()) <= 0;
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(kDayLong[d.weekday - 1], style: T.body(ctx, color: c.muted)),
                      Text(dayMonth(d), style: T.display(ctx, size: 20)),
                    ],
                  ),
                ),
                Lamp(lit: s.dayLit(date), width: 26),
                const SizedBox(width: 6),
              ],
            ),
            const SizedBox(height: 12),
            Section(
              title: 'İşler',
              aside: tasks.isEmpty ? null : '${tasks.length}',
              action: LinkButton('+ İş ekle', onTap: () => showTaskSheet(ctx, date: date)),
              child: tasks.isEmpty
                  ? Padding(
                      padding: const EdgeInsets.symmetric(vertical: 8),
                      child: Text(s.noteFor(date).isEmpty ? 'Yalnızca minimum' : s.noteFor(date),
                          style: T.body(ctx, color: c.muted)),
                    )
                  : HairList(children: [
                      for (final t in tasks)
                        InkWell(
                          onTap: () => showTaskSheet(ctx, date: date, existing: t),
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(minHeight: 52),
                            child: Row(
                              children: [
                                SubjectIcon('${t.task.subject} ${t.task.title}'),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Text(
                                    t.task.title,
                                    style: T.body(ctx, weight: FontWeight.w500, color: t.done ? c.muted : c.ink).copyWith(
                                        decoration: t.done ? TextDecoration.lineThrough : null,
                                        decorationColor: c.muted),
                                  ),
                                ),
                                Transform.translate(
                                  offset: const Offset(9, 0),
                                  child: RoundCheck(value: t.done, label: t.task.title, onTap: () => s.toggleDone(t)),
                                ),
                              ],
                            ),
                          ),
                        ),
                    ]),
            ),
            if (tasks.isNotEmpty && s.noteFor(date).isNotEmpty)
              Padding(
                padding: const EdgeInsets.fromLTRB(2, 0, 2, 14),
                child: Text(s.noteFor(date), style: T.body(ctx, size: 12, color: c.muted)),
              ),
            if (past) MinimumCard(date: date),
          ],
        );
      });
    });

/// Edit an existing task, or add a new one when [existing] is null. The day strip
/// also moves an existing task.
Future<void> showTaskSheet(BuildContext context, {required String date, TaskView? existing}) {
  final s = context.read<AppState>();
  final title = TextEditingController(text: existing?.task.title ?? '');
  final detail = TextEditingController(text: existing?.task.detail ?? '');
  var subject = existing?.task.subject ?? '';
  var day = date;
  return _sheet(context, (ctx) {
    return StatefulBuilder(builder: (ctx, setState) {
      final c = PC.of(ctx);
      final names = s.settings.subjects.map((x) => x.name).toList();
      if (subject.isNotEmpty && !names.contains(subject)) names.insert(0, subject);
      final today = dateOnly(clock());
      final first = parseYmd(date).isBefore(today) ? parseYmd(date) : today;
      final span = daysBetween(first, today) + 21;
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(existing == null ? 'Yeni iş' : 'İşi düzenle', style: T.display(ctx, size: 20)),
          const SizedBox(height: 16),
          _Field('İş', TextField(controller: title, autofocus: existing == null, style: T.body(ctx, size: 16), decoration: fieldDeco(ctx))),
          _Field(
            'Ayrıntı',
            TextField(controller: detail, minLines: 2, maxLines: 4, style: T.body(ctx, size: 16), decoration: fieldDeco(ctx)),
          ),
          _Field(
            'Ders',
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final n in names)
                  _Choice(
                    label: n,
                    icon: SubjectIcon(n, size: 17),
                    selected: subject == n,
                    onTap: () => setState(() => subject = subject == n ? '' : n),
                  ),
              ],
            ),
          ),
          _Field(
            'Gün',
            SizedBox(
              height: 74,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: span,
                separatorBuilder: (_, __) => const SizedBox(width: 6),
                itemBuilder: (_, i) {
                  final d = addDays(first, i);
                  final key = ymd(d);
                  return _DayCell(
                    day: d,
                    load: s.tasksFor(key).length,
                    selected: key == day,
                    onTap: () => setState(() => day = key),
                  );
                },
              ),
            ),
            aside: 'Noktalar o günkü iş sayısı',
          ),
          Row(
            children: [
              if (existing != null)
                LinkButton('Sil', color: c.bad, onTap: () {
                  s.deleteTask(existing);
                  Navigator.pop(ctx);
                  if (context.mounted) {
                    showUndo(context, 'Silindi: ${existing.task.title}', () => s.restoreTask(existing));
                  }
                }),
              const Spacer(),
              PrimaryButton('Kaydet', onTap: () {
                final t = title.text.trim();
                if (t.isEmpty) return;
                if (existing == null) {
                  s.addTask(day, title: t, detail: detail.text.trim(), subject: subject);
                } else {
                  s.editTask(existing, title: t, detail: detail.text.trim(), subject: subject, date: day);
                }
                Navigator.pop(ctx);
              }),
            ],
          ),
        ],
      );
    });
  });
}

class _Field extends StatelessWidget {
  final String label;
  final String? aside;
  final Widget child;
  const _Field(this.label, this.child, {this.aside});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(label, style: T.body(context, size: 12, color: c.muted)),
              const Spacer(),
              if (aside != null) Text(aside!, style: T.body(context, size: 12, color: c.muted)),
            ],
          ),
          const SizedBox(height: 6),
          child,
        ],
      ),
    );
  }
}

class _Choice extends StatelessWidget {
  final String label;
  final Widget icon;
  final bool selected;
  final VoidCallback onTap;
  const _Choice({required this.label, required this.icon, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Semantics(
      button: true,
      selected: selected,
      child: InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: onTap,
        child: Container(
          height: 40,
          padding: EdgeInsets.symmetric(horizontal: selected ? 12 : 13),
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: selected ? c.ink : c.line2, width: selected ? 2 : 1),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              icon,
              const SizedBox(width: 6),
              Text(label, style: T.body(context, weight: selected ? FontWeight.w600 : FontWeight.w500)),
            ],
          ),
        ),
      ),
    );
  }
}

class _DayCell extends StatelessWidget {
  final DateTime day;
  final int load;
  final bool selected;
  final VoidCallback onTap;
  const _DayCell({required this.day, required this.load, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '${dateWithDay(day, long: true)}, $load iş',
      excludeSemantics: true,
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Container(
          width: 54,
          decoration: BoxDecoration(
            color: c.paper,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: selected ? c.ink : c.line, width: selected ? 2 : 1),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(kDayShort[day.weekday - 1], style: T.body(context, size: 12, height: 1.3, color: c.muted)),
              Text('${day.day}', style: T.body(context, size: 16, height: 1.3, weight: FontWeight.w600)),
              const SizedBox(height: 3),
              SizedBox(
                height: 5,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 3,
                  children: [
                    for (var i = 0; i < load.clamp(0, 5); i++)
                      Container(width: 5, height: 5, decoration: BoxDecoration(color: c.sl, shape: BoxShape.circle)),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

Future<void> showPieceSheet(BuildContext context, Piece p) {
  final s = context.read<AppState>();
  final state = TextEditingController(text: p.state);
  final next = TextEditingController(text: p.next);
  return _sheet(context, (ctx) {
    final c = PC.of(ctx);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(p.name, style: T.display(ctx, size: 20)),
        const SizedBox(height: 16),
        _Field('Durum',
            TextField(controller: state, minLines: 1, maxLines: 3, style: T.body(ctx, size: 16), decoration: fieldDeco(ctx))),
        _Field('Sıradaki adım', TextField(controller: next, style: T.body(ctx, size: 16), decoration: fieldDeco(ctx))),
        Row(
          children: [
            Expanded(
              child: Text('GitHub’a da yazılır, haftalık planlamada görülür.',
                  style: T.body(ctx, size: 12, color: c.muted)),
            ),
            const SizedBox(width: 12),
            PrimaryButton('Kaydet', onTap: () {
              s.editPiece(p, state: state.text.trim(), next: next.text.trim());
              Navigator.pop(ctx);
            }),
          ],
        ),
      ],
    );
  });
}
