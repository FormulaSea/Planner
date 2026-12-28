import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
import '../reminders.dart';
import '../state.dart';
import '../theme.dart';
import '../ui/common.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    final goals = s.settings.goals;

    return ListView(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 32),
      children: [
        const PageHeader(kicker: 'Planner', title: 'Ayarlar'),
        Section(
          title: 'Günlük soru hedefleri',
          action: goals.length < Settings.maxGoals
              ? GhostButton(
                  label: '+ Ders ${goals.length}/${Settings.maxGoals}',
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
        Section(
          title: 'Dersler',
          child: Padding(
            padding: const EdgeInsets.only(top: 6),
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                for (final sub in s.settings.subjects) _SubjectChip(sub),
                InkWell(
                  borderRadius: BorderRadius.circular(8),
                  onTap: () => _editSubject(context, null),
                  child: Container(
                    height: 32,
                    padding: const EdgeInsets.symmetric(horizontal: 10),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(8),
                      border: Border.all(color: c.line2),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [Text('+ Ders ekle', style: T.body(context, size: 13, color: c.muted))],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        Section(
          title: 'Görünüm',
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final t in PC.all)
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(right: t == PC.all.last ? 0 : 8),
                        child: _ThemeTile(theme: t, selected: s.settings.theme == t.name, onTap: () => s.setTheme(t.name)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Vurgu rengi', style: T.body(context, size: 12, color: c.muted)),
              const SizedBox(height: 8),
              Row(
                children: [
                  for (final k in PC.accents.keys)
                    Expanded(
                      child: _AccentDot(
                        color: PC.byName(s.settings.theme).accentFor(k),
                        label: c.dark ? PC.accentLabels[k]!.$2 : PC.accentLabels[k]!.$1,
                        selected: s.settings.accent == k,
                        onTap: () => s.setAccent(k),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 16),
              Text('Widget teması', style: T.body(context, size: 12.5, color: c.muted)),
              const SizedBox(height: 6),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final k in ['app', ...PC.labels.keys])
                    _Pick(
                      label: k == 'app' ? 'Uygulamayla aynı' : PC.labels[k]!,
                      selected: s.settings.widgetTheme == k,
                      onTap: () => s.setWidgetTheme(k),
                    ),
                ],
              ),
            ],
          ),
        ),
        const _RemindersSection(),
        Section(
          title: 'Genel',
          child: HairList(children: [
            _Row(
              title: 'GitHub senkronu',
              sub: _syncText(s),
              subColor: s.syncError != null ? c.warn : null,
              trailing: GhostButton(label: s.syncing ? 'Çekiliyor…' : 'Şimdi çek', onTap: s.syncing ? null : s.pull),
            ),
            _Row(
              title: 'Repo',
              sub: '${s.settings.repo} · ${s.settings.branch}',
              onTap: () async {
                final r = await askText(context, title: 'GitHub reposu', initial: s.settings.repo, hint: 'kullanıcı/repo');
                if (r != null) s.setRepo(r);
              },
            ),
            _Row(
              title: 'GitHub token',
              sub: s.token == null ? 'Yok · ilerleme sadece telefonda' : 'Kayıtlı · ilerleme repoya yazılıyor',
              onTap: () => _tokenDialog(context, s),
              trailing: Icon(Icons.chevron_right_rounded, color: c.muted),
            ),
            _Row(
              title: 'Bitmeyen işi ertesi güne taşı',
              sub: 'Her sabah otomatik',
              trailing: Switch(value: s.settings.carryOver, onChanged: s.setCarryOver),
            ),
            _Row(title: 'Widget\'lar', sub: 'Ana ekranda boş yere uzun bas → Widget\'lar → Planner', muted: true),
          ]),
        ),
        Text('Planner 0.2.0 · ${todayYmd()}', style: T.mono(context, size: 11)),
      ],
    );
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

  static Future<void> _editSubject(BuildContext context, Subject? sub) async {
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
                      style: T.mono(context, size: 11, color: c.ink2).copyWith(decoration: TextDecoration.underline, decorationColor: c.line2),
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

class _SubjectChip extends StatelessWidget {
  final Subject sub;
  const _SubjectChip(this.sub);

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: () => SettingsScreen._editSubject(context, sub),
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(borderRadius: BorderRadius.circular(8), border: Border.all(color: c.line2)),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(subjectIcon(sub.name), size: 15, color: c.sl),
            const SizedBox(width: 6),
            Text(sub.name, style: T.body(context, size: 13)),
            if (sub.level.isNotEmpty) ...[const SizedBox(width: 6), LevelBadge(sub.level)],
          ],
        ),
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
  final bool muted;
  const _Row({required this.title, this.sub, this.subColor, this.trailing, this.onTap, this.muted = false});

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
                  Text(title, style: T.body(context, color: muted ? c.muted : c.ink)),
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
                Container(height: 5, width: 26, decoration: BoxDecoration(color: t.accent, borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 6),
                Container(height: 5, decoration: BoxDecoration(color: t.ink, borderRadius: BorderRadius.circular(3))),
                const SizedBox(height: 5),
                Container(height: 5, width: 34, decoration: BoxDecoration(color: t.line2, borderRadius: BorderRadius.circular(3))),
              ],
            ),
          ),
          const SizedBox(height: 6),
          Text(PC.labels[t.name]!,
              style: T.body(context, size: 12, weight: selected ? FontWeight.w600 : FontWeight.w400,
                  color: selected ? c.ink : c.muted)),
        ],
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  const _Pick({required this.label, required this.selected, required this.onTap});

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 11),
        decoration: BoxDecoration(
          color: selected ? c.ink : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: selected ? c.ink : c.line2),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(label, style: T.body(context, size: 13, color: selected ? c.bg : c.ink, weight: FontWeight.w500)),
          ],
        ),
      ),
    );
  }
}

class _RemindersSection extends StatelessWidget {
  const _RemindersSection();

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

    return Section(
      title: 'Hatırlatmalar',
      action: Switch(
        value: r.enabled,
        onChanged: (v) async {
          final ok = await s.enableReminders(v);
          if (v && !ok && context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(content: Text('Bildirim izni verilmedi. Ayarlar → Uygulamalar → Planner → Bildirimler.')),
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
                Text('İş bitmişse gelmez. Dünden kalan varsa yazar.', style: T.body(context, size: 12.5, color: c.muted)),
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
    );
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
    return InkWell(
      borderRadius: BorderRadius.circular(10),
      onTap: onTap,
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Column(
          children: [
            Container(
              width: 30,
              height: 30,
              padding: const EdgeInsets.all(3),
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(color: selected ? c.ink : Colors.transparent, width: 2),
              ),
              child: Container(decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
            ),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: T.body(context, size: 12, color: selected ? c.ink : c.muted,
                    weight: selected ? FontWeight.w600 : FontWeight.w400)),
          ],
        ),
      ),
    );
  }
}
