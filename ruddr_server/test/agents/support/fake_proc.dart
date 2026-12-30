import 'dart:io';

import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

/// A scratch `/proc` for Linux's reader ([reader]): the processes a test
/// makes up, each with its parent, its start, its command line and the
/// files it holds open, as Linux shows them. Removed after the test or
/// group that made it.
final class FakeProc {
  FakeProc._(this.root);

  static Future<FakeProc> create() async {
    final root = await Directory.systemTemp.createTemp('proc.');
    addTearDown(() => root.delete(recursive: true));
    return FakeProc._(root.path);
  }

  final String root;

  /// Linux's reader of the system, reading this `/proc`.
  ProcReader get reader => ProcReader(proc: root, pageSize: 4096);

  /// How many inotify instances this system lets an account have.
  Future<void> allowsWatchers(int most) async {
    final folder = await Directory(
      '$root/sys/fs/inotify',
    ).create(recursive: true);
    await File(
      '${folder.path}/max_user_instances',
    ).writeAsString('$most\n');
  }

  /// Makes up process [pid], a child of [parent], started at [start] clock
  /// ticks since boot, run as [command], with [holding] open.
  Future<void> process(
    int pid, {
    int parent = 1,
    String start = '1000',
    List<String> command = const ['claude'],
    List<String> holding = const [],
  }) async {
    final folder = await Directory('$root/$pid/fd').create(recursive: true);
    // From the state on: ppid, pgrp, session, tty, tpgid, flags, minflt,
    // cminflt, majflt, cmajflt, utime, stime, cutime, cstime, priority,
    // nice, threads, itrealvalue, then the start.
    await File('$root/$pid/stat').writeAsString(
      '$pid (${command.first}) S $parent $pid $pid 0 -1 0 0 0 0 0 0 0 0 0 '
      '20 0 1 0 $start 0 0\n',
    );
    await File(
      '$root/$pid/cmdline',
    ).writeAsString('${command.join('\x00')}\x00');
    for (final (index, path) in holding.indexed) {
      await Link('${folder.path}/${index + 3}').create(path);
    }
  }

  /// Process [pid] ends, all it held open with it.
  Future<void> ends(int pid) => Directory('$root/$pid').delete(recursive: true);
}
