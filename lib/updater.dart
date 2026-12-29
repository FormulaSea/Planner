import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:http/http.dart' as http;
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'dates.dart';
import 'theme.dart';
import 'ui/common.dart';

/// A published version.
class Release {
  final String version;
  final int build;
  final String url;
  final int size;
  final String sha256; // empty when GitHub did not give one
  const Release({required this.version, required this.build, required this.url, required this.size, this.sha256 = ''});

  /// Reads GitHub's "latest release" answer. Null when it holds no Planner.apk.
  static Release? parse(String body) {
    try {
      final j = jsonDecode(body) as Map;
      final v = RegExp(r'^v?(\d+)\.(\d+)\.(\d+)$').firstMatch('${j['tag_name']}');
      if (v == null) return null;
      for (final a in j['assets'] as List) {
        if (a is! Map || a['name'] != 'Planner.apk') continue;
        final url = '${a['browser_download_url']}';
        if (Uri.parse(url).scheme != 'https') return null;
        final digest = '${a['digest'] ?? ''}';
        return Release(
          version: '${v[1]}.${v[2]}.${v[3]}',
          build: int.parse(v[1]!) * 10000 + int.parse(v[2]!) * 100 + int.parse(v[3]!), // as in release.yml
          url: url,
          size: (a['size'] as num?)?.toInt() ?? 0,
          sha256: digest.startsWith('sha256:') ? digest.substring(7).toLowerCase() : '',
        );
      }
    } catch (_) {}
    return null;
  }
}

enum UpdatePhase { idle, checking, downloading, ready, installing }

/// Looks for a newer Planner on GitHub Releases, downloads it and installs it.
/// Android asks once, for the first update; after that Planner updates itself while
/// it is in the background.
class Updater extends ChangeNotifier {
  static const _ch = MethodChannel('planner/update');
  static const _every = Duration(hours: 6);
  static const _kAuto = 'updateAuto', _kChecked = 'updateChecked';

  /// The repo from the settings, and what must be saved before the app is replaced.
  final String Function() repo;
  final Future<void> Function() beforeInstall;
  final http.Client Function() client;
  Updater({required this.repo, required this.beforeInstall, http.Client Function()? client})
      : client = client ?? http.Client.new {
    _ch.setMethodCallHandler((call) async {
      if (call.method == 'status') _onStatus('${call.arguments}');
    });
  }

  String version = '';
  int build = 0;
  bool auto = true;
  bool _silent = false; // Android lets Planner replace itself without asking
  String _dir = '';
  UpdatePhase phase = UpdatePhase.idle;
  double progress = 0;
  Release? release;
  String? error;
  DateTime? checkedAt;
  String? _file;
  bool _loaded = false;

  bool get available => release != null && release!.build > build;
  bool get _busy => phase != UpdatePhase.idle && phase != UpdatePhase.ready;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final p = await SharedPreferences.getInstance();
      auto = p.getBool(_kAuto) ?? true;
      checkedAt = DateTime.tryParse(p.getString(_kChecked) ?? '');
      final i = await _ch.invokeMapMethod<String, dynamic>('info');
      version = '${i!['version']}';
      build = i['build'] as int;
      _silent = i['silent'] == true;
      _dir = '${i['dir']}';
      _loaded = true;
      notifyListeners();
    } catch (_) {
      // Not on Android (tests): the updater stays off.
    }
  }

  Future<void> setAuto(bool v) async {
    auto = v;
    notifyListeners();
    (await SharedPreferences.getInstance()).setBool(_kAuto, v);
    if (v) await maybeCheck();
  }

  /// On start and on return to the app; asks GitHub at most every six hours.
  Future<void> maybeCheck() async {
    await load();
    if (!_loaded || !auto || _busy) return;
    if (phase == UpdatePhase.ready) return;
    final last = checkedAt;
    if (last != null && !available && clock().difference(last).abs() < _every) return;
    await check();
  }

  /// Checks now and downloads what it finds.
  Future<void> check({bool byHand = false}) async {
    await load();
    if (!_loaded || _busy) return;
    error = null;
    _set(UpdatePhase.checking);
    final c = client();
    try {
      final r = await c.get(
        Uri.https('api.github.com', '/repos/${repo()}/releases/latest'),
        headers: const {'Accept': 'application/vnd.github+json'},
      ).timeout(const Duration(seconds: 20));
      if (r.statusCode != 200) throw 'GitHub yanıtı ${r.statusCode}';
      final found = Release.parse(utf8.decode(r.bodyBytes));
      if (found == null) throw 'Sürüm okunamadı';
      release = found;
      checkedAt = clock();
      (await SharedPreferences.getInstance()).setString(_kChecked, checkedAt!.toIso8601String());
      if (!available) {
        _clean();
        _set(UpdatePhase.idle);
        return;
      }
      await _download(c, found);
      _set(UpdatePhase.ready);
    } catch (e) {
      // Quiet when it was automatic: no connection is not news.
      error = byHand ? (e is String ? e : 'Bağlanılamadı') : null;
      _set(UpdatePhase.idle);
    } finally {
      c.close();
    }
  }

  Future<void> _download(http.Client c, Release r) async {
    final out = File('$_dir/Planner-${r.version}.apk');
    if (out.existsSync() && out.lengthSync() == r.size) {
      _file = out.path;
      return;
    }
    _clean();
    progress = 0;
    _set(UpdatePhase.downloading);
    out.parent.createSync(recursive: true);
    final part = File('${out.path}.part');
    final sink = part.openWrite();
    var got = 0, shown = 0;
    try {
      final res = await c.send(http.Request('GET', Uri.parse(r.url))).timeout(const Duration(seconds: 30));
      if (res.statusCode != 200) throw 'İndirme yanıtı ${res.statusCode}';
      await for (final chunk in res.stream.timeout(const Duration(seconds: 60))) {
        sink.add(chunk);
        got += chunk.length;
        if (r.size > 0 && got * 100 ~/ r.size != shown) {
          shown = got * 100 ~/ r.size;
          progress = got / r.size;
          notifyListeners();
        }
      }
    } finally {
      await sink.close();
    }
    if (r.size > 0 && got != r.size) {
      part.deleteSync();
      throw 'İndirme yarım kaldı';
    }
    part.renameSync(out.path);
    _file = out.path;
  }

  void _clean() {
    _file = null;
    try {
      final d = Directory(_dir);
      if (d.existsSync()) d.deleteSync(recursive: true);
    } catch (_) {}
  }

  /// When the app goes to the background: replaces it there if Android lets it.
  Future<void> onBackground() async {
    if (auto && _silent && phase == UpdatePhase.ready) await install(byHand: false);
  }

  Future<void> install({bool byHand = true}) async {
    final f = _file;
    if (f == null || phase != UpdatePhase.ready) return;
    _set(UpdatePhase.installing);
    try {
      await beforeInstall();
      await _ch.invokeMethod<void>('install', {'path': f, 'sha256': release!.sha256, 'byHand': byHand});
    } on PlatformException catch (e) {
      if (e.code == 'broken') _clean();
      error = e.message;
      _set(_file == null ? UpdatePhase.idle : UpdatePhase.ready);
    }
  }

  void _onStatus(String s) {
    // Android closes the app when the new version is in, so success never comes back here.
    // 'asked': its own question is on the screen; the button stays usable behind it.
    error = s == 'asked' || s == 'cancelled' ? null : 'Yüklenemedi: $s';
    _set(_file == null ? UpdatePhase.idle : UpdatePhase.ready);
  }

  void _set(UpdatePhase p) {
    phase = p;
    notifyListeners();
  }
}

/// "Yeni sürüm hazır", on Bugün. Shown only when there is something to do.
class UpdateCard extends StatelessWidget {
  const UpdateCard({super.key});

  @override
  Widget build(BuildContext context) {
    final u = context.watch<Updater>();
    final c = PC.of(context);
    if (!u.available || (u.phase != UpdatePhase.ready && u.phase != UpdatePhase.installing)) {
      return const SizedBox.shrink();
    }
    return Paper(
      padding: const EdgeInsets.fromLTRB(16, 10, 12, 10),
      child: Row(
        children: [
          SIcon('download', size: 20, color: c.accent),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Planner ${u.release!.version} hazır', style: T.body(context, weight: FontWeight.w600)),
                Text(u.error ?? 'İndirildi, yükleme birkaç saniye sürer',
                    style: T.body(context, size: 12, color: u.error == null ? c.muted : c.bad)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          PrimaryButton(u.phase == UpdatePhase.installing ? 'Yükleniyor' : 'Yükle',
              onTap: u.phase == UpdatePhase.installing ? null : u.install),
        ],
      ),
    );
  }
}
