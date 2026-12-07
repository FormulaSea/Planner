import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_store.dart';
import '../state.dart';
import '../theme.dart';
import '../ui/common.dart';
import '../ui/mica.dart';
import 'school.dart';
import 'sheets.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final now = dateOnly(DateTime.now());
    final today = ymd(now);
    final tasks = s.tasksFor(today);
    final carried = s.carried();
    final school = context.watch<SchoolStore>();
    final lessons = school.lessonsOn(now);
    final soon = school.upcomingExams(days: 7);

    return RefreshIndicator(
      onRefresh: s.pull,
      color: c.accent,
      backgroundColor: c.paper,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          PageHeader(kicker: longDate(now), title: 'Bugün', trailing: _SyncDot(s)),
          if (carried.isNotEmpty) ...[
            Section(
              title: 'Dünden kalan',
              aside: '${carried.length} iş',
              child: HairList(
                children: [for (final t in carried) _CarriedRow(t)],
              ),
            ),
          ],
          if (tasks.isEmpty)
            _NoTaskCard(note: s.noteFor(today))
          else
            for (final t in tasks) ...[
              _TaskCard(t),
              const SizedBox(height: 12),
            ],
          const SizedBox(height: 12),
          if (lessons.isNotEmpty || soon.isNotEmpty)
            Section(
              title: 'Okulda',
              aside: lessons.isNotEmpty ? '${lessons.length} ders' : null,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (lessons.isNotEmpty)
                    Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: LessonStrip(lessons)),
                  if (soon.isNotEmpty) HairList(children: [for (final e in soon) ExamRow(e, today: now)]),
                ],
              ),
            ),
          Section(
            title: 'Minimum',
            aside: s.minimumMet(today) ? 'tamam' : null,
            child: HairList(
              children: [
                for (final g in s.settings.goals)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 10),
                    child: Row(
                      children: [
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(g.name, style: T.body(context)),
                              const SizedBox(height: 8),
                              Track(
                                value: s.targetFor(g, today) == 0
                                    ? 1
                                    : s.countFor(g, today) / s.targetFor(g, today),
                                color: s.countFor(g, today) >= s.targetFor(g, today) ? c.ok : c.ink,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(width: 14),
                        NumField(
                          value: s.countFor(g, today),
                          borderColor: s.countFor(g, today) >= s.targetFor(g, today) ? c.ok : null,
                          onChanged: (v) => s.setCount(today, g, v),
                        ),
                        const SizedBox(width: 8),
                        SizedBox(
                          width: 38,
                          child: Text('/ ${s.targetFor(g, today)}',
                              style: T.mono(context,
                                  color: s.countFor(g, today) >= s.targetFor(g, today) ? c.ok : c.muted)),
                        ),
                      ],
                    ),
                  ),
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 4),
                  child: Row(
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${s.settings.reviewMinutes} dk konu tekrarı', style: T.body(context)),
                            Text('Günün matematik ya da fizik konusu',
                                style: T.body(context, size: 12.5, color: c.muted)),
                          ],
                        ),
                      ),
                      CheckSquare(value: s.reviewDone(today), onTap: () => s.toggleReview(today)),
                    ],
                  ),
                ),
              ],
            ),
          ),
          Text(
            s.settings.carryOver
                ? (carried.isEmpty
                    ? 'Dünden kalan iş yok. Bitmeyen iş yarın sabah buraya kendiliğinden gelir.'
                    : 'Biten iş, bittiği güne işlenir. Telafi yok, kaldığın yerden devam.')
                : 'Bitmeyen işler taşınmıyor (Ayarlar → Genel).',
            style: T.body(context, size: 12.5, color: c.muted),
          ),
        ],
      ),
    );
  }
}

class _SyncDot extends StatelessWidget {
  final AppState s;
  const _SyncDot(this.s);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    if (s.syncing) {
      return const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2));
    }
    final err = s.syncError != null;
    return Tooltip(
      message: err ? s.syncError! : 'Senkron tamam',
      child: Container(
        width: 9,
        height: 9,
        margin: const EdgeInsets.only(bottom: 10),
        decoration: BoxDecoration(color: err ? c.warn : c.ok, shape: BoxShape.circle),
      ),
    );
  }
}

class _TaskCard extends StatelessWidget {
  final TaskView t;
  const _TaskCard(this.t);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    return MicaCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Kicker(t.task.subject.isEmpty ? 'Günün işi' : 'Günün işi · ${t.task.subject}'),
          const SizedBox(height: 8),
          Text(
            t.task.title,
            style: T.display(context, size: 23).copyWith(
                  decoration: t.done ? TextDecoration.lineThrough : null,
                  color: t.done ? c.muted : c.ink,
                ),
          ),
          if (t.task.detail.isNotEmpty) ...[
            const SizedBox(height: 6),
            Text(t.task.detail, style: T.body(context, size: 14, color: c.sl)),
          ],
          const SizedBox(height: 14),
          Row(
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: t.done ? c.ok : c.ink,
                  foregroundColor: c.bg,
                  minimumSize: const Size(0, 42),
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => s.toggleDone(t),
                child: Text(t.done ? 'Bitti ✓' : 'Bitti', style: const TextStyle(fontWeight: FontWeight.w600)),
              ),
              const SizedBox(width: 6),
              TextButton(
                onPressed: () => showTaskSheet(context, date: t.date, existing: t),
                child: Text('Düzenle', style: T.body(context, size: 13.5, color: c.sl)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _NoTaskCard extends StatelessWidget {
  final String note;
  const _NoTaskCard({required this.note});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Kicker('Günün işi'),
          const SizedBox(height: 8),
          Text(note.isEmpty ? 'Yalnızca minimum' : note, style: T.display(context, size: 22)),
          const SizedBox(height: 6),
          Text('Bugün tek iş minimumlar. Bitince dur.', style: T.body(context, size: 14, color: c.sl)),
        ],
      ),
    );
  }
}

class _CarriedRow extends StatelessWidget {
  final TaskView t;
  const _CarriedRow(this.t);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    return InkWell(
      onTap: () => showTaskSheet(context, date: t.date, existing: t),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 4),
        child: Row(
          children: [
            SizedBox(width: 56, child: Text(shortDay(parseYmd(t.date)), style: T.mono(context, color: c.warn))),
            Expanded(child: Text(t.task.title, style: T.body(context, size: 14))),
            CheckSquare(value: t.done, onTap: () => s.toggleDone(t), size: 22),
          ],
        ),
      ),
    );
  }
}
