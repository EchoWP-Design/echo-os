// Einstellungen: Echo-OS-Pi (Adresse + Zugangscode) und optional ein eigener
// Claude-API-Schlüssel. Beides bleibt verschlüsselt auf diesem Gerät.
import 'package:flutter/material.dart';

import '../apps.dart';
import '../chat.dart';
import '../settings.dart';
import '../updater.dart';
import '../version.dart';
import '../widgets/neon.dart';

class SettingsScreen extends StatefulWidget {
  const SettingsScreen({super.key, required this.settings, this.onSave, this.apps = const AppsApi(), this.updater});

  final EchoSettings settings;

  /// Android-Seite (Browser öffnen für den APK-Download).
  final AppsApi apps;

  /// Zum Testen austauschbar; Standard fragt GitHub.
  final Updater? updater;

  /// Zum Testen austauschbar; Standard speichert dauerhaft.
  final Future<void> Function(EchoSettings settings)? onSave;

  @override
  State<SettingsScreen> createState() => _SettingsScreenState();
}

class _SettingsScreenState extends State<SettingsScreen> {
  late final _host = TextEditingController(text: widget.settings.piHost);
  late final _token = TextEditingController(text: widget.settings.piToken);
  late final _key = TextEditingController(text: widget.settings.claudeKey);
  String _status = '';
  late String _mode = widget.settings.viewMode;
  String _updStatus = '';
  AppRelease? _release;

  @override
  void dispose() {
    _host.dispose();
    _token.dispose();
    _key.dispose();
    super.dispose();
  }

  void _apply() {
    widget.settings
      ..piHost = _host.text.trim()
      ..piToken = _token.text.trim()
      ..claudeKey = _key.text.trim()
      ..viewMode = _mode;
  }

  Future<void> _save() async {
    _apply();
    final onSave = widget.onSave;
    if (onSave != null) {
      await onSave(widget.settings);
    } else {
      await widget.settings.save();
    }
    if (mounted) setState(() => _status = 'Gespeichert.');
  }

  Future<void> _test() async {
    _apply();
    setState(() => _status = 'Teste Verbindung …');
    String result;
    if (!widget.settings.hasPi) {
      result = 'Pi: Adresse und Zugangscode fehlen.';
    } else {
      final ok = await PiBackend(widget.settings.piHost, widget.settings.piToken).reachable();
      result = ok
          ? 'Pi erreichbar – ECHO antwortet über deinen Echo-OS-Pi.'
          : 'Pi nicht erreichbar oder Code falsch (${piBase(widget.settings.piHost)}).';
    }
    if (mounted) setState(() => _status = result);
  }

  Future<void> _checkUpdate() async {
    setState(() {
      _updStatus = 'Suche nach Updates …';
      _release = null;
    });
    String result;
    AppRelease? rel;
    try {
      final r = await (widget.updater ?? Updater()).latest();
      if (r != null && Updater.isNewer(r)) {
        rel = r;
        result = 'Neue Version ${r.label} ist da. Deine Einstellungen bleiben beim Aktualisieren erhalten.';
      } else {
        result = 'Du hast die neueste Version.';
      }
    } on UpdateException catch (e) {
      result = e.message;
    }
    if (mounted) {
      setState(() {
        _updStatus = result;
        _release = rel;
      });
    }
  }

  Future<void> _download() async {
    final r = _release;
    if (r == null) return;
    final ok = await widget.apps.openUrl(r.apkUrl);
    if (!mounted) return;
    setState(() => _updStatus = ok
        ? 'Download gestartet. Öffne danach die geladene Datei und bestätige „Aktualisieren“.'
        : 'Kein Browser gefunden. Auf dem Fire TV die App „Downloader“ öffnen und diese Adresse eingeben:\n${r.apkUrl}');
  }

  Widget _field(String label, TextEditingController c, {String? hint, bool secret = false, Key? key}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        key: key,
        controller: c,
        obscureText: secret,
        autocorrect: false,
        enableSuggestions: !secret,
        decoration: InputDecoration(labelText: label, hintText: hint),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(backgroundColor: neonBg, title: const Text('Einstellungen')),
      body: ListView(padding: const EdgeInsets.all(24), children: [
        const Text('ECHO auf deinem Echo-OS-Pi',
            style: TextStyle(color: neonCyan, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text(
          'Adresse und Zugangscode zeigt der Pi beim Start unten rechts auf dem Fernseher '
          '(oder im Agenten über „Code auf dem Fernseher anzeigen“).',
          style: TextStyle(color: neonDim),
        ),
        const SizedBox(height: 14),
        _field('Pi-Adresse', _host, hint: 'z. B. 192.168.178.193', key: const ValueKey('pi-host')),
        _field('Zugangscode', _token, secret: true, key: const ValueKey('pi-token')),
        const SizedBox(height: 10),
        const Text('Ohne Pi: direkt mit Claude',
            style: TextStyle(color: neonCyan, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text(
          'Optional. Eigener API-Schlüssel aus der Claude Console; wird nur genutzt, wenn der Pi '
          'nicht erreichbar ist, und kostet pro Nachricht.',
          style: TextStyle(color: neonDim),
        ),
        const SizedBox(height: 14),
        _field('Claude-API-Schlüssel', _key, hint: 'sk-ant-…', secret: true, key: const ValueKey('claude-key')),
        const Text('Code und Schlüssel werden verschlüsselt nur auf diesem Gerät gespeichert.',
            style: TextStyle(color: neonDim, fontSize: 13)),
        const SizedBox(height: 20),
        Wrap(spacing: 12, runSpacing: 12, children: [
          FilledButton(key: const ValueKey('save'), onPressed: _save, child: const Text('Speichern')),
          OutlinedButton(onPressed: _test, child: const Text('Verbindung testen')),
        ]),
        const SizedBox(height: 16),
        Text(_status, key: const ValueKey('status'), style: const TextStyle(color: neonText)),
        const SizedBox(height: 24),
        const Text('Ansicht', style: TextStyle(color: neonCyan, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Fernseher: Kachel-Startseite. Handy: Fernbedienung für den Pi. Wird beim Speichern übernommen.',
            style: TextStyle(color: neonDim)),
        const SizedBox(height: 10),
        Wrap(spacing: 10, runSpacing: 10, children: [
          for (final m in const [('auto', 'Automatisch'), ('tv', 'Fernseher'), ('phone', 'Handy')])
            ChoiceChip(
              key: ValueKey('mode-${m.$1}'),
              label: Text(m.$2),
              selected: _mode == m.$1,
              onSelected: (_) => setState(() => _mode = m.$1),
            ),
        ]),
        const SizedBox(height: 24),
        const Text('Update', style: TextStyle(color: neonCyan, fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 6),
        const Text('Die App prüft beim Start höchstens einmal am Tag, ob es eine neue Version gibt.',
            style: TextStyle(color: neonDim)),
        const SizedBox(height: 10),
        Wrap(spacing: 12, runSpacing: 12, children: [
          OutlinedButton(
              key: const ValueKey('update-check'), onPressed: _checkUpdate, child: const Text('Nach Updates suchen')),
          if (_release != null)
            FilledButton(key: const ValueKey('update-load'), onPressed: _download, child: const Text('Herunterladen')),
        ]),
        if (_updStatus.isNotEmpty) ...[
          const SizedBox(height: 10),
          Text(_updStatus, key: const ValueKey('update-status'), style: const TextStyle(color: neonText)),
        ],
        const SizedBox(height: 28),
        Text('Echo-App $appVersion (Build $appBuild)',
            key: const ValueKey('version'), style: const TextStyle(color: neonDim, fontSize: 13)),
      ]),
    );
  }
}
