import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_store.dart';
import '../models.dart';
import '../state.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'school.dart';
import 'sheets.dart';

class WorkScreen extends StatelessWidget {
  const WorkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final today = dateOnly(DateTime.now());
    final pieces = s.pieces..sort((a, b) => (a.parked ? 1 : 0).compareTo(b.parked ? 1 : 0));

    final dated = s.plan.deadlines.where((d) => d.start != null).toList()
      ..sort((a, b) => a.start!.compareTo(b.start!));
    final upcoming = dated.where((d) => daysBetween(today, parseYmd(d.end ?? d.start!)) >= 0).toList();
    final undated = s.plan.deadlines.where((d) => d.start == null).toList();
    final exams = context.watch<SchoolStore>().upcomingExams(days: 120);

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        const PageHeader(kicker: 'IA, EE, TOK, sözlüler', title: 'Ödevler'),
        Section(
          title: 'Üzerinde çalışılan',
          child: HairList(children: [for (final p in pieces) _PieceRow(p)]),
        ),
        Section(
          title: 'Takvim',
          child: HairList(
            children: [
              for (final d in upcoming) _DeadlineRow(d, today: today),
              for (final d in undated) _DeadlineRow(d, today: today),
            ],
          ),
        ),
        if (exams.isNotEmpty)
          Section(
            title: 'Okul sınavları',
            aside: 'e-Okul',
            child: HairList(children: [for (final e in exams) ExamRow(e, today: today)]),
          ),
        if (upcoming.isEmpty && undated.isEmpty)
          Text('Takvimde iş yok.', style: T.body(context, color: c.muted)),
      ],
    );
  }
}

class _PieceRow extends StatelessWidget {
  final Piece p;
  const _PieceRow(this.p);

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    final muted = p.parked;
    return InkWell(
      onTap: () => showPieceSheet(context, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(top: 1, right: 12),
              child: Icon(subjectIcon(p.icon.isNotEmpty ? p.icon : p.subject), size: 20, color: muted ? c.muted : c.sl),
            ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(p.name,
                          style: T.body(context, weight: FontWeight.w600, color: muted ? c.muted : c.ink)),
                      const SizedBox(width: 6),
                      LevelBadge(s.levelOf(p.subject)),
                    ],
                  ),
                  if (p.state.isNotEmpty)
                    Text(p.state, style: T.body(context, size: 13, color: c.muted)),
                  if (p.next.isNotEmpty)
                    Text.rich(TextSpan(children: [
                      TextSpan(text: '* ', style: T.body(context, size: 13.5, color: c.accent, weight: FontWeight.w700)),
                      TextSpan(text: 'Sıradaki: ${p.next}', style: T.body(context, size: 13.5, color: c.ink2)),
                    ])),
                ],
              ),
            ),
            Text('Düzenle', style: T.body(context, size: 12.5, color: c.sl)),
          ],
        ),
      ),
    );
  }
}

class _DeadlineRow extends StatelessWidget {
  final Deadline d;
  final DateTime today;
  const _DeadlineRow(this.d, {required this.today});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final hot = d.hot;
    String right = '';
    if (d.start != null) {
      final toStart = daysBetween(today, parseYmd(d.start!));
      right = toStart > 0 ? '$toStart gün' : 'bu hafta';
    }
    final label = d.start == null ? 'Tarih yok' : (d.label.isNotEmpty ? d.label : rangeLabel(d.start, d.end));
    final col = hot ? c.accent : c.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(label, style: T.mono(context, color: col))),
          Expanded(
            child: Text(d.title,
                style: T.body(context, size: 14, weight: hot ? FontWeight.w600 : FontWeight.w400,
                    color: d.start == null ? c.muted : c.ink)),
          ),
          if (right.isNotEmpty) Text(right, style: T.mono(context, color: col)),
        ],
      ),
    );
  }
}
