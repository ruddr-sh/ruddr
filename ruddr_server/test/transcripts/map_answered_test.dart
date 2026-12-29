import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_map.dart' show MapRead;
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/slow_disk.dart';
import 'support/agent_moves.dart';
import 'support/fixtures.dart' show scratchFolder;

/// A chat's map is answered once it's cut, and its file written after
/// (S820): only its next cut waits for the disk, and a server stopped
/// before it was written cuts the same again.
void main() {
  withServerpod(
    'A map answered before it\'s written',
    (builder, _) {
      /// Your message and its reply in turn [n], at that minute.
      List<String> turnOf(int n) => [
        claudePrompt('p$n', 'Question $n.', DateTime.utc(2026, 12, 27, 9, n)),
        claudeReply(
          'r$n',
          'Answer $n.',
          DateTime.utc(2026, 12, 27, 9, n),
          tokens: 1000,
        ),
        claudeTurnEnd('e$n', DateTime.utc(2026, 12, 27, 9, n)),
      ];

      /// [map]'s stretches and days, as text.
      List<String> partsOf(ChatMap map) => [
        for (final stretch in map.stretches) jsonEncode(stretch.toJson()),
        for (final day in map.days) jsonEncode(day.toJson()),
      ];

      group(
        'Given a chat of six turns, its pages of two items, and a disk that takes nothing of its map\'s file,',
        () {
          late AgentMoves moves;
          late SlowDisk disk;
          late File file;

          setUp(() async {
            final maps = (await scratchFolder()).path;
            moves = await AgentMoves.start(
              builder,
              agent: AgentKind.claude,
              createdAt: DateTime.utc(2026, 12, 27),
              maps: maps,
              pager: (adapter) =>
                  TranscriptPager(adapter: adapter, minItems: 2),
            );
            await moves.writes('s-1', [
              for (var n = 1; n <= 6; n++) ...turnOf(n),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: DateTime.utc(2026, 12, 27, 9),
            );
            file = File('$maps/${moves.chat.id}.json');
            disk = SlowDisk({'${file.path}.new'});
            addTearDown(disk.answer);
          });

          test(
            'when its map is asked for, '
            'then it comes whole, its file still unwritten.',
            () async {
              final (:map, :read, took: _) = await disk.run(
                () => moves.service.mapRead(moves.chat.id!),
              );
              final written = file.existsSync();

              expect(
                [
                  read,
                  map.stretches.fold<int>(
                    0,
                    (sum, each) => sum + each.messages,
                  ),
                  written,
                ],
                [MapRead.cutAnew, 12, false],
              );
            },
          );

          test(
            'when its map is asked for, and a server starts in its place before it\'s written, '
            'then that one gives the same map.',
            () async {
              final map = await disk.run(
                () => moves.service.map(moves.chat.id!),
              );
              final after = await moves.mapStartedNow(onItsMaps: true);

              expect(partsOf(after), partsOf(map));
            },
          );

          test(
            'when its map is asked for, then again with six turns more as the disk takes it, '
            'then a server started after them has all twelve from its file.',
            () async {
              await disk.run(() => moves.service.map(moves.chat.id!));
              await moves.writes('s-1', [
                for (var n = 7; n <= 12; n++) ...turnOf(n),
              ]);
              final grown = disk.run(() => moves.service.map(moves.chat.id!));
              disk.answer();
              final map = await grown;
              await moves.service.close();
              final after = await moves.readStartedNow();

              expect(
                [after.read, partsOf(after.map)],
                [MapRead.kept, partsOf(map)],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
