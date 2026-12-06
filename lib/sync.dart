import 'dart:convert';

import 'package:http/http.dart' as http;

class SyncException implements Exception {
  final String message;
  SyncException(this.message);
  @override
  String toString() => message;
}

/// Reads and writes files in the GitHub repo through the contents API.
class GitHubFiles {
  final String repo; // owner/name
  final String branch;
  final String? token;
  GitHubFiles({required this.repo, required this.branch, this.token});

  Map<String, String> get _headers => {
        'Accept': 'application/vnd.github+json',
        'X-GitHub-Api-Version': '2022-11-28',
        if (token != null && token!.isNotEmpty) 'Authorization': 'Bearer $token',
      };

  Uri _url(String path, [Map<String, String>? query]) =>
      Uri.https('api.github.com', '/repos/$repo/contents/$path', query);

  /// Returns (text, sha), or null if the file does not exist.
  Future<(String, String)?> read(String path) async {
    final r = await http.get(_url(path, {'ref': branch}), headers: _headers).timeout(const Duration(seconds: 20));
    if (r.statusCode == 404) return null;
    if (r.statusCode != 200) throw SyncException(_explain(r));
    final j = jsonDecode(r.body) as Map<String, dynamic>;
    final raw = (j['content'] as String? ?? '').replaceAll('\n', '');
    return (utf8.decode(base64.decode(raw)), j['sha'] as String? ?? '');
  }

  Future<void> write(String path, String text, String message) async {
    if (token == null || token!.isEmpty) throw SyncException('GitHub token yok');
    String? sha;
    try {
      sha = (await read(path))?.$2;
    } on SyncException {
      sha = null;
    }
    Future<http.Response> put(String? s) => http
        .put(
          _url(path),
          headers: {..._headers, 'Content-Type': 'application/json'},
          body: jsonEncode({
            'message': message,
            'content': base64.encode(utf8.encode(text)),
            'branch': branch,
            if (s != null) 'sha': s,
          }),
        )
        .timeout(const Duration(seconds: 25));
    var r = await put(sha);
    if (r.statusCode == 409 || r.statusCode == 422) {
      // Someone else wrote the file in between: take the new sha and try once more.
      sha = (await read(path))?.$2;
      r = await put(sha);
    }
    if (r.statusCode != 200 && r.statusCode != 201) throw SyncException(_explain(r));
  }

  String _explain(http.Response r) {
    switch (r.statusCode) {
      case 401:
        return 'Token geçersiz (401)';
      case 403:
        return 'Erişim yok ya da istek sınırı doldu (403)';
      case 404:
        return 'Repo ya da dosya bulunamadı (404)';
      default:
        return 'GitHub hatası (${r.statusCode})';
    }
  }
}
