import 'dart:convert';
import 'dart:ffi';
import 'dart:io';
import 'dart:typed_data';

import 'system_reader.dart';

/// macOS's reader of what runs on it (S271; platform.md, macOS: libproc,
/// `ps` and `lsof`), as the Mac probe of 2026-11-30 checked each part on
/// macOS 27:
///
/// - **Each process** of the server's user, from libproc: its parent, its
///   start and its name (`proc_pidinfo`'s BSD info); what it holds in RAM,
///   its physical footprint, Activity Monitor's Memory, and its busy time
///   and its waited-for children's (`proc_pid_rusage`); its command line,
///   each argument whole (`sysctl`'s `KERN_PROCARGS2`). Another user's
///   processes are the system's to read: the machine counts them in the
///   rest.
/// - **The CPUs' time** (Mach's `HOST_CPU_LOAD_INFO`), and **RAM**: its
///   size (`hw.memsize`) and what's available of it, its size less the
///   memory Activity Monitor counts as used, the apps', wired and
///   compressed ([availableOf]).
/// - **A process's start** as Claude's records name it, `ps -o lstart=` in
///   C's words and UTC, as Claude runs it ([lstartIn]).
/// - **The files a process holds** in a folder, as `lsof +d` lists them
///   ([heldIn]).
/// - **The server's user**, `getuid`.
/// - **The machine's boot** (S278): `kern.bootsessionuuid`, which tells one
///   boot from another ([bootSession]), and `kern.boottime`, its second
///   ([bootSeconds]).
///
/// libproc and Mach are opened at the first call, so only a Mac ever opens
/// them.
final class MacReader implements SystemReader {
  MacReader({this.ps = '/bin/ps', this.lsof = '/usr/sbin/lsof'});

  /// `ps`, by its full path.
  final String ps;

  /// `lsof`, by its full path.
  final String lsof;

  late final _Darwin _darwin = _Darwin();

  @override
  Future<SystemReading?> read() async {
    final darwin = _darwin;
    final processes = <int, ProcessSample>{};
    for (final pid in darwin.pids()) {
      if (darwin.sample(pid) case final sample?) processes[pid] = sample;
    }
    final cpu = darwin.cpuTicks();
    final total = darwin.memorySize();
    final vm = darwin.vmPages();
    final page = darwin.pageSize();
    return SystemReading(
      processes: processes,
      busy: cpu?.busy,
      total: cpu?.total,
      cpus: darwin.cpus(),
      memoryTotal: total,
      memoryAvailable: total == null || vm == null || page == null
          ? null
          : availableOf(total: total, pageSize: page, pages: vm),
    );
  }

  /// The second the machine booted, since 1970, as `kern.boottime` gives
  /// it (S278; LateStart); null where it gives none.
  int? bootSeconds() => _darwin.bootSeconds();

  /// This boot's own id, `kern.bootsessionuuid`, which a step of the clock
  /// leaves as it is, as it moves `kern.boottime` (S278; LateStart); null
  /// where it gives none.
  String? bootSession() => _darwin.bootSession();

  @override
  String? startOf(int pid) {
    try {
      final listed = Process.runSync(
        ps,
        ['-o', 'lstart=', '-p', '$pid'],
        environment: const {'LC_ALL': 'C', 'TZ': 'UTC'},
      );
      return listed.exitCode == 0 ? lstartIn('${listed.stdout}') : null;
    } on ProcessException {
      return null;
    }
  }

  @override
  int? startedAt(int pid) => switch (_darwin.bsd(pid)) {
    final info? => info.startSeconds * 1000000 + info.startMicros,
    null => null,
  };

  @override
  int? parentOf(int pid) => _darwin.bsd(pid)?.parent;

  @override
  List<String>? commandOf(int pid) => _darwin.arguments(pid);

  /// From `KERN_PROCARGS2`, which gives the environment of the user's own
  /// programs, and none of the system's own, as `/bin/bash`.
  @override
  String? variableOf(int pid, String name) => switch (_darwin.procargs(pid)) {
    final bytes? => MacReader.variableOfIn(bytes, name),
    null => null,
  };

  @override
  Map<String, List<int>> holding(String folder) {
    final String resolved;
    try {
      resolved = Directory(folder).resolveSymbolicLinksSync();
    } on FileSystemException {
      return const {};
    }
    try {
      // lsof ends with 1 when some process can't be read, whatever it
      // listed: what it printed counts.
      final listed = Process.runSync(lsof, ['-nP', '-F', 'pn', '+d', folder]);
      return heldIn('${listed.stdout}', {folder, resolved});
    } on ProcessException {
      return const {};
    }
  }

  @override
  int? get userId => _darwin.userId();

  /// A Mac gives its accounts no number of them.
  @override
  ({int held, int most})? get fileWatchers => null;

  /// [output], what `ps -o lstart=` printed of one process, as Claude
  /// keeps it: trimmed, as `ps` pads it with spaces; null for none.
  static String? lstartIn(String output) {
    final start = output.trim();
    return start.isEmpty ? null : start;
  }

  /// The processes [output], what `lsof -F pn +d` printed, lists with a
  /// file open right in one of [folders], by that file's name, each lowest
  /// first. Its lines are fields: `p` a process's id, `f` a descriptor, `n`
  /// the name of what that descriptor has open, a full path for a file.
  static Map<String, List<int>> heldIn(String output, Set<String> folders) {
    final held = <String, Set<int>>{};
    int? pid;
    for (final line in LineSplitter.split(output)) {
      if (line.startsWith('p')) {
        pid = int.tryParse(line.substring(1));
      } else if (line.startsWith('n') && pid != null) {
        final path = line.substring(1);
        final at = path.lastIndexOf('/');
        if (at > 0 && folders.contains(path.substring(0, at))) {
          (held[path.substring(at + 1)] ??= {}).add(pid);
        }
      }
    }
    return {
      for (final MapEntry(key: file, value: pids) in held.entries)
        file: pids.toList()..sort(),
    };
  }

  /// RAM available, in bytes, as Activity Monitor tells it: [total] less
  /// the memory it counts as used, the apps' (anonymous pages less those
  /// that can be purged), wired and compressed, of [pages], the VM's
  /// counts, each of [pageSize] bytes.
  static int availableOf({
    required int total,
    required int pageSize,
    required VmPages pages,
  }) {
    final used =
        (pages.internal - pages.purgeable + pages.wired + pages.compressor) *
        pageSize;
    return total - used < 0 ? 0 : total - used;
  }

  /// The arguments `KERN_PROCARGS2` gives in [bytes]: its count, then the
  /// program's path, the padding after it, and each argument, ended by a
  /// zero byte; then its environment, left out. Null for a buffer that
  /// holds fewer than its count says.
  ///
  /// Throws [FormatException] for an argument that isn't UTF-8.
  static List<String>? argumentsIn(Uint8List bytes) => switch (_spans(bytes)) {
    (:final arguments, end: _)? => [
      for (final (start, end) in arguments)
        utf8.decode(bytes.sublist(start, end)),
    ],
    null => null,
  };

  /// The value of [name] in the environment `KERN_PROCARGS2` gives in
  /// [bytes], its entries after its arguments ([argumentsIn]), as
  /// [variableIn] reads them (S628); null for none, or for a buffer that
  /// holds fewer arguments than its count says, as a program of the
  /// system's own gives another's process.
  static String? variableOfIn(Uint8List bytes, String name) =>
      switch (_spans(bytes)) {
        (arguments: _, :final end)? => variableIn(bytes, name, from: end),
        null => null,
      };

  /// Where each argument is in [bytes], what `KERN_PROCARGS2` gives, and
  /// where what follows them begins; null for a buffer that holds fewer
  /// than its count says.
  static ({List<(int, int)> arguments, int end})? _spans(Uint8List bytes) {
    if (bytes.length < 4) return null;
    final count = ByteData.sublistView(bytes).getInt32(0, Endian.host);
    var at = 4;
    while (at < bytes.length && bytes[at] != 0) {
      at++;
    }
    while (at < bytes.length && bytes[at] == 0) {
      at++;
    }
    final arguments = <(int, int)>[];
    for (var index = 0; index < count; index++) {
      final start = at;
      while (at < bytes.length && bytes[at] != 0) {
        at++;
      }
      if (at >= bytes.length) return null;
      arguments.add((start, at));
      at++;
    }
    return (arguments: arguments, end: at);
  }
}

/// The VM's page counts that RAM in use is made of (Mach's
/// `vm_statistics64`): the anonymous ones, those of them that can be
/// purged, the wired ones and those the compressor occupies.
typedef VmPages = ({int internal, int purgeable, int wired, int compressor});

/// A process's BSD info, of what libproc tells.
typedef _Bsd = ({
  int parent,
  int startSeconds,
  int startMicros,
  String name,
  bool zombie,
});

/// macOS's own calls, looked up in the process's libSystem at the first
/// use.
final class _Darwin {
  _Darwin() : _library = DynamicLibrary.process();

  final DynamicLibrary _library;

  late final _listPids = _library
      .lookupFunction<
        Int32 Function(Pointer<Void>, Int32),
        int Function(Pointer<Void>, int)
      >('proc_listallpids');
  late final _pidInfo = _library
      .lookupFunction<
        Int32 Function(Int32, Int32, Uint64, Pointer<Void>, Int32),
        int Function(int, int, int, Pointer<Void>, int)
      >('proc_pidinfo');
  late final _rusage = _library
      .lookupFunction<
        Int32 Function(Int32, Int32, Pointer<Void>),
        int Function(int, int, Pointer<Void>)
      >('proc_pid_rusage');
  late final _sysctl = _library
      .lookupFunction<
        Int32 Function(
          Pointer<Int32>,
          Uint32,
          Pointer<Void>,
          Pointer<IntPtr>,
          Pointer<Void>,
          IntPtr,
        ),
        int Function(
          Pointer<Int32>,
          int,
          Pointer<Void>,
          Pointer<IntPtr>,
          Pointer<Void>,
          int,
        )
      >('sysctl');
  late final _sysctlByName = _library
      .lookupFunction<
        Int32 Function(
          Pointer<Uint8>,
          Pointer<Void>,
          Pointer<IntPtr>,
          Pointer<Void>,
          IntPtr,
        ),
        int Function(
          Pointer<Uint8>,
          Pointer<Void>,
          Pointer<IntPtr>,
          Pointer<Void>,
          int,
        )
      >('sysctlbyname');

  /// This task's send right to its host, which `host_statistics` asks:
  /// each `mach_host_self` adds a reference to it, so the reader takes one
  /// at its first reading and keeps it for its life.
  late final int _host = _library
      .lookupFunction<Uint32 Function(), int Function()>('mach_host_self')();
  late final _hostStatistics = _library
      .lookupFunction<
        Int32 Function(Uint32, Int32, Pointer<Int32>, Pointer<Uint32>),
        int Function(int, int, Pointer<Int32>, Pointer<Uint32>)
      >('host_statistics');
  late final _hostStatistics64 = _library
      .lookupFunction<
        Int32 Function(Uint32, Int32, Pointer<Int32>, Pointer<Uint32>),
        int Function(int, int, Pointer<Int32>, Pointer<Uint32>)
      >('host_statistics64');
  late final _timebase = _library
      .lookupFunction<
        Int32 Function(Pointer<Uint32>),
        int Function(Pointer<Uint32>)
      >('mach_timebase_info');
  late final _getuid = _library
      .lookupFunction<Uint32 Function(), int Function()>('getuid');
  late final _malloc = _library
      .lookupFunction<
        Pointer<Void> Function(IntPtr),
        Pointer<Void> Function(int)
      >('malloc');
  late final _free = _library
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free');

  /// Mach's absolute time, in nanoseconds: its numerator over its
  /// denominator.
  late final ({int numerator, int denominator}) _time = () {
    final info = _alloc<Uint32>(8);
    try {
      _timebase(info);
      return (numerator: info[0], denominator: info[1]);
    } finally {
      _free(info.cast());
    }
  }();

  /// The longest command line, `kern.argmax`.
  late final int _argMax = _byName('kern.argmax') ?? 1024 * 1024;

  /// The system's ticks a second, in which the CPUs' times count: CLK_TCK.
  static const _ticksASecond = 100;

  /// The flavors and sizes of what's read.
  static const _bsdInfo = 3, _bsdInfoSize = 136;
  static const _zombie = 5;
  static const _rusageV2 = 2, _rusageV2Size = 160;
  static const _cpuLoad = 3, _cpuLoadCount = 4;
  static const _vmInfo64 = 4, _vmInfo64Count = 38;

  Pointer<T> _alloc<T extends NativeType>(int bytes) {
    final pointer = _malloc(bytes);
    if (pointer == nullptr) throw StateError('malloc failed');
    return pointer.cast<T>();
  }

  int userId() => _getuid();

  List<int> pids() {
    final count = _listPids(nullptr, 0);
    if (count <= 0) return const [];
    final room = count + 64;
    final buffer = _alloc<Int32>(room * 4);
    try {
      final listed = _listPids(buffer.cast(), room * 4);
      return [
        for (var index = 0; index < listed && index < room; index++)
          if (buffer[index] > 0) buffer[index],
      ];
    } finally {
      _free(buffer.cast());
    }
  }

  _Bsd? bsd(int pid) {
    final buffer = _alloc<Uint8>(_bsdInfoSize);
    try {
      if (_pidInfo(pid, _bsdInfo, 0, buffer.cast(), _bsdInfoSize) !=
          _bsdInfoSize) {
        return null;
      }
      final view = buffer.asTypedList(_bsdInfoSize);
      final data = ByteData.sublistView(view);
      String text(int offset, int length) {
        final bytes = view.sublist(offset, offset + length);
        final end = bytes.indexOf(0);
        return utf8.decode(
          end < 0 ? bytes : bytes.sublist(0, end),
          allowMalformed: true,
        );
      }

      final name = text(64, 32);
      return (
        parent: data.getUint32(16, Endian.host),
        startSeconds: data.getUint64(120, Endian.host),
        startMicros: data.getUint64(128, Endian.host),
        name: name.isEmpty ? text(48, 16) : name,
        // Its status, SZOMB for a zombie.
        zombie: data.getUint32(4, Endian.host) == _zombie,
      );
    } finally {
      _free(buffer.cast());
    }
  }

  ProcessSample? sample(int pid) {
    final info = bsd(pid);
    if (info == null) return null;
    final buffer = _alloc<Uint8>(_rusageV2Size);
    try {
      if (_rusage(pid, _rusageV2, buffer.cast()) != 0) return null;
      final data = ByteData.sublistView(buffer.asTypedList(_rusageV2Size));
      int at(int field) => data.getUint64(field * 8, Endian.host);
      List<String>? command;
      try {
        command = arguments(pid);
      } on FormatException {
        command = null;
      }
      return ProcessSample(
        pid: pid,
        parent: info.parent,
        start: info.startSeconds * 1000000 + info.startMicros,
        name: info.name,
        memory: at(9),
        ticks: _ticks(at(2) + at(3)),
        childTicks: _ticks(at(12) + at(13)),
        command: command ?? const [],
        zombie: info.zombie,
      );
    } finally {
      _free(buffer.cast());
    }
  }

  /// [absolute], Mach's time, in the system's ticks.
  int _ticks(int absolute) =>
      absolute *
      _time.numerator ~/
      _time.denominator ~/
      (Duration.microsecondsPerSecond * 1000 ~/ _ticksASecond);

  List<String>? arguments(int pid) => switch (procargs(pid)) {
    final bytes? => MacReader.argumentsIn(bytes),
    null => null,
  };

  /// What `KERN_PROCARGS2` gives of process [pid]; null where it gives
  /// nothing.
  Uint8List? procargs(int pid) {
    final mib = _alloc<Int32>(12);
    final buffer = _alloc<Uint8>(_argMax);
    final size = _alloc<IntPtr>(8);
    try {
      mib[0] = 1; // CTL_KERN
      mib[1] = 49; // KERN_PROCARGS2
      mib[2] = pid;
      size.value = _argMax;
      if (_sysctl(mib, 3, buffer.cast(), size, nullptr, 0) != 0) return null;
      return Uint8List.fromList(buffer.asTypedList(size.value));
    } finally {
      _free(mib.cast());
      _free(buffer.cast());
      _free(size.cast());
    }
  }

  ({int busy, int total})? cpuTicks() {
    final info = _alloc<Int32>(_cpuLoadCount * 4);
    final count = _alloc<Uint32>(4);
    try {
      count.value = _cpuLoadCount;
      if (_hostStatistics(_host, _cpuLoad, info, count) != 0) return null;
      final ticks = info.cast<Uint32>();
      final [user, system, idle, nice] = [for (var i = 0; i < 4; i++) ticks[i]];
      return (busy: user + system + nice, total: user + system + idle + nice);
    } finally {
      _free(info.cast());
      _free(count.cast());
    }
  }

  VmPages? vmPages() {
    final info = _alloc<Int32>(_vmInfo64Count * 4);
    final count = _alloc<Uint32>(4);
    try {
      count.value = _vmInfo64Count;
      if (_hostStatistics64(_host, _vmInfo64, info, count) != 0) {
        return null;
      }
      final data = ByteData.sublistView(
        info.cast<Uint8>().asTypedList(_vmInfo64Count * 4),
      );
      int at(int offset) => data.getUint32(offset, Endian.host);
      return (
        internal: at(140),
        purgeable: at(88),
        wired: at(12),
        compressor: at(128),
      );
    } finally {
      _free(info.cast());
      _free(count.cast());
    }
  }

  int? memorySize() => _byName('hw.memsize');

  /// `kern.boottime`'s seconds: its `timeval`'s first 8 bytes, before its
  /// microseconds; null where it gives none.
  int? bootSeconds() => switch (_bytesByName('kern.boottime', 16)) {
    final bytes? when bytes.length >= 8 => ByteData.sublistView(
      bytes,
    ).getInt64(0, Endian.host),
    _ => null,
  };

  /// `kern.bootsessionuuid`, new at each boot, which a step of the clock
  /// leaves as it is; null where it gives none.
  String? bootSession() {
    final bytes = _bytesByName('kern.bootsessionuuid', 64);
    if (bytes == null) return null;
    final end = bytes.indexOf(0);
    final text = utf8.decode(
      end < 0 ? bytes : bytes.sublist(0, end),
      allowMalformed: true,
    );
    return text.isEmpty ? null : text;
  }

  int? cpus() => _byName('hw.logicalcpu');

  int? pageSize() => _byName('hw.pagesize');

  /// The number `sysctlbyname` gives for [name], 4 or 8 bytes; null where
  /// it gives none.
  int? _byName(String name) {
    final bytes = _bytesByName(name, 8);
    if (bytes == null) return null;
    final data = ByteData.sublistView(bytes);
    return switch (bytes.length) {
      4 => data.getUint32(0, Endian.host),
      8 => data.getUint64(0, Endian.host),
      _ => null,
    };
  }

  /// What `sysctlbyname` gives for [name], [capacity] bytes at most, as it
  /// sized it; null where it gives none.
  Uint8List? _bytesByName(String name, int capacity) {
    final bytes = utf8.encode(name);
    final key = _alloc<Uint8>(bytes.length + 1);
    final value = _alloc<Uint8>(capacity);
    final size = _alloc<IntPtr>(8);
    try {
      key.asTypedList(bytes.length + 1)
        ..setAll(0, bytes)
        ..[bytes.length] = 0;
      size.value = capacity;
      if (_sysctlByName(key, value.cast(), size, nullptr, 0) != 0) return null;
      return Uint8List.fromList(value.asTypedList(size.value));
    } finally {
      _free(key.cast());
      _free(value.cast());
      _free(size.cast());
    }
  }
}
