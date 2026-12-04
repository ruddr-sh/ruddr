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
    'Given S259\'s image turn, whose one call reads the image you sent by its path, '
    'when a page reads it, '
    'then its read carries that image\'s path as its file.',
    () async {
      final calls = await pagedCalls('transcripts/image.jsonl');

      expect(
        [
          for (final (tool, files) in calls)
            if (tool == 'read') files,
        ],
        [
          [
            '/home/someone/code/ruddr-s259/.ruddr/scratch/'
                'tmp-run.NIhgW8/hc.MGKWHG/images/1/'
                '20261130T104827.040Z-square.png',
          ],
        ],
      );
    },
  );
}
