import 'dart:convert';
import 'dart:io';

class EmptyCaptureException extends FileSystemException {
  const EmptyCaptureException()
      : super('The camera returned an empty recording.');
}

class PendingTake {
  PendingTake(this.source, this.destination);
  final File source;
  final File destination;
  File get receipt => File('${destination.path}.pending');
}

class TakeStore {
  TakeStore(this.directory);
  final Directory directory;

  PendingTake prepare(File source) {
    final extension = source.path.split('.').last.toLowerCase();
    final suffix =
        {'mov', 'mp4', 'm4v', 'webm'}.contains(extension) ? extension : 'mp4';
    final name = 'take_${DateTime.now().microsecondsSinceEpoch}.$suffix';
    return PendingTake(source, File('${directory.path}/$name'));
  }

  Future<List<PendingTake>> recover() async {
    final pending = <PendingTake>[];
    await for (final file in directory.list()) {
      if (file is! File ||
          !RegExp(r'take_\d+\.(mp4|mov|m4v|webm)\.pending$')
              .hasMatch(file.path)) {
        continue;
      }
      final destination =
          File(file.path.substring(0, file.path.length - '.pending'.length));
      if (await destination.exists()) {
        await _removeIfPossible(file);
        continue;
      }
      try {
        final path = jsonDecode(await file.readAsString());
        if (path is String && path.isNotEmpty) {
          pending.add(PendingTake(File(path), destination));
        }
      } on FormatException {
        // A damaged receipt must not hide other takes in the library.
        continue;
      } on FileSystemException {
        continue;
      }
    }
    return pending;
  }

  Future<void> save(PendingTake take) async {
    final source = take.source;
    final destination = take.destination;
    if (await destination.exists()) {
      throw FileSystemException(
          'A take already exists at this location.', destination.path);
    }
    final size = await source.length();
    if (size == 0) {
      // A finalized camera file with zero bytes has no frames to recover.
      await _removeIfPossible(take.receipt);
      throw const EmptyCaptureException();
    }
    // Keep a restart-safe reference before attempting either storage operation.
    if (!await take.receipt.exists()) {
      final temp = File('${take.receipt.path}.tmp');
      await temp.writeAsString(jsonEncode(source.path), flush: true);
      await temp.rename(take.receipt.path);
    }
    try {
      // Cache and documents normally share a volume on phones.
      await source.rename(destination.path);
    } on FileSystemException {
      final partial = File('${destination.path}.partial');
      try {
        final sink = await partial.open(mode: FileMode.write);
        try {
          await for (final chunk in source.openRead()) {
            await sink.writeFrom(chunk);
          }
          await sink.flush();
        } finally {
          await sink.close();
        }
        if (await partial.length() != size) {
          throw const FileSystemException('Video copy was incomplete.');
        }
        await partial.rename(destination.path);
      } catch (_) {
        await _removeIfPossible(partial);
        rethrow;
      }
      await _removeIfPossible(source);
    }
    await _removeIfPossible(take.receipt);
  }

  /// Gives up on an unfinished save and removes what is left of it.
  Future<void> discard(PendingTake take) async {
    await _removeIfPossible(take.receipt);
    await _removeIfPossible(File('${take.destination.path}.partial'));
    await _removeIfPossible(take.source);
  }

  static Future<void> _removeIfPossible(File file) async {
    try {
      await file.delete();
    } on FileSystemException {/* A later save can reuse the staging file. */}
  }
}
