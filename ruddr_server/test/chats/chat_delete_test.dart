import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_work.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../decisions/support/decision_world.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeBackgroundCall, claudePrompt, claudeTaskStarted, claudeTurnEnd;
import '../reviews/support/work_records.dart';
import '../units/support/unit_world.dart';

/// Delete (S101; agents.md, A chat's menu, Delete, p3 A): Ruddr forgets the
/// chat, any chat, archived or not: its messages, its name and its face;
/// a coordinator's takes its members. What it made, its pages and
/// decisions, stays with the project, and its session is never deleted:
/// its agent ends, and its transcript stays where it ran.
void main() {
  withServerpod(
    'Delete',
    (sessionBuilder, _) {
      /// Delete as `run` wires it, on [world]'s services.
      ChatDeletes deletesOf(UnitWorld world) => ChatDeletes(
        agents: world.chats.agents,
        list: world.chats.list,
        transcripts: world.chats.transcripts,
        state: world.state,
        units: world.units,
        asks: world.chats.asks,
        wakes: world.wakes,
        decisions: world.decisions,
      );

      group(
        'Given a coordinator in a repository, with its server-implementer at work on S101 under its state\'s item work, and its server-reviewer, and a decision it opened on the topic agents,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;
          late String transcript;
          late int projectId;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
            await world.units.add(
              coordinator.token,
              member: 'server-implementer',
              brief: briefOf('S101', 'Start fresh'),
              item: 'work',
            );
            await world.watchWith(implementer, 'unit S101 is yours');
            await world.decisions.open(
              coordinator.token,
              topic: 'agents',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which menu?\n## A. The row\'s',
            );
            transcript = (await world.chats.transcripts.transcriptsOf(
              implementer.chatId,
            )).single.path;
            projectId = world.chats.agents.chat(coordinator.chatId)!.projectId!;
          });

          group('when the coordinator is deleted,', () {
            late List<int> deleted;
            late List<ChatListEvent> told;
            late Set<int> ids;
            late List<int> rowsLeft;
            late List<Chat> kept;
            late List<ChatListRow?> listed;
            late List<String> killed;
            late List<Decision> decisions;

            setUpAll(() async {
              told = [];
              final listening = world.chats.list.watchList().listen(told.add);
              addTearDown(listening.cancel);
              await until(() => told.isNotEmpty);
              deleted = await deletesOf(world).delete(coordinator.chatId);
              ids = {coordinator.chatId, implementer.chatId, reviewer.chatId};
              final db = sessionBuilder.build();
              kept = await Chat.db.find(
                db,
                where: (t) => t.id.inSet(ids),
                orderBy: (t) => t.id,
              );
              rowsLeft = [
                await ChatTranscript.db.count(
                  db,
                  where: (t) => t.chatId.inSet(ids),
                ),
                await TeamUnit.db.count(
                  db,
                  where: (t) => t.coordinatorChatId.equals(coordinator.chatId),
                ),
                await StateBlock.db.count(
                  db,
                  where: (t) => t.chatId.equals(coordinator.chatId),
                ),
              ];
              listed = [
                for (final chatId in ids) world.chats.list.rowOf(chatId),
              ];
              killed = [
                for (final (method, params) in world.chats.core.calls)
                  if (method == 'terminal.kill') params['terminal']! as String,
              ];
              decisions = await Decision.db.find(
                db,
                where: (t) => t.chatId.equals(coordinator.chatId),
              );
            });

            test('then it and its two members are deleted, members first.', () {
              expect(deleted, [
                implementer.chatId,
                reviewer.chatId,
                coordinator.chatId,
              ]);
            });

            test(
              'then no row of theirs is left: transcripts, units or state.',
              () {
                expect(rowsLeft, [0, 0, 0]);
              },
            );

            test(
              'then each chat\'s row stays as its id\'s alone, marked deleted, with no name, member name or session.',
              () {
                expect(
                  [
                    for (final chat in kept)
                      (
                        chat.id,
                        chat.deletedAt != null,
                        chat.name,
                        chat.memberName,
                        chat.sessionId,
                      ),
                  ],
                  [
                    for (final chatId in ids.toList()..sort())
                      (chatId, true, null, null, null),
                  ],
                );
              },
            );

            test('then the list told each one\'s removal, and has none.', () {
              expect(
                [
                  {
                    for (final event in told)
                      if (event.kind == ChatListEventKind.removed) event.chatId,
                  },
                  listed,
                ],
                [
                  ids,
                  [null, null, null],
                ],
              );
            });

            test('then each one\'s agent ended.', () {
              expect(
                killed,
                containsAll([
                  coordinator.agent.id,
                  implementer.agent.id,
                  reviewer.agent.id,
                ]),
              );
            });

            test(
              'then the implementer\'s session stays where it ran: its transcript is kept.',
              () async {
                expect(await File(transcript).exists(), isTrue);
              },
            );

            test(
              'then its decision stays with the project.',
              () {
                expect(
                  [
                    for (final decision in decisions)
                      (decision.topic, decision.projectId),
                  ],
                  [('agents', projectId)],
                );
              },
            );

            test('then its units\' and its state\'s folders are gone.', () {
              expect(
                [
                  Directory(
                    '${world.directory}/units/${coordinator.chatId}',
                  ).existsSync(),
                  Directory(
                    '${world.directory}/state/$projectId/${coordinator.chatId}',
                  ).existsSync(),
                ],
                [false, false],
              );
            });
          });
        },
      );

      group(
        'Given a coordinator with its server-implementer and its server-reviewer,',
        () {
          late UnitWorld world;
          late Teammate coordinator;
          late Teammate implementer;
          late Teammate reviewer;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            implementer = await world.member(
              coordinator,
              'implementer',
              name: 'server-implementer',
            );
            reviewer = await world.member(
              coordinator,
              'reviewer',
              name: 'server-reviewer',
            );
          });

          group('when the reviewer alone is deleted,', () {
            late List<int> deleted;
            late Chat? lead;
            late ChatListRow? row;

            setUpAll(() async {
              deleted = await deletesOf(world).delete(reviewer.chatId);
              lead = await Chat.db.findById(
                sessionBuilder.build(),
                coordinator.chatId,
              );
              row = world.chats.list.rowOf(coordinator.chatId);
            });

            test('then only the reviewer is deleted.', () {
              expect(
                [deleted, lead?.id],
                [
                  [reviewer.chatId],
                  coordinator.chatId,
                ],
              );
            });

            test(
              'then the coordinator\'s row lists its implementer alone.',
              () {
                expect(
                  [for (final member in row!.members!) member.chatId],
                  [implementer.chatId],
                );
              },
            );
          });
        },
      );

      /// Delete as `run` wires it, on [world]'s services, its decisions
      /// and pages too, which keep their images.
      ChatDeletes deletesWithDecisions(DecisionWorld world) => ChatDeletes(
        agents: world.chats.agents,
        list: world.chats.list,
        transcripts: world.chats.transcripts,
        asks: world.chats.asks,
        decisions: world.decisions,
      );

      group(
        'Given a coordinator, your message to it with blue.png, and a decision it opened with your note on it carrying red.png,',
        () {
          late DecisionWorld world;
          late Teammate lead;
          late Decision row;
          late DecisionEntry note;

          setUpAll(() async {
            world = await DecisionWorld.start(
              sessionBuilder,
            );
            lead = await world.coordinatorOf('s101-images');
            await world.chats.agents.sendToChat(
              lead.chatId,
              'Look at [image 1]',
              images: [pngImage('blue.png')],
            );
            await world.decisions.open(
              lead.token,
              topic: 'design',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which layout?\n## A. Compact',
            );
            row = (await world.rowsOf(lead)).single;
            note = await world.decisions.note(
              row.id!,
              version: 1,
              pin: 'A',
              text: 'Use [image 1]',
              images: [pngImage('red.png')],
            );
          });

          group('when the coordinator is deleted,', () {
            late Decision? decision;
            late List<String> images;

            setUpAll(() async {
              await deletesWithDecisions(world).delete(lead.chatId);
              decision = await Decision.db.findById(
                sessionBuilder.build(),
                row.id!,
              );
              images = [
                for (final entry in Directory(
                  '${world.directory}/images/${lead.chatId}',
                ).listSync())
                  entry.uri.pathSegments.last,
              ];
            });

            test('then its decision stays.', () {
              expect(decision?.topic, 'design');
            });

            test(
              'then its images folder holds the note\'s red.png alone: your message\'s blue.png went with the chat.',
              () {
                expect(images, note.images);
              },
            );
          });
        },
      );

      group(
        'Given a deleted chat with an owed decision note, its chat paused, then archived, when you wrote it, so the note woke nothing (S462),',
        () {
          late DecisionWorld world;
          late Teammate old;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, typesNotes: true);
            old = await world.coordinatorOf('s101-old');
            await world.decisions.open(
              old.token,
              topic: 'layout',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which layout?\n## A. Compact',
            );
            final row = (await world.rowsOf(old)).single;
            await world.pause(
              old,
              session: '5d0c7a21-0000-4000-8000-000000000101',
            );
            await world.chats.agents.ask(old.chatId, const m.Archive());
            await world.decisions.note(
              row.id!,
              version: 1,
              pin: 'A',
              text: 'A note for the old agent',
            );
            await until(
              () => world.logLines.contains(
                'your note waits for chat ${old.chatId}, waking nothing: '
                'archived: Reopen brings it back',
              ),
              what: 'the note to stay owed',
            );
            await deletesWithDecisions(world).delete(old.chatId);
          });

          group(
            'when a new chat is made, and you note A "A note for the new agent" on a decision of its own,',
            () {
              late Teammate fresh;
              late String notes;

              setUpAll(() async {
                fresh = await world.coordinatorOf('s101-new');
                await world.decisions.open(
                  fresh.token,
                  topic: 'layout',
                  kind: DecisionKind.one,
                  waits: true,
                  markdown: '# Which layout?\n## A. Compact',
                );
                final row = (await world.rowsOf(fresh)).single;
                await world.decisions.note(
                  row.id!,
                  version: 1,
                  pin: 'A',
                  text: 'A note for the new agent',
                );
                notes = await world.nextWatch(fresh);
              });

              test(
                'then it takes an id of its own, not the deleted chat\'s.',
                () {
                  expect(fresh.chatId, greaterThan(old.chatId));
                },
              );

              test(
                'then the notes typed into it are its own alone, none of the deleted chat\'s, which went into no agent.',
                () {
                  expect(
                    [world.typedInto(old.agent.id), notes],
                    [
                      isEmpty,
                      'layout/p1 note n1 on A · “A note for the new agent”',
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose record holds its Write of lib/picker.dart, '
        'its links and its work read from it, each reading kept in a folder of the server\'s,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;
          late String links;
          late String work;

          setUpAll(() async {
            final data = await Directory.systemTemp.createTemp('readings.');
            addTearDown(() => data.delete(recursive: true));
            links = '${data.path}/links';
            work = '${data.path}/work';
            world = await DecisionWorld.start(
              sessionBuilder,
              links: ChatLinkReader(directory: links),
              work: ChatWorkReader(directory: work),
            );
            coordinator = await world.coordinatorOf('s130-kept');
            await world.recordFor(coordinator, [
              claudeWrite(
                '/work/app/lib/picker.dart',
                cwd: '/work/app',
                at: DateTime.utc(2026, 11, 20, 9),
              ),
            ], session: 's130-kept');
            await world.chats.transcripts.links(coordinator.chatId);
            await world.chats.transcripts.work(coordinator.chatId);
          });

          group('when it is deleted,', () {
            late List<bool> before;
            late List<bool> after;

            setUpAll(() async {
              List<bool> kept() => [
                File('$links/${coordinator.chatId}.json').existsSync(),
                File('$work/${coordinator.chatId}.json').existsSync(),
              ];
              before = kept();
              await deletesWithDecisions(world).delete(coordinator.chatId);
              after = kept();
            });

            test(
              'then neither folder keeps its readings any more, as each did until then.',
              () {
                expect(
                  [before, after],
                  [
                    [true, true],
                    [false, false],
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a coordinator on a server keeping its transcripts\' scans, whose agent started the background task "Wait five minutes", '
        'and its transcript\'s scan kept,',
        () {
          late DecisionWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await DecisionWorld.start(sessionBuilder, keepsScans: true);
            coordinator = await world.coordinatorOf('s354-kept');
            final startedAt = DateTime.now().toUtc();
            await world.recordFor(coordinator, [
              claudePrompt('p1', 'Wait for the build.', startedAt),
              claudeBackgroundCall(
                'b1',
                'sleep 300',
                startedAt,
                description: 'Wait five minutes',
              ),
              claudeTaskStarted('b1', startedAt),
              claudeTurnEnd('e1', startedAt),
            ], session: 's354-kept');
            await until(
              () =>
                  world.chats.agents
                      .recordOf(coordinator.chatId)
                      ?.liveTerminal
                      ?.tasks
                      .isNotEmpty ??
                  false,
              what: 'its record to hold its task',
            );
            await world.chats.scans!.keepNow();
          });

          group('when it is deleted,', () {
            late (int, int) rows;

            setUpAll(() async {
              Future<int> rowsOfIts() async => (await KeptScan.db.find(
                sessionBuilder.build(),
                where: (t) => t.chatId.equals(coordinator.chatId),
              )).length;
              final before = await rowsOfIts();
              await deletesWithDecisions(world).delete(coordinator.chatId);
              rows = (before, await rowsOfIts());
            });

            test(
              'then its transcript\'s scan, kept until then, goes with it.',
              () {
                expect(rows, (1, 0));
              },
            );
          });
        },
      );

      group(
        'Given a coordinator\'s ask to be woken once another team\'s member server-implementer rests,',
        () {
          late UnitWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            world = await UnitWorld.start(sessionBuilder, team: quietTeam);
            coordinator = await world.coordinator();
            final other = await world.coordinator();
            final implementer = await world.member(
              other,
              'implementer',
              name: 'server-implementer',
            );
            await world.status(implementer, 'working');
            await world.wakes.rest(
              coordinator.token,
              'chat:${implementer.chatId}',
            );
          });

          group('when the coordinator is deleted,', () {
            late (int, int) rows;

            setUpAll(() async {
              Future<int> rowsOfIts() async => (await WakeAsk.db.find(
                sessionBuilder.build(),
                where: (t) => t.chatId.equals(coordinator.chatId),
              )).length;
              final before = await rowsOfIts();
              await deletesOf(world).delete(coordinator.chatId);
              rows = (before, await rowsOfIts());
            });

            test('then its ask\'s row, kept until then, goes with it.', () {
              expect(rows, (1, 0));
            });
          });
        },
      );

      group('Given a deleted chat,', () {
        late Teammate gone;

        setUpAll(() async {
          final world = await DecisionWorld.start(
            sessionBuilder,
          );
          gone = await world.coordinatorOf('s101-gone');
          await deletesWithDecisions(world).delete(gone.chatId);
        });

        test(
          'when a server starts again on its database, '
          'then it has no chat of the deleted one\'s.',
          () async {
            final again = await ChatWorld.start(sessionBuilder);

            expect(again.agents.chat(gone.chatId), isNull);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
