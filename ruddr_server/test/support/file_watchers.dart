import 'dart:async';
import 'dart:io';

import 'package:test/test.dart';

/// The machine's file watchers, which every program on it shares: Linux
/// gives 128 to all of them together (S601).
final class FileWatchers extends IOOverrides {
  FileWatchers._();

  /// Every one of them taken by other programs, until [free], or the end of
  /// the test or group that took them. A watch started meanwhile fails as
  /// Dart's does then: as it's listened to, by an error that goes to its
  /// zone.
  factory FileWatchers.allTaken() {
    final watchers = FileWatchers._();
    IOOverrides.global = watchers;
    addTearDown(() => IOOverrides.global = null);
    return watchers;
  }

  /// The error a watch fails with, no watcher left, as it reads.
  static const noneLeft = 'OS Error: Too many open files, errno = 24';

  var _free = false;
  final _started = <String>[];

  /// The files and folders watched since [free], in order.
  List<String> get started => List.unmodifiable(_started);

  /// Has the other programs give theirs back.
  void free() => _free = true;

  @override
  Stream<FileSystemEvent> fsWatch(String path, int events, bool recursive) {
    if (!_free) {
      return Stream.multi(
        (_) => throw const OSError('Too many open files', 24),
      );
    }
    _started.add(path);
    return super.fsWatch(path, events, recursive);
  }

  /// A path's type as with no overrides: [IOOverrides]' own finds no file at
  /// any path (Dart 3.12), so a file would read as none.
  @override
  Future<FileSystemEntityType> fseGetType(String path, bool followLinks) {
    IOOverrides.global = null;
    try {
      return FileSystemEntity.type(path, followLinks: followLinks);
    } finally {
      IOOverrides.global = this;
    }
  }
}
