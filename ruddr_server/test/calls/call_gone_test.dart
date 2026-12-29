import 'dart:io';

import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../decisions/support/decision_world.dart' show writeIn;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A pushed call's gone (S112): once what it's about no longer waits for
/// you, wherever that happened, as Needs you drops it, the server tells each
/// device its push reached, naming the item its push named. A call it never
/// pushed tells none.
void main() {
  withServerpod('A pushed call\'s gone', (sessionBuilder, _) {
    group(
      'Given a coordinator\'s waiting decision "Where does the window go?" that called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int decisionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
        });

        test(
          'when its agent settles it on A, '
          'then one gone goes to the devices 3 and 5, naming the decision.',
          () async {
            await world.decisions.decisions.settle(caller.token, 'shell/p1', [
              'A',
            ]);
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when its agent withdraws it as opened by mistake, '
          'then one gone goes to the devices 3 and 5, naming the decision.',
          () async {
            await world.decisions.decisions.withdraw(
              caller.token,
              'shell/p1',
              'Opened by mistake',
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when you answer A on it, which leaves it waiting on its agent, '
          'then one gone goes to the devices 3 and 5, naming the decision.',
          () async {
            await world.decisions.decisions.answer(
              decisionId,
              version: 1,
              options: ['A'],
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when you write the note "Beside which chat?" on it, which leaves it waiting on its agent, '
          'then one gone goes to the devices 3 and 5, naming the decision.',
          () async {
            await world.decisions.decisions.note(
              decisionId,
              version: 1,
              pin: 'q',
              text: 'Beside which chat?',
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when you see its v1, '
          'then no gone goes: it still waits on you.',
          () async {
            await world.decisions.decisions.seen(decisionId, version: 1);
            await world.made();

            expect(world.gones, isEmpty);
          },
        );

        test(
          'when the server restarts, and its agent then settles it on A, '
          'then one gone goes to the devices 3 and 5, naming the decision.',
          () async {
            await world.restart();
            await world.made();
            await world.decisions.decisions.settle(caller.token, 'shell/p1', [
              'A',
            ]);
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when its agent settles it on A, and the server then restarts, '
          'then its one gone stays the only one.',
          () async {
            await world.decisions.decisions.settle(caller.token, 'shell/p1', [
              'A',
            ]);
            await world.made();
            await world.restart();
            await world.made();

            expect(world.gones, hasLength(1));
          },
        );
      },
    );

    group(
      'Given a coordinator\'s check "The list is ready to check" that it goes on without, which called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int decisionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'release',
            kind: DecisionKind.check,
            waits: false,
            markdown: '# The list is ready to check',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
        });

        test(
          'when you answer Done, '
          'then one gone goes to the devices 3 and 5, naming the check.',
          () async {
            await world.decisions.decisions.answer(
              decisionId,
              version: 1,
              options: [],
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a coordinator\'s waiting decision that called with its push reaching no device, your note "Why not below?" on it, and its agent\'s reply to that note, which called with its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int decisionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = const [];
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          decisionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
          final note = await world.decisions.decisions.note(
            decisionId,
            version: 1,
            pin: 'q',
            text: 'Why not below?',
          );
          await world.statusOf(caller.agent, 'working');
          world.reaches = [3, 5];
          await world.decisions.decisions.reply(
            caller.token,
            'shell/p1',
            note.id!,
            'Below hides the input.',
          );
          await world.made();
        });

        test(
          'when you read its reply, '
          'then one gone goes to the devices 3 and 5, naming the reply.',
          () async {
            await world.decisions.decisions.seen(decisionId);
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.reply,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when its agent settles it on A, '
          'then one gone goes to the devices 3 and 5, naming the reply.',
          () async {
            await world.decisions.decisions.settle(caller.token, 'shell/p1', [
              'A',
            ]);
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.reply,
                    chatId: caller.chatId,
                    decisionId: decisionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a working chat whose Allow? for "git push origin main" called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late AgentView agent;
        late String approvalId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          agent = await world.launch();
          approvalId = await world.ask(agent, 'git push origin main');
          await world.made();
        });

        test(
          'when its ask goes, as its hook takes it away once it\'s answered, '
          'then one gone goes to the devices 3 and 5, naming the Allow?.',
          () async {
            world.chats.terminals.label(agent.id, {
              'ruddr.ask.$approvalId': '',
            });
            await until(
              () => world.chats.list
                  .rowOf(agent.chatId)!
                  .pendingApprovals
                  .isEmpty,
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.approval,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: approvalId,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when you delete the chat, '
          'then one gone goes to the devices 3 and 5, naming the Allow?.',
          () async {
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              asks: world.chats.asks,
              decisions: world.decisions.decisions,
            ).delete(agent.chatId);
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.approval,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: approvalId,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when the server restarts, '
          'then no gone goes: the Allow? still waits.',
          () async {
            await world.restart();
            await world.made();

            expect(world.gones, isEmpty);
          },
        );
      },
    );

    group(
      'Given a working chat whose agent\'s own dialog for "git push" called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late AgentView agent;
        late String dialogId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          agent = await world.launch();
          dialogId = await world.showDialog(agent, 'git push');
          await world.made();
        });

        test(
          'when its hook asks after all, '
          'then no gone goes: the Allow? still waits.',
          () async {
            await world.ask(agent, 'git push origin main');
            await world.made();

            expect(world.gones, isEmpty);
          },
        );

        test(
          'when its hook asks after all, and takes your Allow, '
          'then one gone goes to the devices 3 and 5, naming the Allow? their push named.',
          () async {
            await world.ask(agent, 'git push origin main');
            world.hookTakes(agent, 'allow');
            await until(
              () => world.chats.list
                  .rowOf(agent.chatId)!
                  .pendingApprovals
                  .isEmpty,
              what: 'the Allow? to go from its row',
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.approval,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: dialogId,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a working chat whose Claude shows its own dialog, which called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late AgentView agent;
        late String dialogId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          agent = await world.launch();
          await world.statusOf(agent, 'blocked', kind: 'permission');
          await until(
            () =>
                world.chats.list
                    .rowOf(agent.chatId)
                    ?.pendingApprovals
                    .any((approval) => approval.kind == ApprovalKind.dialog) ??
                false,
          );
          dialogId = world.chats.list
              .rowOf(agent.chatId)!
              .pendingApprovals
              .single
              .id;
          await world.made();
        });

        test(
          'when its agent works again, the dialog answered in its terminal, '
          'then one gone goes to the devices 3 and 5, naming the dialog.',
          () async {
            await world.statusOf(agent, 'working');
            await until(
              () => world.chats.list
                  .rowOf(agent.chatId)!
                  .pendingApprovals
                  .isEmpty,
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.approval,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: dialogId,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given the desktop in front on no chat, and a working chat whose Allow? for "git push origin main" called there as a toast, never pushed,',
      () {
        late CallWorld world;
        late AgentView agent;
        late String approvalId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          watchAs(world, desktopAt(front: true));
          agent = await world.launch();
          approvalId = await world.ask(agent, 'git push origin main');
          await world.made();
        });

        test(
          'when its ask goes, as its hook takes it away once it\'s answered, '
          'then no gone goes.',
          () async {
            world.chats.terminals.label(agent.id, {
              'ruddr.ask.$approvalId': '',
            });
            await until(
              () => world.chats.list
                  .rowOf(agent.chatId)!
                  .pendingApprovals
                  .isEmpty,
            );
            await world.made();

            expect(world.gones, isEmpty);
          },
        );
      },
    );

    group(
      'Given a working chat whose Claude blocked on a question, a stop that called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          agent = await world.launch();
          await world.statusOf(agent, 'blocked', kind: 'question');
          await world.made();
        });

        test(
          'when its agent works again, the question answered, '
          'then one gone goes to the devices 3 and 5, naming its stop.',
          () async {
            await world.statusOf(agent, 'working');
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.stopped,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a working chat whose turn of your prompt "Fix the parser" ended and called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late AgentView agent;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          agent = await world.launch();
          final File transcript = await world.transcriptOf(agent);
          final at = DateTime.now().toUtc();
          final end = at.add(const Duration(seconds: 3));
          await world.write(agent, transcript, [
            claudePrompt(
              'u1',
              'Fix the parser',
              at.add(const Duration(seconds: 1)),
            ),
            claudeReply(
              'r1',
              'Fixed.',
              at.add(const Duration(seconds: 2)),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', end),
          ], end: end);
          await world.made();
        });

        test(
          'when you see the chat, '
          'then one gone goes to the devices 3 and 5, naming its finished turn.',
          () async {
            await world.chats.agents.seen(agent.chatId);
            await until(
              () => world.chats.list.rowOf(agent.chatId)?.seenAt != null,
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.finished,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when a device that hadn\'t drawn its end says you saw the chat, '
          'then no gone goes: it\'s news still (S830).',
          () async {
            final ended = world.chats.agents.forYouAtOf(agent.chatId)!;
            final drawn = ended.subtract(const Duration(minutes: 1));

            await world.chats.agents.seen(agent.chatId, upTo: drawn);
            await until(
              () => world.chats.list.rowOf(agent.chatId)?.seenAt != null,
              what: 'its row saying when you saw it',
            );
            await world.made();

            expect(world.gones, isEmpty);
          },
        );

        test(
          'when you delete the chat, '
          'then one gone goes to the devices 3 and 5, naming its finished turn.',
          () async {
            await ChatDeletes(
              agents: world.chats.agents,
              list: world.chats.list,
              transcripts: world.chats.transcripts,
              asks: world.chats.asks,
              decisions: world.decisions.decisions,
            ).delete(agent.chatId);
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.finished,
                    chatId: agent.chatId,
                    decisionId: null,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );

        test(
          'when the server restarts, '
          'then no gone goes: you haven\'t seen the chat.',
          () async {
            await world.restart();
            await world.made();

            expect(world.gones, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat whose turns of your prompts "Fix the parser" and "Fix the lexer" each ended and called, their pushes reaching the device 3,',
      () {
        late CallWorld world;
        late AgentView agent;
        late List<int> rows;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3];
          agent = await world.launch();
          final File transcript = await world.transcriptOf(agent);
          final at = DateTime.now().toUtc();
          final parsed = at.add(const Duration(seconds: 3));
          await world.write(agent, transcript, [
            claudePrompt(
              'u1',
              'Fix the parser',
              at.add(const Duration(seconds: 1)),
            ),
            claudeReply(
              'r1',
              'Fixed.',
              at.add(const Duration(seconds: 2)),
              tokens: 3000,
            ),
            claudeTurnEnd('e1', parsed),
          ], end: parsed);
          await world.made();
          final lexed = at.add(const Duration(seconds: 6));
          await world.write(agent, transcript, [
            claudePrompt(
              'u2',
              'Fix the lexer',
              at.add(const Duration(seconds: 4)),
            ),
            claudeReply(
              'r2',
              'Fixed too.',
              at.add(const Duration(seconds: 5)),
              tokens: 3000,
            ),
            claudeTurnEnd('e2', lexed),
          ], end: lexed);
          await world.made();
          rows = [
            for (final row in await Call.db.find(
              sessionBuilder.build(),
              where: (t) => t.chatId.equals(agent.chatId),
              orderBy: (t) => t.id,
            ))
              row.id!,
          ];
        });

        test(
          'when you see the chat, '
          'then each turn\'s gone names the row its push named, its own call\'s (S564).',
          () async {
            await world.chats.agents.seen(agent.chatId);
            await until(
              () => world.chats.list.rowOf(agent.chatId)?.seenAt != null,
              what: 'the chat\'s row to say you saw it',
            );
            await world.made();

            final [parser, lexer] = rows;
            expect(
              {
                'pushed': world.pushedCalls,
                'gone': [for (final gone in world.gones) gone.call],
              },
              {
                'pushed': [parser, lexer],
                'gone': [parser, lexer],
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator\'s page on "design", its notes set together, with its waiting question design/p1 "Where does Try it open?" on its #d-card that called, its push reaching the devices 3 and 5,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int questionId;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          world.reaches = [3, 5];
          final repository = await gitRepository(name: 'app');
          caller = await world.decisions.coordinatorInRepository(repository);
          await world.statusOf(caller.agent, 'working');
          await writeIn(
            repository,
            'design/index.html',
            '<section id="d" data-states="card"><p>Drawn</p></section>',
          );
          await world.decisions.pages.open(
            caller.token,
            file: '$repository/design/index.html',
            topic: 'design',
          );
          final pageId = (await world.decisions.pageRowsOf(caller)).single.id!;
          await world.decisions.pages.setNotes(pageId, PageNotes.together);
          await world.decisions.decisions.open(
            caller.token,
            topic: 'design',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does Try it open?\n## A. An overlay\n## B. The App tab',
            pageAt: '#d-card',
          );
          questionId = (await world.decisions.rowsOf(caller)).single.id!;
          await world.endTurnOf(caller.agent);
          await world.made();
        });

        test(
          'when you answer A on p1 with the page\'s notes, which leaves it waiting on your Send, '
          'then one gone goes to the devices 3 and 5, naming the question.',
          () async {
            await world.decisions.decisions.answer(
              questionId,
              version: 1,
              options: ['A'],
              withNotes: true,
            );
            await world.made();

            expect(
              [
                for (final gone in world.gones) [gone.data, gone.to],
              ],
              [
                [
                  (
                    type: CallType.decision,
                    chatId: caller.chatId,
                    decisionId: questionId,
                    approvalId: null,
                    threadId: null,
                  ),
                  [3, 5],
                ],
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
