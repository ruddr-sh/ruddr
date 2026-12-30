import 'dart:async';
import 'dart:ffi';
import 'dart:io';
import 'dart:isolate';
import 'dart:math' as math;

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
/// tell what the server uses from what the allocator kept; and where the
/// installed server's [trims] return what glibc holds free (S214), what
/// they returned since the line before. The first comes [every] after
/// [start].
final class MemoryLog {
  MemoryLog({
    required this.log,
    this.every = const Duration(hours: 1),
    MemoryFigures Function()? read,
    this.trims,
  }) : read = read ?? memoryNow;

  /// Where each line goes.
  final void Function(String line) log;

  /// How often a line is logged.
  final Duration every;

  /// The server's memory now, as [memoryNow] reads it.
  final MemoryFigures Function() read;

  /// What returns the memory glibc holds free (S214), whose returns each
  /// line says; null where nothing does.
  final AllocatorTrims? trims;

  Timer? _timer;

  /// Logs a line every [every].
  void start() {
    _timer ??= Timer.periodic(
      every,
      (_) => log(lineOf(read(), returned: trims?.takeReturned())),
    );
  }

  /// Logs no more lines.
  void close() => _timer?.cancel();

  /// [figures] as its line says them, in whole MB of 2^20 bytes:
  /// `resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB,
  /// glibc 30 MB in use, 520 MB held free, arenas 548 MB`, with no glibc
  /// figures where glibc isn't the allocator; then what the trims
  /// [returned] since the line before (S214), `returned 480 MB`, where any
  /// ran. glibc's held free counts the blocks it returned too: a trim gives
  /// back their pages and keeps them on its free lists.
  static String lineOf(MemoryFigures figures, {int? returned}) {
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
      if (returned != null) 'returned ${mb(returned)}',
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
/// system, and says so in [log]; and answers its [AllocatorTrims], which
/// return what glibc holds free every [AllocatorTrims.installedEvery] once
/// started (S214), and says that too. Its own path can't do either alone:
/// Dart's I/O threads and Serverpod's sqlite pool, which runs every query
/// in an `Isolate.run`, spread the buffers over threads the server doesn't
/// own, each with an arena of its own (S188), and no path of the server's
/// frees what those arenas hold. A development run's, and a test's, stays
/// as glibc sets it, with no trims, and so does a process the server
/// starts, as nothing goes in its environment. Where [library], this
/// process's own unless given, holds no glibc, as on a Mac, nothing is set
/// and there are no trims.
AllocatorTrims? setAllocator({
  required bool installed,
  required void Function(String line) log,
  DynamicLibrary? library,
}) {
  if (!installed) return null;
  final glibc = _glibcOf(library ?? DynamicLibrary.process());
  if (glibc == null) return null;
  if (glibc.mallopt(_mMmapThreshold, installedMmapThreshold) == 1) {
    log('glibc\'s mmap threshold held at ${installedMmapThreshold >> 10} KB');
  }
  log(
    'glibc\'s free memory returned every '
    '${AllocatorTrims.installedEvery.inMinutes} minutes',
  );
  return AllocatorTrims(trim: () => Isolate.run(_trimGlibc));
}

/// Has this process's glibc give back the pages of every arena's free blocks
/// (`malloc_trim`), and answers by how much its resident memory fell over it.
int _trimGlibc() {
  final before = ProcessInfo.currentRss;
  _glibcOf(DynamicLibrary.process())?.mallocTrim(0);
  return math.max(0, before - ProcessInfo.currentRss);
}

/// Returns the memory glibc holds free to the system every [every] once
/// [start]ed (S214): glibc gives back only what lies at its arenas' tops,
/// and the blocks still in use, spread over the arenas of many threads,
/// hold their tops, so what's freed under them stays resident until
/// `malloc_trim` gives back its pages. What each returned adds up until
/// [takeReturned].
///
/// The installed server's go off its loop, each in an isolate of its own
/// (S868): glibc trims its arenas one after another, holding each as it does,
/// whichever thread asks.
final class AllocatorTrims {
  AllocatorTrims({required this.trim, this.every = installedEvery});

  /// How often the installed server's trims run: each takes under a third
  /// of a millisecond per MB held free (S214's probe), about 0.15 s at the
  /// 545 MB the installed server held.
  static const installedEvery = Duration(minutes: 10);

  /// Returns what glibc holds free now, and answers how much resident memory
  /// that gave back, in bytes.
  final Future<int> Function() trim;

  /// How often it trims.
  final Duration every;

  Timer? _timer;
  var _returned = 0;

  /// Trims every [every].
  void start() {
    _timer ??= Timer.periodic(every, (_) => trimNow().ignore());
  }

  /// Trims no more.
  void close() => _timer?.cancel();

  /// Trims now, done once what it returned is counted ([takeReturned]).
  Future<void> trimNow() async {
    final returned = await trim();
    _returned += returned;
  }

  /// What its trims returned since this was last asked, in bytes.
  int takeReturned() {
    final returned = _returned;
    _returned = 0;
    return returned;
  }
}

/// glibc's `mallopt` and `malloc_trim` in [library]; null when [library]
/// holds no glibc, whose own `gnu_get_libc_version` it has: another libc's
/// takes other settings.
({
  int Function(int setting, int value) mallopt,
  int Function(int pad) mallocTrim,
})?
_glibcOf(DynamicLibrary library) {
  try {
    library.lookup<NativeFunction<Pointer<Char> Function()>>(
      'gnu_get_libc_version',
    );
    return (
      mallopt: library
          .lookupFunction<Int Function(Int, Int), int Function(int, int)>(
            'mallopt',
          ),
      mallocTrim: library.lookupFunction<Int Function(Size), int Function(int)>(
        'malloc_trim',
      ),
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
