import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../dates.dart';
import '../models.dart';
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
                    child: Center(child: Text('+ Ders ekle', style: T.body(context, size: 13, color: c.muted))),
                  ),
                ),
              ],
            ),
          ),
        ),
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
            _Row(
              title: 'Tema',
              trailing: SegmentedButton<String>(
                segments: const [
                  ButtonSegment(value: 'light', label: Text('Light')),
                  ButtonSegment(value: 'midnight', label: Text('Midnight')),
                ],
                selected: {s.settings.theme},
                showSelectedIcon: false,
                onSelectionChanged: (v) => s.setTheme(v.first),
                style: ButtonStyle(
                  visualDensity: VisualDensity.compact,
                  textStyle: WidgetStatePropertyAll(T.body(context, size: 12.5, weight: FontWeight.w600)),
                  backgroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? c.ink : Colors.transparent),
                  foregroundColor: WidgetStateProperty.resolveWith((st) => st.contains(WidgetState.selected) ? c.bg : c.muted),
                  side: WidgetStatePropertyAll(BorderSide(color: c.line2)),
                ),
              ),
            ),
            _Row(title: 'Hatırlatmalar', sub: 'Sonra ayarlanacak', muted: true),
            _Row(title: 'Widget\'lar', sub: 'Ana ekranda boş yere uzun bas → Widget\'lar → Planner', muted: true),
          ]),
        ),
        Text('Planner 0.1.1 · ${todayYmd()}', style: T.mono(context, size: 11)),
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
