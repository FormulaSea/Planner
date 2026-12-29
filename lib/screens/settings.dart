import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../eokul/school_store.dart';
import '../models.dart';
import '../reminders.dart';
import '../state.dart';
import '../theme.dart';
import '../ui/common.dart';
import '../updater.dart';
import 'school.dart' show agoLabel;
import 'school_settings.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final school = context.watch<SchoolStore>();
    final up = context.watch<Updater>();
    final c = PC.of(context);
    final r = s.settings.reminders;
    final group = dayGroup(clock());
    void open(Widget page) => Navigator.of(context).push(MaterialPageRoute<void>(builder: (_) => page));

    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
      children: [
        PageHeader(kicker: up.version.isEmpty ? 'Planner' : 'Planner ${up.version}', title: 'Ayarlar'),
        _Group([
          _Entry(
            icon: 'target',
            title: 'Günlük hedefler',
            sub: [
              for (final g in s.settings.goals) '${g.name} ${g.targets[group] ?? 0}',
              'tekrar ${s.settings.reviewMinutes} dk',
            ].join(', '),
            onTap: () => open(const _GoalsPage()),
          ),
          _Entry(
            icon: 'diger',
            title: 'Dersler',
            sub: '${s.settings.subjects.length} ders',
            onTap: () => open(const _SubjectsPage()),
          ),
          _Entry(
            icon: 'bell',
            title: 'Hatırlatmalar',
            sub: r.enabled
                ? 'İş ${hhmm(r.taskTimes[group] ?? 1050)}${r.minimum ? ', minimum ${hhmm(r.minimumTime)}' : ''}'
                : 'Kapalı',
            onTap: () => open(const _RemindersPage()),
          ),
        ]),
        Section(
          title: 'Görünüm',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 6),
              Row(
                spacing: 10,
                children: [
                  for (final t in PC.all)
                    Expanded(
                      child: _ThemeTile(
                          theme: t.withAccent(s.settings.accent),
                          selected: s.settings.theme == t.name,
                          onTap: () => s.setTheme(t.name),
                        ),
                    ),
                ],
              ),
              const SizedBox(height: 10),
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  for (final k in PC.accents.keys)
                    _AccentDot(
                      color: PC.byName(s.settings.theme).accentFor(k),
                      label: c.dark ? PC.accentLabels[k]!.$2 : PC.accentLabels[k]!.$1,
                      selected: s.settings.accent == k,
                      onTap: () => s.setAccent(k),
                    ),
                ],
              ),
            ],
          ),
        ),
        _Group([
          _Entry(
            icon: 'widget',
            title: 'Widget’lar',
            sub: s.settings.widgetTheme == 'app'
                ? 'Uygulamayla aynı tema'
                : '${PC.labels[s.settings.widgetTheme]} teması',
            onTap: () => open(const _WidgetsPage()),
          ),
          _Entry(
            icon: 'school',
            title: 'e-Okul',
            sub: school.loginNeeded
                ? 'e-Devlet oturumu kapalı'
                : (school.connectedOnce || school.hasData ? 'Bağlı, veriler yalnız telefonda' : 'Bağlı değil'),
            warn: school.loginNeeded,
            onTap: () => open(const SchoolSettingsScreen()),
          ),
          _Entry(
            icon: 'sync',
            title: 'Plan ve yedek',
            sub: s.syncError ?? 'GitHub, ${s.lastPull == null ? 'henüz çekilmedi' : '${agoLabel(s.lastPull)} çekildi'}',
            warn: s.syncError != null,
            onTap: () => open(const _PlanPage()),
          ),
          _Entry(
            icon: 'download',
            title: 'Güncelleme',
            sub: updateText(up),
            warn: up.error != null,
            onTap: () => open(const _UpdatePage()),
          ),
        ]),
      ],
    );
  }
}

/// What the updater is doing, in one line.
String updateText(Updater u) => switch (u.phase) {
      UpdatePhase.checking => 'Bakılıyor…',
      UpdatePhase.downloading => '${u.release?.version} indiriliyor, %${(u.progress * 100).round()}',
      UpdatePhase.installing => '${u.release?.version} yükleniyor',
      UpdatePhase.ready => '${u.release?.version} indi, yüklenmeye hazır',
      UpdatePhase.idle => u.error ??
          (u.checkedAt == null
              ? (u.auto ? 'Yeni sürüm kendiliğinden iner' : 'Elle bakılır')
              : (u.available ? '${u.release!.version} çıktı' : 'Güncel, ${agoLabel(u.checkedAt)} bakıldı')),
    };

class _Group extends StatelessWidget {
  final List<Widget> children;
  const _Group(this.children);

  @override
  Widget build(BuildContext context) =>
      Paper(padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 2), child: HairList(children: children));
}

class _Entry extends StatelessWidget {
  final String icon;
  final String title;
  final String sub;
  final bool warn;
  final VoidCallback onTap;
  const _Entry({required this.icon, required this.title, required this.sub, required this.onTap, this.warn = false});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return InkWell(
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          children: [
            Container(
              width: 36,
              height: 36,
              alignment: Alignment.center,
              decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(10)),
              child: SIcon(icon, size: 19),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: T.body(context, weight: FontWeight.w500)),
                  Text(sub, style: T.body(context, size: 12, color: warn ? c.warn : c.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            SIcon('right', size: 16, color: c.muted),
          ],
        ),
      ),
    );
  }
}

class _Page extends StatelessWidget {
  final String title;
  final List<Widget> children;
  const _Page(this.title, this.children);

  @override
  Widget build(BuildContext context) => Scaffold(
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 32),
            children: [SubHeader(title), ...children],
          ),
        ),
      );
}

class _GoalsPage extends StatelessWidget {
  const _GoalsPage();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final goals = s.settings.goals;
    return _Page('Günlük hedefler', [
      Section(
        title: 'Soru',
        action: goals.length < Settings.maxGoals
            ? LinkButton(
                '+ Ders ekle',
                onTap: () async {
                  final name = await askText(context, title: 'Hedefe ders ekle', hint: 'ör. Fizik', ok: 'Ekle');
                  if (name != null) s.addGoal(name);
                },
              )
            : null,
        child: Column(
          children: [
            _GoalHeader(goals: goals),
            HairList(children: [
              for (final grp in const ['mw', 'tf', 'we'])
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    children: [
                      Expanded(child: Text(kGroupLabels[grp]!, style: T.body(context))),
                      for (final g in goals)
                        Padding(
                          padding: const EdgeInsets.only(left: 8),
                          child: NumField(
                            value: g.targets[grp] ?? 0,
                            width: 64,
                            onChanged: (v) => s.setGoalTarget(g, grp, v),
                          ),
                        ),
                    ],
                  ),
                ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 6),
                child: Row(
                  children: [
                    Expanded(child: Text('Konu tekrarı (dk)', style: T.body(context))),
                    NumField(value: s.settings.reviewMinutes, width: 64, onChanged: s.setReviewMinutes),
                  ],
                ),
              ),
            ]),
          ],
        ),
      ),
    ]);
  }
}

class _SubjectsPage extends StatelessWidget {
  const _SubjectsPage();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    return _Page('Dersler', [
      _Group([
        for (final sub in s.settings.subjects)
          InkWell(
            onTap: () => _editSubject(context, sub),
            child: ConstrainedBox(
              constraints: const BoxConstraints(minHeight: 52),
              child: Row(
                children: [
                  SubjectIcon(sub.name),
                  const SizedBox(width: 12),
                  Text(sub.name, style: T.body(context, weight: FontWeight.w500)),
                  const SizedBox(width: 8),
                  LevelBadge(sub.level),
                  const Spacer(),
                  SIcon('right', size: 16, color: PC.of(context).muted),
                ],
              ),
            ),
          ),
      ]),
      Align(
        alignment: Alignment.centerLeft,
        child: LinkButton('+ Ders ekle', onTap: () => _editSubject(context, null)),
      ),
    ]);
  }
}

class _WidgetsPage extends StatelessWidget {
  const _WidgetsPage();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    return _Page('Widget’lar', [
      Section(
        title: 'Tema',
        child: HairList(children: [
          for (final k in ['app', ...PC.labels.keys])
            _Row(
              title: k == 'app' ? 'Uygulamayla aynı' : PC.labels[k]!,
              onTap: () => s.setWidgetTheme(k),
              trailing: s.settings.widgetTheme == k ? SIcon('check', size: 18, color: c.accent) : null,
            ),
        ]),
      ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Text('Eklemek için ana ekranda boş yere uzun bas, Widget’lar, Planner.',
            style: T.body(context, size: 12, color: c.muted)),
      ),
    ]);
  }
}

class _PlanPage extends StatelessWidget {
  const _PlanPage();

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    return _Page('Plan ve yedek', [
      _Group([
        _Row(
          title: 'GitHub’dan çek',
          sub: _syncText(s),
          subColor: s.syncError != null ? c.warn : null,
          trailing: GhostButton(label: s.syncing ? 'Çekiliyor…' : 'Şimdi çek', onTap: s.syncing ? null : s.pull),
        ),
        _Row(
          title: 'Repo',
          sub: '${s.settings.repo}, ${s.settings.branch}',
          trailing: SIcon('right', size: 16, color: c.muted),
          onTap: () async {
            final r = await askText(context, title: 'GitHub reposu', initial: s.settings.repo, hint: 'kullanıcı/repo');
            if (r != null) s.setRepo(r);
          },
        ),
        _Row(
          title: 'GitHub token',
          sub: s.token == null ? 'Yok, ilerleme yalnız telefonda' : 'Kayıtlı, ilerleme repoya yazılıyor',
          onTap: () => _tokenDialog(context, s),
          trailing: SIcon('right', size: 16, color: c.muted),
        ),
      ]),
      _Group([
        _Row(
          title: 'Bitmeyen işi göster',
          sub: 'Ertesi sabah Bugün’de “Kalan” olarak çıkar',
          trailing: Switch(value: s.settings.carryOver, onChanged: s.setCarryOver),
        ),
        _Row(
          title: 'Adın',
          sub: s.settings.name.isEmpty ? 'Selamlamada ad yok' : s.settings.name,
          trailing: SIcon('right', size: 16, color: c.muted),
          onTap: () async {
            final n = await askText(context, title: 'Adın', initial: s.settings.name);
            if (n != null) s.setName(n);
          },
        ),
      ]),
    ]);
  }

  String _syncText(AppState s) {
    if (s.syncError != null) return s.syncError!;
    final p = s.lastPull;
    if (p == null) return 'Henüz çekilmedi';
    final hh = p.hour.toString().padLeft(2, '0'), mm = p.minute.toString().padLeft(2, '0');
    final same = ymd(p) == todayYmd();
    return 'Son çekme ${same ? '' : '${shortDay(p)} '}$hh:$mm';
  }

  Future<void> _tokenDialog(BuildContext context, AppState s) async {
    final ctl = TextEditingController();
    final res = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('GitHub token', style: T.display(ctx, size: 19)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'github.com → Settings → Developer settings → Fine-grained tokens. '
              'Sadece bu repo, Contents: Read and write.',
              style: T.body(ctx, size: 13, color: PC.of(ctx).muted),
            ),
            const SizedBox(height: 12),
            TextField(
              controller: ctl,
              obscureText: true,
              autocorrect: false,
              decoration: fieldDeco(ctx, hint: 'github_pat_…'),
            ),
          ],
        ),
        actions: [
          if (s.token != null) TextButton(onPressed: () => Navigator.pop(ctx, ''), child: const Text('Sil')),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Kaydet')),
        ],
      ),
    );
    if (res != null) await s.setToken(res);
  }
}

class _UpdatePage extends StatelessWidget {
  const _UpdatePage();

  @override
  Widget build(BuildContext context) {
    final u = context.watch<Updater>();
    final c = PC.of(context);
    final busy =
        u.phase == UpdatePhase.checking || u.phase == UpdatePhase.downloading || u.phase == UpdatePhase.installing;
    return _Page('Güncelleme', [
      _Group([
        _Row(
          title: u.version.isEmpty ? 'Planner' : 'Planner ${u.version}',
          sub: updateText(u),
          subColor: u.error != null ? c.warn : null,
          trailing: u.phase == UpdatePhase.ready
              ? PrimaryButton('Yükle', onTap: u.install)
              : GhostButton(label: 'Şimdi bak', onTap: busy ? null : () => u.check(byHand: true)),
        ),
        if (u.phase == UpdatePhase.downloading)
          Padding(padding: const EdgeInsets.symmetric(vertical: 14), child: Track(value: u.progress, color: c.accent)),
        _Row(
          title: 'Kendiliğinden güncelle',
          sub: 'Yeni sürüm iner, sen uygulamadan çıkınca yüklenir',
          trailing: Switch(value: u.auto, onChanged: u.setAuto),
        ),
      ]),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: 2),
        child: Text('Android ilk güncellemede bir kez onay ister.', style: T.body(context, size: 12, color: c.muted)),
      ),
    ]);
  }
}

Future<void> _editSubject(BuildContext context, Subject? sub) async {
  final s = context.read<AppState>();
  final name = TextEditingController(text: sub?.name ?? '');
  var level = sub?.level ?? '';
  await showDialog<void>(
    context: context,
    builder: (ctx) => StatefulBuilder(
      builder: (ctx, setState) => AlertDialog(
        title: Text(sub == null ? 'Ders ekle' : 'Dersi düzenle', style: T.display(ctx, size: 19)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: name, autofocus: sub == null, decoration: fieldDeco(ctx, label: 'Ad')),
            const SizedBox(height: 12),
            SegmentedButton<String>(
              segments: const [
                ButtonSegment(value: 'HL', label: Text('HL')),
                ButtonSegment(value: 'SL', label: Text('SL')),
                ButtonSegment(value: '', label: Text('—')),
              ],
              selected: {level},
              showSelectedIcon: false,
              onSelectionChanged: (v) => setState(() => level = v.first),
            ),
          ],
        ),
        actions: [
          if (sub != null)
            TextButton(
              onPressed: () {
                s.removeSubject(sub);
                Navigator.pop(ctx);
              },
              child: Text('Sil', style: TextStyle(color: PC.of(ctx).bad)),
            ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              if (sub == null) {
                s.addSubject(name.text, level);
              } else {
                s.updateSubject(sub, name.text, level);
              }
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    ),
  );
}

class _GoalHeader extends StatelessWidget {
  final List<Goal> goals;
  const _GoalHeader({required this.goals});

  @override
  Widget build(BuildContext context) {
    final s = context.read<AppState>();
    final c = PC.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: 4, bottom: 2),
      child: Row(
        children: [
          Expanded(child: Text('Soru / gün', style: T.mono(context, size: 11))),
          for (final g in goals)
            Padding(
              padding: const EdgeInsets.only(left: 8),
              child: SizedBox(
                width: 64,
                child: InkWell(
                  onTap: () => _goalMenu(context, s, g),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Text(
                      g.name,
                      textAlign: TextAlign.center,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: T
                          .mono(context, size: 11, color: c.ink2)
                          .copyWith(decoration: TextDecoration.underline, decorationColor: c.line2),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _goalMenu(BuildContext context, AppState s, Goal g) async {
    final ctl = TextEditingController(text: g.name);
    await showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Hedef dersi', style: T.display(ctx, size: 19)),
        content: TextField(controller: ctl, decoration: fieldDeco(ctx, label: 'Ad')),
        actions: [
          TextButton(
            onPressed: () {
              s.removeGoal(g);
              Navigator.pop(ctx);
            },
            child: Text('Kaldır', style: TextStyle(color: PC.of(ctx).bad)),
          ),
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Vazgeç')),
          FilledButton(
            onPressed: () {
              s.renameGoal(g, ctl.text);
              Navigator.pop(ctx);
            },
            child: const Text('Kaydet'),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  final String title;
  final String? sub;
  final Color? subColor;
  final Widget? trailing;
  final VoidCallback? onTap;
  const _Row({required this.title, this.sub, this.subColor, this.trailing, this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return InkWell(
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
                  if (sub != null) Text(sub!, style: T.body(context, size: 12.5, color: subColor ?? c.muted)),
                ],
              ),
            ),
            if (trailing != null) trailing!,
          ],
        ),
      ),
    );
  }
}

class _ThemeTile extends StatelessWidget {
  final PC theme;
  final bool selected;
  final VoidCallback onTap;
  const _ThemeTile({required this.theme, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    final t = theme;
    return GestureDetector(
      onTap: onTap,
      child: Column(
        children: [
          AnimatedContainer(
            duration: const Duration(milliseconds: 160),
            height: 64,
            decoration: BoxDecoration(
              color: t.bg,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: selected ? c.ink : c.line2, width: selected ? 2 : 1),
            ),
            padding: const EdgeInsets.all(8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Container(
                    height: 5,
                    width: 26,
                    decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 6),
                Container(height: 5, decoration: BoxDecoration(color: t.ink, borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 5),
                Container(
                    height: 5,
                    width: 34,
                    decoration: BoxDecoration(color: t.line2, borderRadius: BorderRadius.circular(3))),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(PC.labels[t.name]!,
              style: T.body(context,
                  size: 12, weight: selected ? FontWeight.w600 : FontWeight.w400, color: selected ? c.ink : c.muted)),
        ],
      ),
    );
  }
}

class _RemindersPage extends StatelessWidget {
  const _RemindersPage();

  Future<void> _pickTime(BuildContext context, int current, void Function(int) onPicked) async {
    final t = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: current ~/ 60, minute: current % 60),
      builder: (ctx, child) => MediaQuery(
        data: MediaQuery.of(ctx).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (t != null) onPicked(t.hour * 60 + t.minute);
  }

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final r = s.settings.reminders;

    Widget timeButton(int minutes, void Function(int) set) => GhostButton(
          label: hhmm(minutes),
          onTap: r.enabled ? () => _pickTime(context, minutes, set) : null,
        );

    return _Page('Hatırlatmalar', [
      Section(
        title: r.enabled ? 'Açık' : 'Kapalı',
        action: Switch(
          value: r.enabled,
          onChanged: (v) async {
            final ok = await s.enableReminders(v);
            if (v && !ok && context.mounted) {
              ScaffoldMessenger.of(context).showSnackBar(
                const SnackBar(
                    content: Text('Bildirim izni verilmedi. Ayarlar → Uygulamalar → Planner → Bildirimler.')),
              );
            }
          },
        ),
        child: Opacity(
          opacity: r.enabled ? 1 : 0.45,
          child: HairList(children: [
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Günün işi', style: T.body(context)),
                  Text('İş bitmişse gelmez. Dünden kalan varsa yazar.',
                      style: T.body(context, size: 12.5, color: c.muted)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      for (final g in const ['mw', 'tf', 'we'])
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(kGroupLabels[g]!, style: T.mono(context, size: 11)),
                              const SizedBox(height: 4),
                              timeButton(r.taskTimes[g]!, (m) => s.updateReminders((x) => x.taskTimes[g] = m)),
                            ],
                          ),
                        ),
                    ],
                  ),
                ],
              ),
            ),
            _ReminderRow(
              title: 'Akşam minimum kontrolü',
              sub: 'Soru ya da tekrar eksikse ne kaldığını yazar',
              on: r.minimum,
              onChanged: r.enabled ? (v) => s.updateReminders((x) => x.minimum = v) : null,
              time: timeButton(r.minimumTime, (m) => s.updateReminders((x) => x.minimumTime = m)),
            ),
            _ReminderRow(
              title: 'Teslim yaklaşınca',
              sub: '1 hafta ve 1 gün önce, 09:00',
              on: r.deadlines,
              onChanged: r.enabled ? (v) => s.updateReminders((x) => x.deadlines = v) : null,
            ),
            _ReminderRow(
              title: 'Pazar planlama',
              sub: 'Gelecek haftayı planlama hatırlatması',
              on: r.sunday,
              onChanged: r.enabled ? (v) => s.updateReminders((x) => x.sunday = v) : null,
              time: timeButton(r.sundayTime, (m) => s.updateReminders((x) => x.sundayTime = m)),
            ),
            _ReminderRow(
              title: 'Now Bar’da göster',
              sub: 'Günün işi ve minimum bildirim yerine Now Bar kartı olur; karttan bitirebilirsin',
              on: r.nowBar,
              onChanged: r.enabled ? (v) => s.updateReminders((x) => x.nowBar = v) : null,
            ),
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 10),
              child: Row(
                children: [
                  Expanded(child: Text('Deneme bildirimi', style: T.body(context))),
                  GhostButton(label: 'Gönder', onTap: r.enabled ? ReminderService.test : null),
                ],
              ),
            ),
          ]),
        ),
      )
    ]);
  }
}

class _ReminderRow extends StatelessWidget {
  final String title;
  final String sub;
  final bool on;
  final ValueChanged<bool>? onChanged;
  final Widget? time;
  const _ReminderRow({required this.title, required this.sub, required this.on, this.onChanged, this.time});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: T.body(context)),
                Text(sub, style: T.body(context, size: 12.5, color: c.muted)),
              ],
            ),
          ),
          if (time != null && on) ...[time!, const SizedBox(width: 8)],
          Switch(value: on, onChanged: onChanged),
        ],
      ),
    );
  }
}

/// One accent of the picker: a dot with an ink ring when chosen.
class _AccentDot extends StatelessWidget {
  final Color color;
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _AccentDot({required this.color, required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Semantics(
      button: true,
      selected: selected,
      label: '$label vurgu rengi',
      child: InkResponse(
        radius: 24,
        onTap: onTap,
        child: SizedBox(
          width: 44,
          height: 44,
          child: Center(
            child: Container(
              width: 34,
              height: 34,
              padding: const EdgeInsets.all(2),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? c.ink : Colors.transparent, width: 2),
              ),
              child: Container(decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ),
          ),
        ),
      ),
    );
  }
}
