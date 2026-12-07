import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../dates.dart';
import '../eokul/school_data.dart';
import '../eokul/school_store.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'eokul_web.dart';

String agoLabel(DateTime? t) {
  if (t == null) return 'hiç yenilenmedi';
  final d = DateTime.now().difference(t);
  if (d.inMinutes < 1) return 'az önce';
  if (d.inMinutes < 60) return '${d.inMinutes} dk önce';
  if (d.inHours < 24) return '${d.inHours} sa önce';
  return '${d.inDays} gün önce';
}

String fmtNum(double v) => v == v.roundToDouble() ? v.toStringAsFixed(0) : v.toStringAsFixed(1);

Future<void> openEOkul(BuildContext context) =>
    Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => const EOkulWebScreen()));

class SchoolScreen extends StatelessWidget {
  const SchoolScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    final today = dateOnly(DateTime.now());
    final lessons = s.lessonsOn(today);
    final exams = s.upcomingExams();

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        PageHeader(
          kicker: 'e-Okul · ${agoLabel(s.lastRefresh)}',
          title: 'Okul',
          trailing: s.hasData
              ? GhostButton(label: 'Yenile', icon: Icons.sync_rounded, onTap: () => openEOkul(context))
              : null,
        ),
        if (!s.hasData) const _Intro(),
        if (s.freshCount > 0)
          Container(
            margin: const EdgeInsets.only(bottom: 18),
            padding: const EdgeInsets.fromLTRB(14, 10, 6, 10),
            decoration: BoxDecoration(
              color: c.accentSoft,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              children: [
                Icon(Icons.fiber_new_rounded, color: c.accent),
                const SizedBox(width: 10),
                Expanded(
                  child: Text('Son yenilemede ${s.freshCount} yeni ya da değişen satır var.',
                      style: T.body(context, size: 13.5)),
                ),
                TextButton(onPressed: s.clearFresh, child: Text('Gördüm', style: T.body(context, size: 13, color: c.sl))),
              ],
            ),
          ),
        if (lessons.isNotEmpty)
          Section(
            title: 'Bugün okulda',
            aside: '${lessons.length} ders',
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: LessonStrip(lessons),
            ),
          ),
        if (exams.isNotEmpty)
          Section(
            title: 'Yaklaşan sınavlar',
            child: HairList(children: [for (final e in exams) ExamRow(e, today: today)]),
          ),
        if (s.grades.isNotEmpty)
          Section(
            title: 'Notlar',
            aside: '${s.grades.length} ders',
            child: HairList(children: [for (final g in s.grades) _GradeRow(g)]),
          ),
        if (s.absence != null) _AbsenceSection(s),
        if (s.years.isNotEmpty)
          Section(
            title: 'Geçmiş yıllar',
            aside: 'ağırlıklı yıl sonu',
            child: HairList(children: [
              for (final y in s.years.reversed)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    children: [
                      Expanded(child: Text(y.grade, style: T.body(context))),
                      Text(y.year, style: T.mono(context, size: 12, color: c.muted)),
                      const SizedBox(width: 14),
                      SizedBox(
                        width: 56,
                        child: Text(y.value.toStringAsFixed(2),
                            textAlign: TextAlign.right, style: T.mono(context, size: 14, weight: FontWeight.w600)),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
        if (s.timetable.isNotEmpty)
          Section(
            title: 'Ders programı',
            child: HairList(children: [
              for (final w in s.timetable.keys.toList()..sort())
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 44,
                        child: Text(kDayShort[w - 1],
                            style: T.mono(context, color: w == today.weekday ? c.accent : c.muted)),
                      ),
                      Expanded(
                        child: Text(
                          s.timetable[w]!.map((l) => l.name).join(' · '),
                          style: T.body(context, size: 13.5, color: c.ink2),
                        ),
                      ),
                    ],
                  ),
                ),
            ]),
          ),
        if (s.hasData)
          Section(
            title: 'Kaydedilen sayfalar',
            aside: '${s.pages.length}',
            child: HairList(children: [
              for (final p in (s.pages.values.toList()..sort((a, b) => b.at.compareTo(a.at)))) _PageRow(p),
            ]),
          ),
        if (s.hasData && s.grades.isEmpty && s.absence == null && s.timetable.isEmpty && s.exams.isEmpty && s.years.isEmpty)
          Padding(
            padding: const EdgeInsets.only(bottom: 18),
            child: Text(
              'Sayfalar kaydedildi ama içinden not, devamsızlık ya da ders programı ayıklayamadım. '
              'Aşağıdan "Ham veriyi kopyala"ya bas ve Claude\'a yapıştır; ayrıştırıcıyı sayfalarına göre yazsın.',
              style: T.body(context, size: 13, color: c.muted),
            ),
          ),
        const _SchoolSettings(),
      ],
    );
  }
}

class _Intro extends StatelessWidget {
  const _Intro();

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final s = context.watch<SchoolStore>();
    return Container(
      margin: const EdgeInsets.only(bottom: 22),
      padding: const EdgeInsets.fromLTRB(20, 18, 20, 18),
      decoration: BoxDecoration(
        color: c.paper,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: c.line),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Kicker('e-Okul bağlantısı'),
          const SizedBox(height: 8),
          Text('Notların, devamsızlığın ve ders programın burada', style: T.display(context, size: 21)),
          const SizedBox(height: 8),
          Text(
            'e-Okul uygulamanın içinde açılır. Sen giriş yaparsın, açtığın sayfalardaki tablolar telefona kaydedilir. '
            'Hiçbir şey GitHub\'a ya da başka bir yere gitmez.',
            style: T.body(context, size: 13.5, color: c.sl),
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              FilledButton(
                style: FilledButton.styleFrom(
                  backgroundColor: c.ink,
                  foregroundColor: c.bg,
                  minimumSize: const Size(0, 40),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                ),
                onPressed: () => openEOkul(context),
                child: const Text('e-Okul\'u aç', style: TextStyle(fontWeight: FontWeight.w600)),
              ),
              GhostButton(
                label: s.hasLogin ? 'Giriş bilgileri kayıtlı' : 'Giriş bilgilerini kaydet',
                icon: s.hasLogin ? Icons.lock_rounded : Icons.lock_open_rounded,
                onTap: () => showLoginSheet(context),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// Today's lessons as a row of small numbered chips.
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

class _GradeRow extends StatelessWidget {
  final SubjectGrades g;
  const _GradeRow(this.g);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final avg = g.average;
    final col = avg == null ? c.muted : (avg >= 85 ? c.ok : (avg < 50 ? c.bad : c.ink));
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 9),
      child: Row(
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
                        margin: const EdgeInsets.only(right: 6),
                        decoration: BoxDecoration(color: c.accent, shape: BoxShape.circle),
                      ),
                    Flexible(child: Text(g.subject, style: T.body(context, weight: FontWeight.w500))),
                  ],
                ),
                if (g.items.isNotEmpty)
                  Text(
                    g.items.map((i) => '${_short(i.label)} ${fmtNum(i.value)}').join('  ·  '),
                    style: T.mono(context, size: 11.5, color: c.muted),
                  ),
              ],
            ),
          ),
          const SizedBox(width: 12),
          Text(avg == null ? '–' : fmtNum(avg), style: T.mono(context, size: 17, color: col, weight: FontWeight.w600)),
        ],
      ),
    );
  }

  static String _short(String label) {
    final n = norm(label);
    final k = RegExp(r'\d').firstMatch(label)?.group(0) ?? '';
    if (n.contains('yazili') || n.contains('sinav')) return 'Y$k';
    if (n.contains('sozlu')) return 'S$k';
    if (n.contains('perf')) return 'P$k';
    if (n.contains('proje')) return 'Pr$k';
    return label.length > 8 ? label.substring(0, 8) : label;
  }
}

class _AbsenceSection extends StatelessWidget {
  final SchoolStore s;
  const _AbsenceSection(this.s);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final a = s.absence!;
    Widget row(String label, double value, int limit) {
      final ratio = limit == 0 ? 0.0 : value / limit;
      final col = ratio >= 0.8 ? c.bad : (ratio >= 0.5 ? c.warn : c.ok);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(label, style: T.body(context))),
                Text('${fmtNum(value)} / $limit gün', style: T.mono(context, size: 12.5, color: col)),
              ],
            ),
            const SizedBox(height: 8),
            Track(value: ratio, color: col),
          ],
        ),
      );
    }

    final left = s.limitUnexcused - a.unexcused;
    return Section(
      title: 'Devamsızlık',
      aside: left <= 2 ? 'sınıra ${fmtNum(left < 0 ? 0 : left)} gün' : null,
      child: HairList(children: [
        row('Özürsüz', a.unexcused, s.limitUnexcused),
        row('Toplam (özürlü + özürsüz)', a.total, s.limitTotal),
      ]),
    );
  }
}

class _PageRow extends StatelessWidget {
  final SPage p;
  const _PageRow(this.p);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final rows = p.tables.fold<int>(0, (n, t) => n + t.rows.length);
    return InkWell(
      onTap: () => _showPage(context, p),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 10),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(p.title, style: T.body(context, weight: FontWeight.w500)),
                  Text('${p.tables.length} tablo · $rows satır · ${agoLabel(p.at)}'
                      '${p.fresh.isNotEmpty ? ' · ${p.fresh.length} yeni' : ''}',
                      style: T.body(context, size: 12.5, color: p.fresh.isNotEmpty ? c.accent : c.muted)),
                ],
              ),
            ),
            Icon(Icons.chevron_right_rounded, color: c.muted),
          ],
        ),
      ),
    );
  }
}

Future<void> _sheet(BuildContext context, Widget Function(BuildContext) builder) => showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (ctx) => Padding(
        padding: EdgeInsets.fromLTRB(20, 0, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
        child: builder(ctx),
      ),
    );

/// The raw tables of one saved page.
Future<void> _showPage(BuildContext context, SPage p) => _sheet(context, (ctx) {
      final c = PC.of(ctx);
      return ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * 0.8),
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Kicker(agoLabel(p.at)),
              const SizedBox(height: 6),
              Text(p.title, style: T.display(ctx, size: 22)),
              const SizedBox(height: 12),
              for (final t in p.tables) ...[
                if (t.caption.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: Text(t.caption, style: T.body(ctx, size: 13, weight: FontWeight.w600)),
                  ),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Table(
                    defaultColumnWidth: const IntrinsicColumnWidth(),
                    border: TableBorder.all(color: c.line),
                    children: [
                      for (var i = 0; i < t.rows.length; i++)
                        TableRow(
                          decoration: BoxDecoration(
                            color: i == 0
                                ? c.surface2
                                : (p.fresh.contains(rowSig(t.rows[i])) ? c.accentSoft : null),
                          ),
                          children: [
                            for (var k = 0; k < _width(t); k++)
                              Padding(
                                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                                child: ConstrainedBox(
                                  constraints: const BoxConstraints(maxWidth: 180),
                                  child: Text(k < t.rows[i].length ? t.rows[i][k] : '',
                                      style: T.body(ctx, size: 12.5, weight: i == 0 ? FontWeight.w600 : FontWeight.w400)),
                                ),
                              ),
                          ],
                        ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
              ],
              GhostButton(
                label: 'Bu sayfayı sil',
                icon: Icons.delete_outline_rounded,
                soft: false,
                onTap: () {
                  ctx.read<SchoolStore>().removePage(p.key);
                  Navigator.pop(ctx);
                },
              ),
            ],
          ),
        ),
      );
    });

int _width(STable t) => t.rows.fold(0, (m, r) => r.length > m ? r.length : m);

Future<void> showLoginSheet(BuildContext context) {
  final s = context.read<SchoolStore>();
  final tc = TextEditingController(text: s.tc ?? '');
  final no = TextEditingController(text: s.schoolNo ?? '');
  return _sheet(context, (ctx) {
    final c = PC.of(ctx);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Kicker('e-Okul giriş bilgileri'),
        const SizedBox(height: 12),
        TextField(
          controller: tc,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(11)],
          decoration: fieldDeco(ctx, label: 'Öğrenci TC kimlik no'),
        ),
        const SizedBox(height: 10),
        TextField(
          controller: no,
          keyboardType: TextInputType.number,
          inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(8)],
          decoration: fieldDeco(ctx, label: 'Okul numarası'),
        ),
        const SizedBox(height: 10),
        Text(
          'Telefonun şifreli deposunda (Android Keystore) durur, yalnız meb.gov.tr giriş ekranına yazılır. '
          'Güvenlik kodunu her seferinde sen yazarsın.',
          style: T.body(ctx, size: 12.5, color: c.muted),
        ),
        const SizedBox(height: 14),
        Row(
          children: [
            FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: c.ink,
                foregroundColor: c.bg,
                minimumSize: const Size(0, 40),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
              ),
              onPressed: () async {
                await s.setLogin(tc.text, no.text);
                if (ctx.mounted) Navigator.pop(ctx);
              },
              child: const Text('Kaydet', style: TextStyle(fontWeight: FontWeight.w600)),
            ),
            const SizedBox(width: 10),
            if (s.hasLogin)
              TextButton(
                onPressed: () async {
                  await s.setLogin(null, null);
                  if (ctx.mounted) Navigator.pop(ctx);
                },
                child: Text('Sil', style: T.body(ctx, size: 13.5, color: c.bad)),
              ),
          ],
        ),
      ],
    );
  });
}

class _SchoolSettings extends StatelessWidget {
  const _SchoolSettings();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final c = PC.of(context);
    Widget row(String title, String sub, Widget trailing, {VoidCallback? onTap}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.body(context)),
                      if (sub.isNotEmpty) Text(sub, style: T.body(context, size: 12.5, color: c.muted)),
                    ],
                  ),
                ),
                trailing,
              ],
            ),
          ),
        );

    return Section(
      title: 'e-Okul ayarları',
      child: HairList(children: [
        row('Giriş bilgileri', s.hasLogin ? 'Kayıtlı, giriş ekranında kendiliğinden dolar' : 'Kayıtlı değil',
            Icon(Icons.chevron_right_rounded, color: c.muted),
            onTap: () => showLoginSheet(context)),
        row(
          'Özürsüz devamsızlık sınırı',
          'Lisede 10 gün',
          NumField(value: s.limitUnexcused, onChanged: (v) => s.setLimits(unexcused: v)),
        ),
        row(
          'Toplam devamsızlık sınırı',
          'Lisede 30 gün',
          NumField(value: s.limitTotal, onChanged: (v) => s.setLimits(total: v)),
        ),
        row(
          'Özeti plana gönder',
          'Ders ortalamaları, devamsızlık ve sınav tarihleri progress.json\'a yazılır; Claude planı sınavlara göre kurar. '
              'TC, ad ve ham sayfalar gitmez.',
          Switch(value: s.share, onChanged: s.setShare),
        ),
        if (s.hasData)
          row('Ham veriyi kopyala', 'TC, okul no ve ad çıkarılmış hâli. Ayrıştırıcıyı düzeltmek için Claude\'a yapıştır.',
              Icon(Icons.copy_rounded, size: 20, color: c.sl), onTap: () async {
            await Clipboard.setData(ClipboardData(text: s.exportText()));
            if (context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Panoya kopyalandı')));
            }
          }),
        row('e-Okul oturumunu kapat', 'Uygulamadaki tarayıcının çerezlerini siler',
            Icon(Icons.logout_rounded, size: 20, color: c.sl), onTap: () async {
          await WebViewCookieManager().clearCookies();
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Oturum kapatıldı')));
          }
        }),
        if (s.hasData)
          row('Okul verilerini sil', 'Kaydedilen bütün sayfalar silinir',
              Icon(Icons.delete_outline_rounded, size: 20, color: c.bad), onTap: () async {
            final ok = await showDialog<bool>(
              context: context,
              builder: (ctx) => AlertDialog(
                title: Text('Okul verileri silinsin mi?', style: T.display(ctx, size: 19)),
                actions: [
                  TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Vazgeç')),
                  FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Sil')),
                ],
              ),
            );
            if (ok == true) s.clearAll();
          }),
      ]),
    );
  }
}
