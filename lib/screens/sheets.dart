import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../ui/common.dart';

Future<void> _sheet(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: builder(ctx),
      ),
    );

/// The tasks of one day, with edit and add.
Future<void> showDaySheet(BuildContext context, String date) => _sheet(context, (ctx) {
      return Consumer<AppState>(builder: (ctx, s, _) {
        final c = PC.of(ctx);
        final tasks = s.tasksFor(date);
        return Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Kicker(longDate(parseYmd(date))),
            const SizedBox(height: 6),
            Text(tasks.isEmpty ? 'İş yok' : '${tasks.length} iş', style: T.display(ctx, size: 22)),
            const SizedBox(height: 12),
            if (tasks.isEmpty)
              Text(s.noteFor(date).isEmpty ? 'Yalnızca minimum.' : s.noteFor(date),
                  style: T.body(ctx, color: c.muted))
            else
              HairList(children: [
                for (final t in tasks)
                  Row(
                    children: [
                      CheckSquare(value: t.done, onTap: () => s.toggleDone(t), size: 22),
                      const SizedBox(width: 4),
                      Expanded(
                        child: Text(t.task.title,
                            style: T.body(ctx).copyWith(decoration: t.done ? TextDecoration.lineThrough : null)),
                      ),
                      TextButton(
                        onPressed: () => showTaskSheet(ctx, date: date, existing: t),
                        child: Text('Düzenle', style: T.body(ctx, size: 13, color: c.sl)),
                      ),
                    ],
                  ),
              ]),
            const SizedBox(height: 14),
            GhostButton(label: '+ Bu güne iş ekle', onTap: () => showTaskSheet(ctx, date: date)),
          ],
        );
      });
    });

/// Edit an existing task, or add a new one when [existing] is null.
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
      if (subject.isNotEmpty && !names.contains(subject)) names.add(subject);
      return Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(existing == null ? 'Yeni iş' : 'İşi düzenle'),
          const SizedBox(height: 12),
          TextField(controller: title, autofocus: existing == null, decoration: fieldDeco(ctx, label: 'İş')),
          const SizedBox(height: 10),
          TextField(
            controller: detail,
            minLines: 2,
            maxLines: 4,
            decoration: fieldDeco(ctx, label: 'Ayrıntı (isteğe bağlı)'),
          ),
          const SizedBox(height: 12),
          Text('Ders', style: T.body(ctx, size: 12, color: c.muted)),
          const SizedBox(height: 6),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final n in ['', ...names])
                ChoiceChip(
                  label: Text(n.isEmpty ? 'Yok' : n),
                  selected: subject == n,
                  onSelected: (_) => setState(() => subject = n),
                  selectedColor: c.ink,
                  labelStyle: T.body(ctx, size: 12.5, color: subject == n ? c.bg : c.ink),
                  side: BorderSide(color: c.line2),
                  backgroundColor: Colors.transparent,
                  showCheckmark: false,
                ),
            ],
          ),
          if (existing == null) ...[
            const SizedBox(height: 12),
            Text('Gün', style: T.body(ctx, size: 12, color: c.muted)),
            const SizedBox(height: 6),
            SizedBox(
              height: 36,
              child: ListView(
                scrollDirection: Axis.horizontal,
                children: [
                  for (var i = 0; i < 14; i++)
                    Builder(builder: (_) {
                      final d = ymd(addDays(dateOnly(DateTime.now()), i));
                      final sel = d == day;
                      return Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                          label: Text(shortDay(parseYmd(d))),
                          selected: sel,
                          onSelected: (_) => setState(() => day = d),
                          selectedColor: c.ink,
                          labelStyle: T.mono(ctx, size: 11.5, color: sel ? c.bg : c.ink),
                          side: BorderSide(color: c.line2),
                          backgroundColor: Colors.transparent,
                          showCheckmark: false,
                        ),
                      );
                    }),
                ],
              ),
            ),
          ],
          const SizedBox(height: 18),
          Row(
            children: [
              if (existing != null)
                TextButton(
                  onPressed: () {
                    s.deleteTask(existing);
                    Navigator.pop(ctx);
                  },
                  child: Text('Sil', style: T.body(ctx, size: 14, color: c.bad)),
                ),
              const Spacer(),
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.ink,
                  foregroundColor: c.bg,
                  minimumSize: const Size(0, 44),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () {
                  final t = title.text.trim();
                  if (t.isEmpty) return;
                  if (existing == null) {
                    s.addTask(day, title: t, detail: detail.text.trim(), subject: subject);
                  } else {
                    s.editTask(existing, title: t, detail: detail.text.trim(), subject: subject);
                  }
                  Navigator.pop(ctx);
                },
                child: const Text('Kaydet'),
              ),
            ],
          ),
        ],
      );
    });
  });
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
        Kicker(p.name),
        const SizedBox(height: 12),
        TextField(controller: state, minLines: 1, maxLines: 3, decoration: fieldDeco(ctx, label: 'Durum')),
        const SizedBox(height: 10),
        TextField(controller: next, decoration: fieldDeco(ctx, label: 'Sıradaki adım')),
        const SizedBox(height: 8),
        Text('Değişiklik GitHub\'a da yazılır; haftalık planlamada görürüm.',
            style: T.body(ctx, size: 12.5, color: c.muted)),
        const SizedBox(height: 16),
        Align(
          alignment: Alignment.centerRight,
          child: FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: c.ink,
              foregroundColor: c.bg,
              minimumSize: const Size(0, 44),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () {
              s.editPiece(p, state: state.text.trim(), next: next.text.trim());
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ),
      ],
    );
  });
}
