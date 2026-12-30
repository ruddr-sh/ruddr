import 'dart:ffi';
import 'dart:io';

import 'package:ruddr_server/src/machine/memory_log.dart';

/// Sets glibc's allocator as the server's start sets it, [installed] or a
/// development run (S214), then frees small blocks the way that left the
/// installed server's memory held free: built as the installed server is,
/// AOT, for a test to read. It takes the blocks one after another, writes
/// each, as a buffer is written, and frees all but one in 32, the last
/// among those kept, so that the blocks it keeps hold its arena's top and
/// glibc gives back nothing on its own. It prints its resident memory then,
/// `resident before <bytes>`; returns what glibc holds free, where its start
/// set trims; and prints its memory's line, as the server's log says it.
/// What the start logged goes to its error output:
///
/// `trim_load installed|development <blocks> <KiB a block>`
Future<void> main(List<String> args) async {
  final [mode, count, kib] = args;
  final trims = setAllocator(
    installed: mode == 'installed',
    log: stderr.writeln,
  );
  final library = DynamicLibrary.process();
  final malloc = library
      .lookupFunction<
        Pointer<Void> Function(Size),
        Pointer<Void> Function(int)
      >('malloc');
  final free = library
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >('free');
  final size = int.parse(kib) << 10;
  final blocks = [for (var i = 0; i < int.parse(count); i++) malloc(size)];
  for (final block in blocks) {
    block.cast<Uint8>().asTypedList(size).fillRange(0, size, 1);
  }
  for (var i = 0; i < blocks.length; i++) {
    if (i % 32 != 31) free(blocks[i]);
  }
  stdout.writeln('resident before ${ProcessInfo.currentRss}');
  await trims?.trimNow();
  stdout.writeln(
    MemoryLog.lineOf(memoryNow(), returned: trims?.takeReturned()),
  );
}
