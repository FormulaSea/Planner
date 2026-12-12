import 'package:flutter_test/flutter_test.dart';
import 'package:planner/eokul/sync_plan.dart';

void main() {
  test('known pages first, then matching menu links, no duplicates or risky links', () {
    final landing = Uri.parse('https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV01001.aspx?x=1');
    final t = planTargets(landing, [
      {'text': 'Devamsızlık Bilgileri', 'href': 'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02005.aspx'},
      {'text': 'Haftalık Ders Programı', 'href': 'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02010.aspx'},
      {'text': 'Not Bilgileri', 'href': 'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02002.aspx'},
      {'text': 'Şifre Değiştir', 'href': 'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV09001.aspx'},
      {'text': 'Güvenli Çıkış', 'href': 'https://e-okul.meb.gov.tr/logout.aspx'},
      {'text': 'Notlar', 'href': 'https://example.com/x.aspx'},
      {'text': 'Ana Sayfa', 'href': 'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV01001.aspx'},
    ]);
    expect(t.map((e) => e.url.toString()).toList(), [
      'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02002.aspx',
      'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02008.aspx',
      'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02005.aspx',
      'https://e-okul.meb.gov.tr/IlkOgretim/VELI/IOV02010.aspx',
    ]);
    expect(t[2].label, 'Devamsızlık Bilgileri');
  });
}
