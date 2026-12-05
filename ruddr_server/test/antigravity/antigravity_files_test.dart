import 'dart:convert';

import 'package:ruddr_server/src/antigravity/antigravity_adapter.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';

/// Antigravity's file calls carry their files, as Claude's and Codex's do
/// (S290; L272): a call that names a file by its path, agy's `read_file`,
/// marks that path as its file, which leads its line, its whole path in the
/// tip; a call that names none marks no file.
void main() {
  /// Each call on the newest page of [recording], agy's kit's, as a page
  /// reads it: its tool, and the files it marks.
  Future<List<(String?, List<String>?)>> pagedCalls(String recording) async {
    final page = await const TranscriptPager(adapter: AntigravityAdapter())
        .page([
          TranscriptFile(
            key: 'agy',
            path: Kit.named('antigravity').path(recording),
          ),
        ]);
    return [
      for (final item in page.items)
        if (item.kind == ChatItemKind.toolCall) (item.toolName, item.toolFiles),
    ];
  }

  /// The `Path` each `read_file` call of [recording], agy's kit's, names,
  /// as agy recorded it (L336): what a re-recording changes with it.
  List<String> pathsReadIn(String recording) => [
    for (final line in Kit.named('antigravity').lines(recording))
      if (jsonDecode(line) case {'tool_calls': final List<Object?> calls})
        for (final call in calls)
          if (call case {
            'name': 'read_file',
            'args': {'Path': final String path},
          })
            path,
  ];

  group(
    'Given S259\'s probe conversation, whose calls read its folder `work` and the image `work/red.png` by their paths, and run commands, a subagent and a workflow,',
    () {
      const work =
          '/tmp/claude-1000/-home-someone-code-ruddr-server2/'
          '9fc9cf90-e942-4f30-bc66-1ca7db8d7eba/scratchpad/s259/work';

      group('when a page reads it,', () {
        late List<(String?, List<String>?)> calls;

        setUpAll(() async {
          calls = await pagedCalls('transcripts/probe.jsonl');
        });

        test(
          'then each of its reads carries the path it read as its file, `work`\'s and then `red.png`\'s.',
          () {
            expect(
              [
                for (final (tool, files) in calls)
                  if (tool == 'read') files,
              ],
              [
                [work],
                ['$work/red.png'],
              ],
            );
          },
        );

        test('then each of its other calls carries no file.', () {
          expect(
            [
              for (final call in calls)
                if (call.$1 != 'read') call,
            ],
            [
              ('command', null),
              ('command', null),
              ('invoke_subagent', null),
              ('run_workflow', null),
              ('command', null),
              ('command', null),
              ('command', null),
              ('command', null),
            ],
          );
        });
      });
    },
  );

  test(
    'Given S259\'s image turn, whose one call reads the image you sent by the path it records, '
    'when a page reads it, '
    'then its read carries that image\'s path as its file.',
    () async {
      final recorded = pathsReadIn('transcripts/image.jsonl').single;

      final calls = await pagedCalls('transcripts/image.jsonl');

      expect(
        [
          for (final (tool, files) in calls)
            if (tool == 'read') files,
        ],
        [
          [recorded],
        ],
      );
    },
  );
}
