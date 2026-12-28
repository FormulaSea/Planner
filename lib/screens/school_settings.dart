import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../eokul/school_data.dart';
import '../eokul/school_store.dart';
import '../eokul/sync.dart';
import '../theme.dart';
import '../ui/common.dart';
import 'school.dart';

/// Everything about the e-Okul connection that is not needed every day.
class SchoolSettingsScreen extends StatelessWidget {
  const SchoolSettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<SchoolStore>();
    final sync = context.watch<SchoolSync>();
    final c = PC.of(context);
    Widget row(String title, String sub, Widget? trailing, {VoidCallback? onTap, Color? color}) => InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(vertical: 11),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.body(context, color: color)),
                      if (sub.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(sub, style: T.body(context, size: 12.5, color: c.muted)),
                        ),
                    ],
                  ),
                ),
                if (trailing != null) ...[const SizedBox(width: 12), trailing],
              ],
            ),
          ),
        );
    Widget radio(String value, String title, String sub) => row(
          title,
          sub,
          Icon(s.method == value ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
              color: s.method == value ? c.accent : c.muted),
          onTap: () => s.setMethod(value),
        );
    final chevron = Icon(Icons.chevron_right_rounded, color: c.muted);

    return Scaffold(
      backgroundColor: c.bg,
      body: SafeArea(
        child: ListView(
          padding: const EdgeInsets.fromLTRB(12, 4, 20, 32),
          children: [
            Row(
              children: [
                IconButton(
                  icon: Icon(Icons.arrow_back_rounded, color: c.ink),
                  onPressed: () => Navigator.of(context).pop(),
                ),
                const SizedBox(width: 4),
                Text('e-Okul ayarları', style: T.display(context, size: 22)),
              ],
            ),
            const SizedBox(height: 12),
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _StatusSection(s: s, sync: sync),
                  if (s.grades.isNotEmpty)
                    Section(
                      title: 'Haftalık ders saatleri',
                      aside: 'ağırlıklı ortalama için',
                      child: HairList(children: [
                        for (final g in s.grades)
                          row(
                            titleCase(g.subject),
                            s.hourOverrides.containsKey(norm(g.subject))
                                ? 'Elle girildi'
                                : (s.timetable.isEmpty ? 'Ders programı yok, elle gir' : 'Ders programından'),
                            NumField(value: s.hoursOf(g.subject), onChanged: (v) => s.setHours(g.subject, v)),
                          ),
                      ]),
                    ),
                  Section(
                    title: 'Bağlantı',
                    child: HairList(children: [
                      radio('edevlet', 'e-Devlet ile (önerilen)',
                          'Bir kez giriş yaparsın, oturum açık kalır; Planner açıldıkça kendisi yeniler.'),
                      radio('eokul', 'e-Okul girişi',
                          'TC + okul no + güvenlik kodu, her seferinde elle. Otomatik yenileme yok.'),
                      if (s.method == 'edevlet') ...[
                        row('Otomatik yenile', 'Planner açıldığında, son yenilemeden 2 saat geçtiyse',
                            Switch(value: s.autoSync, onChanged: s.setAutoSync)),
                        row('Öğrenci', s.studentNo == null ? 'Seçilmedi; ilk yenilemede sorulur' : 'Okul no ${s.studentNo}',
                            s.studentNo == null ? null : Text('Değiştir', style: T.body(context, size: 13, color: c.sl)),
                            onTap: s.studentNo == null
                                ? null
                                : () {
                                    s.setStudent(null);
                                    sync.run();
                                    Navigator.of(context).pop();
                                  }),
                      ],
                      if (s.method == 'eokul')
                        row('Giriş bilgileri', s.hasLogin ? 'Kayıtlı, giriş ekranında kendiliğinden dolar' : 'Kayıtlı değil',
                            chevron,
                            onTap: () => showLoginSheet(context)),
                      row('Tarayıcıda aç', 'e-Okul\'u elle gez; açtığın tablolu sayfalar kaydedilir', chevron,
                          onTap: () => openEOkul(context)),
                    ]),
                  ),
                  Section(
                    title: 'Kilit ekranı',
                    child: HairList(children: [
                      row(
                        'Now Bar\'da ders',
                        !s.timetableIsManual
                            ? 'Ders programı girilince çalışır'
                            : (!s.hasBells
                                ? 'Zil saatleri eksik; Claude\'a gönder'
                                : 'Şu anki ders ve bitimine kalan süre; teneffüste sıradaki ders'),
                        Switch(value: s.lockScreenLessons, onChanged: s.setLockScreenLessons),
                      ),
                      const _LiveStatus(),
                      row('Now Bar\'da dene', '5 dakikalık örnek kart gönderir; Planner bundan sonra Now Bar ayarlarında görünür',
                          Icon(Icons.play_arrow_rounded, color: c.sl), onTap: s.testLockScreen),
                      row('Programı kilit ekranı görünümünde aç', 'Now Bar kartına dokununca açılan sayfa',
                          Icon(Icons.chevron_right_rounded, color: c.muted),
                          onTap: s.openLockScreenTimetable),
                    ]),
                  ),
                  Section(
                    title: 'Devamsızlık sınırları',
                    child: HairList(children: [
                      row('Özürsüz', 'Lisede 10 gün',
                          NumField(value: s.limitUnexcused, onChanged: (v) => s.setLimits(unexcused: v))),
                      row('Toplam (özürlü + özürsüz)', 'Lisede 30 gün',
                          NumField(value: s.limitTotal, onChanged: (v) => s.setLimits(total: v))),
                    ]),
                  ),
                  Section(
                    title: 'Plan',
                    child: HairList(children: [
                      row(
                        'Özeti plana gönder',
                        'Ders ortalamaları, devamsızlık ve sınav tarihleri progress.json\'a yazılır; Claude planı sınavlara göre kurar. '
                            'TC, ad ve ham sayfalar gitmez.',
                        Switch(value: s.share, onChanged: s.setShare),
                      ),
                    ]),
                  ),
                  Section(
                    title: 'Veri',
                    aside: '${s.pages.length} sayfa',
                    child: HairList(children: [
                      for (final p in (s.pages.values.toList()..sort((a, b) => b.at.compareTo(a.at)))) _PageRow(p),
                      if (s.hasData)
                        row('Ham veriyi kopyala', 'TC, okul no ve ad çıkarılmış hâli. Ayrıştırıcıyı düzeltmek için Claude\'a yapıştır.',
                            Icon(Icons.copy_rounded, size: 20, color: c.sl), onTap: () async {
                          await Clipboard.setData(ClipboardData(text: s.exportText()));
                          if (context.mounted) {
                            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Panoya kopyalandı')));
                          }
                        }),
                      row('Oturumu kapat', 'e-Devlet ve e-Okul çerezlerini siler; otomatik yenileme durur',
                          Icon(Icons.logout_rounded, size: 20, color: c.sl), onTap: () async {
                        await WebViewCookieManager().clearCookies();
                        s.syncResult(needLogin: true);
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Oturum kapatıldı')));
                        }
                      }),
                      if (s.hasData)
                        row('Okul verilerini sil', 'Kaydedilen bütün sayfalar silinir', null, color: c.bad, onTap: () async {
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
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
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
      onTap: () => showPageSheet(context, p),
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
Future<void> showPageSheet(BuildContext context, SPage p) => _sheet(context, (ctx) {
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


class _StatusSection extends StatelessWidget {
  final SchoolStore s;
  final SchoolSync sync;
  const _StatusSection({required this.s, required this.sync});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final auto = s.method == 'edevlet';
    final when = auto ? (s.lastSyncAt ?? s.lastRefresh) : s.lastRefresh;
    final (Color dot, String title) = sync.running
        ? (c.accent, 'Yenileniyor · ${sync.step}')
        : s.loginNeeded
            ? (c.warn, 'e-Devlet oturumu kapalı')
            : s.lastSyncError != null
                ? (c.bad, 'Son yenileme başarısız: ${s.lastSyncError}')
                : (auto && s.connectedOnce ? (c.ok, 'e-Devlet bağlı') : (c.muted, auto ? 'Bağlanmadı' : 'Elle yenileme'));
    return Section(
      title: 'Durum',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 10),
            child: Row(
              children: [
                Container(width: 9, height: 9, decoration: BoxDecoration(color: dot, shape: BoxShape.circle)),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: T.body(context, weight: FontWeight.w500)),
                      Text('Son yenileme ${agoLabel(when)}', style: T.body(context, size: 12.5, color: c.muted)),
                    ],
                  ),
                ),
                GhostButton(
                  label: s.loginNeeded ? 'Giriş yap' : 'Yenile',
                  icon: s.loginNeeded ? Icons.login_rounded : Icons.sync_rounded,
                  onTap: sync.running
                      ? () {}
                      : () => (auto && s.connectedOnce && !s.loginNeeded) ? sync.run() : openEOkul(context),
                ),
              ],
            ),
          ),
          if (s.lastReport.isNotEmpty) ...[
            Text('Son yenilemede okunanlar', style: T.body(context, size: 12.5, color: c.muted)),
            const SizedBox(height: 4),
            for (final r in s.lastReport)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 2),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: Text(r['label'] ?? '', style: T.body(context, size: 12.5))),
                    const SizedBox(width: 8),
                    Flexible(
                      child: Text(r['result'] ?? '',
                          textAlign: TextAlign.right, style: T.mono(context, size: 11, color: c.sl)),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

/// Whether Android lets Planner post notifications and Live Updates; tap to fix.
class _LiveStatus extends StatefulWidget {
  const _LiveStatus();
  @override
  State<_LiveStatus> createState() => _LiveStatusState();
}

class _LiveStatusState extends State<_LiveStatus> with WidgetsBindingObserver {
  bool? _notes;
  bool? _live;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _check();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    if (st == AppLifecycleState.resumed) _check();
  }

  Future<void> _check() async {
    final s = context.read<SchoolStore>();
    final n = await s.notificationsAllowed();
    final l = await s.canPromote();
    if (mounted) {
      setState(() {
        _notes = n;
        _live = l;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final s = context.read<SchoolStore>();
    final ok = _notes == true && _live == true;
    final text = _notes == null
        ? 'Kontrol ediliyor…'
        : _notes == false
            ? 'Bildirimler kapalı. Dokun, aç.'
            : _live == false
                ? 'Canlı bildirim (Live Update) izni kapalı. Dokun, aç.'
                : 'Bildirim ve canlı bildirim izni açık';
    return InkWell(
      onTap: ok ? null : s.openPromotionSettings,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 11),
        child: Row(
          children: [
            Icon(ok ? Icons.check_circle_rounded : Icons.error_outline_rounded, size: 20, color: ok ? c.ok : c.warn),
            const SizedBox(width: 10),
            Expanded(child: Text(text, style: T.body(context, size: 13.5))),
          ],
        ),
      ),
    );
  }
}
