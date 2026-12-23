import 'package:ruddr_server/src/chats/chat_models.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/entry.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/link_lines.dart' show claudeOutput, claudeToolUse, codexCommand;
import 'support/model_world.dart';

/// A tool's output goes to a device as the lines the app reads of it (S615),
/// taken from the whole output wherever they stand: the refusal of the
/// agents' CLI, and a last line that is a path. An output with neither goes
/// with no text, and any reads whole as it's opened.
void main() {
  /// 09:[minute] on 20 November.
  DateTime at(int minute) => DateTime.utc(2026, 11, 20, 9, minute);

  /// A test run's output of 8,000 characters, more than a page keeps of
  /// one: 400 lines, none a refusal nor a path.
  final testRun = [
    for (var line = 1; line <= 400; line++) 'ok ${'$line'.padLeft(16, '0')}',
  ].join('\n');

  withServerpod(
    "A tool's output on the models' stream",
    (sessionBuilder, _) {
      /// The result of call [callId] among [items].
      ChatItem resultOf(Iterable<ChatItem> items, String callId) =>
          items.singleWhere(
            (item) =>
                item.kind == ChatItemKind.toolResult &&
                item.toolCallId == callId,
          );

      group(
        'Given a chat whose record holds five calls of Bash with their outputs, "refused: no such member" over a test run of 8,000 characters, '
        'and the run over "failed: the branch exists", '
        'and the run over the path /srv/app/.worktrees/parser, '
        'and the run alone, '
        'and "All tests passed.",',
        () {
          late ModelWorld world;
          late Teammate chat;
          final run = testRun;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            chat = await world.chatWith('app', [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              for (final (index, output) in [
                'refused: no such member\n$run',
                '$run\nfailed: the branch exists\n',
                '$run\n/srv/app/.worktrees/parser\n',
                run,
                'All tests passed.',
              ].indexed) ...[
                claudeToolUse('call-${index + 1}', 'Bash', {
                  'command': 'make test',
                }, at(2 * index + 1)),
                claudeOutput(
                  'o${index + 1}',
                  'call-${index + 1}',
                  output,
                  at(2 * index + 2),
                ),
              ],
              claudeReply('r1', 'Tested.', at(11), tokens: 1000),
            ], last: 'Tested.');
          });

          group("when a device opens the models' stream, "
              "and reads the third call's output whole by its place,", () {
            late List<ChatItem> items;
            late ChatItem whole;

            setUpAll(() async {
              items = (await world.watch().modelOf(chat.chatId)).turn.items;
              whole = await world.models.item(
                chat.chatId,
                resultOf(items, 'call-3').wholeAt!,
              );
            });

            test('then the first result holds the refusal alone.', () {
              expect(resultOf(items, 'call-1').text, 'refused: no such member');
            });

            test('then the second holds the failure at its end alone.', () {
              expect(
                resultOf(items, 'call-2').text,
                'failed: the branch exists',
              );
            });

            test("then the third holds the worktree's path alone.", () {
              expect(
                resultOf(items, 'call-3').text,
                '/srv/app/.worktrees/parser',
              );
            });

            test(
              'then the last two, the run and the short line, hold no text.',
              () {
                expect(
                  [
                    resultOf(items, 'call-4').text,
                    resultOf(items, 'call-5').text,
                  ],
                  [null, null],
                );
              },
            );

            test('then the output read whole is all of it, as recorded.', () {
              expect(
                [whole.text, whole.truncated],
                ['$run\n/srv/app/.worktrees/parser\n', false],
              );
            });
          });
        },
      );

      group(
        "Given a device's stream holding the model of a chat whose record ends with its call of Bash still running,",
        () {
          late ModelWorld world;
          late Teammate chat;
          late ModelStream stream;

          setUpAll(() async {
            world = await ModelWorld.start(sessionBuilder);
            chat = await world.chatWith('app', [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Testing.', at(1), tokens: 1000),
              claudeToolUse('call-1', 'Bash', {'command': 'make test'}, at(2)),
            ], last: 'Testing.');
            stream = world.watch();
            await stream.modelOf(chat.chatId);
          });

          group('when the call prints a test run of 8,000 characters, '
              'and then "failed: no toolchain",', () {
            late ChatItem result;

            setUpAll(() async {
              final path = (await world.chats.transcripts.transcriptsOf(
                chat.chatId,
              )).last.path;
              await appendLines(path, [
                claudeOutput(
                  'o1',
                  'call-1',
                  '$testRun\nfailed: no toolchain',
                  at(3),
                ),
              ]);
              Iterable<ChatItem> told() => [
                for (final event in stream.after(chat.chatId)) ...?event.items,
              ];
              await stream.until(
                (_) => told().any(
                  (item) => item.kind == ChatItemKind.toolResult,
                ),
                what: "the call's result on the stream",
              );
              result = resultOf(told(), 'call-1');
            });

            test('then the stream tells its result as that failure alone.', () {
              expect(result.text, 'failed: no toolchain');
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );

  test(
    "Given Codex's command `ruddr worktree add parser`, which printed a test run of 8,000 characters, "
    "and then the worktree's path /srv/app/.worktrees/parser, "
    'when a model sends the call, '
    'then it holds the path alone of what it printed.',
    () {
      final read =
          adapterFor(AgentKind.codex).parse(
                codexCommand(
                  'exec-1',
                  'ruddr worktree add parser',
                  '$testRun\n/srv/app/.worktrees/parser\n',
                  at(1),
                ),
              )
              as ItemEntry;

      final sent = ChatModels.cut(read.item);

      expect(
        [sent.kind, sent.result],
        [ChatItemKind.madeWorktree, '/srv/app/.worktrees/parser'],
      );
    },
  );

  test(
    "Given Codex's command `ruddr worktree add parser`, which printed \"Preparing worktree\" alone, "
    'when a model sends the call, '
    'then it holds nothing of what it printed.',
    () {
      final read =
          adapterFor(AgentKind.codex).parse(
                codexCommand(
                  'exec-1',
                  'ruddr worktree add parser',
                  'Preparing worktree\n',
                  at(1),
                ),
              )
              as ItemEntry;

      final sent = ChatModels.cut(read.item);

      expect([sent.kind, sent.result], [ChatItemKind.madeWorktree, null]);
    },
  );
}
