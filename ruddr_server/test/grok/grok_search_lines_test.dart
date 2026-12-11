import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../transcripts/support/fixtures.dart';

/// A Grok call's line reads its own words (L388; shell.md, *A call leads
/// with its kind's icon*): a search's, its grepToolCall's or its
/// globToolCall's, what it looked for, never the folder it looked in, as
/// Claude's Grep and Glob read their pattern; a call that writes a file,
/// that file, as before (L277). Through Grok's adapter, on its kit's
/// recordings.
void main() {
  /// The calls [entries] draw, each line's in order.
  List<ChatItem> callsIn(Iterable<TranscriptEntry> entries) => [
    for (final entry in entries)
      if (entry case ItemEntry(:final item, :final after))
        for (final each in [item, ...after])
          if (each.kind == ChatItemKind.toolCall) each,
  ];

  group(
    'Given Grok\'s recorded search turn (search.jsonl, S424), which found kiwi with its grep tool and plum.txt by name with its glob tool, each in /tmp/hc.FPTOWI/work,',
    () {
      group('when its lines are read,', () {
        late List<ChatItem> calls;

        setUpAll(() {
          calls = callsIn(entriesOf(const GrokAdapter(), 'grok/search.jsonl'));
        });

        test(
          'then its grepToolCall\'s line reads its pattern, kiwi, and names no file, nor the folder it searched.',
          () {
            final grep = calls.singleWhere(
              (call) => call.toolAsCalled == 'grepToolCall',
            );

            expect((grep.toolSummary, grep.toolFiles), ('kiwi', null));
          },
        );

        test(
          'then its globToolCall\'s line reads its glob pattern, **/plum.txt, and names no file, nor the folder it searched.',
          () {
            final glob = calls.singleWhere(
              (call) => call.toolAsCalled == 'globToolCall',
            );

            expect((glob.toolSummary, glob.toolFiles), ('**/plum.txt', null));
          },
        );
      });
    },
  );

  group(
    'Given Grok\'s recorded files turn (files.jsonl, S387), which wrote, edited and deleted notes.txt with its file tools,',
    () {
      /// The file the turn wrote, edited and deleted, where its probe ran.
      const notes =
          '/tmp/claude-1000/-home-someone-code-ruddr-server2/9fc9cf90-e942-4f30-bc66-1ca7db8d7eba/scratchpad/s387probe/work/notes.txt';

      group('when its lines are read,', () {
        late List<ChatItem> written;

        setUpAll(() {
          written = [
            for (final call in callsIn(
              entriesOf(const GrokAdapter(), 'grok/files.jsonl'),
            ))
              if (call.toolAsCalled == 'editToolCall' ||
                  call.toolAsCalled == 'deleteToolCall')
                call,
          ];
        });

        test(
          'then each of its editToolCall and deleteToolCall lines reads notes.txt, its path, as before.',
          () {
            expect(
              [for (final call in written) call.toolSummary],
              [notes, notes, notes],
            );
          },
        );

        test(
          'then each of its editToolCall and deleteToolCall lines names notes.txt as its file, as before.',
          () {
            expect(
              [for (final call in written) call.toolFiles],
              [
                [notes],
                [notes],
                [notes],
              ],
            );
          },
        );
      });
    },
  );
}
