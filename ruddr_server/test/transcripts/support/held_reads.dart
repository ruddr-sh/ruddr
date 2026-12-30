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
/// tells one waits; once [fail] is called, each one fails. A read made
/// outside [run], as a request's, goes on.
final class HeldReads {
  HeldReads(this.path);

  final String path;
  final _held = Completer<void>();
  final _released = Completer<void>();
  var _holding = false;
  var _once = false;
  var _took = false;
  var _failing = false;

  /// Done once a read waits.
  Future<void> get held => _held.future;

  /// Holds the reads from now on.
  void hold() => _holding = true;

  /// Holds no read that comes from now on: those waiting wait still, until
  /// [release] (S761).
  void holdNoMore() => _holding = false;

  /// Holds only the next read that finds bytes (S185): those after it go
  /// on, as a page asked while it waits reads.
  void holdNext() {
    _holding = true;
    _once = true;
  }

  /// Lets every read go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Fails the reads from now on, as of a transcript that can't be read
  /// (S452): each read that finds bytes throws.
  void fail() => _failing = true;

  /// Runs [body], each file at [path] that it, or what it starts, makes
  /// read as [hold] and [fail] say.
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
    if (_failing) throw FileSystemException('cannot read it', path);
    if (!_holding || _released.isCompleted) return;
    if (_once) {
      if (_took) return;
      _took = true;
    }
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

/// The transcript at [path], whose reads that what [run] starts makes are
/// held as asked (S185), as a world started in it makes its chats': from
/// [holdStarts], each read of it from its first byte, as its session's
/// start is read (S95); from [holdLengths], each look at how long it is,
/// as only its background commands' reads look (S58); from [holdLeaving],
/// each end of a watch of it, as its tail's before it moves to another
/// transcript (S725); from [holdLooks], each look whether it's there, before
/// it's looked for elsewhere (S840). Each waits until [release], [held] telling
/// one waits, and [ended] tells once each that waited is done. The tail that
/// follows it, past its start, reads on.
final class HeldTranscript {
  HeldTranscript(this.path);

  final String path;
  final _held = Completer<void>();
  final _released = Completer<void>();
  final _ended = Completer<void>();
  var _starts = false;
  var _lengths = false;
  var _leaving = false;
  var _looks = false;
  var _waiting = 0;

  /// Done once a read waits.
  Future<void> get held => _held.future;

  /// Done once each read that waited, let go, has closed its handle, and
  /// each watch that did has ended.
  Future<void> get ended => _ended.future;

  /// Holds the reads of it from its first byte from now on.
  void holdStarts() => _starts = true;

  /// Holds the looks at how long it is from now on.
  void holdLengths() => _lengths = true;

  /// Holds the end of each watch of it from now on: its tail stays on it.
  void holdLeaving() => _leaving = true;

  /// Holds the looks whether it's there from now on.
  void holdLooks() => _looks = true;

  /// Lets every read go, those waiting and those after.
  void release() {
    if (!_released.isCompleted) _released.complete();
  }

  /// Runs [body], each file at [path] that it, or what it starts, makes
  /// read as [holdStarts], [holdLengths], [holdLeaving] and [holdLooks] say.
  T run<T>(T Function() body) {
    final outside = Zone.current;
    return IOOverrides.runZoned(
      body,
      createFile: (name) {
        final file = outside.run(() => File(name));
        return name == path ? _HeldTranscriptFile(file, this) : file;
      },
    );
  }

  bool get _holding => !_released.isCompleted;

  Future<void> _wait() async {
    _waiting++;
    if (!_held.isCompleted) _held.complete();
    await _released.future;
  }

  void _done() {
    if (--_waiting == 0 && !_ended.isCompleted) _ended.complete();
  }

  /// [watch], whose end waits as [holdLeaving] says.
  Stream<FileSystemEvent> _watched(Stream<FileSystemEvent> watch) {
    StreamSubscription<FileSystemEvent>? watching;
    late final StreamController<FileSystemEvent> told;
    told = StreamController(
      sync: true,
      onListen: () => watching = watch.listen(
        told.add,
        onError: told.addError,
        onDone: told.close,
      ),
      onCancel: () async {
        await watching?.cancel();
        if (!_leaving || !_holding) return;
        await _wait();
        _done();
      },
    );
    return told.stream;
  }
}

/// [file], read as [held] says.
final class _HeldTranscriptFile implements File {
  _HeldTranscriptFile(this.file, this.held);

  final File file;
  final HeldTranscript held;

  /// Whether its last look at how long it is waited: the handle it opens
  /// next is that read's.
  var _waited = false;

  @override
  String get path => file.path;

  @override
  Future<bool> exists() async {
    if (held._looks && held._holding) {
      await held._wait();
      held._done();
    }
    return file.exists();
  }

  @override
  bool existsSync() => file.existsSync();

  @override
  Future<int> length() async {
    if (held._lengths && held._holding) {
      _waited = true;
      await held._wait();
    }
    return file.length();
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) async {
    final waited = _waited;
    _waited = false;
    return _HeldTranscriptHandle(
      await file.open(mode: mode),
      held,
      waited: waited,
    );
  }

  @override
  Stream<List<int>> openRead([int? start, int? end]) =>
      file.openRead(start, end);

  @override
  Future<DateTime> lastModified() => file.lastModified();

  @override
  DateTime lastModifiedSync() => file.lastModifiedSync();

  @override
  Future<FileStat> stat() => file.stat();

  @override
  FileStat statSync() => file.statSync();

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => held._watched(file.watch(events: events, recursive: recursive));

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}

/// [handle] of a [HeldTranscript], whose read from its first byte waits as
/// [held] says, and which tells it once it's closed when a read of it
/// waited.
final class _HeldTranscriptHandle implements RandomAccessFile {
  _HeldTranscriptHandle(this.handle, this.held, {required this.waited});

  final RandomAccessFile handle;
  final HeldTranscript held;
  bool waited;
  var _position = 0;

  @override
  Future<int> length() => handle.length();

  @override
  Future<RandomAccessFile> setPosition(int position) async {
    await handle.setPosition(position);
    _position = position;
    return this;
  }

  @override
  Future<Uint8List> read(int count) async {
    if (!waited && _position == 0 && held._starts && held._holding) {
      waited = true;
      await held._wait();
    }
    final bytes = await handle.read(count);
    _position += bytes.length;
    return bytes;
  }

  @override
  Future<void> close() async {
    try {
      await handle.close();
    } finally {
      if (waited) held._done();
    }
  }

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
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
  bool existsSync() => file.existsSync();

  @override
  Future<FileStat> stat() => file.stat();

  @override
  FileStat statSync() => file.statSync();

  /// How long it is, as a background reader looks before it reads on
  /// (S354): a look, never held.
  @override
  Future<int> length() => file.length();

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
