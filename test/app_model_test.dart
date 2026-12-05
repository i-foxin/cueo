import 'dart:convert';
import 'dart:io';
import 'package:cueo/app_model.dart';
import 'package:cueo/models.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late Directory storage;
  const channel = MethodChannel('plugins.flutter.io/path_provider');
  File stored(String name) => File('${storage.path}/prompt_studio/$name');

  setUp(() async {
    storage = await Directory.systemTemp.createTemp('cueo_model_test');
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, (_) async => storage.path);
  });
  tearDown(() async {
    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(channel, null);
    await storage.delete(recursive: true);
  });

  test('first launch gets a welcome script, and edits survive a restart',
      () async {
    final model = AppModel();
    await model.load();
    expect(model.scripts.single.title, welcomeTitle);
    final pitch = await model.addScript('Pitch', 'Hello there');
    final twin = await model.addScript('Pitch', 'Same title, other script');
    expect(twin.title, 'Pitch 2');
    await model.saveScript(pitch.copyWith(text: 'Hello again', pinned: true));
    model.select(pitch.id);
    model.update(model.settings
        .copyWith(scrollMode: ScrollMode.auto, wpm: 150, fontSize: 30));
    await model.flush();
    await model.rehearsed(pitch.id, 42, 133);

    final reopened = AppModel();
    await reopened.load();
    expect(reopened.scripts, hasLength(3));
    expect(reopened.scripts.first.title, 'Pitch', reason: 'pinned first');
    expect(reopened.current.text, 'Hello again');
    expect(reopened.current.rehearsals, 1);
    expect(reopened.current.paceWpm, 133);
    expect(reopened.settings.scrollMode, ScrollMode.auto);
    expect(reopened.settings.wpm, 150);
    expect(reopened.settings.fontSize, 30);
    expect(await stored('scripts.json.tmp').exists(), isFalse);

    await reopened.deleteScript(pitch.id);
    expect(reopened.scripts.map((s) => s.title), isNot(contains('Pitch')));
    expect(reopened.current.id, isNot(pitch.id));
  });

  test('reads scripts saved by the first version', () async {
    await stored('scripts.json').create(recursive: true);
    await stored('scripts.json').writeAsString(jsonEncode([
      {'title': 'Old one', 'text': 'Kept words'}
    ]));
    final model = AppModel();
    await model.load();
    expect(model.scripts.single.title, 'Old one');
    expect(model.scripts.single.id, isNotEmpty);
    expect(model.current.text, 'Kept words');
  });

  test('a damaged library is set aside, not overwritten', () async {
    await stored('scripts.json').create(recursive: true);
    await stored('scripts.json').writeAsString('[{"title": "Half wri');
    final model = AppModel();
    await model.load();
    expect(model.takeProblem(), isNotNull);
    expect(model.scripts, isEmpty);
    final kept = await stored('scripts.json')
        .parent
        .list()
        .where((f) => f.path.contains('scripts.json.damaged-'))
        .toList();
    expect(await (kept.single as File).readAsString(), contains('Half wri'));
  });

  test('takes keep their details and can be renamed and deleted', () async {
    final model = AppModel();
    await model.load();
    final file = stored('take_1765000000000000.mp4');
    await file.writeAsBytes(List.filled(2048, 7));
    await model.addTake(file, script: 'Pitch', seconds: 75);
    var take = model.takes.single;
    expect(take.title, 'Pitch');
    expect(take.seconds, 75);
    expect(take.bytes, 2048);
    expect(take.created, DateTime.fromMicrosecondsSinceEpoch(1765000000000000));
    await model.renameTake(take, 'Best one');
    await model.favoriteTake(model.takes.single, true);

    final reopened = AppModel();
    await reopened.load();
    take = reopened.takes.single;
    expect(take.title, 'Best one');
    expect(take.favorite, isTrue);
    expect(await reopened.deleteTake(take), isTrue);
    expect(reopened.takes, isEmpty);
    expect(await file.exists(), isFalse);
  });
}
