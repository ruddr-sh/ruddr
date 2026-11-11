import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/transcripts/chat_tail.dart';

import '../../chats/support/chat_world.dart';

/// A tail of [world]'s chat [chatId] of its own, whose reads of the
/// transcript at [path] that find new lines wait for [release], each once
/// [held] tells one waits: another reader of the same lines reads them
/// first. Returns it once it watches [path]; close it when done.
Future<ChatTail> followHeld(
  ChatWorld world,
  int chatId,
  String path, {
  required void Function() held,
  required Future<void> Function() release,
}) async {
  final watching = Completer<void>();
  final outside = Zone.current;
  final tail = await IOOverrides.runZoned(
    () => world.transcripts.follow(chatId),
    createFile: (name) {
      final file = outside.run(() => File(name));
      if (name != path) return file;
      return _HeldFile(file, watching, () async {
        held();
        await release();
      });
    },
  );
  await watching.future;
  return tail!;
}

/// [file], whose handles' reads that find bytes wait for [beforeRead].
final class _HeldFile implements File {
  _HeldFile(this.file, this.watching, this.beforeRead);

  final File file;
  final Completer<void> watching;
  final Future<void> Function() beforeRead;

  @override
  String get path => file.path;

  @override
  Future<bool> exists() => file.exists();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async =>
      _HeldHandle(await file.open(mode: mode), beforeRead);

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) {
    if (!watching.isCompleted) watching.complete();
    return file.watch(events: events, recursive: recursive);
  }

  @override
  DateTime lastModifiedSync() => file.lastModifiedSync();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

final class _HeldHandle implements RandomAccessFile {
  _HeldHandle(this.handle, this.beforeRead);

  final RandomAccessFile handle;
  final Future<void> Function() beforeRead;

  @override
  Future<int> length() => handle.length();

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await handle.setPosition(position);
    return this;
  }

  @override
  Future<Uint8List> read(int count) async {
    final bytes = await handle.read(count);
    if (bytes.isNotEmpty) await beforeRead();
    return bytes;
  }

  @override
  Future<void> close() => handle.close();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
