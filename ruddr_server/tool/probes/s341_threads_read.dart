// S341: what the file reads of one read of a chat's decision lines cost,
// as DecisionService.chatLinesOf reads them (decision_service.dart:1633):
// each decision's thread file read whole and parsed, 32 at once
// (_eachRead), for [count] made-up threads of [lines] lines in all,
// [bytes] bytes in all. It leaves out what chatLinesOf does after: its
// cards, its entries' filtering and the pages' lines. Prints times only.
//
//   dart run tool/probes/s341_threads_read.dart 360 1653 290000
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/decisions/thread_file.dart';

Future<void> main(List<String> args) async {
  final [count, lines, bytes] = [for (final arg in args) int.parse(arg)];
  final folder = await Directory.systemTemp.createTemp('s341-threads.');
  try {
    // [lines] lines in all, spread over the files, the first ones a line
    // more; each line padded so that they hold [bytes] in all.
    final perLine = bytes ~/ lines;
    String line(int width) =>
        jsonEncode({'kind': 'note', 'id': 'n', 'text': ''}).replaceFirst(
          '"text":""',
          '"text":"${'w' * (width - 37).clamp(1, 1 << 20)}"',
        );
    var written = 0;
    var bytesWritten = 0;
    final files = <ThreadFile>[];
    for (var n = 0; n < count; n++) {
      final mine = lines ~/ count + (n < lines % count ? 1 : 0);
      final text = '${List.filled(mine, line(perLine)).join('\n')}\n';
      final file = File('${folder.path}/$n.jsonl')..writeAsStringSync(text);
      written += mine;
      bytesWritten += text.length;
      files.add(ThreadFile(file.path));
    }
    final took = <int>[];
    for (var run = 0; run < 11; run++) {
      final watch = Stopwatch()..start();
      for (var start = 0; start < files.length; start += 32) {
        await Future.wait([
          for (final file in files.skip(start).take(32)) file.read(),
        ]);
      }
      took.add(watch.elapsedMicroseconds);
    }
    took.sort();
    // ignore: avoid_print
    print(
      'S341 threads=$count lines=$written bytes=$bytesWritten '
      'read=${took[5] / 1000}ms',
    );
  } finally {
    await folder.delete(recursive: true);
  }
}
