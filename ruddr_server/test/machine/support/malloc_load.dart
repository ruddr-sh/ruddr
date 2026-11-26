import 'dart:ffi';
import 'dart:io';

import 'package:ruddr_server/src/machine/memory_log.dart';

/// Sets glibc's allocator as the server's start sets it, [installed] or a
/// development run (S196), then frees large buffers the way that left the
/// installed server's memory behind (S188), and prints its memory's line,
/// as the server's log says it, built as the installed server is, AOT, for
/// a test to read; what the start logged goes to its error output:
///
/// `malloc_load installed|development <blocks> <MiB a block>`
///
/// One block of twice that size is freed first, which raises glibc's own
/// threshold over the blocks; then the blocks are taken one after another,
/// and every other one is freed, the first among them, so that each block
/// freed lies between two kept and none merges back into the free end of
/// its arena.
void main(List<String> args) {
  final [mode, count, mib] = args;
  setAllocator(installed: mode == 'installed', log: stderr.writeln);
  final library = DynamicLibrary.process();
  final malloc = library
      .lookupFunction<
        Pointer<Void> Function(Size),
        Pointer<Void> Function(int)
      >(
        'malloc',
      );
  final free = library
      .lookupFunction<
        Void Function(Pointer<Void>),
        void Function(Pointer<Void>)
      >(
        'free',
      );
  final size = int.parse(mib) << 20;
  free(malloc(2 * size));
  final blocks = [for (var i = 0; i < int.parse(count); i++) malloc(size)];
  for (var i = 0; i < blocks.length; i += 2) {
    free(blocks[i]);
  }
  stdout.writeln(MemoryLog.lineOf(memoryNow()));
}
