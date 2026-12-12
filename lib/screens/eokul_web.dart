import 'dart:async';
import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import '../eokul/school_store.dart';
import '../eokul/scripts.dart';
import '../theme.dart';
import '../ui/common.dart';

/// e-Okul inside the app. The user logs in; every page with tables that they
/// open is read and saved on the phone.
class EOkulWebScreen extends StatefulWidget {
  const EOkulWebScreen({super.key});

  @override
  State<EOkulWebScreen> createState() => _EOkulWebScreenState();
}

class _EOkulWebScreenState extends State<EOkulWebScreen> {
  late final WebViewController _web;
  late final SchoolStore _store;
  final _saved = <String>[];
  bool _loading = true;
  int _progress = 0;
  String? _toast;
  Timer? _toastTimer;
  bool _hint = true;

  /// e-Devlet's student list is showing: the login is done.
  bool _loggedIn = false;

  @override
  void initState() {
    super.initState();
    _store = context.read<SchoolStore>();
    _web = WebViewController()
      ..setJavaScriptMode(JavaScriptMode.unrestricted)
      ..setBackgroundColor(Colors.white)
      ..addJavaScriptChannel('Planner', onMessageReceived: _onMessage)
      ..setNavigationDelegate(NavigationDelegate(
        onProgress: (p) {
          if (mounted) setState(() => _progress = p);
        },
        onPageStarted: (_) {
          if (mounted) setState(() => _loading = true);
        },
        onPageFinished: (_) => _afterLoad(),
        onNavigationRequest: (r) {
          final u = Uri.tryParse(r.url);
          if (u == null) return NavigationDecision.prevent;
          if (u.scheme == 'about' || u.scheme == 'data' || u.scheme == 'javascript') {
            return NavigationDecision.navigate;
          }
          if (u.scheme == 'https' && isAllowedHost(u.host)) return NavigationDecision.navigate;
          _show('Bu adres açılmıyor: ${u.host}');
          return NavigationDecision.prevent;
        },
      ))
      ..loadRequest(Uri.parse(_store.startUrl));
  }

  @override
  void dispose() {
    _toastTimer?.cancel();
    super.dispose();
  }

  Future<void> _afterLoad() async {
    if (!mounted) return;
    setState(() => _loading = false);
    final url = Uri.tryParse(await _web.currentUrl() ?? '');
    if (url == null) return;
    if (url.host.endsWith('turkiye.gov.tr') && url.path.contains('ogrenci-bilgi-sistemi')) {
      try {
        await _web.runJavaScript(probeScript);
      } catch (_) {}
      return;
    }
    if (!isMebHost(url.host)) return;
    try {
      if (_store.hasLogin) {
        await _web.runJavaScript(autofillScript(_store.tc ?? '', _store.schoolNo ?? ''));
      }
      await _web.runJavaScript(captureScript);
    } catch (_) {}
  }

  Future<void> _captureNow() async {
    HapticFeedback.selectionClick();
    try {
      await _web.runJavaScript('window.__plannerCapture ? window.__plannerCapture() : 0;');
      await _web.runJavaScript(captureScript);
    } catch (_) {
      _show('Sayfa okunamadı');
    }
  }

  void _onMessage(JavaScriptMessage m) {
    Map<String, dynamic> j;
    try {
      j = jsonDecode(m.message) as Map<String, dynamic>;
    } catch (_) {
      return;
    }
    switch (j['type']) {
      case 'page':
        final page = _store.capture(j);
        if (page != null) {
          if (!_saved.contains(page.title)) _saved.add(page.title);
          final fresh = page.fresh.isNotEmpty ? ' · ${page.fresh.length} yeni satır' : '';
          _show('Kaydedildi: ${page.title}$fresh');
          setState(() {});
        }
      case 'probe':
        final has = (j['students'] as List? ?? const []).isNotEmpty;
        if (has != _loggedIn) setState(() => _loggedIn = has);
      case 'autofill':
        final n = (j['filled'] as num?)?.toInt() ?? 0;
        if (n > 0) _show('Bilgiler dolduruldu, güvenlik kodunu yaz');
      case 'error':
        debugPrint('EOKUL_JS: ${j['message']}');
    }
  }

  void _show(String text) {
    if (!mounted) return;
    _toastTimer?.cancel();
    setState(() => _toast = text);
    _toastTimer = Timer(const Duration(milliseconds: 2600), () {
      if (mounted) setState(() => _toast = null);
    });
  }

  Future<void> _back() async {
    if (await _web.canGoBack()) {
      await _web.goBack();
    } else if (mounted) {
      Navigator.of(context).pop();
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _back();
      },
      child: Scaffold(
        backgroundColor: c.bg,
        body: SafeArea(
          child: Column(
            children: [
              // Top bar
              Container(
                height: 56,
                padding: const EdgeInsets.symmetric(horizontal: 4),
                decoration: BoxDecoration(border: Border(bottom: BorderSide(color: c.line))),
                child: Row(
                  children: [
                    IconButton(
                      icon: Icon(Icons.close_rounded, color: c.ink),
                      tooltip: 'Kapat',
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                    Expanded(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('e-Okul', style: T.display(context, size: 18)),
                          Text(
                            _saved.isEmpty ? 'Açtığın tablolu sayfalar kaydedilir' : '${_saved.length} sayfa kaydedildi',
                            style: T.body(context, size: 12, color: _saved.isEmpty ? c.muted : c.ok),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      icon: Icon(Icons.arrow_back_rounded, color: c.sl),
                      tooltip: 'Geri',
                      onPressed: _back,
                    ),
                    IconButton(
                      icon: Icon(Icons.refresh_rounded, color: c.sl),
                      tooltip: 'Yenile',
                      onPressed: () => _web.reload(),
                    ),
                  ],
                ),
              ),
              if (_loading)
                LinearProgressIndicator(value: _progress == 0 ? null : _progress / 100, minHeight: 2)
              else
                const SizedBox(height: 2),
              if (_hint)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.fromLTRB(16, 10, 8, 10),
                  color: c.surface2,
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          _store.method == 'edevlet'
                              ? 'e-Devlet\'e bir kez giriş yap. Öğrenci listesi görününce "Verileri çek"e bas; gerisini Planner kendisi yapar ve oturum açık kalır.'
                              : (_store.hasLogin
                                  ? 'Giriş yap (yalnız güvenlik kodu), sonra Not, Devamsızlık, Ders programı sayfalarını birer kez aç.'
                                  : 'Giriş yap, sonra Not, Devamsızlık, Ders programı sayfalarını birer kez aç.'),
                          style: T.body(context, size: 12.5, color: c.ink2),
                        ),
                      ),
                      IconButton(
                        icon: Icon(Icons.close_rounded, size: 18, color: c.muted),
                        onPressed: () => setState(() => _hint = false),
                      ),
                    ],
                  ),
                ),
              Expanded(
                child: Stack(
                  children: [
                    WebViewWidget(controller: _web),
                    if (_toast != null)
                      Positioned(
                        left: 16,
                        right: 16,
                        bottom: 16,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                          decoration: BoxDecoration(color: c.ink, borderRadius: BorderRadius.circular(10)),
                          child: Text(_toast!, style: T.body(context, size: 13, color: c.bg)),
                        ),
                      ),
                  ],
                ),
              ),
              if (_loggedIn)
                Container(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  color: c.okSoft,
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_rounded, color: c.ok),
                      const SizedBox(width: 10),
                      Expanded(child: Text('Giriş tamam', style: T.body(context, weight: FontWeight.w600))),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: c.ink,
                          foregroundColor: c.bg,
                          minimumSize: const Size(0, 38),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                        ),
                        onPressed: () => Navigator.of(context).pop(true),
                        child: const Text('Verileri çek', style: TextStyle(fontWeight: FontWeight.w600)),
                      ),
                    ],
                  ),
                )
              else
              Container(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
                decoration: BoxDecoration(color: c.bg, border: Border(top: BorderSide(color: c.line))),
                child: Row(
                  children: [
                    Expanded(
                      child: GhostButton(
                        label: 'Bu sayfayı kaydet',
                        icon: Icons.download_rounded,
                        soft: false,
                        onTap: _captureNow,
                      ),
                    ),
                    const SizedBox(width: 10),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: c.ink,
                        foregroundColor: c.bg,
                        minimumSize: const Size(0, 38),
                        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                      ),
                      onPressed: () => Navigator.of(context).pop(),
                      child: const Text('Bitti', style: TextStyle(fontWeight: FontWeight.w600)),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
