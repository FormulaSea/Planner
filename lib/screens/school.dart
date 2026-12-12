import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_data.dart';
import '../eokul/school_store.dart';
import '../eokul/sync.dart';
import '../theme.dart';
import '../ui/common.dart';
import '../ui/mica.dart';
import 'eokul_web.dart';
import 'school_settings.dart';

String agoLabel(DateTime? t) {
  if (t == null) return 'hiç yenilenmedi';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'az önce';
  if (d.inMinutes < 60) return '${d.inMinutes} dk önce';
  if (d.inHours < 24) return '${d.inHours} sa önce';
  return '${d.inDays} gün önce';
}

String fmtNum(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

/// Opens e-Okul / e-Devlet in the visible browser. After an e-Devlet login the
/// automatic refresh starts right away.
Future<void> openEOkul(BuildContext context) async {
  final store = context.read<SchoolStore>();
  final sync = context.read<SchoolSync>();
  final r = await Navigator.of(context).push<bool>(MaterialPageRoute(builder: (_) => const EOkulWebScreen()));
  await flushCookies();
  if (store.method == 'edevlet' && (r == true || store.loginNeeded || !store.connectedOnce)) {
    sync.run();
  }
}

/// "MATEMATİK" → "Matematik"; leaves mixed-case names alone.
String titleCase(String s) {
  if (s != trUpper(s)) return s;
  return s
      .split(' ')
      .map((w) => w.isEmpty ? w : w[0] + w.substring(1).replaceAll('I', 'ı').replaceAll('İ', 'i').toLowerCase())
      .join(' ');
}

const _scoreNames = {'S': 'Sınav', 'P': 'Perf', 'U': 'Uyg', 'Pr': 'Proje', 'Ortak': 'Ortak'};

/// "S2" → "Sınav 2", "Ortak" → "Ortak".
String scoreName(String label) {
  final m = RegExp(r'^([A-Za-z]+?)(\d*)$').firstMatch(label);
  if (m == null) return label;
  final n = m.group(2) ?? '';
  return '${_scoreNames[m.group(1)] ?? m.group(1)!}${n.isEmpty ? '' : ' $n'}';
}

Color gradeColor(PC c, double? v) => v == null ? c.muted : (v >= 85 ? c.ok : (v < 50 ? c.bad : (v < 70 ? c.warn : c.ink)));

const _tabs = ['Özet', 'Notlar', 'Devamsızlık', 'Program'];

class SchoolScreen extends StatefulWidget {
  const SchoolScreen({super.key});

  @override
  State<SchoolScreen> createState() => _SchoolScreenState();
}

class _SchoolScreenState extends State<SchoolScreen> {
  int _tab = 0;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    return RefreshIndicator(
      color: c.accent,
      onRefresh: () async {
        final sync = context.read<SchoolSync>();
        if (s.method == 'edevlet' && s.connectedOnce) {
          await sync.run();
        } else {
          await openEOkul(context);
        }
      },
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
        children: [
          PageHeader(
            kicker: 'e-Okul',
            title: 'Okul',
            trailing: IconButton(
              tooltip: 'e-Okul ayarları',
              icon: Icon(Icons.tune_rounded, color: c.sl),
              onPressed: () =>
                  Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const SchoolSettingsScreen())),
            ),
          ),
          const _ConnectionCard(),
          if (s.hasData) ...[
            _Segments(index: _tab, onTap: (i) => setState(() => _tab = i)),
            const SizedBox(height: 18),
            switch (_tab) {
              0 => _Overview(onSeeGrades: () => setState(() => _tab = 1)),
              1 => const _GradesTab(),
              2 => const _AbsenceTab(),
              _ => const _TimetableTab(),
            },
          ],
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ connection

class _ConnectionCard extends StatelessWidget {
  const _ConnectionCard();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final sync = context.watch<SchoolSync>();
    final c = PC.of(context);

    Widget card({required Widget child, Color? color}) => Container(
          width: double.infinity,
          margin: const EdgeInsets.only(bottom: 18),
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
          decoration: BoxDecoration(
            color: color ?? c.paper,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: c.line),
          ),
          child: child,
        );
    Widget primary(String label, VoidCallback onTap) => FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: c.ink,
            foregroundColor: c.bg,
            minimumSize: const Size(0, 40),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
          ),
          onPressed: onTap,
          child: Text(label, style: const TextStyle(fontWeight: FontWeight.w600)),
        );

    switch (sync.phase) {
      case SyncPhase.running:
        final frac = sync.total == 0 ? null : (sync.done / sync.total).clamp(0.0, 1.0);
        return card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2, color: c.accent),
                  ),
                  const SizedBox(width: 12),
                  Expanded(child: Text('Yenileniyor · ${sync.step}', style: T.body(context, weight: FontWeight.w500))),
                  if (sync.total > 0) Text('${sync.done}/${sync.total}', style: T.mono(context, color: c.muted)),
                ],
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(2),
                child: LinearProgressIndicator(value: frac, minHeight: 3, color: c.accent, backgroundColor: c.line),
              ),
            ],
          ),
        );
      case SyncPhase.needsStudent:
        return card(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Kicker('Hangi öğrenci?'),
              const SizedBox(height: 6),
              Text('e-Devlet hesabında birden fazla öğrenci var. Seçtiğin hatırlanır.',
                  style: T.body(context, size: 13, color: c.sl)),
              const SizedBox(height: 10),
              for (final st in sync.students)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () => sync.run(studentNo: st.no),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        border: Border.all(color: c.line),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Row(
                        children: [
                          Expanded(child: Text(st.name, style: T.body(context, weight: FontWeight.w500))),
                          Text('no ${st.no}', style: T.mono(context, color: c.muted)),
                          const SizedBox(width: 6),
                          Icon(Icons.chevron_right_rounded, color: c.muted),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      case SyncPhase.needsLogin:
        return card(
          child: _CardBody(
            icon: Icons.lock_outline_rounded,
            iconColor: c.warn,
            title: 'e-Devlet oturumu kapanmış',
            text: 'Bir kez giriş yap; sonra Planner yine kendisi yeniler.',
            actions: [primary('e-Devlet ile giriş yap', () => openEOkul(context))],
          ),
        );
      case SyncPhase.error:
        return card(
          child: _CardBody(
            icon: Icons.error_outline_rounded,
            iconColor: c.bad,
            title: 'Yenilenemedi',
            text: '${sync.error ?? 'Bilinmeyen hata'}. Kaydedilmiş veriler duruyor.',
            actions: [
              primary('Tekrar dene', () => sync.run()),
              GhostButton(label: 'Tarayıcıda aç', icon: Icons.open_in_new_rounded, onTap: () => openEOkul(context)),
            ],
          ),
        );
      case SyncPhase.idle:
        break;
    }

    if (!s.hasData && !s.connectedOnce) {
      return card(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Kicker('e-Okul bağlantısı'),
            const SizedBox(height: 8),
            Text('Notların, devamsızlığın ve ders programın burada', style: T.display(context, size: 21)),
            const SizedBox(height: 8),
            Text(
              'e-Devlet\'e bir kez giriş yaparsın, oturum açık kalır. Planner açıldıkça e-Okul\'u kendisi okur; '
              'veriler yalnız telefonda durur.',
              style: T.body(context, size: 13.5, color: c.sl),
            ),
            const SizedBox(height: 14),
            Wrap(
              spacing: 10,
              runSpacing: 10,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                primary('e-Devlet ile bağlan', () {
                  s.setMethod('edevlet');
                  openEOkul(context);
                }),
                TextButton(
                  onPressed: () {
                    s.setMethod('eokul');
                    openEOkul(context);
                  },
                  child: Text('TC + okul no ile gir', style: T.body(context, size: 13, color: c.sl)),
                ),
              ],
            ),
          ],
        ),
      );
    }

    // Connected and quiet: the status lives in e-Okul settings.
    return const SizedBox.shrink();
  }
}

class _CardBody extends StatelessWidget {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String text;
  final List<Widget> actions;
  const _CardBody({required this.icon, required this.iconColor, required this.title, required this.text, required this.actions});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: iconColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: T.body(context, weight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(text, style: T.body(context, size: 13, color: c.sl)),
              const SizedBox(height: 12),
              Wrap(spacing: 10, runSpacing: 8, crossAxisAlignment: WrapCrossAlignment.center, children: actions),
            ],
          ),
        ),
      ],
    );
  }
}

// ------------------------------------------------------------ segments

class _Segments extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _Segments({required this.index, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(11)),
      child: Row(
        children: [
          for (var i = 0; i < _tabs.length; i++)
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: () => onTap(i),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  decoration: BoxDecoration(
                    color: i == index ? c.bg : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                    boxShadow: i == index
                        ? [BoxShadow(color: Colors.black.withValues(alpha: 0.08), blurRadius: 6, offset: const Offset(0, 1))]
                        : null,
                  ),
                  alignment: Alignment.center,
                  child: Text(
                    _tabs[i],
                    style: T.body(context,
                        size: 13, weight: i == index ? FontWeight.w600 : FontWeight.w400, color: i == index ? c.ink : c.sl),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

class _Empty extends StatelessWidget {
  final String text;
  const _Empty(this.text);
  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(text, textAlign: TextAlign.center, style: T.body(context, size: 13.5, color: PC.of(context).muted)),
      );
}

// ------------------------------------------------------------ overview

class _Overview extends StatelessWidget {
  final VoidCallback onSeeGrades;
  const _Overview({required this.onSeeGrades});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    final today = dateOnly(DateTime.now());
    final lessons = s.lessonsOn(today);
    final exams = s.upcomingExams();
    final m = s.mean;
    final fresh = s.grades.where((g) => g.fresh && g.items.isNotEmpty).toList();
    final next = exams.isEmpty ? null : exams.first;
    final a = s.absence;
    final graded = s.grades.where((g) => g.average != null).toList()
      ..sort((x, y) => y.average!.compareTo(x.average!));
    final scoreCount = s.grades.fold<int>(0, (n, g) => n + g.items.length);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Hero: the weighted average, with three small figures underneath.
        MicaCard(
          padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(m.weighted ? 'Dönem ortalaması · ders saatine göre' : 'Dönem ortalaması'),
              const SizedBox(height: 4),
              Row(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    m.value == null ? '–' : m.value!.toStringAsFixed(2),
                    style: T.display(context, size: 58, color: c.ink, weight: FontWeight.w500)
                        .copyWith(height: 1.0, letterSpacing: -1.5),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: Text(
                        m.value == null
                            ? 'henüz not yok'
                            : (m.weighted ? 'haftada ${m.hours} ders saati üzerinden' : 'ders saatleri girilmedi, düz ortalama'),
                        style: T.body(context, size: 12.5, color: c.sl),
                      ),
                    ),
                  ),
                ],
              ),
              if (m.value != null) ...[
                const SizedBox(height: 12),
                _Gauge(value: m.value!),
              ],
              const SizedBox(height: 16),
              Row(
                children: [
                  _HeroStat(
                    label: 'Özürsüz',
                    value: a == null ? '–' : fmtNum(a.unexcused),
                    unit: a == null ? '' : '/${s.limitUnexcused}',
                    color: a != null && a.unexcused >= s.limitUnexcused * 0.8 ? c.bad : null,
                  ),
                  _HeroStat(
                    label: 'Sıradaki sınav',
                    value: next == null ? '–' : '${daysBetween(today, parseYmd(next.date))}',
                    unit: next == null ? '' : ' gün',
                    color: next != null && daysBetween(today, parseYmd(next.date)) <= 3 ? c.accent : null,
                  ),
                  _HeroStat(label: 'Not', value: '$scoreCount', unit: ' · ${graded.length} ders'),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: 22),
        if (fresh.isNotEmpty)
          Section(
            title: 'Yeni notlar',
            action: TextButton(
              onPressed: s.clearFresh,
              child: Text('Gördüm', style: T.body(context, size: 13, color: c.sl)),
            ),
            child: SizedBox(
              height: 92,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                padding: const EdgeInsets.only(top: 8),
                itemCount: fresh.length,
                separatorBuilder: (_, __) => const SizedBox(width: 10),
                itemBuilder: (_, i) => _FreshCard(fresh[i]),
              ),
            ),
          ),
        if (lessons.isNotEmpty)
          Section(
            title: 'Bugün',
            aside: '${lessons.length} ders',
            child: Padding(padding: const EdgeInsets.symmetric(vertical: 8), child: LessonStrip(lessons)),
          ),
        if (graded.isNotEmpty)
          Section(
            title: 'Dersler',
            action: TextButton(
              onPressed: onSeeGrades,
              child: Text('Tümü', style: T.body(context, size: 13, color: c.sl)),
            ),
            child: Column(children: [
              for (final g in graded.take(6))
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      SizedBox(
                        width: 108,
                        child: Text(titleCase(g.subject),
                            maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context, size: 13)),
                      ),
                      Expanded(
                        child: Track(value: ((g.average! - 40) / 60).clamp(0.0, 1.0), color: gradeColor(c, g.average)),
                      ),
                      const SizedBox(width: 10),
                      SizedBox(
                        width: 34,
                        child: Text(fmtNum(g.average!),
                            textAlign: TextAlign.right,
                            style: T.mono(context, size: 12.5, color: gradeColor(c, g.average), weight: FontWeight.w600)),
                      ),
                      SizedBox(
                        width: 30,
                        child: Text('${s.hoursOf(g.subject)}s',
                            textAlign: TextAlign.right, style: T.mono(context, size: 10.5, color: c.muted)),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
        if (exams.isNotEmpty)
          Section(
            title: 'Yaklaşan sınavlar',
            child: HairList(children: [for (final e in exams.take(5)) ExamRow(e, today: today)]),
          ),
        if (s.grades.isEmpty && a == null && s.timetable.isEmpty && s.years.isEmpty)
          const _Empty('Sayfalar kaydedildi ama içinden not, devamsızlık ya da program çıkaramadım. '
              'Ayarlar → Ham veriyi kopyala ile Claude\'a gönder.'),
      ],
    );
  }
}

/// A thin 0–100 scale with a marker, ticks at 50, 70 and 85.
class _Gauge extends StatelessWidget {
  final double value;
  const _Gauge({required this.value});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return LayoutBuilder(builder: (context, box) {
      final w = box.maxWidth;
      double x(double v) => (v.clamp(0, 100) / 100) * w;
      return SizedBox(
        height: 22,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            Positioned(
              left: 0,
              right: 0,
              top: 6,
              child: Container(
                height: 4,
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(2),
                  gradient: LinearGradient(colors: [c.bad, c.warn, c.ink.withValues(alpha: 0.5), c.ok],
                      stops: const [0.45, 0.6, 0.78, 0.9]),
                ),
              ),
            ),
            for (final t in const [50.0, 70.0, 85.0])
              Positioned(
                left: x(t) - 8,
                top: 12,
                child: SizedBox(
                  width: 16,
                  child: Text('${t.toInt()}',
                      textAlign: TextAlign.center, style: T.mono(context, size: 9, color: c.muted)),
                ),
              ),
            Positioned(
              left: x(value) - 6,
              top: 2,
              child: Container(
                width: 12,
                height: 12,
                decoration: BoxDecoration(
                  color: c.bg,
                  shape: BoxShape.circle,
                  border: Border.all(color: c.ink, width: 2.5),
                ),
              ),
            ),
          ],
        ),
      );
    });
  }
}

class _HeroStat extends StatelessWidget {
  final String label;
  final String value;
  final String unit;
  final Color? color;
  const _HeroStat({required this.label, required this.value, this.unit = '', this.color});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: T.body(context, size: 11.5, color: c.sl)),
          const SizedBox(height: 2),
          Text.rich(TextSpan(children: [
            TextSpan(text: value, style: T.mono(context, size: 19, color: color ?? c.ink, weight: FontWeight.w600)),
            TextSpan(text: unit, style: T.mono(context, size: 11, color: c.muted)),
          ])),
        ],
      ),
    );
  }
}

class _FreshCard extends StatelessWidget {
  final SubjectGrades g;
  const _FreshCard(this.g);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final last = g.items.last;
    return Container(
      width: 150,
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: c.accent.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(titleCase(g.subject), maxLines: 1, overflow: TextOverflow.ellipsis, style: T.body(context, size: 13)),
          Row(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(fmtNum(last.value),
                  style: T.mono(context, size: 24, color: gradeColor(c, last.value), weight: FontWeight.w600)),
              const SizedBox(width: 6),
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(scoreName(last.label), style: T.body(context, size: 11.5, color: c.muted)),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

// ------------------------------------------------------------ grades

class _GradesTab extends StatefulWidget {
  const _GradesTab();
  @override
  State<_GradesTab> createState() => _GradesTabState();
}

class _GradesTabState extends State<_GradesTab> {
  bool _byAvg = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    final list = [...s.grades];
    if (_byAvg) list.sort((a, b) => (b.average ?? -1).compareTo(a.average ?? -1));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Section(
          title: 'Bu dönem',
          aside: '${list.length} ders',
          action: TextButton(
            onPressed: () => setState(() => _byAvg = !_byAvg),
            child: Text(_byAvg ? 'Ortalamaya göre' : 'Sırayla', style: T.body(context, size: 13, color: c.sl)),
          ),
          child: list.isEmpty
              ? const _Empty('Not sayfası henüz okunmadı.')
              : HairList(children: [for (final g in list) _SubjectRow(g)]),
        ),
        if (s.years.isNotEmpty)
          Section(
            title: 'Geçmiş yıllar',
            aside: 'ağırlıklı yıl sonu',
            child: HairList(children: [
              for (final y in s.years.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  child: Row(
                    children: [
                      SizedBox(width: 92, child: Text(y.grade, style: T.body(context, size: 13.5))),
                      Expanded(child: Track(value: ((y.value - 50) / 50).clamp(0.0, 1.0), color: gradeColor(c, y.value))),
                      const SizedBox(width: 12),
                      SizedBox(
                        width: 48,
                        child: Text(y.value.toStringAsFixed(2),
                            textAlign: TextAlign.right, style: T.mono(context, size: 13, weight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
      ],
    );
  }
}

class _SubjectRow extends StatelessWidget {
  final SubjectGrades g;
  final bool compact;
  const _SubjectRow(this.g, {this.compact = false});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final avg = g.average;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 11),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    if (g.fresh)
                      Container(
                        width: 7,
                        height: 7,
                        margin: const EdgeInsets.only(right: 7),
                        decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                      ),
                    Flexible(child: Text(titleCase(g.subject), style: T.body(context, weight: FontWeight.w500))),
                  ],
                ),
                if (g.items.isNotEmpty) ...[
                  const SizedBox(height: 7),
                  Wrap(
                    spacing: 6,
                    runSpacing: 6,
                    children: [for (final i in g.items) _ScoreChip(i)],
                  ),
                ] else if (!compact)
                  Padding(
                    padding: const EdgeInsets.only(top: 3),
                    child: Text('Henüz not girilmedi', style: T.body(context, size: 12.5, color: c.muted)),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(avg == null ? '–' : fmtNum(avg),
              style: T.mono(context, size: 18, color: gradeColor(c, avg), weight: FontWeight.w600)),
        ],
      ),
    );
  }

}

class _ScoreChip extends StatelessWidget {
  final GradeItem item;
  const _ScoreChip(this.item);

  static const _names = {'S': 'Sınav', 'P': 'Perf', 'U': 'Uyg', 'Pr': 'Proje', 'Ortak': 'Ortak'};

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final m = RegExp(r'^([A-Za-z]+?)(\d*)$').firstMatch(item.label);
    final kind = m == null ? item.label : (_names[m.group(1)] ?? m.group(1)!);
    final n = m?.group(2) ?? '';
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: c.surface2,
        borderRadius: BorderRadius.circular(7),
      ),
      child: Text.rich(TextSpan(children: [
        TextSpan(text: '$kind${n.isEmpty ? '' : ' $n'}  ', style: T.body(context, size: 11.5, color: c.muted)),
        TextSpan(
            text: fmtNum(item.value),
            style: T.mono(context, size: 12.5, color: gradeColor(c, item.value), weight: FontWeight.w600)),
      ])),
    );
  }
}

// ------------------------------------------------------------ absence

class _AbsenceTab extends StatelessWidget {
  const _AbsenceTab();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    final a = s.absence;
    if (a == null) {
      return const _Empty('Devamsızlık sayfası henüz okunmadı. Bir sonraki yenilemede menüden bulunup okunacak.');
    }
    Widget row(String label, double value, int limit) {
      final ratio = limit == 0 ? 0.0 : value / limit;
      final col = ratio >= 0.8 ? c.bad : (ratio >= 0.5 ? c.warn : c.ok);
      final left = limit - value;
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Expanded(child: Text(label, style: T.body(context))),
                Text(fmtNum(value), style: T.mono(context, size: 20, color: col, weight: FontWeight.w600)),
                Text(' / $limit gün', style: T.mono(context, size: 12, color: c.muted)),
              ],
            ),
            const SizedBox(height: 8),
            Track(value: ratio.clamp(0.0, 1.0), color: col),
            const SizedBox(height: 6),
            Text(left > 0 ? 'Sınıra ${fmtNum(left)} gün var' : 'Sınır doldu',
                style: T.body(context, size: 12.5, color: left > 2 ? c.muted : c.bad)),
          ],
        ),
      );
    }

    return Section(
      title: 'Devamsızlık',
      aside: 'özürlü ${fmtNum(a.excused)} gün',
      child: HairList(children: [
        row('Özürsüz', a.unexcused, s.limitUnexcused),
        row('Toplam', a.total, s.limitTotal),
      ]),
    );
  }
}

// ------------------------------------------------------------ timetable

class _TimetableTab extends StatelessWidget {
  const _TimetableTab();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    final tt = s.timetable;
    if (tt.isEmpty) {
      return const _Empty('Ders programı sayfası henüz okunmadı. Bir sonraki yenilemede menüden bulunup okunacak.');
    }
    final manual = s.timetableIsManual;
    final days = tt.keys.toList()..sort();
    final rows = tt.values.fold<int>(0, (m, l) => l.length > m ? l.length : m);
    final today = DateTime.now().weekday;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Text(manual ? 'Claude\'un girdiği program' : 'e-Okul\'dan',
              style: T.body(context, size: 12.5, color: c.muted)),
        ),
        SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Table(
        defaultColumnWidth: const FixedColumnWidth(96),
        columnWidths: const {0: FixedColumnWidth(28)},
        children: [
          TableRow(children: [
            const SizedBox(),
            for (final d in days)
              Padding(
                padding: const EdgeInsets.fromLTRB(6, 0, 6, 8),
                child: Text(kDayShort[d - 1],
                    style: T.mono(context, color: d == today ? c.accent : c.muted, weight: FontWeight.w600)),
              ),
          ]),
          for (var r = 0; r < rows; r++)
            TableRow(children: [
              Padding(
                padding: const EdgeInsets.only(top: 9),
                child: Text('${r + 1}', style: T.mono(context, size: 11, color: c.muted)),
              ),
              for (final d in days)
                Container(
                  margin: const EdgeInsets.all(2),
                  padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 7),
                  decoration: BoxDecoration(
                    color: d == today ? c.accentSoft : c.surface2,
                    borderRadius: BorderRadius.circular(7),
                  ),
                  child: Text(
                    r < tt[d]!.length ? tt[d]![r].name : '',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: T.body(context, size: 12),
                  ),
                ),
            ]),
        ],
      ),
    ),
      ],
    );
  }
}

// ------------------------------------------------------------ shared rows

class LessonStrip extends StatelessWidget {
  final List<Lesson> lessons;
  const LessonStrip(this.lessons, {super.key});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      children: [
        for (final l in lessons)
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
            decoration: BoxDecoration(
              color: c.surface2,
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text.rich(TextSpan(children: [
              TextSpan(text: '${l.period.length <= 2 ? l.period : ''} ', style: T.mono(context, size: 11, color: c.muted)),
              TextSpan(text: l.name, style: T.body(context, size: 13)),
            ])),
          ),
      ],
    );
  }
}

class ExamRow extends StatelessWidget {
  final Exam e;
  final DateTime today;
  const ExamRow(this.e, {super.key, required this.today});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final d = daysBetween(today, parseYmd(e.date));
    final hot = d <= 3;
    final col = hot ? c.accent : c.muted;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(width: 96, child: Text(rangeLabel(e.date, null), style: T.mono(context, color: col))),
          Expanded(
            child: Text(e.title,
                style: T.body(context, size: 14, weight: hot ? FontWeight.w600 : FontWeight.w400)),
          ),
          Text(d == 0 ? 'bugün' : (d == 1 ? 'yarın' : '$d gün'), style: T.mono(context, color: col)),
        ],
      ),
    );
  }
}

