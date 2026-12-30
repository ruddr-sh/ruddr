import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/claude/claude_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart'
    show ChatItem, ChatItemKind;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart' show claudeReply;
import 'support/fixtures.dart';

/// Where a chat's newest page begins as its transcript grows (S824): where
/// its record alone says, so that one kept as it grew, told by [PageStart]
/// when to be built again, begins where one read anew does.

/// A line of its record that draws nothing, [size] bytes long or so.
String unseenLine(int n, {required int size}) =>
    jsonEncode({'type': 'progress', 'uuid': 'unseen-$n', 'x': 'x' * size});

/// Reply [n], of [size] letters.
String replyLine(int n, {required int size}) => _reply(n, 'x' * size);

String _reply(int n, String text) => claudeReply(
  'reply-$n',
  text,
  DateTime.utc(2026, 12, 20, 9, 0, n),
  tokens: 2000,
);

/// A page of the transcript at [path], kept from its end at the first [grew]
/// on, and built again each time its [PageStart] says one read now begins
/// elsewhere, as a chat's kept page is.
final class KeptPage {
  KeptPage(this.pager, this.path);

  final TranscriptPager pager;
  final String path;

  late TranscriptPage _built;
  PageStart? _start;

  /// The items it holds, and how often it was built again.
  final items = <ChatItem>[];
  var builtAgain = 0;

  /// Where it begins: its oldest item, and the line the page before it ends
  /// at.
  (String?, int?) get begins => (items.firstOrNull?.id, _built.before?.offset);

  /// Takes that the transcript goes on with [lines].
  Future<void> grows(List<String> lines) async {
    final file = File(path);
    final from = file.existsSync() ? file.lengthSync() : 0;
    await appendLines(path, lines);
    final start = _start;
    if (start == null) return _build();
    // What its tail tells of them: the items they draw.
    final told = await TranscriptPager(
      adapter: pager.adapter,
      window: pager.window,
      maxWindow: pager.maxWindow,
      minItems: 1 << 30,
    ).page([TranscriptFile(key: 'session', path: path, from: from)]);
    start.readTo(file.lengthSync());
    for (final item in told.items) {
      items.add(item);
      start.added();
    }
    if (!start.moved(items, atStart: _built.before == null)) return;
    builtAgain++;
    await _build();
  }

  Future<void> _build() async {
    final to = File(path).lengthSync();
    _built = await pager.page([
      TranscriptFile(key: 'session', path: path),
    ], newestTo: to);
    _start = _built.start;
    items
      ..clear()
      ..addAll(_built.items);
  }

  /// Where a page read now begins, as [begins] says it.
  Future<(String?, int?)> readAnew() async {
    final page = await pager.page([
      TranscriptFile(key: 'session', path: path),
    ]);
    return (page.items.firstOrNull?.id, page.before?.offset);
  }
}

void main() {
  group(
    'Given a kept page of a transcript, its pages five items at least, read in windows of 1 KB, scanning 8 KB at most, no line of more than 4 KB read,',
    () {
      late KeptPage kept;
      late List<(String?, int?)> begins;
      late List<(String?, int?)> anew;

      setUp(() async {
        kept = KeptPage(
          const TranscriptPager(
            adapter: ClaudeAdapter(),
            window: 1024,
            maxWindow: 4096,
            minItems: 5,
            maxScan: 8 * 1024,
            lookAhead: 512,
          ),
          '${(await scratchFolder()).path}/session.jsonl',
        );
        begins = [];
        anew = [];
      });

      /// Grows the transcript by each of [writes], noting where the page
      /// kept and one read then begin after each.
      Future<void> growsBy(Iterable<List<String>> writes) async {
        for (final lines in writes) {
          await kept.grows(lines);
          begins.add(kept.begins);
          anew.add(await kept.readAnew());
        }
      }

      test(
        'when its agent writes 200 replies of up to 300 letters, one at a time, '
        'then after each it begins where a page read anew does.',
        () async {
          await growsBy([
            for (var n = 0; n < 200; n++) [replyLine(n, size: n * 37 % 300)],
          ]);

          expect(begins, anew);
        },
      );

      test(
        'when its agent writes 200 replies in writes of one to seven, '
        'then after each write it begins where a page read anew does.',
        () async {
          var n = 0;
          await growsBy([
            for (var write = 0; n < 200; write++)
              [
                for (var line = 0; line <= write * 5 % 7; line++)
                  replyLine(n++, size: n * 37 % 300),
              ],
          ]);

          expect(begins, anew);
        },
      );

      test(
        'when its agent writes 200 replies, every ninth longer than two windows, and every fiftieth longer than a line it reads, '
        'then after each it begins where a page read anew does.',
        () async {
          await growsBy([
            for (var n = 0; n < 200; n++)
              [
                replyLine(
                  n,
                  size: n % 50 == 49
                      ? 6000
                      : n % 9 == 8
                      ? 2500
                      : n * 37 % 300,
                ),
              ],
          ]);

          expect(begins, anew);
        },
      );

      test(
        'when its agent writes twenty replies, then 24 KB of lines that draw nothing, and twenty more, '
        'then after each line it begins where a page read anew does.',
        () async {
          await growsBy([
            for (var n = 0; n < 20; n++) [replyLine(n, size: 100)],
            for (var n = 0; n < 80; n++) [unseenLine(n, size: 260)],
            for (var n = 20; n < 40; n++) [replyLine(n, size: 100)],
          ]);

          expect(begins, anew);
        },
      );

      test(
        'when its agent writes 200 replies of a hundred letters, three or so to a window, '
        'then it\'s built again once a window at most, never once a page\'s items.',
        () async {
          await growsBy([
            for (var n = 0; n < 200; n++) [replyLine(n, size: 100)],
          ]);

          final windows = File(kept.path).lengthSync() ~/ 1024;
          expect(kept.builtAgain, inInclusiveRange(1, windows));
        },
      );

      test(
        'when its agent writes a reply of 200 bytes and one of 4,050, which ends just past a window\'s start, '
        'then the page holds both, the long one read whole.',
        () async {
          await growsBy([
            [
              lineOf(200, (text) => _reply(1, text)),
              lineOf(4050, (text) => _reply(2, text)),
            ],
          ]);

          expect(
            [for (final item in kept.items) (item.id, item.kind)],
            [
              ('reply-1', ChatItemKind.assistantText),
              ('reply-2', ChatItemKind.assistantText),
            ],
          );
        },
      );
    },
  );
}
