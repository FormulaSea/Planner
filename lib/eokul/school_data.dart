// e-Okul data captured from the pages the user opens in the in-app browser,
// and best-effort readers that turn those raw tables into grades, absences,
// the timetable and exam dates. Pure Dart, so it is unit-tested.

import '../dates.dart';

class STable {
  final String caption;
  final List<List<String>> rows;
  const STable(this.caption, this.rows);

  factory STable.fromJson(Map<String, dynamic> j) => STable(
        '${j['caption'] ?? ''}',
        [
          for (final r in (j['rows'] as List? ?? const []))
            [for (final c in (r as List? ?? const [])) '${c ?? ''}']
        ],
      );

  Map<String, dynamic> toJson() => {'caption': caption, 'rows': rows};
}

/// One captured page. [key] is what makes two captures "the same page".
class SPage {
  final String key;
  final String title;
  final String url;
  final DateTime at;
  final List<STable> tables;

  /// Visible text of the page (first few thousand characters), for pages that
  /// show figures outside tables, such as absence totals.
  final String text;

  /// Row signatures that were not there the previous time this page was saved.
  final Set<String> fresh;

  const SPage({
    required this.key,
    required this.title,
    required this.url,
    required this.at,
    required this.tables,
    this.text = '',
    this.fresh = const {},
  });

  factory SPage.fromJson(Map<String, dynamic> j) => SPage(
        key: '${j['key'] ?? ''}',
        title: '${j['title'] ?? ''}',
        url: '${j['url'] ?? ''}',
        at: DateTime.tryParse('${j['at']}') ?? DateTime.now(),
        tables: [for (final t in (j['tables'] as List? ?? const [])) STable.fromJson(Map<String, dynamic>.from(t as Map))],
        text: '${j['text'] ?? ''}',
        fresh: {for (final f in (j['fresh'] as List? ?? const [])) '$f'},
      );

  Map<String, dynamic> toJson() => {
        'key': key,
        'title': title,
        'url': url,
        'at': at.toIso8601String(),
        'tables': tables.map((t) => t.toJson()).toList(),
        if (text.isNotEmpty) 'text': text,
        'fresh': fresh.toList(),
      };

  Set<String> get signatures => {
        for (final t in tables)
          for (final r in t.rows) rowSig(r),
        if (text.isNotEmpty) 'text:${text.hashCode}',
      };
}

String rowSig(List<String> r) => r.join('␟');

/// Builds a page from the message the capture script posts. Returns null for
/// pages with nothing worth keeping (login screens, empty pages).
/// Names for e-Okul VBS pages whose heading is only the generic welcome text.
const _knownPages = {
  'IOV02002': 'Not bilgileri',
  'IOV02008': 'Yıl sonu ortalamaları',
};

const _genericTitles = ['e-okul internet uygulamalarina hos geldiniz', 'e-okul', 'e-okul vbs'];

SPage? pageFromMessage(Map<String, dynamic> m, {SPage? previous, DateTime? now}) {
  if (m['isLogin'] == true) return null;
  final host = Uri.tryParse('${m['url'] ?? ''}')?.host ?? '';
  final h = host.toLowerCase();
  if (h.isNotEmpty && h != 'meb.gov.tr' && !h.endsWith('.meb.gov.tr')) return null;
  final tables = [
    for (final t in (m['tables'] as List? ?? const [])) STable.fromJson(Map<String, dynamic>.from(t as Map))
  ].where((t) => t.rows.length >= 2).toList();
  final rawText = '${m['text'] ?? ''}';
  final keepText = norm(rawText).contains('devamsiz') || norm(rawText).contains('ozursuz');
  if (tables.isEmpty && !keepText) return null;
  final text = keepText ? (rawText.length > 6000 ? rawText.substring(0, 6000) : rawText) : '';
  final url = '${m['url'] ?? ''}';
  final heading = '${m['heading'] ?? ''}'.trim();
  final docTitle = '${m['title'] ?? ''}'.trim();
  final path = Uri.tryParse(url)?.path ?? url;
  final file = path.split('/').last.split('.').first.toUpperCase();
  var title = heading.isNotEmpty ? heading : (docTitle.isNotEmpty ? docTitle : 'Sayfa');
  if (_genericTitles.contains(norm(title))) title = _knownPages[file] ?? 'e-Okul sayfası ($file)';
  final page =
      SPage(key: '$path|${norm(title)}', title: title, url: url, at: now ?? DateTime.now(), tables: tables, text: text);
  if (previous == null) return page;
  final old = previous.signatures;
  final fresh = page.signatures.difference(old);
  return SPage(
      key: page.key, title: page.title, url: page.url, at: page.at, tables: page.tables, text: text, fresh: fresh);
}

// ------------------------------------------------------------------ text

/// Lower case, Turkish letters folded to ASCII, spaces squeezed: for matching only.
String norm(String s) {
  const from = 'çğıİöşüÇĞÖŞÜâîû';
  const to = 'cgiiosucgosuaiu';
  final b = StringBuffer();
  for (final ch in s.split('')) {
    final i = from.indexOf(ch);
    b.write(i >= 0 ? to[i] : ch);
  }
  return b.toString().toLowerCase().replaceAll(RegExp(r'\s+'), ' ').trim();
}

final _num = RegExp(r'^\d{1,3}([.,]\d{1,2})?$');

double? gradeValue(String cell) {
  final t = cell.trim();
  if (!_num.hasMatch(t)) return null;
  final v = double.tryParse(t.replaceAll(',', '.'));
  if (v == null || v > 100) return null;
  return v;
}

double? countValue(String cell) {
  final t = cell.trim().replaceAll(',', '.');
  final m = RegExp(r'^(\d{1,3}(\.\d{1,2})?)(\s*gün)?$').firstMatch(t);
  return m == null ? null : double.tryParse(m.group(1)!);
}

final _date = RegExp(r'(\d{1,2})[./](\d{1,2})[./](\d{4})');

/// 'dd.MM.yyyy' anywhere in the cell → 'yyyy-MM-dd'.
String? cellDate(String cell) {
  final m = _date.firstMatch(cell);
  if (m == null) return null;
  final d = int.parse(m.group(1)!), mo = int.parse(m.group(2)!), y = int.parse(m.group(3)!);
  if (mo < 1 || mo > 12 || d < 1 || d > 31) return null;
  return ymd(DateTime(y, mo, d));
}

String firstLine(String s) => s.split('\n').map((x) => x.trim()).firstWhere((x) => x.isNotEmpty, orElse: () => '');

/// Index of the first of the top three rows that matches [test], or -1.
int _headerRow(STable t, bool Function(List<String> normed) test) {
  for (var i = 0; i < t.rows.length && i < 3; i++) {
    if (test(t.rows[i].map(norm).toList())) return i;
  }
  return -1;
}

// ------------------------------------------------------------------ grades

class GradeItem {
  final String label;
  final double value;
  const GradeItem(this.label, this.value);
}

class SubjectGrades {
  final String subject;
  final List<GradeItem> items;
  final double? average;
  final bool fresh;
  const SubjectGrades(this.subject, this.items, this.average, {this.fresh = false});
}

const _gradeWords = ['yazili', 'sozlu', 'puan', 'ortalama', 'not', 'perf', 'proje', 'sinav', 'etkinlik'];

/// e-Okul VBS shows one small table per subject: rows "1".."5" and "Ortak Sınav",
/// columns "Snv Puanı", "Perf", "Uyg", "Prj". The subject name sits above the table.
List<SubjectGrades> _readVbsGrades(SPage p) {
  final out = <SubjectGrades>[];
  var n = 0;
  for (final t in p.tables) {
    final h = _headerRow(t, (r) =>
        r.any((c) => c.startsWith('snv') || c.contains('sinav puani')) &&
        r.any((c) => c.startsWith('perf') || c.startsWith('uyg') || c.startsWith('prj') || c.startsWith('proje')));
    if (h < 0) continue;
    n++;
    final head = t.rows[h].map(norm).toList();
    final items = <GradeItem>[];
    var fresh = false;
    for (final r in t.rows.skip(h + 1)) {
      if (r.isEmpty) continue;
      final rowLabel = norm(r[0]);
      final ortak = rowLabel.contains('ortak');
      final k = RegExp(r'\d+').firstMatch(rowLabel)?.group(0) ?? '';
      for (var i = 1; i < r.length && i < head.length; i++) {
        final v = gradeValue(r[i]);
        if (v == null) continue;
        final c = head[i];
        final kind = (c.startsWith('snv') || c.contains('sinav'))
            ? (ortak ? 'Ortak' : 'S$k')
            : c.startsWith('perf')
                ? 'P$k'
                : c.startsWith('uyg')
                    ? 'U$k'
                    : 'Pr$k';
        items.add(GradeItem(kind, v));
        if (p.fresh.contains(rowSig(r))) fresh = true;
      }
    }
    final cap = firstLine(t.caption);
    final subject = cap.isNotEmpty && gradeValue(cap) == null ? cap : 'Ders $n';
    final avg = items.isEmpty ? null : items.map((e) => e.value).reduce((a, b) => a + b) / items.length;
    out.add(SubjectGrades(subject, items, avg, fresh: fresh));
  }
  return out;
}

List<SubjectGrades> readGrades(Iterable<SPage> pages) {
  final out = <String, SubjectGrades>{};
  for (final p in pages) {
    final vbs = _readVbsGrades(p);
    if (vbs.isNotEmpty) {
      for (final g in vbs) {
        out['${p.key}|${norm(g.subject)}'] = g;
      }
      continue;
    }
    if (norm(p.title).contains('devamsiz') || norm(p.title).contains('ders programi')) continue;
    for (final t in p.tables) {
      final h = _headerRow(t, (r) => r.any((c) => c.contains('ders')) && r.any((c) => _gradeWords.any(c.contains)));
      if (h < 0) continue;
      final head = t.rows[h];
      final nh = head.map(norm).toList();
      final dc = nh.indexWhere((c) => c.contains('ders'));
      bool isPart(String c) => ['yazili', 'sozlu', 'perf', 'proje', 'etkinlik', 'sinav'].any(c.contains);
      final avgCol = nh.lastIndexWhere(
          (c) => c.contains('ortalama') || c.contains('karne') || (c.contains('puan') && !isPart(c)));
      for (final r in t.rows.skip(h + 1)) {
        if (dc >= r.length) continue;
        final subject = firstLine(r[dc]);
        if (subject.isEmpty || gradeValue(subject) != null || norm(subject).startsWith('toplam')) continue;
        final items = <GradeItem>[];
        double? avg;
        for (var i = 0; i < r.length; i++) {
          if (i == dc) continue;
          final v = gradeValue(r[i]);
          if (v == null) continue;
          final label = i < head.length ? firstLine(head[i]) : '';
          if (i == avgCol && avgCol > dc) {
            avg = v;
          } else {
            items.add(GradeItem(label, v));
          }
        }
        if (items.isEmpty && avg == null) continue;
        avg ??= items.map((e) => e.value).reduce((a, b) => a + b) / items.length;
        out[norm(subject)] = SubjectGrades(subject, items, avg, fresh: p.fresh.contains(rowSig(r)));
      }
    }
  }
  return out.values.toList();
}

// ------------------------------------------------------------------ weights

const _noise = {'hl', 'sl', 'ib', 've', 'dersi', 'a', 'b', 'i', 'ii', 'aa', 'ai', 'dili', 'edebiyati'};

List<String> _words(String s) => norm(s)
    .replaceAll(RegExp(r'[^a-z0-9 ]'), ' ')
    .split(' ')
    .where((w) => w.isNotEmpty && !_noise.contains(w))
    .toList();

/// Whether an e-Okul subject name and a timetable name mean the same lesson:
/// "MATEMATİK" ~ "Matematik AA HL", "FİZİK" ~ "Physics"? (no: languages differ).
bool subjectMatches(String a, String b) {
  final x = _words(a), y = _words(b);
  if (x.isEmpty || y.isEmpty) return false;
  if (x.join(' ') == y.join(' ')) return true;
  for (final w in x) {
    if (w.length < 4) continue;
    for (final v in y) {
      if (v.length < 4) continue;
      if (w == v || w.startsWith(v) || v.startsWith(w)) return true;
    }
  }
  return false;
}

/// Weekly lesson count of [subject] in a timetable.
int weeklyHours(String subject, Map<int, List<Lesson>> timetable) =>
    timetable.values.expand((l) => l).where((l) => subjectMatches(subject, l.name)).length;

/// Mean of subject averages weighted by weekly hours. Subjects without hours
/// count with weight 0; with no hours at all it is the plain mean.
({double? value, bool weighted, int hours}) weightedMean(List<SubjectGrades> grades, int Function(SubjectGrades) hoursOf) {
  var sum = 0.0, w = 0;
  for (final g in grades) {
    final h = hoursOf(g);
    if (g.average == null || h <= 0) continue;
    sum += g.average! * h;
    w += h;
  }
  if (w > 0) return (value: sum / w, weighted: true, hours: w);
  final avgs = grades.map((g) => g.average).whereType<double>().toList();
  return (value: avgs.isEmpty ? null : avgs.reduce((a, b) => a + b) / avgs.length, weighted: false, hours: 0);
}

/// A timetable written by Claude in data/timetable.json:
/// {"days": {"1": ["Matematik", "Fizik", ...], ...}, "hours": {"MATEMATİK": 6}}.
Map<int, List<Lesson>> timetableFromJson(Map<String, dynamic> j) {
  final out = <int, List<Lesson>>{};
  final days = j['days'];
  if (days is Map) {
    days.forEach((k, v) {
      final d = int.tryParse('$k');
      if (d == null || d < 1 || d > 7 || v is! List) return;
      final lessons = <Lesson>[];
      for (var i = 0; i < v.length; i++) {
        final name = '${v[i] ?? ''}'.trim();
        if (name.isNotEmpty && name != '-') lessons.add(Lesson('${i + 1}', name));
      }
      if (lessons.isNotEmpty) out[d] = lessons;
    });
  }
  return out;
}

// ------------------------------------------------------------------ past years

class YearAverage {
  final String grade; // "10. Sınıf"
  final String year; // "2025-2026"
  final double value;
  const YearAverage(this.grade, this.year, this.value);
}

double? decimalValue(String cell) {
  final t = cell.trim().replaceAll(',', '.');
  if (!RegExp(r'^\d{1,3}(\.\d+)?$').hasMatch(t)) return null;
  final v = double.tryParse(t);
  return (v == null || v > 100) ? null : v;
}

/// The "Sınıf | Öğretim Yılı | ... | Yıl Sonu Ortalaması | Ağırlıklı Yıl Sonu Ortalaması" table.
List<YearAverage> readYearAverages(Iterable<SPage> pages) {
  for (final p in pages) {
    for (final t in p.tables) {
      final h = _headerRow(t, (r) => r.any((c) => c.contains('ogretim yili')) && r.any((c) => c.contains('ortalama')));
      if (h < 0) continue;
      final head = t.rows[h].map(norm).toList();
      final yi = head.indexWhere((c) => c.contains('ogretim yili'));
      final cols = [
        head.indexWhere((c) => c.contains('agirlikli')),
        head.indexWhere((c) => c.contains('yil sonu') && !c.contains('agirlikli')),
        head.lastIndexWhere((c) => c.contains('donem')),
      ].where((i) => i >= 0).toList();
      final out = <YearAverage>[];
      for (final r in t.rows.skip(h + 1)) {
        double? v;
        for (final i in cols) {
          if (i < r.length) v ??= decimalValue(r[i]);
        }
        if (v == null) continue;
        out.add(YearAverage(firstLine(r[0]), yi >= 0 && yi < r.length ? firstLine(r[yi]) : '', v));
      }
      if (out.isNotEmpty) return out;
    }
  }
  return const [];
}

// ------------------------------------------------------------------ absence

class Absence {
  final double excused;
  final double unexcused;
  const Absence(this.excused, this.unexcused);
  double get total => excused + unexcused;
}

Absence? readAbsence(Iterable<SPage> pages) => _absenceFromTables(pages) ?? _absenceFromText(pages);

/// "Özürsüz Devamsızlık : 2 Gün", "Özürlü: 1,5" in the page text.
Absence? _absenceFromText(Iterable<SPage> pages) {
  double? find(String text, String word) {
    final m = RegExp('$word[^0-9\\n]{0,40}?(\\d{1,3}(?:[.,]\\d{1,2})?)').firstMatch(text);
    return m == null ? null : double.tryParse(m.group(1)!.replaceAll(',', '.'));
  }

  for (final p in pages) {
    if (p.text.isEmpty) continue;
    final t = norm(p.text);
    final un = find(t, 'ozursuz');
    final ex = find(t, 'ozurlu');
    if (un != null || ex != null) return Absence(ex ?? 0, un ?? 0);
  }
  return null;
}

Absence? _absenceFromTables(Iterable<SPage> pages) {
  for (final p in pages) {
    final pt = norm(p.title);
    for (final t in p.tables) {
      final cap = norm(t.caption);
      final related = pt.contains('devamsiz') || cap.contains('devamsiz') ||
          t.rows.take(3).any((r) => r.any((c) => norm(c).contains('ozursuz')));
      if (!related) continue;

      // A day-by-day list (rows with dates) is read only by rule C below.
      final daily = t.rows.skip(1).any((r) => r.any((c) => cellDate(c) != null));

      // A: a header with Özürlü / Özürsüz columns; take the last row with numbers (the total).
      final h = daily ? -1 : _headerRow(t, (r) => r.any((c) => c.contains('ozursuz')));
      if (h >= 0) {
        final nh = t.rows[h].map(norm).toList();
        final ui = nh.indexWhere((c) => c.contains('ozursuz'));
        final ei = nh.indexWhere((c) => c.contains('ozurlu'));
        for (final r in t.rows.skip(h + 1).toList().reversed) {
          final u = ui < r.length ? countValue(r[ui]) : null;
          final e = ei >= 0 && ei < r.length ? countValue(r[ei]) : null;
          if (u != null || e != null) return Absence(e ?? 0, u ?? 0);
        }
      }

      // B: label / value rows ("Özürsüz Devamsızlık | 2").
      double? ex, un;
      for (final r in daily ? const <List<String>>[] : t.rows) {
        for (var i = 0; i + 1 < r.length; i++) {
          final k = norm(r[i]);
          final v = countValue(r[i + 1]);
          if (v == null) continue;
          if (k.contains('ozursuz')) un = v;
          if (k.contains('ozurlu') && !k.contains('ozursuz')) ex = v;
        }
      }
      if (ex != null || un != null) return Absence(ex ?? 0, un ?? 0);

      // C: one row per day with a type column and an amount column.
      final hc = _headerRow(t, (r) => r.any((c) => c.contains('tur') || c.contains('durum') || c.contains('ozur')));
      if (hc >= 0) {
        final nh = t.rows[hc].map(norm).toList();
        final ti = nh.indexWhere((c) => c.contains('tur') || c.contains('durum') || c.contains('ozur'));
        final ai = nh.indexWhere((c) => c.contains('gun') || c.contains('sure') || c.contains('miktar'));
        double e = 0, u = 0;
        var any = false;
        for (final r in t.rows.skip(hc + 1)) {
          if (ti >= r.length) continue;
          final kind = norm(r[ti]);
          final amount = ai >= 0 && ai < r.length ? (countValue(r[ai]) ?? 1) : 1.0;
          if (kind.contains('ozursuz')) {
            u += amount;
            any = true;
          } else if (kind.contains('ozurlu') || kind.contains('raporlu')) {
            e += amount;
            any = true;
          }
        }
        if (any) return Absence(e, u);
      }
    }
  }
  return null;
}

// ------------------------------------------------------------------ timetable

class Lesson {
  final String period;
  final String name;
  const Lesson(this.period, this.name);
}

const _weekdays = [
  ('cumartesi', 6),
  ('pazartesi', 1),
  ('sali', 2),
  ('carsamba', 3),
  ('persembe', 4),
  ('cuma', 5),
  ('pazar', 7),
];

int? weekdayOf(String cell) {
  final n = norm(firstLine(cell));
  for (final w in _weekdays) {
    if (n == w.$1 || n.startsWith('${w.$1} ')) return w.$2;
  }
  return null;
}

/// Weekday (1 = Monday) → lessons in period order.
Map<int, List<Lesson>> readTimetable(Iterable<SPage> pages) {
  for (final p in pages) {
    for (final t in p.tables) {
      final h = _headerRow(t, (r) => r.where((c) => weekdayOf(c) != null).length >= 3);
      if (h < 0) continue;
      final head = t.rows[h];
      final cols = <int, int>{};
      for (var i = 0; i < head.length; i++) {
        final w = weekdayOf(head[i]);
        if (w != null) cols[i] = w;
      }
      final out = <int, List<Lesson>>{};
      var n = 0;
      for (final r in t.rows.skip(h + 1)) {
        n++;
        final first = r.isEmpty ? '' : firstLine(r[0]);
        final period = (!cols.containsKey(0) && first.isNotEmpty) ? first : '$n';
        cols.forEach((i, w) {
          if (i >= r.length) return;
          final name = firstLine(r[i]);
          if (name.isEmpty || name == '-') return;
          out.putIfAbsent(w, () => []).add(Lesson(period, name));
        });
      }
      if (out.isNotEmpty) return out;
    }
  }
  return const {};
}

// ------------------------------------------------------------------ exams

class Exam {
  final String date; // yyyy-MM-dd
  final String title;
  const Exam(this.date, this.title);
  Map<String, dynamic> toJson() => {'date': date, 'title': title};
}

List<Exam> readExams(Iterable<SPage> pages) {
  final out = <String, Exam>{};
  for (final p in pages) {
    final pt = norm(p.title);
    if (pt.contains('devamsiz')) continue;
    for (final t in p.tables) {
      final ctx = '$pt ${norm(t.caption)} ${t.rows.take(2).expand((r) => r).map(norm).join(' ')}';
      if (!ctx.contains('sinav') && !ctx.contains('yazili')) continue;
      if (ctx.contains('devamsiz')) continue;
      final h = _headerRow(t, (r) => r.any((c) => c.contains('ders') || c.contains('sinav')));
      final head = h >= 0 ? t.rows[h].map(norm).toList() : const <String>[];
      for (final r in t.rows.skip(h + 1)) {
        String? date;
        final parts = <String>[];
        for (var i = 0; i < r.length; i++) {
          final d = cellDate(r[i]);
          if (d != null) {
            date ??= d;
            continue;
          }
          final v = firstLine(r[i]);
          if (v.isEmpty || gradeValue(v) != null || RegExp(r'^\d{1,2}[:.]\d{2}').hasMatch(v)) continue;
          final hc = i < head.length ? head[i] : '';
          if (hc.contains('ogretmen') || hc.contains('aciklama')) continue;
          if (parts.length < 2) parts.add(v);
        }
        if (date == null || parts.isEmpty) continue;
        final e = Exam(date, parts.join(' · '));
        out['$date|${norm(e.title)}'] = e;
      }
    }
  }
  return out.values.toList()..sort((a, b) => a.date.compareTo(b.date));
}

// ------------------------------------------------------------------ privacy

/// The captured pages with the TC number, the school number and the name taken out,
/// for sending to someone else.
List<Map<String, dynamic>> redactedExport(Iterable<SPage> pages, {String? schoolNo}) {
  final tc = RegExp(r'\b\d{11}\b');
  String clean(String s) {
    var x = s.replaceAll(tc, '[TC]');
    // Only numbers that cannot be a grade, so a "85" in a grade table stays.
    if (schoolNo != null && (int.tryParse(schoolNo) ?? 0) > 100) {
      x = x.replaceAll(RegExp('\\b${RegExp.escape(schoolNo)}\\b'), '[NO]');
    }
    return x;
  }

  List<List<String>> rows(STable t) {
    // A name column: every cell under a "Adı Soyadı" header. A name pair: "Adı Soyadı | X".
    final nameCols = <int>{};
    final out = <List<String>>[];
    for (var ri = 0; ri < t.rows.length; ri++) {
      final r = t.rows[ri];
      if (ri < 3 && nameCols.isEmpty) {
        for (var i = 0; i < r.length; i++) {
          if (_isNameLabel(r[i]) && r.length > 2) nameCols.add(i);
        }
        if (nameCols.isNotEmpty) {
          out.add(r.map(clean).toList());
          continue;
        }
      }
      out.add([
        for (var i = 0; i < r.length; i++)
          (nameCols.contains(i) || (r.length == 2 && i == 1 && _isNameLabel(r[0]))) ? '[AD]' : clean(r[i])
      ]);
    }
    return out;
  }

  return [
    for (final p in pages)
      {
        'title': clean(p.title),
        'path': Uri.tryParse(p.url)?.path ?? '',
        'tables': [
          for (final t in p.tables) {'caption': clean(t.caption), 'rows': rows(t)}
        ],
        if (p.text.isNotEmpty) 'text': clean(p.text),
      }
  ];
}

bool _isNameLabel(String cell) {
  final n = norm(cell);
  return (n.contains('adi') && n.contains('soyad')) || n == 'ad soyad' || n == 'ogrenci';
}
