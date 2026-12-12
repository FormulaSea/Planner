// Which e-Okul VBS pages an automatic refresh visits. Pure Dart, unit-tested.

import 'school_data.dart';

class SyncTarget {
  final String label;
  final Uri url;
  const SyncTarget(this.label, this.url);
}

/// Pages known from real captures, relative to the VBS folder (…/VELI/).
const knownVbsPages = [
  ('IOV02002.aspx', 'Not bilgileri'),
  ('IOV02008.aspx', 'Yıl sonu ortalamaları'),
];

const _wanted = [
  ('devamsiz', 'Devamsızlık'),
  ('ders program', 'Ders programı'),
  ('haftalik', 'Ders programı'),
  ('sinav', 'Sınavlar'),
  ('not', 'Notlar'),
  ('ortalama', 'Ortalamalar'),
];

const _avoid = ['cikis', 'sifre', 'guncelle', 'kaydet', 'sil', 'basvuru', 'dilekce', 'nakil', 'anket'];

/// [landing] is the first e-Okul page after "Bağlan"; [links] the menu links on it.
List<SyncTarget> planTargets(Uri landing, List<Map<String, String>> links, {int max = 8}) {
  final out = <SyncTarget>[];
  final seen = <String>{landing.path.toLowerCase()};
  void add(String label, Uri u) {
    if (!(u.host == 'meb.gov.tr' || u.host.endsWith('.meb.gov.tr'))) return;
    final key = u.path.toLowerCase();
    if (seen.contains(key) || out.length >= max) return;
    seen.add(key);
    out.add(SyncTarget(label, u));
  }

  final segs = landing.pathSegments;
  final dir = segs.length > 1 ? segs.sublist(0, segs.length - 1).join('/') : '';
  for (final k in knownVbsPages) {
    add(k.$2, Uri(scheme: landing.scheme, host: landing.host, path: dir.isEmpty ? '/${k.$1}' : '/$dir/${k.$1}'));
  }
  for (final l in links) {
    final text = norm(l['text'] ?? '');
    final href = Uri.tryParse(l['href'] ?? '');
    if (href == null || text.isEmpty || _avoid.any(text.contains)) continue;
    for (final w in _wanted) {
      if (RegExp('(^|\\s)${w.$1}').hasMatch(text)) {
        add(l['text']!.trim(), href);
        break;
      }
    }
  }
  return out;
}
