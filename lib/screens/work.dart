import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_store.dart';
import '../models.dart';
import '../state.dart';
import '../subjects.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'sheets.dart';
import 'today.dart';

class WorkScreen extends StatelessWidget {
  const WorkScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    context.watch<SchoolStore>();
    final c = PC.of(context);
    final today = dateOnly(clock());
    final exams = s.examsAhead(days: 120);
    final working = s.pieces.where((p) => !p.parked).toList();
    final parked = s.pieces.where((p) => p.parked).toList();
    final onCards = {for (final p in working) s.deadlineOf(p)?.id};

    // The calendar leaves out what a card above already shows.
    final rest = s.plan.deadlines
        .where((d) =>
            !AppState.isExam(d) &&
            !(AppState.isExamPeriod(d) && exams.isNotEmpty) &&
            !onCards.contains(d.id) &&
            (d.start == null || daysBetween(today, parseYmd(d.end ?? d.start!)) >= 0))
        .toList()
      ..sort((a, b) => (a.start ?? '9').compareTo(b.start ?? '9'));
    final months = <String, List<Deadline>>{};
    for (final d in rest) {
      final m = d.start == null ? 'Tarihsiz' : _month(parseYmd(d.start!), today);
      months.putIfAbsent(m, () => []).add(d);
    }

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        const PageHeader(kicker: 'Sınavlar, IA, EE, sözlüler', title: 'Ödevler'),
        if (exams.isNotEmpty) _BigExam(exams.first, today: today),
        if (exams.length > 1)
          Padding(
            padding: const EdgeInsets.only(bottom: 14),
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _SmallExam(exams[1], today: today)),
                  if (exams.length > 2) ...[
                    const SizedBox(width: 12),
                    Expanded(child: _SmallExam(exams[2], today: today)),
                  ],
                ],
              ),
            ),
          ),
        if (exams.length > 3)
          Section(
            title: 'Diğer sınavlar',
            child: HairList(children: [
              for (final e in exams.skip(3))
                _Line(
                  icon: SubjectIcon(e.key),
                  title: e.name,
                  right: '${dateWithDay(parseYmd(e.date))}, ${daysLeft(daysBetween(today, parseYmd(e.date)))}',
                ),
            ]),
          ),
        if (working.isNotEmpty)
          Section(
            title: 'Üzerinde çalıştığın',
            aside: '${working.length}',
            child: HairList(children: [for (final p in working) _PieceCard(p, today: today)]),
          ),
        if (parked.isNotEmpty)
          Section(
            title: 'Parkta',
            aside: '${parked.length}',
            child: HairList(children: [
              for (final p in parked)
                _Line(
                  icon: SubjectIcon(p.icon.isEmpty ? p.subject : p.icon, color: c.muted),
                  title: p.name,
                  right: _parkedNote(p),
                  onTap: () => showPieceSheet(context, p),
                ),
            ]),
          ),
        if (months.isNotEmpty)
          Section(
            title: 'Takvim',
            child: HairList(children: [for (final e in months.entries) _MonthRow(e.key, e.value)]),
          ),
      ],
    );
  }

  static String _month(DateTime d, DateTime today) {
    final name = kMonthLong[d.month - 1];
    // Another year is named once the same month could mean both.
    return daysBetween(today, d) > 330 ? '$name ${d.year}' : name;
  }

  static String _parkedNote(Piece p) {
    final t = p.next.isNotEmpty ? p.next : p.state;
    return t.replaceFirst(RegExp(r'^Parkta,\s*'), '').replaceFirst(RegExp(r'\s*park$'), '');
  }
}

class _BigExam extends StatelessWidget {
  final ExamItem e;
  final DateTime today;
  const _BigExam(this.e, {required this.today});

  @override
  Widget build(BuildContext context) {
    final art = artFor(subjectNames[e.key] ?? e.name, e.detail);
    final d = parseYmd(e.date);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: kNight, borderRadius: BorderRadius.circular(18)),
      child: Column(
        children: [
          SizedBox(
            height: 124,
            width: double.infinity,
            child: Image.asset(artAsset(art),
                fit: BoxFit.cover,
                alignment: artIsPortrait(art) ? const Alignment(0, -0.42) : Alignment.center,
                excludeFromSemantics: true),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(e.name, style: T.display(context, size: 20, color: Colors.white)),
                      if (e.detail.isNotEmpty)
                        Text(e.detail,
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: T.body(context, color: kNightText)),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(_cap(daysLeft(daysBetween(today, d))), style: T.display(context, size: 28, color: kLampLight)),
                    Text(dateWithDay(d, long: true), style: T.body(context, size: 12, color: kNightText)),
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

String _cap(String s) => '${trUpper(s[0])}${s.substring(1)}';

class _SmallExam extends StatelessWidget {
  final ExamItem e;
  final DateTime today;
  const _SmallExam(this.e, {required this.today});

  @override
  Widget build(BuildContext context) {
    final d = parseYmd(e.date);
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(color: kNight, borderRadius: BorderRadius.circular(18)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            height: 92,
            width: double.infinity,
            child: Image.asset(artAsset(subjectArt(e.key)), fit: BoxFit.cover, excludeFromSemantics: true),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.name, style: T.body(context, color: Colors.white, weight: FontWeight.w600)),
                const SizedBox(height: 2),
                Text(_cap(daysLeft(daysBetween(today, d))), style: T.display(context, size: 20, color: kLampLight)),
                const SizedBox(height: 2),
                Text(dateWithDay(d, long: true), style: T.body(context, size: 12, color: kNightText)),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Line extends StatelessWidget {
  final Widget icon;
  final String title;
  final String right;
  final VoidCallback? onTap;
  const _Line({required this.icon, required this.title, required this.right, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return InkWell(
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 48),
        child: Row(
          children: [
            icon,
            const SizedBox(width: 10),
            Expanded(child: Text(title, style: T.body(context, weight: FontWeight.w500, color: c.ink2))),
            const SizedBox(width: 10),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 170),
              child: Text(right, textAlign: TextAlign.right, style: T.body(context, size: 12, color: c.muted)),
            ),
          ],
        ),
      ),
    );
  }
}

/// An IA or the EE being worked on: where it stands, the next step, its next deadline.
class _PieceCard extends StatelessWidget {
  final Piece p;
  final DateTime today;
  const _PieceCard(this.p, {required this.today});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    final d = s.deadlineOf(p);
    final level = p.name.endsWith('IA') ? s.levelOf(p.subject) : '';
    return InkWell(
      onTap: () => showPieceSheet(context, p),
      child: Padding(
        padding: const EdgeInsets.only(top: 2, bottom: 14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                SubjectIcon(p.icon.isEmpty ? p.subject : p.icon),
                const SizedBox(width: 8),
                Expanded(
                  child: Row(
                    children: [
                      Flexible(child: Text(p.name, style: T.body(context, size: 16, weight: FontWeight.w600))),
                      if (level.isNotEmpty) ...[const SizedBox(width: 8), LevelBadge(level)],
                    ],
                  ),
                ),
                Transform.translate(
                  offset: const Offset(6, 0),
                  child: LinkButton('Düzenle', onTap: () => showPieceSheet(context, p)),
                ),
              ],
            ),
            if (p.state.isNotEmpty) Text(p.state, style: T.body(context, color: c.muted)),
            if (p.next.isNotEmpty) ...[
              const SizedBox(height: 6),
              Text.rich(TextSpan(children: [
                TextSpan(text: 'Sıradaki  ', style: T.body(context, color: c.accent, weight: FontWeight.w600)),
                TextSpan(text: p.next, style: T.body(context)),
              ])),
            ],
            if (d != null) ...[
              const SizedBox(height: 8),
              Row(
                children: [
                  SIcon('work', size: 16, color: c.sl),
                  const SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      '${_deadlineName(d, p)} ${d.label.isNotEmpty ? d.label : longRange(d.start!, d.end)}',
                      style: T.body(context, size: 12, color: c.sl),
                    ),
                  ),
                  Text(
                    daysBetween(today, parseYmd(d.start!)) > 0
                        ? '${daysBetween(today, parseYmd(d.start!))} gün'
                        : 'bu hafta',
                    style: T.mono(context, color: c.sl),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  /// "Kimya IA final" on the Kimya IA card is just "Final".
  static String _deadlineName(Deadline d, Piece p) {
    final t = d.title.replaceFirst(p.name, '').trim();
    return t.isEmpty ? 'Teslim' : _cap(t);
  }
}

class _MonthRow extends StatelessWidget {
  final String month;
  final List<Deadline> items;
  const _MonthRow(this.month, this.items);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 13),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 72,
            child: Text(month, style: T.body(context, color: c.muted, weight: FontWeight.w500)),
          ),
          Expanded(
            child: Column(
              spacing: 10,
              children: [
                for (final d in items)
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(child: Text(d.title.replaceAll(' · ', ', '), style: T.body(context))),
                      if (d.start != null) ...[
                        const SizedBox(width: 10),
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(_when(d), style: T.body(context, size: 12, color: c.muted)),
                        ),
                      ],
                    ],
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static String _when(Deadline d) {
    if (d.label.isNotEmpty) return d.label;
    final a = parseYmd(d.start!), b = parseYmd(d.end ?? d.start!);
    if (a == b) return '${a.day}';
    return a.month == b.month ? '${a.day}–${b.day}' : rangeLabel(d.start, d.end);
  }
}
