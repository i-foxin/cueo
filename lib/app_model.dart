import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:path_provider/path_provider.dart';
import 'models.dart';
import 'take_store.dart';

const welcomeTitle = 'Welcome to Cueo';
const welcomeText = '''Welcome to Cueo.

Start reading this out loud. The script follows your voice and lights up each word as you say it.

[pause, then smile]

Words in square brackets are notes for you. Cueo shows them but never waits for you to say them.

Slow down, speed up or stop for a breath. The script waits for you.

Open Adjust to change the text size, switch to a steady scroll, or set up the camera.

When you are ready, open Scripts and add your own words.''';

final _video = RegExp(r'\.(mp4|mov|m4v|webm)$', caseSensitive: false);
final _stamp = RegExp(r'take_(\d+)\.');

/// Scripts, settings and takes, kept in the app's documents folder.
class AppModel extends ChangeNotifier {
  Directory? root;
  bool loaded = false;

  /// A storage problem to show the user, if any.
  String? problem;

  List<Script> _scripts = [];
  Settings settings = const Settings();
  List<Take> takes = [];
  final pending = <String, PendingTake>{};
  Map<String, dynamic> _takeDetails = {};
  final _writes = <String, Future<void>>{};
  Timer? _settingsTimer;
  bool _damaged = false;

  static final _blank = Script(
      id: '',
      title: 'No script',
      text: '',
      created: DateTime(2026),
      updated: DateTime(2026));

  Future<void> load() async {
    try {
      final documents = await getApplicationDocumentsDirectory();
      final dir = await Directory('${documents.path}/prompt_studio')
          .create(recursive: true);
      root = dir;
      final savedSettings = await _read('settings.json');
      if (savedSettings is Map) settings = Settings.fromJson(savedSettings);
      final savedScripts = await _read('scripts.json');
      if (savedScripts is List) {
        _scripts = [
          for (final entry in savedScripts)
            if (entry is Map) Script.fromJson(entry)
        ];
      } else if (savedScripts == null && !_damaged) {
        _scripts = [Script.create(welcomeTitle, welcomeText)];
        await _saveScripts();
      }
      final details = await _read('takes.json');
      if (details is Map) _takeDetails = Map<String, dynamic>.from(details);
      for (final take in await TakeStore(dir).recover()) {
        pending[take.destination.path] = take;
      }
      await refreshTakes();
    } catch (e) {
      problem = 'Cueo could not open its storage: $e';
    }
    loaded = true;
    notifyListeners();
  }

  /// Reads a JSON file. A damaged file is set aside, never overwritten.
  Future<Object?> _read(String name) async {
    final file = File('${root!.path}/$name');
    if (!await file.exists()) return null;
    try {
      return jsonDecode(await file.readAsString());
    } catch (_) {
      try {
        await file.rename(
            '${file.path}.damaged-${DateTime.now().millisecondsSinceEpoch}');
      } on FileSystemException {/* Leave it in place. */}
      _damaged = true;
      problem = 'Some saved data could not be read and was set aside.';
      return null;
    }
  }

  /// Writes through a temporary file so a crash cannot truncate saved data.
  Future<bool> _write(String name, Object? data) {
    final dir = root;
    if (dir == null) return Future.value(false);
    final text = jsonEncode(data);
    final done = Completer<bool>();
    _writes[name] = (_writes[name] ?? Future.value()).then((_) async {
      try {
        final temp = File('${dir.path}/$name.tmp');
        await temp.writeAsString(text, flush: true);
        await temp.rename('${dir.path}/$name');
        done.complete(true);
      } catch (e) {
        problem = 'Could not save your changes: $e';
        done.complete(false);
        notifyListeners();
      }
    });
    return done.future;
  }

  // Scripts

  /// Pinned scripts first, then newest or alphabetical.
  List<Script> get scripts {
    final list = [..._scripts];
    list.sort((a, b) {
      if (a.pinned != b.pinned) return a.pinned ? -1 : 1;
      return settings.sortByTitle
          ? a.title.toLowerCase().compareTo(b.title.toLowerCase())
          : b.updated.compareTo(a.updated);
    });
    return list;
  }

  Script get current {
    for (final script in _scripts) {
      if (script.id == settings.scriptId) return script;
    }
    final list = scripts;
    return list.isEmpty ? _blank : list.first;
  }

  Script? script(String id) {
    for (final script in _scripts) {
      if (script.id == id) return script;
    }
    return null;
  }

  Future<bool> _saveScripts() =>
      _write('scripts.json', [for (final s in _scripts) s.toJson()]);

  void select(String id) {
    if (settings.scriptId == id) return;
    update(settings.copyWith(scriptId: id));
  }

  /// A title that is not already used, such as "Pitch 2".
  String freeTitle(String wanted) {
    final base = wanted.trim().isEmpty ? 'Untitled' : wanted.trim();
    final used = {for (final s in _scripts) s.title.toLowerCase()};
    if (!used.contains(base.toLowerCase())) return base;
    for (var n = 2;; n++) {
      if (!used.contains('$base $n'.toLowerCase())) return '$base $n';
    }
  }

  /// Adds a script or replaces the one with the same id.
  Future<bool> saveScript(Script script, {bool touch = true}) {
    final next = touch ? script.copyWith(updated: DateTime.now()) : script;
    final index = _scripts.indexWhere((s) => s.id == next.id);
    if (index < 0) {
      _scripts.add(next);
    } else {
      _scripts[index] = next;
    }
    notifyListeners();
    return _saveScripts();
  }

  Future<Script> addScript(String title, String text) async {
    final script = Script.create(freeTitle(title), text);
    await saveScript(script, touch: false);
    return script;
  }

  Future<bool> deleteScript(String id) {
    _scripts.removeWhere((s) => s.id == id);
    notifyListeners();
    return _saveScripts();
  }

  Future<void> rehearsed(String id, int seconds, double? pace) async {
    final target = script(id);
    if (target == null) return;
    await saveScript(
        target.copyWith(
            rehearsals: target.rehearsals + 1,
            lastRunSeconds: seconds,
            paceWpm: pace),
        touch: false);
  }

  // Settings

  void update(Settings next) {
    settings = next;
    notifyListeners();
    _settingsTimer?.cancel();
    _settingsTimer = Timer(const Duration(milliseconds: 400), flush);
  }

  /// Writes pending settings now, for example before the app is suspended.
  Future<void> flush() async {
    if (_settingsTimer == null) return;
    _settingsTimer?.cancel();
    _settingsTimer = null;
    await _write('settings.json', settings.toJson());
  }

  // Takes

  Future<void> refreshTakes() async {
    final dir = root;
    if (dir == null) return;
    final found = <Take>[];
    await for (final entry in dir.list()) {
      if (entry is! File || !_video.hasMatch(entry.path)) continue;
      try {
        final stat = await entry.stat();
        found.add(_take(entry, stat.size, stat.modified));
      } on FileSystemException {
        continue;
      }
    }
    found.sort((a, b) => b.created.compareTo(a.created));
    takes = found;
    notifyListeners();
  }

  Take _take(File file, int bytes, DateTime modified) {
    final name = file.uri.pathSegments.last;
    final details = _takeDetails[name];
    final stamp = _stamp.firstMatch(name);
    return Take(
        file: file,
        bytes: bytes,
        created: stamp == null
            ? modified
            : DateTime.fromMicrosecondsSinceEpoch(int.parse(stamp[1]!)),
        name: details is Map ? details['name'] as String? : null,
        script: details is Map ? details['script'] as String? : null,
        seconds: details is Map ? details['seconds'] as int? : null,
        favorite: details is Map && details['favorite'] == true);
  }

  int get takesBytes => takes.fold(0, (sum, take) => sum + take.bytes);

  Future<void> _describe(String fileName, Map<String, Object?> changes) async {
    final details = _takeDetails[fileName];
    _takeDetails[fileName] = {
      if (details is Map) ...details,
      ...changes,
    }..removeWhere((_, value) => value == null || value == false);
    await _write('takes.json', _takeDetails);
    await refreshTakes();
  }

  /// Records what was on screen for a newly saved take.
  Future<void> addTake(File file, {String? script, int? seconds}) => _describe(
      file.uri.pathSegments.last, {'script': script, 'seconds': seconds});

  Future<void> renameTake(Take take, String name) => _describe(
      take.fileName, {'name': name.trim().isEmpty ? null : name.trim()});

  Future<void> favoriteTake(Take take, bool favorite) =>
      _describe(take.fileName, {'favorite': favorite});

  Future<bool> deleteTake(Take take) async {
    try {
      if (await take.file.exists()) await take.file.delete();
    } on FileSystemException catch (e) {
      problem = 'Could not delete the take: ${e.message}';
      notifyListeners();
      return false;
    }
    _takeDetails.remove(take.fileName);
    await _write('takes.json', _takeDetails);
    await refreshTakes();
    return true;
  }

  Future<void> discardPending(PendingTake take) async {
    final dir = root;
    if (dir != null) await TakeStore(dir).discard(take);
    pending.remove(take.destination.path);
    notifyListeners();
  }

  /// Returns and clears the latest storage problem.
  String? takeProblem() {
    final message = problem;
    problem = null;
    return message;
  }

  @override
  void dispose() {
    _settingsTimer?.cancel();
    super.dispose();
  }
}
