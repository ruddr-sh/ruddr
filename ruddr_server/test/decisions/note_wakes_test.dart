import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../reviews/support/review_repos.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// Your note or answer on a paused chat's decision, page or review wakes
/// it, as your message does (S462; SPEC §21, Writing to a paused agent
/// resumes it; decisions.md, Send as in the TUI): its chat resumes as it
/// goes, and the agent that comes back is given it once it's ready, as a
/// note owed to an agent asleep always was. What your message doesn't
/// wake, a note doesn't either, as an archived chat; and only yours wake
/// it, never its agent's own reply.
void main() {
  withServerpod('Your notes wake a paused chat', (sessionBuilder, _) {
    /// Opens shell/p1 [window] for [caller], waited for, and returns its
    /// row's id.
    Future<int> openWindow(DecisionWorld world, Teammate caller) async {
      await world.decisions.open(
        caller.token,
        topic: 'shell',
        kind: DecisionKind.one,
        waits: true,
        markdown: window,
      );
      return (await world.rowsOf(caller)).single.id!;
    }

    /// Opens design/index.html, in [caller]'s [repository], as its page on
    /// "design", and returns its row's id.
    Future<int> openPage(
      DecisionWorld world,
      String repository,
      Teammate caller,
    ) async {
      await writeIn(
        repository,
        'design/index.html',
        '<section id="d" data-states="card"><p>Drawn</p></section>',
      );
      await world.pages.open(
        caller.token,
        file: '$repository/design/index.html',
        topic: 'design',
      );
      return (await world.pageRowsOf(caller)).single.id!;
    }

    /// The agent that came back for [caller]'s chat, as [caller], and what
    /// was typed into it before it reported ready, watched for as long as
    /// a test watches for what must not happen ([absentFor]); then it
    /// reports ready, as hc tells it (mechanics only).
    Future<(Teammate, List<String>)> readyBack(
      DecisionWorld world,
      Teammate caller,
    ) async {
      final back = await world.chats.cameBack(caller.chatId);
      try {
        await until(
          () => world.typedInto(back.id).isNotEmpty,
          within: absentFor,
          what: 'something typed into ${back.id} before it is ready',
        );
      } on TimeoutException {
        // Nothing went in, as nothing should yet.
      }
      final beforeReady = world.typedInto(back.id);
      await world.chats.report(back.id, 'idle');
      return (
        (agent: back, chatId: caller.chatId, token: caller.token),
        beforeReady,
      );
    }

    /// Done once each move asked of [caller]'s record before now is in: it
    /// asks one more, which a paused record refuses, changing nothing
    /// (mechanics only).
    Future<void> movesIn(DecisionWorld world, Teammate caller) =>
        world.chats.agents.ask(caller.chatId, const m.CancelPause());

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent paused,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUp(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.pause(
            agent,
            session: '5d0c7a21-0000-4000-8000-000000000462',
          );
        });

        test(
          'when you note "Too small" on A, and the agent that comes back for it is ready, '
          'then that agent is given the note once, nothing before it is ready.',
          () async {
            await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            );
            final (back, beforeReady) = await readyBack(world, agent);
            final given = await world.nextWatch(back);

            expect(
              [beforeReady, given, world.typedInto(back.agent.id).length],
              [isEmpty, 'shell/p1 note n1 on A · “Too small”', 1],
            );
          },
        );

        test(
          'when you answer A with "Docked.", and the agent that comes back for it is ready, '
          'then that agent is given the answer once, nothing before it is ready.',
          () async {
            await world.decisions.answer(
              decisionId,
              version: 1,
              options: ['A'],
              note: 'Docked.',
            );
            final (back, beforeReady) = await readyBack(world, agent);
            final given = await world.nextWatch(back);

            expect(
              [beforeReady, given, world.typedInto(back.agent.id).length],
              [
                isEmpty,
                'shell/p1 answer n1: A · “Docked.” · '
                    'ruddr decision settle shell/p1 A',
                1,
              ],
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its chat paused, then archived,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.pause(
            agent,
            session: '5d0c7a21-0000-4000-8000-000000000463',
          );
          await world.chats.agents.ask(agent.chatId, const m.Archive());
        });

        group(
          'when you note "Too small" on A, Reopen it after, and the agent that comes back is ready,',
          () {
            late m.AgentRecord? beforeReopen;
            late List<String> beforeReady;
            late String given;
            late int typed;

            setUpAll(() async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Too small',
              );
              await until(
                () => world.logLines.contains(
                  'your note waits for chat ${agent.chatId}, waking nothing: '
                  'archived: Reopen brings it back',
                ),
                what: 'the note to wake nothing',
              );
              beforeReopen = world.chats.agents.recordOf(agent.chatId);
              await world.chats.agents.ask(agent.chatId, const m.Reopen());
              final Teammate back;
              (back, beforeReady) = await readyBack(world, agent);
              given = await world.nextWatch(back);
              typed = world.typedInto(back.agent.id).length;
            });

            test(
              'then its chat stays paused and archived until you Reopen it.',
              () {
                expect(
                  [beforeReopen?.stand, beforeReopen?.archived],
                  [isA<m.Paused>(), true],
                );
              },
            );

            test(
              'then the note waits for it: the agent that comes back is given it once, nothing before it is ready.',
              () {
                expect(
                  [beforeReady, given, typed],
                  [isEmpty, 'shell/p1 note n1 on A · “Too small”', 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and your note "Too small" on A given to it, and its agent\'s pause marked, its terminal still ending,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late Completer<void> ended;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          const session = '5d0c7a21-0000-4000-8000-000000000464';
          final transcript = await world.resting(agent, session: session);
          final decisionId = await openWindow(world, agent);
          await world.decisions.note(
            decisionId,
            version: 1,
            pin: 'A',
            text: 'Too small',
          );
          final note = await world.nextWatch(agent);
          await world.working(
            agent,
            transcript,
            '<ruddr-watch>\n$note\n</ruddr-watch>',
          );
          await world.turnEnds(agent, transcript);
          ended = await world.markPause(agent, session: session);
        });

        test(
          'when its agent replies "Smaller then?" to your note, and its terminal ends, '
          'then its chat stays paused, no agent coming back for it.',
          () async {
            await world.decisions.reply(
              agent.token,
              'shell/p1',
              'n1',
              'Smaller then?',
            );
            ended.complete();
            await world.chats.agents.until(
              agent.chatId,
              (record) => record.stand is! m.Pausing,
            );
            await movesIn(world, agent);

            expect(
              world.chats.agents.recordOf(agent.chatId)?.stand,
              isA<m.Paused>(),
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" open by its coordinator, its notes going at once, '
      'and its agent paused,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          pageId = await openPage(world, repository, coordinator);
          await world.pages.setNotes(pageId, PageNotes.atOnce);
          await world.pause(
            coordinator,
            session: '5d0c7a21-0000-4000-8000-000000000465',
          );
        });

        test(
          'when you note "Fewer?" on #rules, and the agent that comes back for it is ready, '
          'then that agent is given the note once, nothing before it is ready.',
          () async {
            await world.pages.note(
              pageId,
              version: 1,
              path: '#rules',
              element: 'Rules',
              text: 'Fewer?',
            );
            final (back, beforeReady) = await readyBack(world, coordinator);
            final given = await world.nextWatch(back);

            expect(
              [beforeReady, given, world.typedInto(back.agent.id).length],
              [isEmpty, 'design page note n1 on #rules “Rules” · “Fewer?”', 1],
            );
          },
        );
      },
    );

    group(
      'Given the page on "design" open by its coordinator, its notes set together, '
      'and its agent paused,',
      () {
        late DecisionWorld world;
        late Teammate coordinator;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final repository = await gitRepository(name: 'app');
          coordinator = await world.coordinatorInRepository(repository);
          pageId = await openPage(world, repository, coordinator);
          await world.pages.setNotes(pageId, PageNotes.together);
          await world.pause(
            coordinator,
            session: '5d0c7a21-0000-4000-8000-000000000466',
          );
        });

        group(
          'when you note "Fewer?" on #rules and "Bigger?" on #cards, '
          'then send its notes, and the agent that comes back for them is ready,',
          () {
            late m.AgentStand? beforeSend;
            late List<String> beforeReady;
            late String given;
            late int typed;

            setUpAll(() async {
              await world.pages.note(
                pageId,
                version: 1,
                path: '#rules',
                element: 'Rules',
                text: 'Fewer?',
              );
              await world.pages.note(
                pageId,
                version: 1,
                path: '#cards',
                element: 'Cards',
                text: 'Bigger?',
              );
              await movesIn(world, coordinator);
              beforeSend = world.chats.agents
                  .recordOf(coordinator.chatId)
                  ?.stand;
              await world.pages.sendNotes(pageId);
              final Teammate back;
              (back, beforeReady) = await readyBack(world, coordinator);
              given = await world.nextWatch(back);
              typed = world.typedInto(back.agent.id).length;
            });

            test('then its chat stays paused until you send them.', () {
              expect(beforeSend, isA<m.Paused>());
            });

            test(
              'then that agent is given the two once, in one message, a line each, in the order you wrote them, nothing before it is ready.',
              () {
                expect(
                  [beforeReady, given, typed],
                  [
                    isEmpty,
                    'design page note n1 on #rules “Rules” · “Fewer?”\n'
                        'design page note n2 on #cards “Cards” · “Bigger?”',
                    1,
                  ],
                );
              },
            );
          },
        );
      },
    );

    /// The review of the branch "picker" in a repository of its own, one
    /// commit beyond main, "feat: Draw the picker", which adds
    /// lib/picker.dart's five lines, opened on a coordinator's chat: the
    /// coordinator, the review's id and its commit (mechanics only).
    Future<({Teammate coordinator, int pageId, String draw})> pickerReview(
      DecisionWorld world,
    ) async {
      final repository = await gitRepository(name: 'app');
      final draw = await commitChanges(
        repository,
        'feat: Draw the picker',
        branch: 'picker',
        at: '2026-11-15T09:00:00Z',
        files: {'lib/picker.dart': numberedLines(5)},
      );
      final coordinator = await world.coordinatorInRepository(repository);
      final pageId = (await world.reviews.openForChat(coordinator.chatId)).id!;
      return (coordinator: coordinator, pageId: pageId, draw: draw);
    }

    /// Notes lines 2 to 3 of lib/picker.dart at [draw], "Why two lines?",
    /// on review [pageId].
    Future<void> noteTwoLines(DecisionWorld world, int pageId, String draw) =>
        world.pages.note(
          pageId,
          version: 0,
          path: 'lib/picker.dart:2-3',
          element: '',
          address: draw,
          text: 'Why two lines?',
        );

    /// The review's line for that note, lines 2 to 3 at [draw].
    String twoLines(String draw) =>
        'review-picker page note n1 on lib/picker.dart:2-3 at '
        '${draw.substring(0, 7)} · “Why two lines?”\n'
        '  2 | line 2\n'
        '  3 | line 3';

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened on a coordinator\'s chat, '
      'and its notes going together, and its agent paused,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late String draw;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          (coordinator: first, :pageId, :draw) = await pickerReview(world);
          await world.pause(
            first,
            session: '5d0c7a21-0000-4000-8000-000000000467',
          );
        });

        group(
          'when you note lines 2 to 3 of lib/picker.dart at its head, "Why two lines?", send the notes, '
          'and the agent that comes back for it is ready,',
          () {
            late m.AgentStand? beforeSend;
            late List<String> beforeReady;
            late String given;
            late int typed;

            setUpAll(() async {
              await noteTwoLines(world, pageId, draw);
              await movesIn(world, first);
              beforeSend = world.chats.agents.recordOf(first.chatId)?.stand;
              await world.pages.sendNotes(pageId);
              final Teammate back;
              (back, beforeReady) = await readyBack(world, first);
              given = await world.nextWatch(back);
              typed = world.typedInto(back.agent.id).length;
            });

            test('then its chat stays paused until you send them.', () {
              expect(beforeSend, isA<m.Paused>());
            });

            test(
              'then that agent is given the note once, with those lines\' text at that commit, nothing before it is ready.',
              () {
                expect(
                  [beforeReady, given, typed],
                  [isEmpty, twoLines(draw), 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given the review of the branch "picker", one commit beyond main, "feat: Draw the picker", which adds lib/picker.dart\'s five lines, opened on a coordinator\'s chat, '
      'and its notes set to go at once, and its agent paused,',
      () {
        late DecisionWorld world;
        late Teammate first;
        late String draw;
        late int pageId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          (coordinator: first, :pageId, :draw) = await pickerReview(world);
          await world.pages.setNotes(pageId, PageNotes.atOnce);
          await world.pause(
            first,
            session: '5d0c7a21-0000-4000-8000-000000000468',
          );
        });

        test(
          'when you note lines 2 to 3 of lib/picker.dart at its head, "Why two lines?", '
          'and the agent that comes back for it is ready, '
          'then that agent is given the note once, with those lines\' text at that commit, nothing before it is ready.',
          () async {
            await noteTwoLines(world, pageId, draw);
            final (back, beforeReady) = await readyBack(world, first);
            final given = await world.nextWatch(back);

            expect(
              [beforeReady, given, world.typedInto(back.agent.id).length],
              [isEmpty, twoLines(draw), 1],
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent exited once its session "5d0c7a21-0000-4000-8000-000000000469" had run,',
      () {
        const session = '5d0c7a21-0000-4000-8000-000000000469';
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          await world.resting(agent, session: session);
          world.chats.terminals.exit(agent.agent.id, exitCode: 0);
          await world.chats.agents.until(
            agent.chatId,
            (record) => record.stand is m.Ended,
          );
        });

        group(
          'when you note "Too small" on A, and the agent that comes back for it is ready,',
          () {
            late List<Object?> argv;
            late List<String> beforeReady;
            late String given;
            late int typed;

            setUpAll(() async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Too small',
              );
              final Teammate back;
              (back, beforeReady) = await readyBack(world, agent);
              argv = runOf(world.chats.core, agent.chatId)['argv']! as List;
              given = await world.nextWatch(back);
              typed = world.typedInto(back.agent.id).length;
            });

            test('then it comes back on that session.', () {
              expect(argv, containsAllInOrder(['--resume', session]));
            });

            test(
              'then that agent is given the note once, nothing before it is ready.',
              () {
                expect(
                  [beforeReady, given, typed],
                  [isEmpty, 'shell/p1 note n1 on A · “Too small”', 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent exited at rest, before its first message,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          agent = await world.coordinatorOf('app');
          decisionId = await openWindow(world, agent);
          world.chats.terminals.exit(agent.agent.id, exitCode: 0);
          await world.chats.agents.until(
            agent.chatId,
            (record) => record.stand is m.Ended,
            timeout: hangAfter,
          );
        });

        group(
          'when you note "Too small" on A, and the agent that comes back for it is ready,',
          () {
            late List<List<String>> runs;
            late List<String> beforeReady;
            late String given;
            late int typed;

            setUpAll(() async {
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Too small',
              );
              final Teammate back;
              (back, beforeReady) = await readyBack(world, agent);
              runs = world.chats.runsOf(agent.chatId);
              given = await world.nextWatch(back);
              typed = world.typedInto(back.agent.id).length;
            });

            test('then it begins a new session (S770).', () {
              expect(
                [
                  runs.length,
                  LaunchRecipe.resumedIn(AgentKind.claude, runs.last),
                ],
                [2, null],
              );
            });

            test(
              'then that agent is given the note once, nothing before it is ready.',
              () {
                expect(
                  [beforeReady, given, typed],
                  [isEmpty, 'shell/p1 note n1 on A · “Too small”', 1],
                );
              },
            );
          },
        );
      },
    );

    group(
      'Given shell/p1 "Where does the live app\'s window go?" waiting, opened by its agent, '
      'and its agent exited before its first word,',
      () {
        late DecisionWorld world;
        late Teammate agent;
        late int decisionId;

        setUpAll(() async {
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
          );
          final launched = await world.chats.launch();
          agent = (
            agent: launched,
            chatId: launched.chatId,
            token: tokenOf(world.chats.core, launched.chatId),
          );
          decisionId = await openWindow(world, agent);
          world.chats.terminals.exit(agent.agent.id, exitCode: 0);
          await world.chats.agents.until(
            agent.chatId,
            (record) => record.stand is m.Ended,
            timeout: hangAfter,
          );
        });

        group('when you note "Too small" on A,', () {
          late m.AgentStand? stand;
          late List<AgentView> live;
          late String? noteId;
          late Decision row;

          setUpAll(() async {
            noteId = (await world.decisions.note(
              decisionId,
              version: 1,
              pin: 'A',
              text: 'Too small',
            )).id;
            await until(
              () => world.logLines.contains(
                'your note waits for chat ${agent.chatId}, waking nothing: '
                'ended with no session to resume',
              ),
              what: 'the note to wake nothing',
            );
            stand = world.chats.agents.recordOf(agent.chatId)?.stand;
            live = [
              for (final each in world.chats.agents.agents.values)
                if (each.chatId == agent.chatId && each.live) each,
            ];
            row = (await world.rowsOf(agent)).single;
          });

          test('then its chat stays ended, nothing launched for it.', () {
            expect([stand, live], [isA<m.Ended>(), isEmpty]);
          });

          test(
            'then the note stays owed: on its thread as n1, given to no agent.',
            () {
              expect([noteId, row.watchedUpTo], ['n1', 0]);
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
