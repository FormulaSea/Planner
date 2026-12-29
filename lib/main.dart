import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:webview_flutter/webview_flutter.dart';

import 'eokul/sync.dart';

import 'screens/school.dart';
import 'screens/settings.dart';
import 'screens/today.dart';
import 'screens/week.dart';
import 'screens/work.dart';
import 'state.dart';
import 'theme.dart';
import 'ui/common.dart';
import 'updater.dart';

void main() {
  runZonedGuarded(() {
    WidgetsFlutterBinding.ensureInitialized();
    // Show what went wrong instead of a grey box.
    ErrorWidget.builder = (d) => _ErrorText('${d.exceptionAsString()}\n\n${d.stack ?? ''}');
    final state = AppState();
    state.init();
    runApp(MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: state),
        ChangeNotifierProvider.value(value: state.school),
        ChangeNotifierProvider(create: (_) => SchoolSync(state.school)),
        ChangeNotifierProvider(create: (_) => Updater(repo: () => state.settings.repo, beforeInstall: state.flush)),
      ],
      child: const PlannerApp(),
    ));
  }, (e, st) {
    debugPrint('PLANNER_UNCAUGHT: $e\n$st');
  });
}

class _ErrorText extends StatelessWidget {
  final String text;
  const _ErrorText(this.text);

  @override
  Widget build(BuildContext context) => Directionality(
        textDirection: TextDirection.ltr,
        child: Container(
          color: const Color(0xFF111110),
          padding: const EdgeInsets.all(16),
          child: SingleChildScrollView(
            child: Text(
              'Planner hata verdi. Bu ekranın görüntüsünü at:\n\n$text',
              style: const TextStyle(color: Color(0xFFF28A7E), fontSize: 12, fontFamily: 'JetBrainsMono'),
            ),
          ),
        ),
      );
}

class PlannerApp extends StatelessWidget {
  const PlannerApp({super.key});

  @override
  Widget build(BuildContext context) {
    final theme = context.select<AppState, String>((s) => s.settings.theme);
    final accent = context.select<AppState, String>((s) => s.settings.accent);
    final pc = PC.byName(theme, accent: accent);
    return MaterialApp(
      title: 'Planner',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(pc),
      home: const Shell(),
    );
  }
}

class Shell extends StatefulWidget {
  const Shell({super.key});
  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState st) {
    final s = context.read<AppState>();
    final up = context.read<Updater>();
    if (st == AppLifecycleState.paused) s.flush().whenComplete(up.onBackground);
    if (st == AppLifecycleState.resumed) {
      s.onResume();
      up.maybeCheck();
      context.read<SchoolSync>().maybeAuto();
    }
  }

  bool _autoChecked = false;

  @override
  Widget build(BuildContext context) {
    final s = context.watch<AppState>();
    final c = PC.of(context);
    SystemChrome.setSystemUIOverlayStyle(SystemUiOverlayStyle(
      statusBarColor: Colors.transparent,
      statusBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
      systemNavigationBarColor: c.bg,
      systemNavigationBarIconBrightness: c.dark ? Brightness.light : Brightness.dark,
    ));
    if (!s.ready) return Scaffold(backgroundColor: c.bg);
    if (s.initError != null) return Scaffold(backgroundColor: c.bg, body: SafeArea(child: _ErrorText(s.initError!)));

    if (!_autoChecked) {
      _autoChecked = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        context.read<SchoolSync>().maybeAuto();
        context.read<Updater>().maybeCheck();
      });
    }
    final web = context.select<SchoolSync, WebViewController?>((x) => x.web);

    const pages = [TodayScreen(), WeekScreen(), SchoolScreen(), WorkScreen(), SettingsScreen()];
    return Scaffold(
      body: Stack(
        children: [
          SafeArea(bottom: false, child: IndexedStack(index: _tab, children: pages)),
          // The automatic e-Okul refresh runs in this out-of-sight browser.
          if (web != null)
            Positioned(
              left: 0,
              top: 0,
              width: 2,
              height: 2,
              child: IgnorePointer(child: Opacity(opacity: 0.01, child: WebViewWidget(controller: web))),
            ),
        ],
      ),
      bottomNavigationBar: _TabBar(index: _tab, onTap: (i) => setState(() => _tab = i)),
    );
  }
}

class _TabBar extends StatelessWidget {
  final int index;
  final ValueChanged<int> onTap;
  const _TabBar({required this.index, required this.onTap});

  static const _items = [
    ('home', 'Bugün'),
    ('week', 'Hafta'),
    ('school', 'Okul'),
    ('work', 'Ödevler'),
    ('set', 'Ayarlar'),
  ];

  @override
  Widget build(BuildContext context) {
    final c = PC.of(context);
    return Container(
      decoration: BoxDecoration(color: c.bg, border: Border(top: BorderSide(color: c.line))),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 62,
          child: Row(
            children: [
              for (var i = 0; i < _items.length; i++)
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 5),
                    child: Material(
                      color: i == index ? c.surface2 : Colors.transparent,
                      borderRadius: BorderRadius.circular(12),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(12),
                        onTap: () {
                          HapticFeedback.selectionClick();
                          onTap(i);
                        },
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SIcon(_items[i].$1, size: 20, color: i == index ? c.accent : c.sl),
                            const SizedBox(height: 4),
                            Text(
                              _items[i].$2,
                              style: T.body(context,
                                  size: 12, height: 1.15, color: i == index ? c.ink : c.sl,
                                  weight: i == index ? FontWeight.w600 : FontWeight.w500),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
