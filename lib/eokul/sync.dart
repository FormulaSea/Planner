import 'dart:async';
import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'school_store.dart';
import 'scripts.dart';
import 'sync_plan.dart';

enum SyncPhase { idle, running, needsLogin, needsStudent, error }

class StudentChoice {
  final String name;
  final String no;
  const StudentChoice(this.name, this.no);
}

/// Refreshes e-Okul data by itself, the way the official VBS app does: open
/// e-Devlet's student page in a hidden WebView (the e-Devlet session is in the
/// WebView cookies), press "Bağlan", then visit the VBS pages and save them.
/// Never types a password or a code: if e-Devlet asks for a login, it stops.
class SchoolSync extends ChangeNotifier {
  SchoolSync(this.store);
  final SchoolStore store;

  SyncPhase phase = SyncPhase.idle;
  String step = '';
  int done = 0;
  int total = 0;
  int freshRows = 0;
  List<StudentChoice> students = const [];
  String? error;

  /// Non-null while a refresh runs; the app shell mounts it out of sight.
  WebViewController? web;

  Completer<String>? _page;
  final Map<String, Completer<Map<String, dynamic>>> _waits = {};

  bool get running => phase == SyncPhase.running;

  void maybeAuto() {
    if (!running && store.autoDue) run();
  }

  void _set(String s, {int? d, int? t}) {
    step = s;
    if (d != null) done = d;
    if (t != null) total = t;
    notifyListeners();
  }

  void _onMessage(JavaScriptMessage m) {
    Map<String, dynamic> j;
    try {
      j = jsonDecode(m.message) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    final type = '${j['type']}';
    if (type == 'page') {
      final p = store.capture(j);
      if (p != null) freshRows += p.fresh.length;
    }
    final w = _waits.remove(type);
    if (w != null && !w.isCompleted) w.complete(j);
  }

  Future<Map<String, dynamic>> _js(String script, String type, {Duration timeout = const Duration(seconds: 8)}) {
    final c = Completer<Map<String, dynamic>>();
    _waits[type] = c;
    web!.runJavaScript(script).catchError((Object e) {
      if (!c.isCompleted) c.completeError(e);
    });
    return c.future.timeout(timeout);
  }

  /// Waits for the next finished page load and returns its URL.
  Future<String> _nextPage({Duration timeout = const Duration(seconds: 25)}) {
    _page = Completer<String>();
    return _page!.future.timeout(timeout);
  }

  Future<Uri> _load(Uri u) async {
    final next = _nextPage();
    await web!.loadRequest(u);
    await next;
    return _settle();
  }

  /// Lets redirects finish, then returns where the page ended up.
  Future<Uri> _settle() async {
    await Future<void>.delayed(const Duration(milliseconds: 700));
    return Uri.tryParse(await web!.currentUrl() ?? '') ?? Uri();
  }

  /// Runs a refresh. [studentNo] answers the "which student?" question.
  Future<void> run({String? studentNo}) async {
    if (running) return;
    if (studentNo != null) store.setStudent(studentNo);
    phase = SyncPhase.running;
    error = null;
    freshRows = 0;
    done = 0;
    total = 0;
    _set('e-Devlet açılıyor');

    final c = WebViewController();
    await c.setJavaScriptMode(JavaScriptMode.unrestricted);
    await c.addJavaScriptChannel('Planner', onMessageReceived: _onMessage);
    await c.setNavigationDelegate(NavigationDelegate(
      onPageFinished: (url) {
        final p = _page;
        if (p != null && !p.isCompleted) p.complete(url);
      },
      onNavigationRequest: (r) {
        final u = Uri.tryParse(r.url);
        if (u == null) return NavigationDecision.prevent;
        if (u.scheme == 'about' || u.scheme == 'data' || u.scheme == 'javascript') return NavigationDecision.navigate;
        return (u.scheme == 'https' && isAllowedHost(u.host)) ? NavigationDecision.navigate : NavigationDecision.prevent;
      },
    ));
    web = c;
    notifyListeners();

    var outcome = SyncPhase.idle;
    try {
      // 1. e-Devlet student page
      await _load(Uri.parse(SchoolStore.edevletUrl));
      final probe = await _js(probeScript, 'probe');
      students = [
        for (final s in (probe['students'] as List? ?? const []))
          StudentChoice('${(s as Map)['name'] ?? ''}', '${s['no'] ?? ''}')
      ].where((s) => s.no.isNotEmpty).toList();
      if (students.isEmpty) {
        if (probe['login'] == true) {
          outcome = SyncPhase.needsLogin;
          store.syncResult(needLogin: true);
          return;
        }
        throw const _SyncError('e-Devlet öğrenci sayfasında öğrenci bulunamadı');
      }

      // 2. pick the student
      final saved = store.studentNo;
      StudentChoice? pick;
      for (final s in students) {
        if (s.no == saved) pick = s;
      }
      if (pick == null && students.length == 1) pick = students.single;
      if (pick == null) {
        outcome = SyncPhase.needsStudent;
        return;
      }
      if (store.studentNo != pick.no) store.setStudent(pick.no);

      // 3. "Veli Bilgilendirme Sistemine Bağlan"
      _set('e-Okul\'a bağlanılıyor');
      final next = _nextPage();
      final clicked = await _js(clickStudentScript(pick.no), 'clicked');
      if (clicked['ok'] != true) throw const _SyncError('Bağlan düğmesi bulunamadı');
      await next;
      var here = await _settle();
      for (var i = 0; i < 4 && !isMebHost(here.host); i++) {
        await _nextPage(timeout: const Duration(seconds: 15));
        here = await _settle();
      }
      if (!isMebHost(here.host)) throw const _SyncError('e-Okul açılmadı');

      // 4. menu + pages
      final menu = await _js(menuScript, 'menu').catchError((_) => <String, dynamic>{});
      final links = [
        for (final l in (menu['links'] as List? ?? const []))
          {'text': '${(l as Map)['text'] ?? ''}', 'href': '${l['href'] ?? ''}'}
      ];
      store.setMenu([
        for (final l in links) {'text': l['text']!, 'path': Uri.tryParse(l['href']!)?.path ?? ''}
      ]);
      final targets = planTargets(here, links);
      final report = <Map<String, String>>[];
      _set('Sayfalar okunuyor', d: 0, t: targets.length + 2);
      report.add({'label': 'Giriş sayfası', 'path': here.path, 'result': await _capture()});
      done = 1;
      for (final t in targets) {
        _set(t.label, d: done);
        String result;
        try {
          final u = await _load(t.url);
          result = isMebHost(u.host) ? await _capture() : 'yönlendirildi: ${u.host}';
        } on TimeoutException {
          result = 'zaman aşımı';
        }
        report.add({'label': t.label, 'path': t.url.path, 'result': result});
        done++;
      }

      // Absence menus that work by postback have no link: click the menu text.
      if (store.absence == null) {
        _set('Devamsızlık aranıyor', d: done);
        String result;
        try {
          await _load(here);
          final next = _nextPage(timeout: const Duration(seconds: 12));
          final r = await _js(clickTextScript(r'devams[ıi]z'), 'clickedText');
          if (r['ok'] == true) {
            try {
              await next;
            } on TimeoutException {
              // A partial postback swaps content without a page load.
            }
            await Future<void>.delayed(const Duration(milliseconds: 900));
            result = '"${r['text']}" tıklandı → ${await _capture()}';
          } else {
            next.ignore();
            result = 'menüde bulunamadı';
          }
        } on TimeoutException {
          result = 'zaman aşımı';
        }
        report.add({'label': 'Devamsızlık (menü tıklama)', 'path': '', 'result': result});
      }
      done = total;
      store.setReport(report);
      store.syncResult(ok: true);
      await flushCookies();
    } on _SyncError catch (e) {
      outcome = SyncPhase.error;
      error = e.message;
      store.syncResult(error: e.message);
    } on TimeoutException {
      outcome = SyncPhase.error;
      error = 'Sayfa yanıt vermedi';
      store.syncResult(error: error);
    } catch (e) {
      outcome = SyncPhase.error;
      error = 'Beklenmedik hata';
      debugPrint('SYNC: $e');
      store.syncResult(error: error);
    } finally {
      for (final w in _waits.values) {
        if (!w.isCompleted) w.completeError(TimeoutException('stopped'));
      }
      _waits.clear();
      web = null;
      phase = outcome;
      step = '';
      notifyListeners();
    }
  }

  /// Reads the page; returns a short note for the refresh report.
  Future<String> _capture() async {
    try {
      final m = await _js(captureScript, 'page', timeout: const Duration(seconds: 6));
      final n = (m['tables'] as List? ?? const []).length;
      final hasText = '${m['text'] ?? ''}'.toLowerCase().contains('devams');
      return '$n tablo${hasText ? ', devamsızlık yazısı var' : ''}';
    } on TimeoutException {
      return 'okunamadı';
    }
  }

  void dismiss() {
    if (running) return;
    phase = SyncPhase.idle;
    error = null;
    notifyListeners();
  }
}

class _SyncError implements Exception {
  final String message;
  const _SyncError(this.message);
}

const _cookies = MethodChannel('planner/cookies');

/// Writes the WebView cookies (the e-Devlet session) to disk now, so a login
/// survives the app being closed or updated right after it.
Future<void> flushCookies() async {
  try {
    await _cookies.invokeMethod<void>('flush');
  } catch (_) {}
}
