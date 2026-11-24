import 'dart:io';
import 'dart:typed_data';

import 'package:ruddr_server/src/machine/memory_log.dart';

/// Prints its own memory's line, as the server's log says it (S158), built
/// as the installed server is, AOT, for a test to read, while it holds
/// what it's given:
///
/// `memory_line <MiB in its Dart heap> <a file it reads outside it>`
///
/// Exits 0 once it printed the line with both still held.
Future<void> main(List<String> args) async {
  final [inHeapMib, path] = args;
  final size = int.parse(inHeapMib) << 20;
  final inHeap = Uint8List(size)..fillRange(0, size, 1);
  // A file's read lands outside the heap, as its external size.
  final file = await File(path).open();
  final outside = await file.read(await file.length());
  await file.close();
  stdout.writeln(MemoryLog.lineOf(memoryNow()));
  // Both used after the line, so neither goes before it's read.
  exit(inHeap.last == 1 && outside.isNotEmpty ? 0 : 1);
}
