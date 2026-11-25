import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/fresh_lines.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// Start fresh (S101; agents.md, A chat's menu, Start fresh): a new
/// session in the same chat, its name, face, place, role, model and effort
/// kept, starting from its role's instructions alone; the earlier messages
/// stay above its line, the earlier session stays Claude's or Codex's, and
/// Undo resumes it. A member keeps its team, and its coordinator is told.
void main() {
  withServerpod('Start fresh', (builder, _) {
    /// The kinds of the server's records' lines in [page], in order: its
    /// pauses', resumes' and Start freshes'.
    List<ChatItemKind> linesIn(ChatPage page) => [
      for (final item in page.items)
        if (item.kind == ChatItemKind.paused ||
            item.kind == ChatItemKind.resumed ||
            item.kind == ChatItemKind.startedFresh)
          item.kind,
    ];

    group(
      'Given Claude in the role implementer, "You implement the task.", launched at max, reporting session "s101-a", its reply by claude-opus-5-5, its turn ended,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          old = await claudeIn(
            world,
            session: 's101-a',
            effort: 'max',
            replyModel: 'claude-opus-5-5',
            role: 'implementer',
            state: 'idle',
          );
        });

        group('when it is started fresh,', () {
          late AgentView fresh;
          late List<String> run;
          late ChatPage page;
          late Chat row;

          setUpAll(() async {
            fresh = await world.agents.startFresh(old.chatId);
            run = world.runsOf(old.chatId).last;
            page = await world.streams.page(old.chatId);
            row = (await Chat.db.findById(builder.build(), old.chatId))!;
          });

          test(
            'then a new agent runs in its chat, on a new session, on the claude-opus-5-5 it ran on at max, with its role\'s instructions.',
            () {
              expect(
                [
                  fresh.chatId,
                  fresh.id != old.id,
                  run.contains('--resume'),
                  run,
                ],
                [
                  old.chatId,
                  true,
                  false,
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--effort',
                    'max',
                    '--append-system-prompt',
                    'You implement the task.',
                  ]),
                ],
              );
            },
          );

          test('then its earlier agent was stopped.', () {
            expect(world.callsTo(old.id), contains('terminal.kill'));
          });

          test(
            'then its chat shows the Start fresh line, and no pause.',
            () {
              expect(linesIn(page), [ChatItemKind.startedFresh]);
            },
          );

          test(
            'then its chat keeps session s101-a for Undo, and its mark is gone.',
            () {
              expect(
                [
                  row.freshFrom,
                  row.agentState.freshing,
                  row.agentState.relaunching,
                ],
                ['s101-a', false, false],
              );
            },
          );
        });
      },
    );

    group(
      'Given Claude in the role implementer, reporting session "s101-c", its turn ended, and the implementer\'s file edited since to "You implement it anew.",',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          old = await claudeIn(
            world,
            session: 's101-c',
            role: 'implementer',
            state: 'idle',
          );
          await File(
            '${world.agents.roles!.directory}/implementer.md',
          ).writeAsString('---\nagent: claude\n---\nYou implement it anew.\n');
        });

        test(
          'when it is started fresh, '
          'then its new agent gets the instructions as the file has them now.',
          () async {
            await world.agents.startFresh(old.chatId);

            expect(
              world.runsOf(old.chatId).last,
              containsAllInOrder([
                '--append-system-prompt',
                'You implement it anew.',
              ]),
            );
          },
        );
      },
    );

    group(
      'Given Claude reporting session "s101-b", started fresh, its new agent reporting session "s101-b-fresh",',
      () {
        late PauseWorld world;
        late AgentView old;
        late AgentView fresh;

        setUp(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          old = await claudeIn(world, session: 's101-b', state: 'idle');
          fresh = await world.agents.startFresh(old.chatId);
          final path = '${(await scratchFolder()).path}/s101-b-fresh.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            fresh.id,
            sessionId: 's101-b-fresh',
            path: path,
          );
          await world.status(fresh.id, 'idle');
        });

        group('when its Start fresh is undone,', () {
          late AgentView back;
          late List<String> run;
          late ChatPage page;
          late List<String> sessions;

          setUp(() async {
            back = await world.agents.undoFresh(old.chatId);
            run = world.runsOf(old.chatId).last;
            page = await world.streams.page(old.chatId);
            sessions = [
              for (final transcript in await world.transcripts.transcriptsOf(
                old.chatId,
              ))
                transcript.sessionId,
            ];
          });

          test('then its agent resumes session s101-b, in its chat.', () {
            expect(
              [back.chatId, back.id != fresh.id, run],
              [
                old.chatId,
                true,
                containsAllInOrder(['--resume', 's101-b']),
              ],
            );
          });

          test('then its fresh agent was stopped.', () {
            expect(world.callsTo(fresh.id), contains('terminal.kill'));
          });

          test('then its Start fresh line is gone from its chat.', () {
            expect(linesIn(page), isEmpty);
          });

          test(
            'then its chat\'s transcripts are s101-b\'s alone: the fresh session\'s left it.',
            () {
              expect(sessions, ['s101-b']);
            },
          );
        });

        test(
          'when its Start fresh is undone twice, '
          'then the second is refused: there\'s nothing left to undo.',
          () async {
            await world.agents.undoFresh(old.chatId);

            expect(
              await failureOf(() => world.agents.undoFresh(old.chatId)),
              agentError(
                AgentErrorKind.invalid,
                'chat ${old.chatId} has no Start fresh to undo',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator and its member review, in the implementer role, reporting session "s101-review", idle,',
      () {
        late PauseWorld world;
        late AgentView coordinator;
        late Chat member;

        setUpAll(() async {
          world = await PauseWorld.start(builder, roles: await teamRoles());
          coordinator = await world.launch();
          await world.status(coordinator.id, 'idle');
          final name = await world.team.start(
            tokenOf(world.core, coordinator.chatId),
            role: 'implementer',
            name: 'review',
            task: 'Review the change',
          );
          member = world.agents.chats.values.singleWhere(
            (chat) =>
                chat.coordinatorChatId == coordinator.chatId &&
                chat.memberName == name,
          );
          await until(() => world.agentOf(member.id!) != null);
          final agent = world.agentOf(member.id!)!;
          await world.status(agent.id, 'idle');
          await until(() => world.agents.waitingCount(member.id!) == 0);
          final path = '${(await scratchFolder()).path}/s101-review.jsonl';
          await writeLines(path, []);
          await world.labelSession(
            agent.id,
            sessionId: 's101-review',
            path: path,
          );
        });

        group(
          'when the coordinator starts it fresh with `ruddr agent fresh review`,',
          () {
            late String printed;
            late ChatPage page;
            late ChatPage reviewPage;
            late Chat row;
            late List<String> owed;

            setUpAll(() async {
              printed = await world.team.fresh(
                tokenOf(world.core, coordinator.chatId),
                'review',
              );
              page = await world.streams.page(coordinator.chatId);
              reviewPage = await world.streams.page(member.id!);
              row = world.chatOf(member.id!);
              owed = [
                for (final line in FreshLines(
                  world.agents,
                ).owedTo(coordinator.chatId))
                  line.line,
              ];
            });

            test('then the CLI prints that review started fresh.', () {
              expect(printed, 'started review fresh, chat ${member.id}');
            });

            test(
              'then review\'s own chat shows its Start fresh line, and the coordinator\'s none.',
              () {
                expect(
                  [linesIn(reviewPage), linesIn(page)],
                  [
                    [ChatItemKind.startedFresh],
                    <ChatItemKind>[],
                  ],
                );
              },
            );

            test(
              'then the coordinator is owed the watch\'s line that review started fresh from its role\'s instructions alone.',
              () {
                expect(owed, [
                  'review started fresh: it has its role\'s instructions '
                      'alone',
                ]);
              },
            );

            test('then review is still of its team, by its name.', () {
              expect(
                [row.coordinatorChatId, row.memberName, row.role],
                [coordinator.chatId, 'review', 'implementer'],
              );
            });
          },
        );

        test(
          'when review calls `ruddr agent fresh review` itself, '
          'then it is refused: only its coordinator starts it fresh.',
          () async {
            expect(
              await failureOf(
                () => world.team.fresh(
                  tokenOf(world.core, member.id!),
                  'review',
                ),
              ),
              agentError(
                AgentErrorKind.invalid,
                'only your coordinator starts members fresh',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a stopped Claude chat launched at max, its session "s101-ended" with its reply by claude-opus-5-5,',
      () {
        late PauseWorld world;
        late AgentView old;

        setUpAll(() async {
          world = await PauseWorld.start(builder);
          old = await claudeIn(
            world,
            session: 's101-ended',
            effort: 'max',
            replyModel: 'claude-opus-5-5',
            state: 'idle',
          );
          await world.agents.stop(old.id);
          await until(() => world.stateOf(old.chatId).endedAt != null);
        });

        group('when it is started fresh,', () {
          late List<String> run;
          late Chat row;

          setUpAll(() async {
            await world.agents.startFresh(old.chatId);
            run = world.runsOf(old.chatId).last;
            row = world.chatOf(old.chatId);
          });

          test(
            'then its new agent runs on the claude-opus-5-5 it ran on, at max, on a new session.',
            () {
              expect(
                [run, run.contains('--resume')],
                [
                  containsAllInOrder([
                    '--model',
                    'claude-opus-5-5',
                    '--effort',
                    'max',
                  ]),
                  false,
                ],
              );
            },
          );

          test(
            'then it keeps s101-ended, the session it ran last, for Undo.',
            () {
              expect(row.freshFrom, 's101-ended');
            },
          );
        });
      },
    );

    group('Given Claude paused on session "s101-paused",', () {
      late PauseWorld world;
      late AgentView paused;

      setUpAll(() async {
        world = await PauseWorld.start(builder, roles: await teamRoles());
        (paused, _) = await world.pausedChat('s101-paused');
      });

      group('when it is started fresh,', () {
        late AgentView fresh;
        late List<String> run;
        late Chat row;
        late AgentColumns state;

        setUpAll(() async {
          fresh = await world.agents.startFresh(paused.chatId);
          run = world.runsOf(paused.chatId).last;
          row = world.chatOf(paused.chatId);
          state = world.stateOf(paused.chatId);
        });

        test('then a new agent runs in its chat, on a new session.', () {
          expect(
            [fresh.chatId, run.contains('--resume')],
            [paused.chatId, false],
          );
        });

        test(
          'then it is paused no more, and keeps s101-paused for Undo.',
          () {
            expect(
              [state.pausedAt, row.freshFrom],
              [null, 's101-paused'],
            );
          },
        );
      });
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
