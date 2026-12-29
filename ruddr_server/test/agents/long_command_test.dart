import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:test/test.dart';

import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../codex/support/codex_goals.dart';
import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/agent_boxes.dart';
import 'support/folding_box.dart';
import 'support/pull_world.dart' show claudeScreen;

/// A command with long words, or words of several lines, is that command to its
/// agent, as a short one is (S786): Claude's, Codex's and Antigravity's boxes
/// fold such a paste, and read no command in the fold, so a long `/goal` went to
/// the model as a message, and no goal was set.
void main() {
  withServerpod('A long command', (builder, _) {
    late PauseWorld world;
    late AgentView agent;
    late String session;

    /// The id of the send of each scenario, its own: one known is typed once.
    late String sendId;

    setUp(() async {
      await noEarlierChats(builder);
      session = 's786-${DateTime.now().microsecondsSinceEpoch}';
      sendId = 'goal-$session';
    });

    /// The fate of the send [id] in [world], once it's told (mechanics
    /// only).
    Future<SendFate> fateOf(String id) async {
      late SendFate fate;
      await until(() async {
        fate = await world.agents.sendOnce.fateOf(id);
        return fate.kind != SendFateKind.saved;
      }, what: 'what came of $id');
      return fate;
    }

    group('Codex commands', () {
      late CodexGoals goals;
      late FoldingBox box;

      /// Codex's box, which folds a paste past 1,000 characters, each `/goal`
      /// it takes set as its goal (mechanics only).
      FoldingBox codexBox({
        FutureOr<void> Function(String terminal, Taken taken)? takes,
      }) => FoldingBox(
        world.terminals,
        folds: (paste) => paste.length > 1000,
        mark: (paste) => '[Pasted Content ${paste.length} chars]',
        screen: codexScreen,
        takes:
            takes ??
            (_, taken) async {
              if (taken.command != 'goal') return;
              await goals.take(
                session,
                taken.words,
                rollout: transcriptOf(world, agent),
              );
            },
      );

      /// A Codex chat in [state], as hc reports it (mechanics only).
      Future<void> codex(
        String state, {
        FutureOr<void> Function(String terminal, Taken taken)? takes,
      }) async {
        world = await PauseWorld.start(
          builder,
          homes: {AgentKind.codex: goals.home},
        );
        agent = await codexIn(world, session: session, state: state);
        world.terminals.screens[agent.id] = codexScreen('');
        box = codexBox(takes: takes);
      }

      setUp(() async => goals = await CodexGoals.start());

      group(
        'Given a resting Codex chat on Second before Main has kept any goal files,',
        () {
          setUp(() async {
            final logins = LoginFolders((await scratchFolder()).path);
            final home = await logins.make(AgentKind.codex);
            final login = await File('$home/auth.json').writeAsString('{}');
            final subscriptions = await keptSubscriptions(
              builder,
              logins: logins,
            );
            final second = await subscriptions.addLogin(
              AgentKind.codex,
              'Second',
              login.path,
            );
            world = await PauseWorld.start(
              builder,
              homes: {AgentKind.codex: goals.home},
              logins: logins,
              subscriptions: subscriptions,
            );
            world.agents.startsOn = (kind, {model}) async =>
                kind == AgentKind.codex ? second.id : null;
            agent = await codexIn(world, session: session, state: 'idle');
            world.terminals.screens[agent.id] = codexScreen('');
            box = codexBox(
              takes: (_, taken) async {
                if (taken.command != 'goal') return;
                await goals.take(
                  session,
                  taken.words,
                  rollout: transcriptOf(world, agent),
                  attachmentsHome: home,
                );
              },
            );
          });

          test(
            'when you set a goal of 8,000 characters, '
            'then its strip and thread show the full objective.',
            () async {
              final words = 'The build is green.'.padRight(8000, '!');
              await world.agents.sendToChat(agent.chatId, '/goal $words');
              final stand = await world.transcripts.goals(agent.chatId);
              final page = await world.transcripts.page(agent.chatId);
              final shown = [
                for (final item in page.items)
                  if (item.goalLine?.step == GoalStep.started) item.text,
              ];

              expect(world.agents.loginFileOf(agent.chatId)?.name, 'Second');
              expect(box.took, [(command: 'goal', words: words)]);
              expect((stand.goal?.objective, shown.join()), (words, words));
            },
          );
        },
      );

      test('Given a resting Codex chat as the server is away, '
          'when you set a goal of 8,000 characters in its own terminal and the server starts, '
          'then its row shows the full objective.', () async {
        final words = 'The build is green.'.padRight(8000, '!');
        await codex('idle');
        final before = world;
        await before.close();

        await goals.take(
          session,
          words,
          rollout: transcriptOf(before, agent),
        );
        world = await PauseWorld.start(
          builder,
          core: before.core,
          terminals: before.terminals,
          homes: {AgentKind.codex: goals.home},
        );
        String? shown() => world.list.rowOf(agent.chatId)?.latestMessage;
        await until(
          () => ![null, 'Ready.'].contains(shown()),
          what: 'its row read anew',
        );

        expect(shown(), words);
      });

      test('Given a resting Codex chat, '
          'when you set it a goal of 900 characters, '
          'then Codex takes it as its goal, word for word.', () async {
        final words = 'The build is green.'.padRight(900, '!');
        await codex('idle');

        await world.agents.sendToChat(agent.chatId, '/goal $words');

        expect(box.took, [(command: 'goal', words: words)]);
      });

      test('Given a resting Codex chat, '
          'when you set it a goal of 1,100 characters, '
          'then Codex takes it as its goal, word for word.', () async {
        final words = 'The build is green.'.padRight(1100, '!');
        await codex('idle');

        await world.agents.sendToChat(agent.chatId, '/goal $words');

        expect(box.took, [(command: 'goal', words: words)]);
      });

      group('Given a resting Codex chat,', () {
        setUp(() => codex('idle'));

        group(
          'when you set it a goal of 8,000 characters, which Codex keeps in a file of its own,',
          () {
            final words = 'The build is green.'.padRight(8000, '!');
            late List<Taken> taken;
            late String? shownObjective;
            late List<String?> shownGoals;
            late SendFate fate;

            setUp(() async {
              await world.agents.sendToChat(
                agent.chatId,
                '/goal $words',
                sendId: sendId,
              );
              taken = List.of(box.took);
              final stand = await world.transcripts.goals(agent.chatId);
              shownObjective = stand.goal?.objective;
              final page = await world.transcripts.page(agent.chatId);
              shownGoals = [
                for (final item in page.items)
                  if (item.goalLine?.step == GoalStep.started) item.text,
              ];
              fate = await fateOf(sendId);
            });

            test('then Codex takes it as its goal, word for word.', () {
              expect(taken, [(command: 'goal', words: words)]);
            });

            test('then its strip reads your full objective.', () {
              expect(shownObjective, words);
            });

            test('then its thread reads your full objective once.', () {
              expect(shownGoals, [words]);
            });

            test('then your message is known as sent by the goal line.', () {
              expect(fate.kind, SendFateKind.typed);
            });
          },
        );
      });

      test('Given a resting Codex chat, '
          'when you set it a goal of three paragraphs and 1,100 characters, '
          'then Codex takes it as its goal, each line as it was.', () async {
        final words =
            'The build is green.\n\n- The tests pass.\n- The docs are current.\n\n'
                    'Then stop.'
                .padRight(1100, '!');
        await codex('idle');

        await world.agents.sendToChat(agent.chatId, '/goal $words');

        expect(box.took, [(command: 'goal', words: words)]);
      });

      test('Given a resting Codex chat, '
          'when you set it a goal of over 1,000 characters that names the file harbor.dart you picked, '
          'then Codex takes it as its goal, that file by its path.', () async {
        final rest = ' reads every tide.'.padRight(1100, '!');
        await codex('idle');

        await world.agents.sendToChat(
          agent.chatId,
          '/goal harbor.dart$rest',
          chips: [
            MessageChip(
              kind: MessageChipKind.file,
              start: '/goal '.length,
              end: '/goal harbor.dart'.length,
              value: 'lib/harbor.dart',
            ),
          ],
        );

        expect(box.took, [(command: 'goal', words: 'lib/harbor.dart$rest')]);
      });

      group(
        'Given a resting Codex chat whose goal "The docs are current" stands blocked,',
        () {
          setUp(() async {
            final asks =
                Kit.named('codex').json('screens/goal_replace.json')['text']
                    as String;
            Taken? asked;
            await codex(
              'idle',
              takes: (terminal, taken) {
                if (taken.command != 'goal') return;
                asked = taken;
                world.terminals.screens[terminal] = asks;
              },
            );
            goals.put(
              session,
              objective: 'The docs are current',
              status: 'blocked',
              setAt: DateTime.now().toUtc(),
            );
            world.terminals.onKeys = (terminal, keys) async {
              // 1 is "Replace current goal".
              if (keys case ['1'] when asked != null) {
                world.terminals.screens[terminal] = codexScreen('');
                await goals.take(
                  session,
                  asked!.words,
                  rollout: transcriptOf(world, agent),
                );
              }
            };
          });

          test(
            'when you set it a goal of 1,100 characters and Codex asks "Replace goal?", '
            'then its goal is the new one, word for word.',
            () async {
              final words = 'The build is green.'.padRight(1100, '!');
              await world.agents.sendToChat(agent.chatId, '/goal $words');
              await until(
                () => goals.statusOf(session) == 'active',
                what: 'the new goal set',
              );
              final stand = await world.transcripts.goals(agent.chatId);

              expect(stand.goal?.objective, words);
            },
          );
        },
      );

      test('Given a Codex chat in the middle of a turn, '
          'when you send it a message of 1,100 characters that begins with /goal, '
          'then Codex takes it as its goal, word for word.', () async {
        final words = 'The build is green.'.padRight(1100, '!');
        await codex('working');

        await world.agents.sendToChat(agent.chatId, '/goal $words');

        expect(box.took, [(command: 'goal', words: words)]);
      });

      group(
        'Given a resting Codex chat with a goal of 1,100 characters in its box, whose server stopped with its Enter still to come, and started again,',
        () {
          final words = 'The build is green.'.padRight(1100, '!');

          setUp(() async {
            await codex('idle');
            // hc shows no screen once the words are in, so no Enter goes.
            final stopped = Completer<void>();
            world.terminals.answeringRead = (_) =>
                box.pastes.isEmpty ? null : stopped.future;
            world.agents
                .sendToChat(agent.chatId, '/goal $words', sendId: sendId)
                .ignore();
            await until(
              () => box.pastes.join() == '/goal $words',
              what: 'its words in the box',
            );
            final before = world;
            await before.close();
            stopped.complete();
            before.terminals.answeringRead = null;
            world = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              homes: {AgentKind.codex: goals.home},
              settleAfter: const Duration(milliseconds: 50),
            );
          });

          test(
            'when the server looks at that box, '
            'then your message is Not sent, and Codex took nothing.',
            () async {
              final fate = await fateOf(sendId);

              expect((fate.kind, box.took.length), (SendFateKind.none, 0));
            },
          );

          test(
            'when you send it again, '
            'then Codex takes it as its goal, once, word for word.',
            () async {
              await fateOf(sendId);
              await world.agents.sendToChat(
                agent.chatId,
                '/goal $words',
                sendId: sendId,
              );
              await until(() => box.took.isNotEmpty, what: 'its Enter');

              expect(box.took, [(command: 'goal', words: words)]);
            },
          );
        },
      );
    });

    group(
      'Given a resting Claude chat whose box folds pastes with more than two line breaks and drops Enter on commands with invisible characters,',
      () {
        late FoldingBox box;

        setUp(() async {
          world = await PauseWorld.start(builder);
          agent = await claudeIn(world, session: session, state: 'idle');
          world.terminals.screens[agent.id] = claudeScreen('');
          box = FoldingBox(
            world.terminals,
            folds: (paste) =>
                paste.length > 800 || '\n'.allMatches(paste).length > 2,
            mark: (paste) =>
                '[Pasted text #1 +${'\n'.allMatches(paste).length} lines]',
            screen: claudeScreen,
            keeps: (taken) =>
                taken.command != null && taken.words.contains('\u200B'),
          );
        });

        test('when you set it a goal of three paragraphs, '
            'then Claude takes it as its goal, each line as it was.', () async {
          await world.agents.sendToChat(
            agent.chatId,
            '/goal The build is green.\n\n- The tests pass.\n- The docs are current.\n\nThen stop.',
          );

          expect(box.took, [
            (
              command: 'goal',
              words:
                  'The build is green.\n\n- The tests pass.\n- The docs are current.\n\nThen stop.',
            ),
          ]);
        });

        test(
          'when you send it the skill /tide:review with four lines of words, '
          'then Claude runs that skill with them.',
          () async {
            await world.agents.sendToChat(
              agent.chatId,
              '/tide:review Look at:\n- the parser\n- its tests\n- the docs',
            );

            expect(box.took, [
              (
                command: 'tide:review',
                words: 'Look at:\n- the parser\n- its tests\n- the docs',
              ),
            ]);
          },
        );

        test(
          'when you set a goal whose pasted objective starts with three line breaks, '
          'then Claude takes it as its goal.',
          () async {
            const words = 'The build is green.';
            await world.agents.sendToChat(agent.chatId, '/goal \n\n\n$words');

            expect(box.took, [(command: 'goal', words: words)]);
          },
        );
      },
    );

    test(
      'Given a resting Antigravity chat, whose box folds a paste past 1,000 characters, '
      'when you send it /btw with 1,100 characters of words, '
      'then Antigravity runs it with them.',
      () async {
        final words = 'Which test is slowest?'.padRight(1100, '!');
        world = await PauseWorld.start(builder);
        agent = await antigravityIn(
          world,
          session: session,
          model: 'gemini-4-hydrogen',
          effort: 'low',
          state: 'idle',
        );
        world.terminals.screens[agent.id] = antigravityScreen('');
        final box = FoldingBox(
          world.terminals,
          folds: (paste) => paste.length > 1000,
          mark: (paste) => '[Pasted text #1 ${paste.length} chars]',
          screen: antigravityScreen,
        );

        await world.agents.sendToChat(agent.chatId, '/btw $words');

        expect(box.took, [(command: 'btw', words: words)]);
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
