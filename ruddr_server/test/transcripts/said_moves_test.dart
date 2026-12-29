import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show chatItem;
import 'package:ruddr_server/src/transcripts/said_files.dart';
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
import 'support/fixtures.dart';

// The said file of a chat that more than one agent had (S656;
// other-agents.md, *A chat moves to another agent*): each agent's words
// under its own name, whoever has the chat as the file is written, whole
// or topped up.

DateTime at(int minute) => DateTime.utc(2026, 12, 23, 15, minute);

/// The said files of [moves]' chat, in a folder of their own (mechanics
/// only).
Future<SaidFiles> saidOf(AgentMoves moves) async => SaidFiles(
  directory: '${(await scratchFolder()).path}/said',
  transcripts: moves.service,
);

/// What the chat's said file holds, each heading with its time left out,
/// as `**Claude**` for `**Claude, 14:02**` (mechanics only).
Future<String> untimedOf(SaidFiles said, AgentMoves moves) async =>
    (await File(said.pathOf(moves.chat.id!)).readAsString()).replaceAllMapped(
      RegExp(
        r'^\*\*(.+?), (?:\d+ [A-Z][a-z]+, )?\d\d:\d\d\*\*$',
        multiLine: true,
      ),
      (match) => '**${match[1]}**',
    );

/// A chat on Claude, whose session s-1 holds your [asked] at 15:01 UTC and
/// its [answered] at 15:02, and whose record holds [recorded] (mechanics
/// only).
Future<AgentMoves> onClaude(
  TestSessionBuilder builder, {
  required String asked,
  required String answered,
  List<ChatItem> recorded = const [],
}) async {
  final moves = await AgentMoves.start(
    builder,
    agent: AgentKind.claude,
    createdAt: at(0),
    recordedLines: (_) => recorded,
  );
  await moves.writes('s-1', [
    claudePrompt('p1', asked, at(1)),
    claudeReply('r1', answered, at(2), tokens: 9),
    claudeTurnEnd('e1', at(2)),
  ]);
  await moves.labels(AgentKind.claude, 's-1', source: 'startup', at: at(1));
  return moves;
}

/// [moves]' chat moves to Codex, whose session c-1 holds your [asked] at
/// 15:10 UTC and its [answered] at 15:11 (mechanics only).
Future<void> toCodex(
  AgentMoves moves, {
  required String asked,
  required String answered,
}) async {
  moves.movesTo(AgentKind.codex);
  await moves.writes('c-1', [
    codexPrompt('q1', asked, at(10)),
    codexReply('a1', answered, at(11)),
    codexTurnEnd(at(11)),
  ]);
  await moves.labels(AgentKind.codex, 'c-1', source: 'startup', at: at(10));
}

/// [moves]' chat moves back to Claude, whose session s-1 goes on with your
/// [asked] at 15:20 UTC and its [answered] at 15:21 (mechanics only).
Future<void> backToClaude(
  AgentMoves moves, {
  required String asked,
  required String answered,
}) async {
  moves.movesTo(AgentKind.claude);
  await moves.service.goesOn(
    moves.chat.id!,
    's-1',
    from: await File(moves.pathOf('s-1')).length(),
    at: at(19),
  );
  await moves.writes('s-1', [
    claudePrompt('p3', asked, at(20)),
    claudeReply('r3', answered, at(21), tokens: 9),
    claudeTurnEnd('e3', at(21)),
  ]);
  await moves.labels(AgentKind.claude, 's-1', source: 'resume', at: at(20));
}

void main() {
  withServerpod(
    'A moved chat\'s said file',
    (builder, _) {
      group(
        'Given a chat on Claude that answered your "Count the files." with "Two files.",',
        () {
          late AgentMoves moves;
          late SaidFiles said;

          setUp(() async {
            moves = await onClaude(
              builder,
              asked: 'Count the files.',
              answered: 'Two files.',
            );
            said = await saidOf(moves);
          });

          test(
            'when it moves to Codex, which answers your "Check the parser." with "The parser is fine.", and its said file is first written then, '
            'then Claude\'s words stand under Claude, and Codex\'s under Codex.',
            () async {
              await toCodex(
                moves,
                asked: 'Check the parser.',
                answered: 'The parser is fine.',
              );
              await said.write(moves.chat.id!);

              expect(
                await untimedOf(said, moves),
                '**You**\n'
                'Count the files.\n'
                '\n'
                '**Claude**\n'
                'Two files.\n'
                '\n'
                '**You**\n'
                'Check the parser.\n'
                '\n'
                '**Codex**\n'
                'The parser is fine.\n',
              );
            },
          );

          test(
            'when it moves to Codex, which answers your "Check the parser." with "The parser is fine.", back to Claude, which answers your "And the tests?" with "They pass.", and its said file is first written then, '
            'then each agent\'s words stand under its name, in the order they were said.',
            () async {
              await toCodex(
                moves,
                asked: 'Check the parser.',
                answered: 'The parser is fine.',
              );
              await backToClaude(
                moves,
                asked: 'And the tests?',
                answered: 'They pass.',
              );
              await said.write(moves.chat.id!);

              expect(
                await untimedOf(said, moves),
                '**You**\n'
                'Count the files.\n'
                '\n'
                '**Claude**\n'
                'Two files.\n'
                '\n'
                '**You**\n'
                'Check the parser.\n'
                '\n'
                '**Codex**\n'
                'The parser is fine.\n'
                '\n'
                '**You**\n'
                'And the tests?\n'
                '\n'
                '**Claude**\n'
                'They pass.\n',
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude that answered your "Count the files." with "Two files.", its said file written then,',
        () {
          late AgentMoves moves;
          late SaidFiles said;

          setUp(() async {
            moves = await onClaude(
              builder,
              asked: 'Count the files.',
              answered: 'Two files.',
            );
            said = await saidOf(moves);
            await said.write(moves.chat.id!);
          });

          test(
            'when Claude answers your "And the folders?" with "One folder.", the chat moves to Codex, which answers your "Check the parser." with "The parser is fine.", and its file is written again, '
            'then what Claude wrote since stands under Claude, and Codex\'s under Codex.',
            () async {
              await moves.writes('s-1', [
                claudePrompt('p2', 'And the folders?', at(5)),
                claudeReply('r2', 'One folder.', at(6), tokens: 9),
                claudeTurnEnd('e2', at(6)),
              ]);
              await toCodex(
                moves,
                asked: 'Check the parser.',
                answered: 'The parser is fine.',
              );
              await said.write(moves.chat.id!);

              expect(
                await untimedOf(said, moves),
                '**You**\n'
                'Count the files.\n'
                '\n'
                '**Claude**\n'
                'Two files.\n'
                '\n'
                '**You**\n'
                'And the folders?\n'
                '\n'
                '**Claude**\n'
                'One folder.\n'
                '\n'
                '**You**\n'
                'Check the parser.\n'
                '\n'
                '**Codex**\n'
                'The parser is fine.\n',
              );
            },
          );

          test(
            'when it moves to Codex, which answers your "Check the parser." with "The parser is fine.", then back to Claude, which answers your "And the tests?" with "They pass.", its file written at each move, '
            'then each agent\'s words stand under its name, each once.',
            () async {
              await toCodex(
                moves,
                asked: 'Check the parser.',
                answered: 'The parser is fine.',
              );
              await said.write(moves.chat.id!);
              await backToClaude(
                moves,
                asked: 'And the tests?',
                answered: 'They pass.',
              );
              await said.write(moves.chat.id!);

              expect(
                await untimedOf(said, moves),
                '**You**\n'
                'Count the files.\n'
                '\n'
                '**Claude**\n'
                'Two files.\n'
                '\n'
                '**You**\n'
                'Check the parser.\n'
                '\n'
                '**Codex**\n'
                'The parser is fine.\n'
                '\n'
                '**You**\n'
                'And the tests?\n'
                '\n'
                '**Claude**\n'
                'They pass.\n',
              );
            },
          );
        },
      );

      test(
        'Given a chat on Claude whose last words "Done, both of them." at 15:03 UTC only Ruddr\'s record holds, moved to Codex at 15:09, which answered your "Check the parser." with "The parser is fine.", '
        'when its said file is written, '
        'then those words stand under Claude, before what you asked Codex.',
        () async {
          final moves = await onClaude(
            builder,
            asked: 'Count the files.',
            answered: 'Two files.',
            recorded: [
              chatItem(
                id: 'last:1',
                kind: ChatItemKind.assistantText,
                at: at(3),
                text: 'Done, both of them.',
              ),
              chatItem(
                id: 'switch:1',
                kind: ChatItemKind.switchedAgent,
                at: at(9),
              ).copyWith(
                agentSwitch: AgentSwitch(
                  from: AgentKind.claude,
                  to: AgentKind.codex,
                ),
              ),
            ],
          );
          await toCodex(
            moves,
            asked: 'Check the parser.',
            answered: 'The parser is fine.',
          );
          final said = await saidOf(moves);
          await said.write(moves.chat.id!);

          expect(
            await untimedOf(said, moves),
            '**You**\n'
            'Count the files.\n'
            '\n'
            '**Claude**\n'
            'Two files.\n'
            '\n'
            'Done, both of them.\n'
            '\n'
            '- Ruddr: Switched from Claude to Codex\n'
            '\n'
            '**You**\n'
            'Check the parser.\n'
            '\n'
            '**Codex**\n'
            'The parser is fine.\n',
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
