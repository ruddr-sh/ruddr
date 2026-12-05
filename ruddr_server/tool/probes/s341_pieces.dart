import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';

// S341: the tail's start and six pages back on one transcript, read in
// place, through the server's own reader (docs/probes/s341-chat-loading.md,
// run A). Prints times and counts only.
//
//   dart run tool/probes/s341_pieces.dart <transcript>
// ignore_for_file: avoid_print
Future<void> main(List<String> args) async {
  final path = args.single;
  final size = File(path).lengthSync();
  print('size ${(size / 1e6).toStringAsFixed(1)} MB');
  final watch = Stopwatch()..start();
  final tail = ChatTail(adapter: const ClaudeAdapter(), key: 'k', path: path);
  await tail.ready;
  print('tail ready ${watch.elapsedMilliseconds} ms');
  await tail.close();
  final pager = TranscriptPager(adapter: const ClaudeAdapter());
  final files = [TranscriptFile(key: 'k', path: path)];
  PagePosition? before;
  for (var n = 0; n < 6; n++) {
    watch.reset();
    final page = await pager.page(files, before: before);
    print(
      'page $n ${watch.elapsedMilliseconds} ms, ${page.items.length} items, '
      'ends at ${page.before?.offset}',
    );
    before = page.before;
    if (before == null) break;
  }
}
