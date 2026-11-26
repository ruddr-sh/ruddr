import 'dart:async';
import 'dart:ffi';
import 'dart:io';

/// The Dart heap of the server's isolates, in bytes (S158): what their
/// objects take, what the VM holds for them, and what lives outside it on
/// their behalf, such as a typed list's bytes.
typedef DartHeap = ({int used, int capacity, int external});

/// What glibc's allocator holds, in bytes, as its `mallinfo2` counts it
/// over all its arenas (S196): the blocks in use, in the arenas or mapped
/// on their own; the freed ones it holds in its arenas, not given back to
/// the system; and what its arenas took from the system, their blocks in use
/// and the freed ones together.
typedef MallocFigures = ({int inUse, int heldFree, int arenas});

/// The server's memory at one time (S158): its resident memory, as the
/// system counts it; its Dart heap, null where the VM it runs on gives
/// none; and what glibc's allocator holds (S196), null where glibc isn't
/// its allocator, as on a Mac.
typedef MemoryFigures = ({
  int resident,
  DartHeap? heap,
  MallocFigures? malloc,
});

/// The server's memory, a line in its log every [every] (S158): its
/// resident memory, its Dart heap's used and capacity, and the heap's
/// external size, so that a day of lines tells growth from a working set;
/// and where glibc is its allocator, what glibc holds (S196), so that they
/// tell what the server uses from what the allocator kept. The first comes
/// [every] after [start].
final class MemoryLog {
  MemoryLog({
    required this.log,
    this.every = const Duration(hours: 1),
    MemoryFigures Function()? read,
  }) : read = read ?? memoryNow;

  /// Where each line goes.
  final void Function(String line) log;

  /// How often a line is logged.
  final Duration every;

  /// The server's memory now, as [memoryNow] reads it.
  final MemoryFigures Function() read;

  Timer? _timer;

  /// Logs a line every [every].
  void start() {
    _timer ??= Timer.periodic(every, (_) => log(lineOf(read())));
  }

  /// Logs no more lines.
  void close() => _timer?.cancel();

  /// [figures] as its line says them, in whole MB of 2^20 bytes:
  /// `resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB,
  /// glibc 30 MB in use, 520 MB held free, arenas 548 MB`, with no glibc
  /// figures where glibc isn't the allocator.
  static String lineOf(MemoryFigures figures) {
    String mb(int bytes) => '${(bytes / (1 << 20)).round()} MB';
    final heap = figures.heap;
    final malloc = figures.malloc;
    return [
      'resident ${mb(figures.resident)}',
      if (heap == null)
        'Dart heap unknown'
      else ...[
        'Dart heap ${mb(heap.used)} used of ${mb(heap.capacity)}',
        'external ${mb(heap.external)}',
      ],
      if (malloc != null) ...[
        'glibc ${mb(malloc.inUse)} in use',
        '${mb(malloc.heldFree)} held free',
        'arenas ${mb(malloc.arenas)}',
      ],
    ].join(', ');
  }
}

/// This process's memory now: its resident set, as
/// [ProcessInfo.currentRss] reads it; its isolates' heap, as [dartHeapOf]
/// reads it from its own VM; and what its glibc holds, as [glibcMallocOf]
/// reads it.
MemoryFigures memoryNow() => (
  resident: ProcessInfo.currentRss,
  heap: _ownHeap?.call(),
  malloc: _ownMalloc?.call(),
);

final _ownHeap = dartHeapOf(DynamicLibrary.process());

final _ownMalloc = glibcMallocOf(DynamicLibrary.process());

/// The reader of the calling isolate's group's heap through [library]'s
/// metrics of the Dart VM (`dart_tools_api.h`), its new and its old space
/// together; null when [library] doesn't hold them. An AOT build, as the
/// installed server is, gives them too, where it leaves out the VM service
/// and its `getMemoryUsage`.
DartHeap Function()? dartHeapOf(DynamicLibrary library) {
  try {
    final group = library
        .lookupFunction<Pointer<Void> Function(), Pointer<Void> Function()>(
          'Dart_CurrentIsolateGroup',
        );
    int Function(Pointer<Void>) metric(String name) =>
        library.lookupFunction<
          Int64 Function(Pointer<Void>),
          int Function(Pointer<Void>)
        >('Dart_IsolateGroupHeap${name}Metric');
    final [
      newUsed,
      oldUsed,
      newCapacity,
      oldCapacity,
      newExternal,
      oldExternal,
    ] = [
      for (final figure in const ['Used', 'Capacity', 'External'])
        for (final space in const ['New', 'Old']) metric('$space$figure'),
    ];
    return () {
      final of = group();
      return (
        used: newUsed(of) + oldUsed(of),
        capacity: newCapacity(of) + oldCapacity(of),
        external: newExternal(of) + oldExternal(of),
      );
    };
  } on ArgumentError {
    return null;
  }
}

/// The reader of what glibc's allocator in [library] holds (S196), through
/// its `mallinfo2`, which glibc has had since 2.33; null when [library]
/// holds none, as the Mac's libc and musl hold none.
MallocFigures Function()? glibcMallocOf(DynamicLibrary library) {
  try {
    final info = library
        .lookupFunction<_MallInfo2 Function(), _MallInfo2 Function()>(
          'mallinfo2',
        );
    return () {
      final counts = info();
      return (
        inUse: counts.uordblks + counts.hblkhd,
        heldFree: counts.fordblks,
        arenas: counts.arena,
      );
    };
  } on ArgumentError {
    return null;
  }
}

/// The mmap threshold the installed server holds glibc at (S196): 128 KiB,
/// glibc's own first one. glibc raises its threshold each time a block
/// mapped on its own is freed, up to 32 MB, and serves every block under it
/// from its arenas, which keep the memory once the block is freed; held,
/// each block of 128 KiB or more is mapped on its own and given back to the
/// system when freed.
const installedMmapThreshold = 128 << 10;

/// glibc's allocator set for a server, [installed] or a development run
/// (S196): the installed server's holds its mmap threshold at
/// [installedMmapThreshold], so the large buffers it frees go back to the
/// system, and says so in [log]. Its own path can't do it alone: Dart's I/O
/// threads and Serverpod's sqlite pool, which runs every query in an
/// `Isolate.run`, spread the buffers over threads the server doesn't own,
/// each with an arena of its own (S188). A development run's, and a test's,
/// stays as glibc sets it, and so does a process the server starts, as
/// nothing goes in its environment. Where [library], this process's own
/// unless given, holds no glibc, as on a Mac, nothing is set.
void setAllocator({
  required bool installed,
  required void Function(String line) log,
  DynamicLibrary? library,
}) {
  if (!installed) return;
  final set = _malloptOf(library ?? DynamicLibrary.process());
  if (set != null && set(_mMmapThreshold, installedMmapThreshold) == 1) {
    log('glibc\'s mmap threshold held at ${installedMmapThreshold >> 10} KB');
  }
}

/// glibc's `mallopt` in [library]; null when [library] holds no glibc,
/// whose own `gnu_get_libc_version` it has: another libc's takes other
/// settings.
int Function(int setting, int value)? _malloptOf(DynamicLibrary library) {
  try {
    library.lookup<NativeFunction<Pointer<Char> Function()>>(
      'gnu_get_libc_version',
    );
    return library
        .lookupFunction<Int Function(Int, Int), int Function(int, int)>(
          'mallopt',
        );
  } on ArgumentError {
    return null;
  }
}

/// glibc's `M_MMAP_THRESHOLD`, as malloc.h names it.
const _mMmapThreshold = -3;

/// glibc's `struct mallinfo2` (malloc.h), every count a `size_t`.
final class _MallInfo2 extends Struct {
  /// What the arenas took from the system, bytes.
  @Size()
  external int arena;

  @Size()
  external int ordblks;

  @Size()
  external int smblks;

  @Size()
  external int hblks;

  /// What the blocks mapped on their own hold, bytes.
  @Size()
  external int hblkhd;

  @Size()
  external int usmblks;

  @Size()
  external int fsmblks;

  /// What the arenas' blocks in use hold, bytes.
  @Size()
  external int uordblks;

  /// What the arenas' freed blocks hold, bytes.
  @Size()
  external int fordblks;

  @Size()
  external int keepcost;
}
