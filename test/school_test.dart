import 'package:flutter_test/flutter_test.dart';
import 'package:planner/eokul/school_data.dart';

Map<String, dynamic> msg(String heading, List<Map<String, dynamic>> tables, {String path = '/OGR/X.aspx'}) => {
      'type': 'page',
      'url': 'https://e-okul.meb.gov.tr$path?x=1',
      'title': 'e-Okul',
      'heading': heading,
      'tables': tables,
      'isLogin': false,
    };

Map<String, dynamic> table(List<List<String>> rows, [String caption = '']) => {'caption': caption, 'rows': rows};

void main() {
  test('Turkish folding', () {
    expect(norm('Özürsüz  Devamsızlık'), 'ozursuz devamsizlik');
    expect(norm('DERSİN ADI'), 'dersin adi');
  });

  test('login pages and empty pages are not kept', () {
    expect(pageFromMessage({...msg('Giriş', []), 'isLogin': true}), isNull);
    expect(pageFromMessage(msg('Boş', [table([['a', 'b']])])), isNull);
  });

  test('grades with written, oral and average columns', () {
    final p = pageFromMessage(msg('Not Bilgileri', [
      table([
        ['Dersin Adı', '1. Yazılı', '2. Yazılı', '1. Sözlü', 'Puanı'],
        ['MATEMATİK', '85', '90,5', '100', '91,83'],
        ['FİZİK', '72', 'G', '', '72'],
        ['TOPLAM', '', '', '', ''],
      ])
    ]))!;
    final g = readGrades([p]);
    expect(g.length, 2);
    expect(g[0].subject, 'MATEMATİK');
    expect(g[0].items.map((e) => e.value).toList(), [85, 90.5, 100]);
    expect(g[0].average, closeTo(91.83, 0.001));
    expect(g[1].average, 72);
  });

  test('grades without an average column are averaged', () {
    final p = pageFromMessage(msg('Notlar', [
      table([
        ['Ders', 'Sınav 1', 'Sınav 2'],
        ['Kimya', '80', '90'],
      ])
    ]))!;
    expect(readGrades([p]).single.average, 85);
  });

  test('absence: totals table', () {
    final p = pageFromMessage(msg('Devamsızlık Bilgileri', [
      table([
        ['Dönem', 'Özürlü', 'Özürsüz', 'Toplam'],
        ['1. Dönem', '2', '1,5', '3,5'],
        ['Toplam', '3', '2', '5'],
      ])
    ]))!;
    final a = readAbsence([p])!;
    expect(a.excused, 3);
    expect(a.unexcused, 2);
    expect(a.total, 5);
  });

  test('absence: label/value rows', () {
    final p = pageFromMessage(msg('Devamsızlık', [
      table([
        ['Özürlü Devamsızlık', '4 gün'],
        ['Özürsüz Devamsızlık', '0,5'],
      ])
    ]))!;
    final a = readAbsence([p])!;
    expect(a.excused, 4);
    expect(a.unexcused, 0.5);
  });

  test('absence: one row per day', () {
    final p = pageFromMessage(msg('Devamsızlık Listesi', [
      table([
        ['Tarih', 'Türü', 'Gün'],
        ['01.10.2026', 'Özürsüz', '1'],
        ['15.10.2026', 'Özürlü', '0,5'],
        ['16.10.2026', 'Özürlü', '1'],
      ])
    ]))!;
    final a = readAbsence([p])!;
    expect(a.unexcused, 1);
    expect(a.excused, 1.5);
  });

  test('timetable by weekday columns', () {
    final p = pageFromMessage(msg('Haftalık Ders Programı', [
      table([
        ['Saat', 'Pazartesi', 'Salı', 'Çarşamba', 'Perşembe', 'Cuma'],
        ['1', 'Matematik\nA. Yılmaz', 'Fizik', '', 'Kimya', 'TOK'],
        ['2', 'Matematik', 'Fizik', 'İngilizce', '-', 'TOK'],
      ])
    ]))!;
    final tt = readTimetable([p]);
    expect(tt[1]!.map((l) => l.name).toList(), ['Matematik', 'Matematik']);
    expect(tt[3]!.single.name, 'İngilizce');
    expect(tt[4]!.single.period, '1');
    expect(weekdayOf('Cumartesi'), 6);
    expect(weekdayOf('Cuma'), 5);
  });

  test('exam dates', () {
    final p = pageFromMessage(msg('Sınav Tarihleri', [
      table([
        ['Ders', 'Sınav', 'Tarih', 'Saat'],
        ['Matematik', '1. Yazılı', '14.12.2026', '10:00'],
        ['Fizik', '1. Yazılı', '16/12/2026', '09:00'],
      ])
    ]))!;
    final e = readExams([p]);
    expect(e.length, 2);
    expect(e[0].date, '2026-12-14');
    expect(e[0].title, 'Matematik · 1. Yazılı');
    expect(e[1].date, '2026-12-16');
  });

  test('absence day lists are not exams', () {
    final p = pageFromMessage(msg('Devamsızlık', [
      table([
        ['Tarih', 'Türü'],
        ['01.10.2026', 'Özürsüz'],
      ])
    ]))!;
    expect(readExams([p]), isEmpty);
  });

  test('new rows are marked against the previous capture', () {
    final m1 = msg('Notlar', [
      table([
        ['Ders', 'Yazılı'],
        ['Kimya', '80'],
      ])
    ]);
    final first = pageFromMessage(m1)!;
    final m2 = msg('Notlar', [
      table([
        ['Ders', 'Yazılı'],
        ['Kimya', '80'],
        ['Fizik', '95'],
      ])
    ]);
    final second = pageFromMessage(m2, previous: first)!;
    expect(second.key, first.key);
    expect(second.fresh, {rowSig(['Fizik', '95'])});
    expect(readGrades([second]).firstWhere((g) => g.subject == 'Fizik').fresh, isTrue);
  });

  test('export takes out TC, school number and name', () {
    final p = pageFromMessage(msg('Öğrenci Bilgileri', [
      table([
        ['Adı Soyadı', 'Kerem Örnek'],
        ['TC Kimlik No', '12345678901'],
        ['Okul No', '1234'],
      ])
    ]))!;
    final out = redactedExport([p], schoolNo: '1234');
    final rows = (out.single['tables'] as List).single['rows'] as List;
    expect(rows[0][1], '[AD]');
    expect(rows[1][1], '[TC]');
    expect(rows[2][1], '[NO]');
  });

  List<List<String>> vbs(List<String> first, {String ortak = ''}) => [
        ['Sıra', 'Snv\nPuanı', 'Perf', 'Uyg', 'Prj'],
        ['1', ...first],
        ['2', '', '', '', ''],
        ['3', '', '', '', ''],
        ['Ortak\nSınav', ortak, '', '', ''],
      ];

  test('e-Okul VBS grade tables, one per subject', () {
    final p = pageFromMessage(msg('e-Okul Internet Uygulamalarına Hoş Geldiniz', [
      table(vbs(['100', 'G', '', '']), 'MATEMATİK'),
      table(vbs(['', '100', '100', ''])),
      table(vbs(['90', '', '', '']), 'FİZİK'),
      table(vbs(['', '', '', '']), 'KİMYA'),
      table(vbs(['80', '', '', ''], ortak: '70'), 'BİYOLOJİ'),
    ], path: '/IlkOgretim/VELI/IOV02002.aspx'))!;
    expect(p.title, 'Not bilgileri');
    final g = readGrades([p]);
    expect(g.map((e) => e.subject).toList(), ['MATEMATİK', 'Ders 2', 'FİZİK', 'KİMYA', 'BİYOLOJİ']);
    expect(g[0].items.map((e) => '${e.label}=${e.value}').toList(), ['S1=100.0']);
    expect(g[1].items.map((e) => e.label).toList(), ['P1', 'U1']);
    expect(g[2].average, 90);
    expect(g[3].average, isNull);
    expect(g[4].items.map((e) => e.label).toList(), ['S1', 'Ortak']);
    expect(g[4].average, 75);
  });

  test('past year averages', () {
    final p = pageFromMessage(msg('e-Okul Internet Uygulamalarına Hoş Geldiniz', [
      table([
        ['Sınıf', 'Öğretim Yılı', '1. Dönem Notu', '2. Dönem Notu', 'Yıl Sonu Ortalaması', 'Ağırlıklı Yıl Sonu Ortalaması'],
        ['9. Sınıf', '2024-2025', '', '', '', '96,0786'],
        ['10. Sınıf', '2025-2026', '', '', '', '96,4394'],
      ])
    ], path: '/IlkOgretim/VELI/IOV02008.aspx'))!;
    expect(p.title, 'Yıl sonu ortalamaları');
    final y = readYearAverages([p]);
    expect(y.length, 2);
    expect(y[1].grade, '10. Sınıf');
    expect(y[1].year, '2025-2026');
    expect(y[1].value, closeTo(96.4394, 1e-9));
    expect(readGrades([p]), isEmpty);
  });

  test('pages outside meb.gov.tr are not kept', () {
    final m = msg('e-Devlet Kapısı', [
      table([
        ['Adı Soyadı', 'Okul No', 'İşlem'],
        ['A B', '1234', 'Bağlan'],
      ])
    ]);
    m['url'] = 'https://www.turkiye.gov.tr/ogrenci-bilgi-sistemi';
    expect(pageFromMessage(m), isNull);
  });

  test('export takes out a whole name column', () {
    final p = pageFromMessage(msg('Öğrenciler', [
      table([
        ['Adı Soyadı', 'Okul No', 'İşlem'],
        ['AYŞE YILMAZ', '1487', 'Bağlan'],
        ['ALİ YILMAZ', '433', 'Bağlan'],
      ])
    ]))!;
    final rows = ((redactedExport([p], schoolNo: '433').single['tables'] as List).single['rows'] as List);
    expect(rows[0], ['Adı Soyadı', 'Okul No', 'İşlem']);
    expect(rows[1][0], '[AD]');
    expect(rows[2], ['[AD]', '[NO]', 'Bağlan']);
  });

  test('subjects match timetable names', () {
    expect(subjectMatches('MATEMATİK', 'Matematik AA HL'), isTrue);
    expect(subjectMatches('FİZİK', 'Fizik HL'), isTrue);
    expect(subjectMatches('TÜRK DİLİ VE EDEBİYATI', 'Türkçe A'), isFalse);
    expect(subjectMatches('KİMYA', 'Fizik'), isFalse);
  });

  test('weighted mean uses weekly hours', () {
    final g = [
      const SubjectGrades('Matematik', [GradeItem('S1', 100)], 100),
      const SubjectGrades('Kimya', [GradeItem('S1', 70)], 70),
      const SubjectGrades('Beden', [], null),
    ];
    final tt = timetableFromJson({
      'days': {
        '1': ['Matematik', 'Matematik', 'Kimya'],
        '2': ['Matematik', '-', 'Beden'],
      }
    });
    expect(weeklyHours('Matematik', tt), 3);
    final m = weightedMean(g, (x) => weeklyHours(x.subject, tt));
    expect(m.weighted, isTrue);
    expect(m.hours, 4);
    expect(m.value, closeTo((100 * 3 + 70 * 1) / 4, 1e-9));
    final plain = weightedMean(g, (_) => 0);
    expect(plain.weighted, isFalse);
    expect(plain.value, 85);
  });

  test('absence from page text when there is no table', () {
    final p = pageFromMessage({
      ...msg('Devamsızlık', []),
      'text': 'Öğrenci Devamsızlık Bilgileri\nÖzürsüz Devamsızlık : 2 Gün\nÖzürlü Devamsızlık : 1,5 Gün',
    })!;
    final a = readAbsence([p])!;
    expect(a.unexcused, 2);
    expect(a.excused, 1.5);
  });
}
