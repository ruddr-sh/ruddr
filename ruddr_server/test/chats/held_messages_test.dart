import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/held_messages.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show teamRoles, tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        codexPrompt,
        codexSessionMeta;
import 'support/pause_world.dart';

void main() {
  withServerpod(
    'Messages waiting for an agent',
    (builder, _) {
      /// Holds hc's answer to typing [text] until [release] completes.
      void holdTyping(PauseWorld world, String text, Future<void> release) {
        final answer = world.core.onCall;
        world.core.onCall = (method, params) =>
            method == 'terminal.send' && params['text'] == text
            ? release.then((_) => answer(method, params))
            : answer(method, params);
      }

      /// A completer completed at the latest when the test's group ends.
      Completer<void> released() {
        final release = Completer<void>();
        addTearDown(() {
          if (!release.isCompleted) release.complete();
        });
        return release;
      }

      group('Given a Claude chat paused to resume session "h-two",', () {
        late PauseWorld world;
        late AgentView paused;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          (paused, _) = await world.pausedChat('h-two');
        });

        group('when you send it "First" followed by "Second",', () {
          late List<bool> waits;
          late List<(String, HeldState)> held;
          late List<(String?, bool, bool)> shown;
          late List<List<String>> runs;

          setUpAll(() async {
            waits = [
              await world.agents.sendToChat(paused.chatId, 'First'),
              await world.agents.sendToChat(paused.chatId, 'Second'),
            ];
            await until(() => world.resumedAgentOf(paused) != null);
            await world.agents.gateway.get(world.resumedAgentOf(paused)!.id);
            held = await heldOnDisk(builder, paused.chatId);
            shown = [
              for (final item in world.agents.heldOf(paused.chatId))
                (item.text, item.held, item.queued),
            ];
            runs = world.runsOf(paused.chatId);
          });

          test('then both wait.', () {
            expect(waits, [true, true]);
          });

          test('then they wait on disk in the order they came.', () {
            expect(held, [
              ('First', HeldState.waiting),
              ('Second', HeldState.waiting),
            ]);
          });

          test('then its chat shows them queued, marked held.', () {
            expect(shown, [('First', true, true), ('Second', true, true)]);
          });

          test('then hc resumes it once, with its session.', () {
            expect(runs, hasLength(2));
            expect(runs.last, containsAllInOrder(['--resume', 'h-two']));
          });
        });
      });

      group(
        'Given a Claude chat paused to resume session "h-order", with "First" and "Second" sent to it,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, _) = await world.pausedChat('h-order');
            await world.agents.sendToChat(paused.chatId, 'First');
            await world.agents.sendToChat(paused.chatId, 'Second');
          });

          group('when its resumed agent is ready,', () {
            late List<String> typed;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              final resumed = await world.readyResumed(paused);
              await untilHeld(builder, paused.chatId, [
                ('First', HeldState.typed),
                ('Second', HeldState.typed),
              ]);
              await world.agents.gateway.get(resumed.id);
              typed = world.typedInto(resumed.id);
              held = await heldOnDisk(builder, paused.chatId);
            });

            test(
              'then they are typed into it in the order they came, once each.',
              () {
                expect(typed, ['First', 'Second']);
              },
            );

            test(
              'then they stay on disk, typed, until its transcript holds them.',
              () {
                expect(held, [
                  ('First', HeldState.typed),
                  ('Second', HeldState.typed),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "h-going", "First" sent to it and its resumed agent ready, hc\'s answer to "First" held,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late AgentView resumed;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, _) = await world.pausedChat('h-going');
            holdTyping(world, 'First', released().future);
            await world.agents.sendToChat(paused.chatId, 'First');
            resumed = await world.readyResumed(paused);
            await until(() => world.typedInto(resumed.id).contains('First'));
          });

          group('when you send it "Third",', () {
            late List<(String, HeldState)> before;
            late bool waits;
            late List<String> typed;

            setUpAll(() async {
              before = await heldOnDisk(builder, paused.chatId);
              waits = await world.agents.sendToChat(paused.chatId, 'Third');
              await world.agents.gateway.get(resumed.id);
              typed = world.typedInto(resumed.id);
            });

            test('then "First" was marked going on disk as hc typed it.', () {
              expect(before, [('First', HeldState.going)]);
            });

            test('then "Third" waits.', () {
              expect(waits, isTrue);
            });

            test('then nothing more is typed while "First" goes in.', () {
              expect(typed, ['First']);
            });
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "h-after", "First" going into its resumed agent as hc types it, and "Third" sent after it,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late AgentView resumed;
          late Completer<void> release;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, _) = await world.pausedChat('h-after');
            release = released();
            holdTyping(world, 'First', release.future);
            await world.agents.sendToChat(paused.chatId, 'First');
            resumed = await world.readyResumed(paused);
            await until(() => world.typedInto(resumed.id).contains('First'));
            await world.agents.sendToChat(paused.chatId, 'Third');
          });

          group('when hc answers for "First",', () {
            late List<String> typed;

            setUpAll(() async {
              release.complete();
              await until(() => world.typedInto(resumed.id).length > 1);
              await world.agents.gateway.get(resumed.id);
              typed = world.typedInto(resumed.id);
            });

            test('then "Third" is typed after it, once.', () {
              expect(typed, ['First', 'Third']);
            });
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "h-cancel", with "First" sent to it, watched,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, _) = await world.pausedChat('h-cancel');
            await world.agents.sendToChat(paused.chatId, 'First');
            // Its agent's stream: the one of a chat with none ends as it comes.
            await until(() => world.resumedAgentOf(paused) != null);
            events = [];
            final watching = world.streams
                .watch(paused.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when you cancel it,', () {
            late String id;
            late List<(String, HeldState)> held;
            late List<String> removed;

            setUpAll(() async {
              id = world.agents.heldOf(paused.chatId).single.id;
              await world.agents.cancelHeld(paused.chatId, id);
              await until(
                () => events.any((e) => e.removedIds?.contains(id) ?? false),
              );
              held = await heldOnDisk(builder, paused.chatId);
              removed = [
                for (final event in events) ...?event.removedIds,
              ];
            });

            test('then it is gone from disk.', () {
              expect(held, isEmpty);
            });

            test('then its chat\'s watchers are told it went, once.', () {
              expect(removed, [id]);
            });
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "h-late", "First" going into its resumed agent as hc types it,',
        () {
          late PauseWorld world;
          late AgentView paused;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, _) = await world.pausedChat('h-late');
            holdTyping(world, 'First', released().future);
            await world.agents.sendToChat(paused.chatId, 'First');
            final resumed = await world.readyResumed(paused);
            await until(() => world.typedInto(resumed.id).contains('First'));
          });

          group('when you cancel it,', () {
            late Object? failure;
            late List<(String, HeldState)> held;

            setUpAll(() async {
              final id = world.agents.heldOf(paused.chatId).single.id;
              failure = await world.agents
                  .cancelHeld(paused.chatId, id)
                  .then<Object?>((_) => null, onError: (Object error) => error);
              held = await heldOnDisk(builder, paused.chatId);
            });

            test('then Cancel is refused: it is going in already.', () {
              expect(
                failure,
                isA<AgentException>().having(
                  (e) => e.kind,
                  'kind',
                  AgentErrorKind.invalid,
                ),
              );
            });

            test('then it stays on disk, going.', () {
              expect(held, [('First', HeldState.going)]);
            });
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "h-holds", "First" typed into its resumed agent, which reports that session\'s transcript,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;
          late List<ChatEvent> events;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, path) = await world.pausedChat('h-holds');
            await world.agents.sendToChat(paused.chatId, 'First');
            final resumed = await world.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('First', HeldState.typed),
            ]);
            await world.labelSession(
              resumed.id,
              sessionId: 'h-holds',
              path: path,
              source: 'resume',
            );
            events = [];
            final watching = world.streams
                .watch(paused.chatId)
                .listen(events.add);
            addTearDown(watching.cancel);
            await until(() => events.isNotEmpty);
          });

          group('when its transcript records "First",', () {
            late String id;
            late List<String> removed;

            setUpAll(() async {
              id = world.agents.heldOf(paused.chatId).single.id;
              await appendLines(path, [
                claudePrompt('first', 'First', DateTime.now().toUtc()),
              ]);
              await untilHeld(builder, paused.chatId, []);
              await until(
                () => events.any((e) => e.removedIds?.contains(id) ?? false),
              );
              removed = [for (final event in events) ...?event.removedIds];
            });

            test(
              'then it is gone from disk, and its chat\'s watchers are told it went, once.',
              () {
                expect(removed, [id]);
              },
            );
          });
        },
      );

      group(
        'Given an idle Codex chat reporting session "h-note", whose settle of what went in comes an hour on, and the server\'s note "Keep the plan." kept first for it, typed in while hc\'s answer to it was lost,',
        () {
          const note = '<ruddr-watch>\nKeep the plan.\n</ruddr-watch>';
          late PauseWorld world;
          late AgentView agent;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              settleAfter: const Duration(hours: 1),
            );
            agent = await world.launch(kind: AgentKind.codex);
            path = '${(await scratchFolder()).path}/chat.jsonl';
            await writeLines(path, [
              codexSessionMeta('h-note', DateTime.now().toUtc()),
            ]);
            await world.labelSession(
              agent.id,
              sessionId: 'h-note',
              path: path,
            );
            await world.untilTailReads(agent.chatId, path);
            await world.status(agent.id, 'idle');
            final answer = world.core.onCall;
            world.core.onCall = (method, params) =>
                method == 'terminal.send' && params['text'] == note
                ? FakeHcCore.noReply
                : answer(method, params);
            addTearDown(() => world.core.onCall = answer);
            await world.agents.keepFirstWith(agent.chatId, [
              note,
            ], (_, _) async {});
            await until(() => world.typedInto(agent.id).contains(note));
            await untilHeld(builder, agent.chatId, [(note, HeldState.going)]);
          });

          group('when its transcript records the note, which draws nothing,', () {
            late List<(String, HeldState)> held;

            setUpAll(() async {
              await appendLines(path, [
                codexPrompt('note', note, DateTime.now().toUtc()),
              ]);
              await untilHeld(builder, agent.chatId, []);
              held = await heldOnDisk(builder, agent.chatId);
            });

            test(
              'then it is gone from disk, its line read live letting it go before any settle (S296).',
              () {
                expect(held, isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat paused to resume session "h-same", "Same" sent to it twice and both typed into its resumed agent, which reports that session\'s transcript,',
        () {
          late PauseWorld world;
          late AgentView paused;
          late String path;

          setUpAll(() async {
            world = await PauseWorld.start(builder);
            (paused, path) = await world.pausedChat('h-same');
            await world.agents.sendToChat(paused.chatId, 'Same');
            await world.agents.sendToChat(paused.chatId, 'Same');
            final resumed = await world.readyResumed(paused);
            await untilHeld(builder, paused.chatId, [
              ('Same', HeldState.typed),
              ('Same', HeldState.typed),
            ]);
            await world.labelSession(
              resumed.id,
              sessionId: 'h-same',
              path: path,
              source: 'resume',
            );
          });

          group('when its transcript records "Same" once,', () {
            late List<(String, HeldState)> held;

            setUpAll(() async {
              await appendLines(path, [
                claudePrompt('same', 'Same', DateTime.now().toUtc()),
              ]);
              await untilHeld(builder, paused.chatId, [
                ('Same', HeldState.typed),
              ]);
              await world.agents.gateway.get(world.resumedAgentOf(paused)!.id);
              held = await heldOnDisk(builder, paused.chatId);
            });

            test('then one of them stays on disk, typed.', () {
              expect(held, [('Same', HeldState.typed)]);
            });
          });
        },
      );

      group(
        'Given a coordinator, idle, and its member "reviewer" paused to resume session "h-reviewer",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late Chat reviewer;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, reviewer) = await teamOf(world, 'h-reviewer');
          });

          group(
            'when you send the coordinator "Ask @reviewer for a second pass",',
            () {
              late bool waits;
              late List<(String?, bool, String?, int?)> shown;
              late List<String> typed;
              late List<List<String>> runs;

              setUpAll(() async {
                waits = await world.agents.sendToChat(
                  coordinator.chatId,
                  'Ask @reviewer for a second pass',
                );
                await until(() => world.runsOf(reviewer.id!).length == 2);
                await world.agents.gateway.get(coordinator.id);
                shown = [
                  for (final item in world.agents.heldOf(coordinator.chatId))
                    (item.text, item.held, item.toName, item.toChatId),
                ];
                typed = world.typedInto(coordinator.id);
                runs = world.runsOf(reviewer.id!);
              });

              test('then it waits.', () {
                expect(waits, isTrue);
              });

              test('then the reviewer resumes with its session.', () {
                expect(
                  runs.last,
                  containsAllInOrder(['--resume', 'h-reviewer']),
                );
              });

              test(
                'then it waits in the coordinator\'s chat, held, naming the reviewer it waits for.',
                () {
                  expect(shown, [
                    (
                      'Ask @reviewer for a second pass',
                      true,
                      'reviewer',
                      reviewer.id,
                    ),
                  ]);
                },
              );

              test('then nothing is typed into the coordinator yet.', () {
                expect(typed, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator, idle, its member "reviewer" paused to resume session "h-up", and "Ask @reviewer for a second pass" sent to the coordinator,',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late Chat reviewer;

          setUpAll(() async {
            world = await PauseWorld.start(builder, roles: await teamRoles());
            (coordinator, reviewer) = await teamOf(world, 'h-up');
            await world.agents.sendToChat(
              coordinator.chatId,
              'Ask @reviewer for a second pass',
            );
            await until(() => world.runsOf(reviewer.id!).length == 2);
          });

          group('when the reviewer\'s resumed agent is ready,', () {
            late List<String> typed;

            setUpAll(() async {
              await until(() => world.agentOf(reviewer.id!)?.live ?? false);
              await world.status(world.agentOf(reviewer.id!)!.id, 'idle');
              await until(() => world.typedInto(coordinator.id).isNotEmpty);
              await world.agents.gateway.get(coordinator.id);
              typed = world.typedInto(coordinator.id);
            });

            test('then the message goes into the coordinator, once.', () {
              expect(typed, ['Ask @reviewer for a second pass']);
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// A coordinator in [world], idle, and its Claude member named
/// `reviewer`, its task typed in and in its transcript, its turn ended,
/// reporting [session], then paused.
Future<(AgentView, Chat)> teamOf(PauseWorld world, String session) async {
  final coordinator = await world.launch();
  await world.status(coordinator.id, 'idle');
  final name = await world.team.start(
    tokenOf(world.core, coordinator.chatId),
    role: 'implementer',
    name: 'reviewer',
    task: 'Review the change',
  );
  final reviewer = world.agents.chats.values.singleWhere(
    (chat) =>
        chat.coordinatorChatId == coordinator.chatId && chat.memberName == name,
  );
  await until(() => world.agentOf(reviewer.id!) != null);
  final member = world.agentOf(reviewer.id!)!;
  await world.status(member.id, 'idle');
  await until(() => world.agents.waitingCount(reviewer.id!) == 0);
  final path = '${(await scratchFolder()).path}/$session.jsonl';
  await writeLines(path, []);
  await world.labelSession(member.id, sessionId: session, path: path);
  final ended = DateTime.now().toUtc();
  await appendLines(path, [
    claudePrompt('task', 'Review the change', ended),
    claudeReply('reviewed', 'Reviewed.', ended, tokens: 40000),
    claudeTurnEnd('reviewed-end', ended),
  ]);
  await rowRead(
    world.list,
    reviewer.id!,
    (row) => row.lastTurnEndedAt == ended,
  );
  // Its task went in: its transcript holds it.
  await until(() => world.agents.heldOf(reviewer.id!).isEmpty);
  await world.pauses.pause(reviewer.id!);
  return (coordinator, world.chatOf(reviewer.id!));
}
