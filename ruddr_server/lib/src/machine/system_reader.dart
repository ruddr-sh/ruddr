import 'dart:io';
import 'dart:math';

import 'process_command.dart';

/// One process as a system's reader saw it (S143).
final class ProcessSample {
  const ProcessSample({
    required this.pid,
    required this.parent,
    required this.start,
    required this.name,
    required this.memory,
    required this.ticks,
    required this.childTicks,
    this.command = const [],
  });

  final int pid;

  /// Its parent's pid, 0 for none.
  final int parent;

  /// When it started, in the system's ticks since its boot: with [pid],
  /// which process this is, as a pid comes back for another.
  final int start;

  /// Its program's name, as the system shows it: at most 15 bytes on
  /// Linux.
  final String name;

  /// What it holds in RAM, shared pages left out: its resident anonymous
  /// memory, in bytes.
  final int memory;

  /// Its own busy time, in the system's ticks.
  final int ticks;

  /// The busy time of its children that ended and that it waited for,
  /// theirs and their own children's, in the same ticks.
  final int childTicks;

  /// Its command line, its program first (S163), as it was started or as
  /// it set it since; empty for one with none, as the kernel's own.
  final List<String> command;
}

/// One reading of the system the server runs on (S143): its processes and
/// its own figures, each null where it couldn't be read.
final class SystemReading {
  const SystemReading({
    required this.processes,
    this.busy,
    this.total,
    this.cpus,
    this.memoryTotal,
    this.memoryAvailable,
  });

  /// Its processes, by pid; null where they can't be listed.
  final Map<int, ProcessSample>? processes;

  /// All its CPUs' busy time, and their whole time, since its boot, in its
  /// ticks.
  final int? busy;
  final int? total;

  /// How many CPUs it has.
  final int? cpus;

  /// Its RAM and what's available of it, in bytes.
  final int? memoryTotal;
  final int? memoryAvailable;
}

/// The reader of what runs on the system the server runs on, one for each
/// OS (S143; platform.md, macOS): Linux's `/proc` serves WSL and a Linux
/// machine alike ([ProcReader]), macOS's comes with the Mac step
/// ([MacReader]). Windows' own processes, the app's and its pages', come
/// with the machine's PowerShell loop's lines instead.
abstract interface class SystemReader {
  /// This system's reader, Linux's reading its RAM from [meminfo].
  static SystemReader here({String meminfo = '/proc/meminfo'}) =>
      Platform.isMacOS ? const MacReader() : ProcReader(meminfo: meminfo);

  /// The system now; null where it can't be read at all.
  Future<SystemReading?> read();
}

/// The processes [proc], Linux's `/proc`, lists now, by pid: [ProcReader]'s
/// listing (S143), which the lands' tests read too (S251). A process can
/// end while the folder is listed, and the kernel then names it with no
/// type, which fails the look the listing takes at it: the listing goes on
/// without it, as it's gone. Null when the folder isn't there or can't be
/// listed: the listing's error names the folder itself then, with a
/// trailing separator or not.
Future<List<int>?> pidsIn(String proc) async {
  if (!await Directory(proc).exists()) return null;
  var listed = true;
  String bare(String path) => path.replaceFirst(RegExp(r'/+$'), '');
  void failed(Object error) {
    if (error is FileSystemException && bare(error.path ?? '') == bare(proc)) {
      listed = false;
    }
  }

  final pids = <int>[];
  await for (final entry in Directory(
    proc,
  ).list(followLinks: false).handleError(failed)) {
    final pid = int.tryParse(entry.path.substring(proc.length + 1));
    if (pid != null) pids.add(pid);
  }
  return listed ? pids : null;
}

/// Linux's reader (S143), from [proc]: each process's `stat` and `statm`,
/// and its command line from `cmdline` (S163), the CPUs' time from `stat`,
/// and RAM from [meminfo].
///
/// A process holds its resident anonymous memory: `statm`'s resident less
/// its shared pages, the file pages that every process mapping them would
/// count again. PSS (`smaps_rollup`) walks every page of a process and cost
/// 0.8 s of CPU for a reading of 244 processes holding 15 GiB; this costs
/// two short files each.
final class ProcReader implements SystemReader {
  ProcReader({this.proc = '/proc', String? meminfo, int? pageSize})
    : meminfo = meminfo ?? '$proc/meminfo',
      pageSize = pageSize ?? _systemPageSize();

  /// The folder of the system's processes, `/proc`.
  final String proc;

  /// The system's memory figures, as `/proc/meminfo` gives them.
  final String meminfo;

  /// The bytes of a page, as `statm` counts in them.
  final int pageSize;

  @override
  Future<SystemReading> read() async {
    final pids = await pidsIn(proc);
    final processes = pids == null ? null : <int, ProcessSample>{};
    for (final pid in pids ?? const <int>[]) {
      if (_sample(pid) case final sample?) processes?[pid] = sample;
    }
    final cpu = _cpu();
    final memory = await _memory();
    return SystemReading(
      processes: processes,
      busy: cpu?.busy,
      total: cpu?.total,
      cpus: cpu?.cpus,
      memoryTotal: memory?.total,
      memoryAvailable: memory?.available,
    );
  }

  /// [pid]'s sample; null for one that ended before its `stat` and `statm`
  /// were read. Its command line is none when it ended before that was.
  ProcessSample? _sample(int pid) {
    final String stat;
    final List<String> statm;
    try {
      stat = File('$proc/$pid/stat').readAsStringSync();
      statm = File('$proc/$pid/statm').readAsStringSync().split(' ');
    } on FileSystemException {
      return null;
    }
    // One that ended since has none to tell, nor one whose command line
    // isn't UTF-8.
    List<String>? command;
    try {
      command = commandAt(proc, pid);
    } on FormatException {
      command = null;
    }
    // Its name, in brackets, may hold spaces and brackets of its own.
    final open = stat.indexOf('(');
    final close = stat.lastIndexOf(')');
    if (open < 0 || close < open || close + 2 > stat.length) return null;
    final fields = stat.substring(close + 2).split(' ');
    int? field(int index) =>
        index < fields.length ? int.tryParse(fields[index]) : null;
    final [parent, utime, stime, cutime, cstime, start] = [
      for (final index in const [1, 11, 12, 13, 14, 19]) field(index),
    ];
    final resident = statm.length > 2 ? int.tryParse(statm[1]) : null;
    final shared = statm.length > 2 ? int.tryParse(statm[2]) : null;
    if (parent == null ||
        utime == null ||
        stime == null ||
        cutime == null ||
        cstime == null ||
        start == null ||
        resident == null ||
        shared == null) {
      return null;
    }
    return ProcessSample(
      pid: pid,
      parent: parent,
      start: start,
      name: stat.substring(open + 1, close),
      memory: max(0, resident - shared) * pageSize,
      ticks: utime + stime,
      childTicks: cutime + cstime,
      command: command ?? const [],
    );
  }

  /// The CPUs' busy and whole time from `stat`'s first line, and how many
  /// CPUs it lists; null without it. Busy is all but idle and waiting for
  /// IO; a guest's time is already in its user's.
  ({int busy, int total, int cpus})? _cpu() {
    final List<String> lines;
    try {
      lines = File('$proc/stat').readAsLinesSync();
    } on FileSystemException {
      return null;
    }
    ({int busy, int total})? all;
    var cpus = 0;
    for (final line in lines) {
      if (line.startsWith('cpu ')) {
        final times = [
          for (final word in line.substring(4).trim().split(RegExp(r'\s+')))
            int.tryParse(word),
        ];
        if (times.length < 8 || times.take(8).contains(null)) return null;
        final [user, nice, system, idle, iowait, irq, softirq, steal] = [
          for (final time in times.take(8)) time!,
        ];
        final total = user + nice + system + idle + iowait + irq + softirq;
        all = (busy: total - idle - iowait, total: total + steal);
      } else if (line.startsWith('cpu')) {
        cpus++;
      }
    }
    return all == null || cpus == 0
        ? null
        : (busy: all.busy, total: all.total, cpus: cpus);
  }

  Future<({int total, int available})?> _memory() async {
    try {
      final figures = <String, int>{};
      for (final line in await File(meminfo).readAsLines()) {
        final [name, value, ...] = line.split(':') + [''];
        final kib = int.tryParse(value.trim().split(' ').first);
        if (kib != null) figures[name] = kib * 1024;
      }
      final total = figures['MemTotal'];
      final available = figures['MemAvailable'];
      if (total == null || available == null) return null;
      return (total: total, available: available);
    } on FileSystemException {
      return null;
    }
  }

  /// `getconf PAGESIZE`; 4096 where it can't say.
  static int _systemPageSize() {
    try {
      final result = Process.runSync('getconf', ['PAGESIZE']);
      return int.tryParse('${result.stdout}'.trim()) ?? 4096;
    } on ProcessException {
      return 4096;
    }
  }
}

/// macOS's reader: it comes with the Mac step (platform.md, macOS: libproc
/// and `ps`), and reads nothing until then, so a Mac's holders are null.
final class MacReader implements SystemReader {
  const MacReader();

  @override
  Future<SystemReading?> read() async => null;
}
