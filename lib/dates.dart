// Date helpers. Dates are stored as yyyy-MM-dd strings in local time.

/// The current time. Tests set it.
DateTime Function() clock = DateTime.now;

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
  if (p.length != 3) return dateOnly(clock());
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}

String todayYmd() => ymd(clock());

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

/// "4 Ocak".
String dayMonth(DateTime d) => '${d.day} ${kMonthLong[d.month - 1]}';

/// "4 Ocak Pzt" / "4 Ocak Pazartesi".
String dateWithDay(DateTime d, {bool long = false}) =>
    '${dayMonth(d)} ${(long ? kDayLong : kDayShort)[d.weekday - 1]}';

/// Minutes after midnight: 510 → "08:30".
String hhmm(int minutes) =>
    '${(minutes ~/ 60).toString().padLeft(2, '0')}:${(minutes % 60).toString().padLeft(2, '0')}';

const _digitWord = ['sıfır', 'bir', 'iki', 'üç', 'dört', 'beş', 'altı', 'yedi', 'sekiz', 'dokuz'];
const _tenWord = ['', 'on', 'yirmi', 'otuz', 'kırk', 'elli'];

String _lastWord(int minutes) {
  final m = minutes % 60;
  final n = m == 0 ? minutes ~/ 60 : m;
  return n % 10 != 0 || n == 0 ? _digitWord[n % 10] : _tenWord[n ~/ 10];
}

bool _backVowel(String word) =>
    'aıou'.contains(word.split('').lastWhere((ch) => 'aıoueiöü'.contains(ch), orElse: () => 'e'));

/// "10:30’a", "16:20’ye": the dative ending as it is read aloud.
String timeDative(int minutes) {
  final w = _lastWord(minutes);
  final y = 'aıoueiöü'.contains(w[w.length - 1]) ? 'y' : '';
  return '${hhmm(minutes)}’$y${_backVowel(w) ? 'a' : 'e'}';
}

/// "08:10’da", "09:40’ta", "10:50’de".
String timeLocative(int minutes) {
  final w = _lastWord(minutes);
  final d = 'fstkçşhp'.contains(w[w.length - 1]) ? 't' : 'd';
  return '${hhmm(minutes)}’$d${_backVowel(w) ? 'a' : 'e'}';
}

const _counts = ['sıfır', 'bir', 'iki', 'üç', 'dört', 'beş', 'altı', 'yedi', 'sekiz', 'dokuz', 'on'];

/// 2 → "iki"; above ten in digits.
String countWord(int n) => n >= 0 && n <= 10 ? _counts[n] : '$n';

/// "18–22 Ocak", "31 Mayıs – 4 Haziran", "12 Ocak".
String longRange(String start, String? end) {
  final a = parseYmd(start), b = parseYmd(end ?? start);
  if (a == b) return dayMonth(a);
  return a.month == b.month ? '${a.day}–${dayMonth(b)}' : '${dayMonth(a)} – ${dayMonth(b)}';
}
