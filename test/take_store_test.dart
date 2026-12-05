import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:cueo/take_store.dart';

class _CrossVolumeClip extends Fake implements File {
  _CrossVolumeClip(this.file, {this.truncated = false});
  final File file;
  final bool truncated;
  @override
  String get path => file.path;
  @override
  Future<int> length() => file.length();
  @override
  Future<File> rename(String newPath) async =>
      throw const FileSystemException('Cross-volume move');
  @override
  Stream<List<int>> openRead([int? start, int? end]) =>
      file.openRead(start, truncated ? 1 : end);
  @override
  Future<FileSystemEntity> delete({bool recursive = false}) =>
      file.delete(recursive: recursive);
}

void main() {
  late Directory dir;
  late File source;
  late TakeStore store;
  setUp(() async {
    dir = await Directory.systemTemp.createTemp('studio_save_test');
    source = await File('${dir.path}/original.mp4').writeAsBytes([1, 2, 3, 4]);
    store = TakeStore(await Directory('${dir.path}/library').create());
  });
  tearDown(() => dir.delete(recursive: true));
  test('commits a complete take and clears its recovery entry', () async {
    final take = store.prepare(source);
    await store.save(take);
    expect(await take.destination.readAsBytes(), [1, 2, 3, 4]);
    expect(await store.recover(), isEmpty);
  });
  test('cross-volume save flushes the complete file before publishing',
      () async {
    final take = store.prepare(_CrossVolumeClip(source));
    await store.save(take);
    expect(await take.destination.readAsBytes(), [1, 2, 3, 4]);
    expect(await take.receipt.exists(), isFalse);
  });
  test('incomplete copy stays out of library and retries after restart',
      () async {
    final take = store.prepare(_CrossVolumeClip(source, truncated: true));
    await expectLater(store.save(take), throwsA(isA<FileSystemException>()));
    expect(await take.destination.exists(), isFalse);
    expect(await source.readAsBytes(), [1, 2, 3, 4]);
    final reopened = TakeStore(store.directory);
    final retry = (await reopened.recover()).single;
    await reopened.save(retry);
    expect(await retry.destination.readAsBytes(), [1, 2, 3, 4]);
  });
  test('rejects an empty camera output', () async {
    await source.writeAsBytes([]);
    final take = store.prepare(source);
    await expectLater(store.save(take), throwsA(isA<EmptyCaptureException>()));
    expect(await take.destination.exists(), isFalse);
    expect(await store.recover(), isEmpty);
  });
}
