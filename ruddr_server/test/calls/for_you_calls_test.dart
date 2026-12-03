import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart'
    show entryTime, jsonObject;
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeCompaction,
        claudeInterrupt,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTurnEnd,
        codexNote,
        codexPrompt,
        codexReply,
        codexTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart';
import 'support/call_world.dart';

/// One event for you, three uses (S211; shell.md, One event for you):
/// whatever calls you writes its event as its call is kept, shown or not,
/// and its chat's row's news and its dot's time move with it, so a call
/// never comes from a row left where it stood. A turn you didn't start and
/// a compaction, at rest or in a run, call nothing and move neither; a
/// chat's start is where it begins in the order, with no event.
void main() {
  withServerpod('One event for you', (sessionBuilder, _) {
    /// [agent]'s row on [world]'s rail now.
    ChatListRow rowOf(CallWorld world, AgentView agent) =>
        world.chats.list.rowOf(agent.chatId)!;

    /// The lines of S294's probe (test/contract/kits/README.md) written
    /// from [from] to [to], each [by] later.
    List<String> pastedWatchesMoved(
      DateTime from,
      DateTime to,
      Duration by,
    ) => [
      for (final line in fixtureLines('claude/pasted_watches.jsonl'))
        if (jsonObject(line) case final event?)
          if (entryTime(event['timestamp']) case final written
              when !written.isBefore(from) && !written.isAfter(to))
            jsonEncode({
              ...event,
              'timestamp': written.add(by).toIso8601String(),
            }),
    ];

    test(
      'Given the calls running, '
      'when a chat is launched, '
      'then its row\'s news is its start, and it has no event for you.',
      () async {
        final world = await CallWorld.start(sessionBuilder);
        final agent = await world.launch();
        await world.made();

        final row = rowOf(world, agent);
        expect((row.newsAt, row.forYouAt), (row.createdAt.toUtc(), null));
      },
    );

    group('Given a working chat with its transcript,', () {
      late CallWorld world;
      late AgentView agent;
      late File transcript;
      late DateTime at;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.launch();
        transcript = await world.transcriptOf(agent);
        at = DateTime.now().toUtc();
      });

      group(
        'when the turn of your prompt "Fix the parser" ends at its third second, none of its members at work,',
        () {
          late DateTime end;
          late List<Call> made;

          setUp(() async {
            end = at.add(const Duration(seconds: 3));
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
            made = await world.made();
          });

          test(
            'then one finished call is made for its chat.',
            () {
              expect(
                [for (final call in made) (call.type, call.chatId)],
                [(CallType.finished, agent.chatId)],
              );
            },
          );

          test(
            'then its row\'s news and its event for you are both the turn\'s end: the event that called.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (end, end));
            },
          );
        },
      );

      group(
        'when your prompt "Check the parser." is followed by its turn\'s end, with no reply, hc saying it\'s idle,',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 1));
            await world.write(agent, transcript, [
              claudePrompt('u1', 'Check the parser.', at),
              claudeTurnEnd('e1', end),
            ], end: end);
            await world.statusOf(agent, 'idle');
            made = await world.made();
          });

          test(
            'then no call is made: your turn calls with its answer.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row has no answer and no event for you, its news still its start.',
            () {
              final row = rowOf(world, agent);
              expect(
                (row.answeredAt, row.forYouAt, row.newsAt),
                (null, null, row.createdAt.toUtc()),
              );
            },
          );
        },
      );

      group(
        'when you interrupt the turn of your prompt "Check the parser.", '
        'and a background task\'s notice starts its own turn, with its reply, which ends, hc saying it\'s idle,',
        () {
          late List<Call> made;

          setUp(() async {
            await transcript.writeAsString(
              '${claudePrompt('u1', 'Check the parser.', at)}\n'
              '${claudeInterrupt('i1', at.add(const Duration(seconds: 1)))}\n',
              mode: FileMode.append,
            );
            final end = at.add(const Duration(seconds: 4));
            await world.write(agent, transcript, [
              claudeTaskNotice(
                'b1',
                'Tests completed.',
                at.add(const Duration(seconds: 2)),
              ),
              claudeReply(
                'r1',
                'The tests passed.',
                at.add(const Duration(seconds: 3)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            await world.statusOf(agent, 'idle');
            made = await world.made();
          });

          test(
            'then no call is made: your words ended with the turn you interrupted.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row has no event for you, its news still its start.',
            () {
              final row = rowOf(world, agent);
              expect((row.forYouAt, row.newsAt), (null, row.createdAt.toUtc()));
            },
          );
        },
      );

      group(
        'when the desktop app is in front on its chat, and the turn of your prompt "Fix the parser" ends at its third second,',
        () {
          late Watching desktop;
          late DateTime end;

          setUp(() async {
            desktop = watchAs(
              world,
              desktopAt(front: true, chatId: agent.chatId),
            );
            end = at.add(const Duration(seconds: 3));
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
            'then no app shows its call and nothing is pushed.',
            () {
              expect([desktop.calls, world.pushes], [isEmpty, isEmpty]);
            },
          );

          test(
            'then its row\'s news and its event for you are both the turn\'s end all the same.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (end, end));
            },
          );
        },
      );

      group(
        'when the turn of another agent\'s message "Review the parser" ends, hc saying it\'s idle,',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                '<hc from="t9 reviewer">Review the parser</hc>',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'Reviewed.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            await world.statusOf(agent, 'idle');
            made = await world.made();
          });

          test(
            'then no call is made.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row\'s news is still its start, and it has no event for you.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (row.createdAt.toUtc(), null));
            },
          );
        },
      );

      group(
        'when the turn of the server\'s watch of two lines, which Claude marked as a paste, ends, as S294\'s probe recorded it from 21:39:45.998 to 21:39:47.022, moved to now, hc saying it\'s idle,',
        () {
          late List<Call> made;

          setUp(() async {
            final by = at.difference(
              DateTime.utc(2026, 12, 1, 21, 39, 45, 998),
            );
            await world.write(
              agent,
              transcript,
              pastedWatchesMoved(
                DateTime.utc(2026, 12, 1, 21, 39, 45, 998),
                DateTime.utc(2026, 12, 1, 21, 39, 47, 22),
                by,
              ),
              end: DateTime.utc(2026, 12, 1, 21, 39, 47, 22).add(by),
            );
            await world.statusOf(agent, 'idle');
            made = await world.made();
          });

          test(
            'then no call is made: the watch\'s turn is Ruddr\'s.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row\'s news is still its start, and it has no event for you.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (row.createdAt.toUtc(), null));
            },
          );
        },
      );

      group(
        'when Claude compacts its context in the run of another agent\'s message "Review the parser", and that turn ends,',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 4));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                '<hc from="t9 reviewer">Review the parser</hc>',
                at.add(const Duration(seconds: 1)),
              ),
              claudeCompaction(
                'k1',
                at.add(const Duration(seconds: 2)),
                trigger: 'auto',
                before: 160000,
                after: 20000,
              ),
              claudeReply(
                'r1',
                'Reviewed.',
                at.add(const Duration(seconds: 3)),
                tokens: 22000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then no call is made.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row\'s news is still its start, and it has no event for you.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (row.createdAt.toUtc(), null));
            },
          );
        },
      );

      group(
        'when the turn of another agent\'s message ends, and its context is compacted at rest after it,',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              claudePrompt(
                'u1',
                '<hc from="t9 reviewer">Review the parser</hc>',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'Reviewed.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            await world.statusOf(agent, 'idle');
            await transcript.writeAsString(
              '${claudeCompaction('k1', at.add(const Duration(seconds: 5)), trigger: 'manual', before: 40000, after: 12000)}\n',
              mode: FileMode.append,
            );
            await until(() => rowOf(world, agent).contextTokens == 12000);
            made = await world.made();
          });

          test(
            'then no call is made.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row\'s news is still its start, and it has no event for you.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (row.createdAt.toUtc(), null));
            },
          );
        },
      );

      group('when an Allow? for "git push" comes,', () {
        late List<Call> made;
        late DateTime asked;

        setUp(() async {
          await world.ask(agent, 'git push');
          made = await world.made();
          asked = rowOf(world, agent).pendingApprovals.single.requestedAt;
        });

        test(
          'then one Allow? call is made for its chat.',
          () {
            expect(
              [for (final call in made) (call.type, call.chatId)],
              [(CallType.approval, agent.chatId)],
            );
          },
        );

        test(
          'then its row\'s news and its event for you are both when it was asked.',
          () {
            final row = rowOf(world, agent);
            expect((row.newsAt, row.forYouAt), (asked, asked));
          },
        );
      });

      group('when its program exits on its own with code 1,', () {
        late List<Call> made;
        late DateTime stopped;

        setUp(() async {
          await world.exit(agent, 1);
          made = await world.made();
          stopped = DateTime.fromMillisecondsSinceEpoch(
            world.chats.terminals.records[agent.id]!['finished_ms']! as int,
            isUtc: true,
          );
        });

        test(
          'then one stop call is made for its chat.',
          () {
            expect(
              [for (final call in made) (call.type, call.chatId)],
              [(CallType.stopped, agent.chatId)],
            );
          },
        );

        test(
          'then its row\'s news and its event for you are both when it stopped.',
          () {
            final row = rowOf(world, agent);
            expect((row.newsAt, row.forYouAt), (stopped, stopped));
          },
        );
      });
    });

    group('Given a Codex chat working, with its transcript,', () {
      late CallWorld world;
      late AgentView agent;
      late File transcript;
      late DateTime at;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder);
        agent = await world.chats.launch(kind: AgentKind.codex);
        await world.statusOf(agent, 'working');
        transcript = await world.transcriptOf(agent);
        at = DateTime.now().toUtc();
      });

      group(
        'when your prompt "Check the parser." is followed by Codex\'s progress note "Reading the lexer first.", and its turn ends with no answer, hc saying it\'s idle,',
        () {
          late List<Call> made;

          setUp(() async {
            final end = at.add(const Duration(seconds: 2));
            await world.write(agent, transcript, [
              codexPrompt('owner-task', 'Check the parser.', at),
              codexNote(
                'note-1',
                'Reading the lexer first.',
                at.add(const Duration(seconds: 1)),
              ),
              codexTurnEnd(end),
            ], end: end);
            await world.statusOf(agent, 'idle');
            made = await world.made();
          });

          test(
            'then no call is made: a progress note is no answer.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row has no event for you, its news still its start.',
            () {
              final row = rowOf(world, agent);
              expect((row.forYouAt, row.newsAt), (null, row.createdAt.toUtc()));
            },
          );
        },
      );

      group(
        'when your prompt "Check the parser." is followed by Codex\'s progress note "Reading the lexer first.", its answer "The parser is fine.", and its turn\'s end,',
        () {
          late DateTime end;
          late List<Call> made;

          setUp(() async {
            end = at.add(const Duration(seconds: 3));
            await world.write(agent, transcript, [
              codexPrompt('owner-task', 'Check the parser.', at),
              codexNote(
                'note-1',
                'Reading the lexer first.',
                at.add(const Duration(seconds: 1)),
              ),
              codexReply(
                'answer-1',
                'The parser is fine.',
                at.add(const Duration(seconds: 2)),
              ),
              codexTurnEnd(end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then one finished call is made for its chat.',
            () {
              expect(
                [for (final call in made) (call.type, call.chatId)],
                [(CallType.finished, agent.chatId)],
              );
            },
          );

          test(
            'then its row\'s news and its event for you are both the turn\'s end, never the note\'s.',
            () {
              final row = rowOf(world, agent);
              expect((row.newsAt, row.forYouAt), (end, end));
            },
          );
        },
      );
    });

    group('Given a working coordinator in "app",', () {
      late CallWorld world;
      late Teammate caller;

      setUp(() async {
        world = await CallWorld.start(sessionBuilder, typesNotes: true);
        caller = await world.decisions.coordinatorOf('app');
        await world.statusOf(caller.agent, 'working');
      });

      group(
        'when its agent opens a decision it waits for, its turn going on,',
        () {
          late List<Call> made;

          setUp(() async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Where does the window go?\n## A. Beside the chat',
            );
            made = await world.made();
          });

          test(
            'then no call is made.',
            () {
              expect(made, isEmpty);
            },
          );

          test(
            'then its row\'s news is still its start, and it has no event for you: it waits on you only once its agent\'s turn ends.',
            () {
              final row = rowOf(world, caller.agent);
              expect((row.newsAt, row.forYouAt), (row.createdAt.toUtc(), null));
            },
          );
        },
      );

      test(
        'when its agent opens a decision it waits for, and its turn ends, '
        'then its row\'s news and its event for you are both its turn\'s end, as its call came.',
        () async {
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where does the window go?\n## A. Beside the chat',
          );
          await world.endTurnOf(caller.agent);
          await world.made();

          final row = rowOf(world, caller.agent);
          expect(
            (row.newsAt, row.forYouAt),
            (row.lastTurnEndedAt, row.lastTurnEndedAt),
          );
        },
      );

      group(
        'when its agent opens a decision it waits for, and its turn ends with a command left running, hc saying it works beside its shell,',
        () {
          late DateTime end;
          late List<Call> made;

          setUp(() async {
            await world.decisions.decisions.open(
              caller.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Where does the window go?\n## A. Beside the chat',
            );
            final transcript = await world.transcriptOf(caller.agent);
            await world.statusOf(
              caller.agent,
              'working',
              msg: '1 shell still running',
            );
            end = DateTime.now().toUtc();
            await world.write(caller.agent, transcript, [
              claudeTurnEnd('e1', end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then one decision call is made: a command left running is no work.',
            () {
              expect(
                [for (final call in made) (call.type, call.chatId)],
                [(CallType.decision, caller.chatId)],
              );
            },
          );

          test(
            'then its row\'s news and its event for you are both its turn\'s end.',
            () {
              final row = rowOf(world, caller.agent);
              expect((row.newsAt, row.forYouAt), (end, end));
            },
          );
        },
      );
    });

    group(
      'Given a working coordinator with its transcript, and its implementer working on its coordinator\'s mail "Fix the lexer",',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late File transcript;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          coordinator = await coordinatorIn(world.chats);
          await world.statusOf(coordinator.agent, 'working');
          transcript = await world.transcriptOf(coordinator.agent);
          final implementer = await startIn(
            world.chats,
            coordinator,
            'implementer',
          );
          final at = DateTime.now().toUtc();
          await world.beginTurnOf(
            implementer.agent,
            claudePrompt(
              'task',
              '<hc from="${coordinator.agent.id} coordinator">Fix the lexer</hc>',
              at,
            ),
            at: at,
          );
        });

        group(
          'when the turn of your prompt "Fix the parser" ends, with its answer, hc saying it\'s idle,',
          () {
            late List<Call> made;

            setUp(() async {
              final at = DateTime.now().toUtc();
              final end = at.add(const Duration(seconds: 3));
              await world.write(coordinator.agent, transcript, [
                claudePrompt(
                  'u1',
                  'Fix the parser',
                  at.add(const Duration(seconds: 1)),
                ),
                claudeReply(
                  'r1',
                  'Started the implementer.',
                  at.add(const Duration(seconds: 2)),
                  tokens: 3000,
                ),
                claudeTurnEnd('e1', end),
              ], end: end);
              await world.statusOf(coordinator.agent, 'idle');
              made = await world.made();
            });

            test(
              'then no call is made: its member is at work.',
              () {
                expect(made, isEmpty);
              },
            );

            test(
              'then its row has no event for you: its answer is none apart from a call.',
              () {
                expect(rowOf(world, coordinator.agent).forYouAt, isNull);
              },
            );
          },
        );
      },
    );

    group(
      'Given a working coordinator with its transcript, and its implementer, whose turn of its task "Fix the parser" ended with a command left running, hc saying it works beside its shell,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late File transcript;

        setUp(() async {
          world = await CallWorld.start(
            sessionBuilder,
            roles: await teamRoles(),
          );
          coordinator = await coordinatorIn(world.chats);
          await world.statusOf(coordinator.agent, 'working');
          transcript = await world.transcriptOf(coordinator.agent);
          final implementer = await startIn(
            world.chats,
            coordinator,
            'implementer',
            task: 'Fix the parser',
          );
          await readyIn(world.chats, implementer);
          final at = DateTime.now().toUtc();
          final ended = at.add(const Duration(seconds: 2));
          await world.write(
            implementer.agent,
            await world.transcriptOf(implementer.agent),
            [
              claudePrompt('m1', 'Fix the parser', at),
              claudeReply(
                'm2',
                'The parser tests run in the background.',
                at.add(const Duration(seconds: 1)),
                tokens: 3000,
              ),
              claudeTurnEnd('m3', ended),
            ],
            end: ended,
          );
          await world.statusOf(
            implementer.agent,
            'working',
            msg: '1 shell still running',
          );
          await until(
            () => !world.chats.agents.atWorkOf(implementer.chatId),
          );
        });

        group('when the turn of your prompt "Fix the parser" ends,', () {
          late DateTime end;
          late List<Call> made;

          setUp(() async {
            final at = DateTime.now().toUtc();
            end = at.add(const Duration(seconds: 3));
            await world.write(coordinator.agent, transcript, [
              claudePrompt(
                'u1',
                'Fix the parser',
                at.add(const Duration(seconds: 1)),
              ),
              claudeReply(
                'r1',
                'The implementer is done.',
                at.add(const Duration(seconds: 2)),
                tokens: 3000,
              ),
              claudeTurnEnd('e1', end),
            ], end: end);
            made = await world.made();
          });

          test(
            'then one finished call is made: its member isn\'t at work.',
            () {
              expect(
                [for (final call in made) (call.type, call.chatId)],
                [(CallType.finished, coordinator.chatId)],
              );
            },
          );

          test(
            'then its row\'s news and its event for you are both the turn\'s end.',
            () {
              final row = rowOf(world, coordinator.agent);
              expect((row.newsAt, row.forYouAt), (end, end));
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
