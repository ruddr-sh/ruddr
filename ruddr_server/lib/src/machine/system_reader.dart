import 'dart:convert';
import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'mac_reader.dart';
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
    this.zombie = false,
  });

  final int pid;

  /// Its parent's pid, 0 for none.
  final int parent;

  /// When it started, as the system counts it, Linux's ticks since its
  /// boot, macOS's microseconds since 1970: with [pid], which process this
  /// is, as a pid comes back for another.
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

  /// Whether it ended and waits for its parent to take its end, a zombie
  /// (S628): it runs nothing, and a signal ends nothing of it.
  final bool zombie;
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
/// machine alike ([ProcReader]), and macOS has libproc, `ps` and `lsof`
/// ([MacReader]; S271). Windows' own processes, the app's and its pages',
/// come with the machine's PowerShell loop's lines instead.
///
/// The one reader of processes (S271): the machine's readings (Machine's
/// holders), and every process the server asks of by its pid, as the
/// agents' sessions that run outside the app (OutsideSessions), the
/// command line an agent of theirs runs, the user the server runs as, and
/// the browsers a server left. One is made at the server's start and
/// given to each.
abstract interface class SystemReader {
  /// This system's reader, Linux's reading its RAM from [meminfo].
  static SystemReader here({String meminfo = '/proc/meminfo'}) =>
      Platform.isMacOS ? MacReader() : ProcReader(meminfo: meminfo);

  /// The system now; null where it can't be read at all.
  Future<SystemReading?> read();

  /// When process [pid] started, as the system tells it, in the words
  /// Claude's records name it by (`procStart`), so that a pid that comes
  /// back for another process reads as another: on Linux, the clock ticks
  /// since boot of its `stat`; on macOS, `ps -o lstart=` in C's words and
  /// UTC. Null when it's gone.
  String? startOf(int pid);

  /// The parent of process [pid]; null when it's gone.
  int? parentOf(int pid);

  /// Process [pid]'s command line, its program first, its arguments in
  /// order, empty ones kept; null when it's gone or can't be read.
  ///
  /// Throws [FormatException] for one that isn't UTF-8.
  List<String>? commandOf(int pid);

  /// The value of [name] in process [pid]'s environment, as it was started
  /// (S628); null when it holds none, or it's gone or can't be read, as
  /// another user's, and on macOS one of the system's own programs.
  String? variableOf(int pid, String name);

  /// The processes with a file open right in [folder], by that file's
  /// name, each lowest first, as `fuser` reads them: [folder] as named
  /// and as its links resolve. None where [folder] isn't there; a process
  /// whose files can't be read, as one that ended meanwhile, holds none,
  /// and one that ends as the processes are listed takes nothing from the
  /// others' (S320).
  Map<String, List<int>> holding(String folder);

  /// The user the server runs as, by its id; null where it can't tell.
  int? get userId;
}

/// What a [SystemReader] tells of processes, from what it reads of each.
extension ProcessParents on SystemReader {
  /// Whether process [pid] is [ancestor] or runs under it, as the parents
  /// [SystemReader.parentOf] reads tell.
  bool runsUnder(int pid, int ancestor) {
    int? current = pid;
    for (var depth = 0; depth < 64 && current != null && current > 0; depth++) {
      if (current == ancestor) return true;
      current = parentOf(current);
    }
    return false;
  }
}

/// The value of [name] among the environment's entries in [bytes], from
/// [from] on, each `NAME=value` ended by a zero byte, as Linux's `environ`
/// and macOS's `KERN_PROCARGS2` hold them: the first entry's that names
/// it, as UTF-8, a byte that isn't read as its replacement; null for none.
String? variableIn(Uint8List bytes, String name, {int from = 0}) {
  final key = utf8.encode('$name=');
  var at = from;
  while (at < bytes.length) {
    var end = at;
    while (end < bytes.length && bytes[end] != 0) {
      end++;
    }
    if (end - at >= key.length) {
      var matches = true;
      for (var index = 0; index < key.length && matches; index++) {
        matches = bytes[at + index] == key[index];
      }
      if (matches) {
        return utf8.decode(
          bytes.sublist(at + key.length, end),
          allowMalformed: true,
        );
      }
    }
    at = end + 1;
  }
  return null;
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

/// What [folder] of `/proc` lists now, read at once (S320): `/proc`'s
/// processes, a process's descriptors in its `fd`. One can go while the
/// folder is listed, a process ending or a descriptor closing, and the
/// kernel then names it with no type, which fails the look the listing
/// takes at it ([pidsIn]); a listing at once stops there, with that
/// entry's error, so the folder is listed again, the entry gone from it
/// then, up to [_listings] times in all. Null when the folder can't be
/// listed, as a process's that ended: the error names the folder itself
/// then, with a trailing separator or not; or when an entry went in each
/// of the listings.
///
/// Not [pidsIn]'s listing, which goes on past the entry: the server reads
/// this one every few tenths of a second while a Codex session waits to
/// come in, one for each process, and Dart's VM (3.12) crashes when an
/// isolate is killed while one is pending, as `dart test` kills a test
/// file's when it ends.
List<FileSystemEntity>? _listedAtOnce(String folder) {
  String bare(String path) => path.replaceFirst(RegExp(r'/+$'), '');
  for (var listing = 1; ; listing++) {
    try {
      return Directory(folder).listSync(followLinks: false);
    } on FileSystemException catch (error) {
      if (bare(error.path ?? '') == bare(folder) || listing == _listings) {
        return null;
      }
    }
  }
}

/// How many times [_listedAtOnce] lists a folder whose entries go as it's
/// listed: one goes in about one listing of `/proc` in a hundred beside
/// processes starting and ending all the time (S320's probe).
const _listings = 8;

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
      _fixedPageSize = pageSize;

  /// The folder of the system's processes, `/proc`.
  final String proc;

  /// The system's memory figures, as `/proc/meminfo` gives them.
  final String meminfo;

  /// The bytes of a page, as `statm` counts in them: the one given, else
  /// the system's, asked at the first reading.
  late final int pageSize = _fixedPageSize ?? _systemPageSize();
  final int? _fixedPageSize;

  @override
  String? startOf(int pid) {
    final fields = _statOf(pid)?.fields;
    // The start is the 22nd field.
    return fields != null && fields.length > 19 ? fields[19] : null;
  }

  @override
  int? parentOf(int pid) {
    final fields = _statOf(pid)?.fields;
    return fields != null && fields.length > 1 ? int.tryParse(fields[1]) : null;
  }

  /// Process [pid]'s `stat`: its name, in brackets, which may hold spaces
  /// and brackets of its own, and its fields after the name's last `)`,
  /// from its state on; null when it's gone, or its `stat` isn't whole.
  ({String name, List<String> fields})? _statOf(int pid) {
    final String stat;
    try {
      stat = File('$proc/$pid/stat').readAsStringSync();
    } on FileSystemException {
      return null;
    }
    final open = stat.indexOf('(');
    final close = stat.lastIndexOf(')');
    if (open < 0 || close < open || close + 2 > stat.length) return null;
    return (
      name: stat.substring(open + 1, close),
      fields: stat.substring(close + 2).split(' '),
    );
  }

  @override
  List<String>? commandOf(int pid) => commandAt(proc, pid);

  /// From `<proc>/<pid>/environ`, which a zombie holds empty.
  @override
  String? variableOf(int pid, String name) {
    try {
      return variableIn(File('$proc/$pid/environ').readAsBytesSync(), name);
    } on FileSystemException {
      return null;
    }
  }

  /// Read from `<proc>/<pid>/fd`, each descriptor's link to what it has
  /// open, `/proc` and each `fd` as [_listedAtOnce] lists them: a process
  /// that ends, or a descriptor that closes, as its folder is listed takes
  /// nothing from the others (S320).
  @override
  Map<String, List<int>> holding(String folder) {
    final String resolved;
    try {
      resolved = Directory(folder).resolveSymbolicLinksSync();
    } on FileSystemException {
      return const {};
    }
    final folders = {folder, resolved};
    final held = <String, List<int>>{};
    for (final process in _listedAtOnce(proc) ?? const <FileSystemEntity>[]) {
      final name = process.path.substring(process.path.lastIndexOf('/') + 1);
      final pid = int.tryParse(name);
      if (pid == null) continue;
      final files = <String>{};
      for (final fd
          in _listedAtOnce('${process.path}/fd') ??
              const <FileSystemEntity>[]) {
        final String target;
        try {
          target = Link(fd.path).targetSync();
        } on FileSystemException {
          continue;
        }
        final at = target.lastIndexOf('/');
        if (at > 0 && folders.contains(target.substring(0, at))) {
          files.add(target.substring(at + 1));
        }
      }
      for (final file in files) {
        (held[file] ??= []).add(pid);
      }
    }
    for (final pids in held.values) {
      pids.sort();
    }
    return held;
  }

  /// From `<proc>/self/status`'s `Uid:`, its real one.
  @override
  int? get userId {
    try {
      for (final line in File('$proc/self/status').readAsLinesSync()) {
        if (line.startsWith('Uid:')) {
          return int.tryParse(
            line.substring(4).trim().split(RegExp(r'\s+'))[0],
          );
        }
      }
    } on FileSystemException {
      return null;
    }
    return null;
  }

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
    final stat = _statOf(pid);
    if (stat == null) return null;
    final List<String> statm;
    try {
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
    final fields = stat.fields;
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
      name: stat.name,
      memory: max(0, resident - shared) * pageSize,
      ticks: utime + stime,
      childTicks: cutime + cstime,
      command: command ?? const [],
      // Its state is the first field: Z a zombie, X one being taken.
      zombie: fields.first == 'Z' || fields.first == 'X',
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
