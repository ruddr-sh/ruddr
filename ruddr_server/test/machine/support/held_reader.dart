import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:ruddr_server/src/machine/system_reader.dart';

import '../../hc/support/waits.dart';
import '../../support/process_runs.dart';

/// A made-up `/proc` in [folder] and how its readings go, told through
/// files, as the reader that makes them runs in an isolate of its own
/// (IsolateReads) and shares nothing with the test (mechanics only).
final class MadeUpProc {
  MadeUpProc(this.folder);

  final String folder;

  /// How many readings were begun.
  int get readings {
    final file = File('$folder/readings');
    return file.existsSync() ? file.readAsLinesSync().length : 0;
  }

  /// Once [count] readings were begun.
  Future<void> begun(int count) =>
      until(() => readings >= count, what: 'reading $count begun');

  /// Lets each reading held go on, and every one after.
  void letGo() => File('$folder/let-go').writeAsStringSync('');

  /// Lists process [pid], under [parent], busy [ticks], holding [pages] of
  /// its own, 4 KiB each; with [ended], one that ended once its `stat` was
  /// read, the rest of its files gone.
  void process(
    int pid, {
    required int parent,
    int ticks = 0,
    int pages = 0,
    bool ended = false,
  }) {
    Directory('$folder/$pid').createSync();
    File('$folder/$pid/stat').writeAsStringSync(
      '$pid (sh) S $parent $pid $pid 0 -1 4194304 100 0 0 0 $ticks 0 0 0 '
      '20 0 1 0 $pid 1000000 $pages 18446744073709551615\n',
    );
    if (ended) return;
    File('$folder/$pid/statm').writeAsStringSync('$pages $pages 0 1 0 1 0\n');
    File('$folder/$pid/cmdline').writeAsStringSync('');
  }

  /// Its CPUs, busy [busy] ticks of [total] since its boot.
  void cpus({required int busy, required int total}) =>
      File('$folder/stat').writeAsStringSync(
        'cpu  $busy 0 0 ${total - busy} 0 0 0 0 0 0\n'
        'cpu0 $busy 0 0 ${total - busy} 0 0 0 0 0 0\n',
      );

  /// Its reader; the functions these give hold its folder alone, as they're
  /// sent where the processes are read.
  static SystemReader _reader(String folder) =>
      ProcReader(proc: folder, meminfo: '$folder/meminfo', pageSize: 4096);

  static SystemReader Function() _over(
    String folder,
    SystemReader Function(String folder) make,
  ) =>
      () => make(folder);

  /// What makes its reader, as it stands.
  SystemReader Function() get read => _over(folder, _reader);

  /// What makes its reader, each reading held once it began until [letGo],
  /// holding the isolate it runs in, as a busy PC's does.
  SystemReader Function() get held => _over(folder, _Held.new);

  /// What makes its reader, which ends the isolate it runs in halfway
  /// through each of its first two readings.
  SystemReader Function() get endsTwice => _over(folder, _EndsTwice.new);
}

final class _Held extends ReaderOver {
  _Held(this.folder) : super(MadeUpProc._reader(folder));

  final String folder;

  @override
  Future<SystemReading?> read() async {
    _begins(folder);
    while (!File('$folder/let-go').existsSync()) {
      sleep(const Duration(milliseconds: 1));
    }
    return super.read();
  }
}

final class _EndsTwice extends ReaderOver {
  _EndsTwice(this.folder) : super(MadeUpProc._reader(folder));

  final String folder;

  @override
  Future<SystemReading?> read() async {
    if (_begins(folder) <= 2) Isolate.exit();
    return super.read();
  }
}

/// Counts a reading begun in [folder], and returns how many were.
int _begins(String folder) {
  final file = File('$folder/readings')
    ..writeAsStringSync('begun\n', mode: FileMode.append);
  return const LineSplitter().convert(file.readAsStringSync()).length;
}
