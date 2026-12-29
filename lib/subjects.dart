import 'package:flutter/material.dart';

import 'eokul/school_data.dart' show norm;

/// Subjects as the app draws them: a line icon, a tone and a light-particle drawing.

const _keys = <String, List<String>>{
  'fizik': ['fizik', 'physics', 'ee'],
  'kimya': ['kimya', 'chemistry'],
  'mat': ['mat', 'math', 'tyt', 'geometri', 'ayt'],
  'tarih': ['tarih', 'history', 'inkilap'],
  'felsefe': ['felsefe', 'philosophy', 'tok', 'mantik'],
  'gp': ['gp', 'global', 'kuresel', 'politics', 'politika', 'cografya'],
  'tr': ['turk', 'turkish', 'edebiyat'],
  'en': ['ingilizce', 'english'],
};

const subjectNames = <String, String>{
  'fizik': 'Fizik',
  'kimya': 'Kimya',
  'mat': 'Matematik',
  'tarih': 'Tarih',
  'felsefe': 'Felsefe',
  'gp': 'Global Politics',
  'tr': 'Türkçe',
  'en': 'İngilizce',
};

/// The icon key of a subject name or a title; 'diger' when nothing fits.
/// Words are compared from their start, so "Matematik AA" and "mat" are the same subject.
String subjectKey(String text) {
  final words = norm(text).split(RegExp(r'[^a-z0-9]+'));
  for (final w in words) {
    if (w.isEmpty) continue;
    for (final e in _keys.entries) {
      for (final k in e.value) {
        if (k.length <= 3 ? w == k || (k == 'mat' && w.startsWith('matem')) : w.startsWith(k)) return e.key;
      }
    }
  }
  return 'diger';
}

const _light = <String, int>{
  'fizik': 0xFF3B63E0,
  'kimya': 0xFF0B8A68,
  'mat': 0xFF2A7FD4,
  'tarih': 0xFF9A5B1E,
  'felsefe': 0xFF0E7490,
  'gp': 0xFF2A62C9,
  'tr': 0xFFC2335F,
  'en': 0xFF7B4AE2,
  'diger': 0xFF6A665E,
};
const _dark = <String, int>{
  'fizik': 0xFF8FA6F5,
  'kimya': 0xFF5CC9A9,
  'mat': 0xFF7FB6F0,
  'tarih': 0xFFD9A46A,
  'felsefe': 0xFF5FB9CF,
  'gp': 0xFF8AAEF2,
  'tr': 0xFFF08FAE,
  'en': 0xFFB79BF5,
  'diger': 0xFFAC98B1,
};

Color subjectTone(String key, {required bool dark}) => Color((dark ? _dark : _light)[key] ?? (dark ? 0xFFAC98B1 : 0xFF6A665E));

const _subjectArt = {
  'fizik': 'physics',
  'kimya': 'chemistry',
  'mat': 'maths',
  'tarih': 'history',
  'felsefe': 'philosophy',
  'gp': 'politics',
  'tr': 'turkish',
  'en': 'english',
};

const _physics = {'a': 5, 'b': 5, 'c': 5, 'd': 4, 'e': 5};
const _chem = {'r1': 4, 'r2': 3, 'r3': 4, 's1': 5, 's2': 4, 's3': 2};

const _mathWords = <(String, String)>[
  ('hopital', 'c5'),
  ('limit', 'c5'),
  ('diferansiyel', 'c8'),
  ('degisim oran', 'c6'),
  ('integral', 'c4'),
  ('turev', 'c1'),
  ('vektor', 'g5'),
  ('duzlem', 'g7'),
  ('trigonometri', 'g3'),
  ('geometri', 'g1'),
  ('karmasik', 'n6'),
  ('dizi', 'n1'),
  ('seri', 'n1'),
  ('uslu', 'n2'),
  ('logaritma', 'f4'),
  ('binom', 'n3'),
  ('permutasyon', 'n4'),
  ('parabol', 'f3'),
  ('polinom', 'f6'),
  ('fonksiyon', 'f2'),
  ('normal dagilim', 's5'),
  ('olasilik', 's4'),
  ('istatistik', 's1'),
];

/// The drawing of a task's topic: "Fizik D.4" → physics-d4, "Kimya R3" → chemistry-r31,
/// a lab → the apparatus. Falls back to the subject's own drawing.
String artFor(String subject, [String title = '']) {
  var key = subjectKey(subject);
  if (key == 'diger') key = subjectKey(title);
  final t = norm(title);
  if (key == 'fizik') {
    final m = RegExp(r'\b([a-e])\.?\s?(\d)\b').firstMatch(t);
    if (m != null && int.parse(m.group(2)!) >= 1 && int.parse(m.group(2)!) <= _physics[m.group(1)]!) {
      return 'physics-${m.group(1)}${m.group(2)}';
    }
  }
  if (key == 'kimya') {
    final m = RegExp(r'\b([rs]\d)(?:\.(\d))?\b').firstMatch(t);
    final max = m == null ? null : _chem[m.group(1)];
    if (max != null) {
      final sub = int.tryParse(m!.group(2) ?? '') ?? 1;
      return 'chemistry-${m.group(1)}${sub < 1 || sub > max ? 1 : sub}';
    }
    if (RegExp(r'\b(lab|deney|titra\w*)\b').hasMatch(t)) return 'chemistry-t1';
  }
  if (key == 'mat') {
    for (final (word, art) in _mathWords) {
      if (RegExp('\\b$word').hasMatch(t)) return 'maths-$art';
    }
  }
  return _subjectArt[key] ?? 'default';
}

String subjectArt(String key) => _subjectArt[key] ?? 'default';

String artAsset(String art) => 'assets/lights/$art.webp';

/// Topic drawings are portrait with the picture in the upper half; subject drawings are landscape.
bool artIsPortrait(String art) => art.contains('-');
