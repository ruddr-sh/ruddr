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

/// The reads of the transcript at [path] that what [run] starts makes, as
/// a world started in it makes its rail's tails' (S140): once [hold] is
/// called, each read that finds bytes waits until [release], and [held]
/// tells one waits. A read made outside [run], as a request's, goes on.
final class HeldReads {
  HeldReads(this.path);

  final String path;
  final _held = Completer<void>();
  final _released = Completer<void>();
  var _holding = false;

  /// Done once a read waits.
  Future<void> get held => _held.future;

  /// Holds the reads from now on.
  void hold() => _holding = true;

  /// Lets every read go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Runs [body], each file at [path] that it, or what it starts, makes
  /// read as [hold] says.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (name) {
        final file = outside.run(() => File(name));
        if (name != path) return file;
        return _HeldFile(file, Completer<void>(), _beforeRead);
      },
    );
  }

  Future<void> _beforeRead() async {
    if (!_holding || _released.isCompleted) return;
    if (!_held.isCompleted) _held.complete();
    await _released.future;
  }
}

/// The looks at the transcript at [path] that what [run] starts makes at
/// when it was written and how long it is (S151), as a world started in it
/// makes its rail's tails': once [hold] is called, each read of when it was
/// written waits until [release], and [looked] tells the first look of
/// either, `statSync` among them, which can't wait. Its other reads go on.
final class HeldWrittenAt {
  HeldWrittenAt(this.path);

  final String path;
  final _looked = Completer<void>();
  final _released = Completer<void>();
  var _holding = false;

  /// Done once a look at it came after [hold].
  Future<void> get looked => _looked.future;

  /// Holds its reads of when it was written from now on.
  void hold() => _holding = true;

  /// Lets every read go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Runs [body], each file at [path] that it, or what it starts, makes
  /// looked at as [hold] says.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (name) {
        final file = outside.run(() => File(name));
        return name == path ? _WrittenAtFile(file, this) : file;
      },
    );
  }

  void _look() {
    if (_holding && !_looked.isCompleted) _looked.complete();
  }

  Future<void> _writtenAt() async {
    _look();
    if (_holding) await _released.future;
  }
}

/// [file], whose reads of when it was written wait as [held] says, and
/// whose looks at it [held] hears.
final class _WrittenAtFile implements File {
  _WrittenAtFile(this.file, this.held);

  final File file;
  final HeldWrittenAt held;

  @override
  String get path => file.path;

  @override
  Future<bool> exists() => file.exists();

  @override
  bool existsSync() => file.existsSync();

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      file.open(mode: mode);

  @override
  Future<int> length() => file.length();

  @override
  Future<DateTime> lastModified() async {
    await held._writtenAt();
    return file.lastModified();
  }

  @override
  DateTime lastModifiedSync() {
    held._look();
    return file.lastModifiedSync();
  }

  @override
  Future<FileStat> stat() async {
    held._look();
    return file.stat();
  }

  @override
  FileStat statSync() {
    held._look();
    return file.statSync();
  }

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => file.watch(events: events, recursive: recursive);

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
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

  /// A stretch read whole, as a chat's links read their record (S171):
  /// it goes on, as only the handles' reads are held.
  @override
  Stream<List<int>> openRead([int? start, int? end]) =>
      file.openRead(start, end);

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
  Future<DateTime> lastModified() => file.lastModified();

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
