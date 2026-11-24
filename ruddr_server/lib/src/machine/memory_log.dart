import 'dart:async';
import 'dart:ffi';
import 'dart:io';

/// The Dart heap of the server's isolates, in bytes (S158): what their
/// objects take, what the VM holds for them, and what lives outside it on
/// their behalf, such as a typed list's bytes.
typedef DartHeap = ({int used, int capacity, int external});

/// The server's memory at one time (S158): its resident memory, as the
/// system counts it, and its Dart heap, null where the VM it runs on gives
/// none.
typedef MemoryFigures = ({int resident, DartHeap? heap});

/// The server's memory, a line in its log every [every] (S158): its
/// resident memory, its Dart heap's used and capacity, and the heap's
/// external size, so that a day of lines tells growth from a working set.
/// The first comes [every] after [start].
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
  /// `resident 1012 MB, Dart heap 640 MB used of 702 MB, external 38 MB`.
  static String lineOf(MemoryFigures figures) {
    String mb(int bytes) => '${(bytes / (1 << 20)).round()} MB';
    final heap = figures.heap;
    return [
      'resident ${mb(figures.resident)}',
      if (heap == null)
        'Dart heap unknown'
      else ...[
        'Dart heap ${mb(heap.used)} used of ${mb(heap.capacity)}',
        'external ${mb(heap.external)}',
      ],
    ].join(', ');
  }
}

/// This process's memory now: its resident set, as
/// [ProcessInfo.currentRss] reads it, and its isolates' heap, as
/// [dartHeapOf] reads it from its own VM.
MemoryFigures memoryNow() =>
    (resident: ProcessInfo.currentRss, heap: _ownHeap?.call());

final _ownHeap = dartHeapOf(DynamicLibrary.process());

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
