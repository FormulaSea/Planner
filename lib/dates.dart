// Date helpers. Dates are stored as yyyy-MM-dd strings in local time.

const kDayShort = ['Pzt', 'Sal', 'Çar', 'Per', 'Cum', 'Cmt', 'Paz'];
const kDayLong = ['Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma', 'Cumartesi', 'Pazar'];
const kMonthShort = ['Oca', 'Şub', 'Mar', 'Nis', 'May', 'Haz', 'Tem', 'Ağu', 'Eyl', 'Eki', 'Kas', 'Ara'];
const kMonthLong = [
  'Ocak',
  'Şubat',
  'Mart',
  'Nisan',
  'Mayıs',
  'Haziran',
  'Temmuz',
  'Ağustos',
  'Eylül',
  'Ekim',
  'Kasım',
  'Aralık'
];

DateTime dateOnly(DateTime d) => DateTime(d.year, d.month, d.day);

String ymd(DateTime d) =>
    '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime parseYmd(String s) {
  final p = s.split('-');
  if (p.length != 3) return dateOnly(DateTime.now());
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String todayYmd() => ymd(DateTime.now());

/// Adds whole days without daylight-saving surprises.
DateTime addDays(DateTime d, int n) => DateTime(d.year, d.month, d.day + n);

DateTime mondayOf(DateTime d) => addDays(dateOnly(d), -(d.weekday - 1));

int daysBetween(DateTime a, DateTime b) => ((dateOnly(b).difference(dateOnly(a)).inHours + 12) / 24).floor();

/// 'mw' Mon–Wed, 'tf' Thu–Fri, 'we' Sat–Sun.
String dayGroup(DateTime d) => d.weekday <= 3 ? 'mw' : (d.weekday <= 5 ? 'tf' : 'we');

const kGroupLabels = {'mw': 'Pzt–Çar', 'tf': 'Per–Cum', 'we': 'Cmt–Paz'};

String shortDay(DateTime d) => '${kDayShort[d.weekday - 1]} ${d.day}';

String longDate(DateTime d) => '${kDayLong[d.weekday - 1]} · ${d.day} ${kMonthLong[d.month - 1]}';

/// "7–13 Aralık" or "29 Ara – 4 Oca".
String weekRange(DateTime monday) {
  final sun = addDays(monday, 6);
  if (monday.month == sun.month) return '${monday.day}–${sun.day} ${kMonthLong[sun.month - 1]}';
  return '${monday.day} ${kMonthShort[monday.month - 1]} – ${sun.day} ${kMonthShort[sun.month - 1]}';
}

/// "21–25 Ara", "31 May–4 Haz".
String rangeLabel(String? start, String? end) {
  if (start == null) return 'Tarih yok';
  final a = parseYmd(start);
  if (end == null || end == start) return '${a.day} ${kMonthShort[a.month - 1]}';
  final b = parseYmd(end);
  if (a.month == b.month) return '${a.day}–${b.day} ${kMonthShort[b.month - 1]}';
  return '${a.day} ${kMonthShort[a.month - 1]}–${b.day} ${kMonthShort[b.month - 1]}';
}
