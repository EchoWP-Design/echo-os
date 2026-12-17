// Update-Hinweis wie bei EchoWP-Mail und EchoWP-ToDo: neueste Echo-App aus den
// GitHub-Releases von Echo-OS lesen und die APK über den Browser laden lassen.
// Die App installiert bewusst nichts selbst (keine Berechtigung „Andere Apps installieren“).
//
// Die Echo-App hängt an den Echo-OS-Releases (Tags v1.4 …), deren Nummer nicht die
// App-Version ist. Jeder Release mit App trägt deshalb zusätzlich EchoApp.json
// ({"version": "1.2.0", "build": 57}, siehe .github/workflows/app.yml).
import 'dart:async';
import 'dart:convert';

import 'package:http/http.dart' as http;

import 'version.dart';

/// Build der laufenden App (0 bei lokalen Test- und Entwicklungs-Builds).
int get currentBuild => int.tryParse(appBuild) ?? 0;

class AppRelease {
  const AppRelease({required this.version, required this.build, required this.apkUrl, required this.pageUrl});

  final String version;
  final int build;
  final String apkUrl;
  final String pageUrl;

  String get label => '$version (Build $build)';
}

class UpdateException implements Exception {
  UpdateException(this.message);
  final String message;
  @override
  String toString() => message;
}

class Updater {
  Updater({http.Client? client}) : _client = client ?? http.Client();

  static const repo = 'EchoWP-Design/echo-os';
  static const apkName = 'EchoApp.apk';
  static const infoName = 'EchoApp.json';
  static const _api = 'https://api.github.com/repos/$repo/releases?per_page=10';

  final http.Client _client;

  /// Neuer als die laufende App? Lokale Builds (Build 0) bekommen keinen Hinweis.
  static bool isNewer(AppRelease r, {int? build}) {
    final b = build ?? currentBuild;
    return b > 0 && r.build > b;
  }

  Future<http.Response> _get(String url) async {
    try {
      return await _client.get(Uri.parse(url), headers: {
        'Accept': 'application/vnd.github+json',
        'User-Agent': 'Echo-App/$appVersion',
      }).timeout(const Duration(seconds: 20));
    } on TimeoutException {
      throw UpdateException('GitHub antwortet nicht. Später erneut versuchen.');
    } catch (_) {
      throw UpdateException('Keine Verbindung zu GitHub. Update-Prüfung nicht möglich.');
    }
  }

  /// Neueste veröffentlichte Echo-App, oder null, wenn kein Release eine trägt.
  Future<AppRelease?> latest() async {
    final r = await _get(_api);
    if (r.statusCode == 403 || r.statusCode == 429) {
      throw UpdateException('GitHub lässt gerade keine Abfrage zu. Später erneut versuchen.');
    }
    if (r.statusCode != 200) throw UpdateException('Update-Prüfung fehlgeschlagen (HTTP ${r.statusCode}).');
    final list = jsonDecode(utf8.decode(r.bodyBytes)) as List;
    for (final j in list) {
      if (j is! Map || j['draft'] == true || j['prerelease'] == true) continue;
      final assets = <String, String>{
        for (final a in (j['assets'] as List? ?? const []))
          if (a is Map && a['name'] is String && a['browser_download_url'] is String)
            a['name'] as String: a['browser_download_url'] as String,
      };
      final apk = assets[apkName], info = assets[infoName];
      if (apk == null || info == null) continue;
      // Releases kommen neueste zuerst: der erste mit App ist der aktuelle
      final ir = await _get(info);
      if (ir.statusCode != 200) throw UpdateException('Update-Prüfung fehlgeschlagen (HTTP ${ir.statusCode}).');
      final m = jsonDecode(utf8.decode(ir.bodyBytes)) as Map;
      return AppRelease(
        version: '${m['version']}',
        build: (m['build'] as num).toInt(),
        apkUrl: apk,
        pageUrl: j['html_url'] as String? ?? 'https://github.com/$repo/releases',
      );
    }
    return null;
  }
}
