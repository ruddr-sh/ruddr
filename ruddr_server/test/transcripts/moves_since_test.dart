import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:ruddr_server/src/transcripts/transcript_place.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/agent_moves.dart';

// What a chat's transcripts tell since a place among them, once the chat
// left an agent and came back to it (S674; S648): stretch by stretch, in the
// order they came.

DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

/// What [moves]' chat's transcripts tell since [after]: the messages, in
/// their order.
Future<List<String?>> saidSince(AgentMoves moves, TranscriptPlace after) async {
  final events = await moves.service.readSince(moves.chat.id!, after: after);
  return [
    for (final event in events)
      if (event is TailItems)
        for (final item in event.items)
          if (item.kind
              case ChatItemKind.userText || ChatItemKind.assistantText)
            item.text,
  ];
}

void main() {
  withServerpod(
    'What a chat there and back tells since',
    (builder, _) {
      group(
        'Given a chat on Claude, which said "Two files.", then on Codex, which said "The parser is fine.", then back on Claude\'s session, which said "They pass.",',
        () {
          late AgentMoves moves;
          late int asked;
          late int left;

          setUpAll(() async {
            moves = await AgentMoves.start(
              builder,
              agent: AgentKind.claude,
              createdAt: at(0),
            );
            await moves.writes('s-1', [
              claudePrompt('p1', 'Count the files.', at(1)),
            ]);
            asked = await File(moves.pathOf('s-1')).length();
            await moves.writes('s-1', [
              claudeReply('r1', 'Two files.', at(2), tokens: 9),
              claudeTurnEnd('e1', at(2)),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'startup',
              at: at(1),
            );
            moves.movesTo(AgentKind.codex);
            await moves.writes('c-1', [
              codexPrompt('q1', 'Check the parser.', at(10)),
              codexReply('a1', 'The parser is fine.', at(11)),
              codexTurnEnd(at(11)),
            ]);
            await moves.labels(
              AgentKind.codex,
              'c-1',
              source: 'startup',
              at: at(10),
            );
            moves.movesTo(AgentKind.claude);
            left = await File(moves.pathOf('s-1')).length();
            await moves.service.goesOn(
              moves.chat.id!,
              's-1',
              from: left,
              at: at(19),
            );
            await moves.writes('s-1', [
              claudePrompt('p2', 'And the tests?', at(20)),
              claudeReply('r2', 'They pass.', at(21), tokens: 9),
              claudeTurnEnd('e2', at(21)),
            ]);
            await moves.labels(
              AgentKind.claude,
              's-1',
              source: 'resume',
              at: at(20),
            );
          });

          test(
            'when what came since your first message is read, '
            'then it is each agent\'s words after it, once each, in the order they came.',
            () async {
              final said = await saidSince(
                moves,
                TranscriptPlace.readTo(moves.pathOf('s-1'), asked),
              );

              expect(said, [
                'Two files.',
                'Check the parser.',
                'The parser is fine.',
                'And the tests?',
                'They pass.',
              ]);
            },
          );

          test(
            'when what came since Claude was back, before it wrote, is read, '
            'then it is what was said on it since alone.',
            () async {
              final said = await saidSince(
                moves,
                TranscriptPlace.readTo(moves.pathOf('s-1'), left),
              );

              expect(said, ['And the tests?', 'They pass.']);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
