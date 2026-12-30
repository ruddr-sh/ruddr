import 'dart:async';
import 'dart:convert';

import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/member_answers.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart' show resumeNote;
import 'package:test/test.dart';

import '../agents/support/fleet_shows.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/held_reads.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/fake_clock.dart';
import 'support/resume_world.dart';

typedef _Agent = ({String agentId, int chatId, String path});

/// As the server starts, what concerns one chat waits for that chat's
/// transcripts alone (S984; startup.md, *A server restart is invisible unless
/// it fails*): an agent's try, your Resume, a coordinator's answer on its
/// member's card, and when an agent last answered. In each, another chat's
/// transcript is held from being read, as a start's reads of every chat take
/// minutes on a busy computer.
void main() {
  withServerpod(
    'What a start waits for, chat by chat',
    (builder, _) {
      DateTime at(int hour, int minute, [int second = 0]) =>
          DateTime.utc(2026, 12, 29, hour, minute, second);

      /// [world]'s Claude agent of [session], whose turn a usage limit stopped
      /// at [stopped], which resets at [resets], in Claude's [words].
      Future<_Agent> limited(
        ResumeWorld world,
        String session, {
        required DateTime stopped,
        required DateTime resets,
        required String words,
      }) async {
        final agent = await world.idleAgent(session);
        await world.writes(agent.path, [
          claudeApiError(
            'limit',
            words,
            stopped,
            error: 'rate_limit',
            apiError: 'usage_limit_reached',
            resetsAt: resets,
          ),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its limit held',
        );
        return agent;
      }

      /// [world]'s Claude agent of [session], whose turn stopped at [stopped]
      /// on Claude at capacity.
      Future<_Agent> atCapacity(
        ResumeWorld world,
        String session, {
        required DateTime stopped,
      }) async {
        final agent = await world.idleAgent(session);
        await world.writes(agent.path, [
          claudeApiError(
            'capacity',
            'API Error: 529 Overloaded. The API is at capacity',
            stopped,
            error: 'server_error',
          ),
        ]);
        await world.status(agent.agentId, 'error');
        await until(
          () => world.interruptionOf(agent.chatId) != null,
          what: 'its stop held',
        );
        return agent;
      }

      /// [agent]'s try, due at [due], goes in, and its transcript begins its
      /// turn then, as it works on it.
      Future<void> tryBegins(
        ResumeWorld world,
        _Agent agent, {
        required DateTime due,
      }) async {
        world.clock.moveTo(due);
        await until(
          () => world.typedInto(agent.agentId).contains(resumeNote),
          what: 'its try',
        );
        await world.status(agent.agentId, 'working');
        await world.writes(agent.path, [
          claudePrompt('try', resumeNote, due),
        ]);
        await until(
          () =>
              world.chats.agents
                  .recordOf(agent.chatId)
                  ?.liveTerminal
                  ?.begunAt ==
              due,
          what: 'its try\'s turn begun',
        );
      }

      /// A server started at [now] on the hc and the chats that [before],
      /// closed, left, once it waits on a read of the transcript [held] holds.
      Future<ResumeWorld> startedAgain(
        ResumeWorld before, {
        required DateTime now,
        required HeldReads held,
      }) async {
        before.clock.moveTo(now);
        final world = await held.run(
          () => ResumeWorld.start(
            builder,
            clock: before.clock,
            core: before.chats.core,
            terminals: before.chats.terminals,
            waitsForHc: false,
          ),
        );
        await untilDone(held.held, 'the start to reach the held transcript');
        return world;
      }

      /// The reads of the transcript at [path], held from now until they're
      /// released, or the test or group is over.
      HeldReads holdingReadsOf(String path) {
        final reads = HeldReads(path)..hold();
        addTearDown(reads.release);
        return reads;
      }

      /// [world]'s clock runs on, from one wait's end to the next, until
      /// [holds].
      Future<void> runsUntil(
        ResumeWorld world,
        bool Function() holds, {
        required String what,
      }) => until(() {
        if (holds()) return true;
        if (world.clock.waiting.firstOrNull case final next?) {
          world.clock.moveTo(next);
        }
        return false;
      }, what: what);

      group(
        'Given a Claude agent stopped at 17:00 on its usage limit until 17:05, '
        'and another stopped at 17:00 on Claude at capacity, whose try began at 17:01 and got through at 17:01:20, the server down since 17:01:10,',
        () {
          late ResumeWorld before;
          late _Agent limit;
          late _Agent through;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(at(17, 0)),
            );
            limit = await limited(
              before,
              's984-limit',
              stopped: at(17, 0),
              resets: at(17, 5),
              words: 'You\'ve hit your limit · resets 5:05pm',
            );
            through = await atCapacity(
              before,
              's984-through',
              stopped: at(17, 0),
            );
            await tryBegins(before, through, due: at(17, 1));
            before.clock.moveTo(at(17, 1, 10));
            await before.close();
            await before.writes(through.path, [
              claudeReply(
                'passes',
                'The suite passes.',
                at(17, 1, 15),
                tokens: 2000,
              ),
              claudeTurnEnd('try-end', at(17, 1, 20)),
            ]);
            before.chats.terminals.status(through.agentId, 'idle');
          });

          group(
            'when it starts again at 17:10 with the other\'s transcript held from being read,',
            () {
              late HeldReads reads;
              late ResumeWorld world;
              late ChatLostConnection? runUnread;

              setUpAll(() async {
                reads = holdingReadsOf(through.path);
                world = await startedAgain(
                  before,
                  now: at(17, 10),
                  held: reads,
                );
                await runsUntil(
                  world,
                  () => world.typedInto(limit.agentId).isNotEmpty,
                  what: 'the try of the one whose limit ended',
                );
                runUnread = world.chats.agents.lostConnectionOf(through.chatId);
              });

              test(
                'then the one whose limit ended gets "Continue where you stopped.".',
                () {
                  expect(world.typedInto(limit.agentId), [resumeNote]);
                },
              );

              test(
                'then the other\'s run of tries isn\'t ended before its transcript is read.',
                () {
                  expect(runUnread?.since.toUtc(), at(17, 0));
                },
              );

              group('and that transcript is then read,', () {
                late List<LostConnectionLine?> lines;

                setUpAll(() async {
                  reads.release();
                  await runsUntil(
                    world,
                    () =>
                        world.chats.agents.lostConnectionOf(through.chatId) ==
                        null,
                    what: 'the other\'s run over',
                  );
                  final page = await world.chats.streams.page(through.chatId);
                  lines = [
                    for (final item in page.items)
                      if (item.kind == ChatItemKind.lostConnection)
                        item.lostConnection,
                  ];
                });

                test(
                  'then the other\'s run ended at 17:01:20, back, as its transcript tells.',
                  () {
                    expect(
                      [
                        for (final line in lines)
                          (line?.endedAt?.toUtc(), line?.endedFor),
                      ],
                      [(at(17, 1, 20), LostConnectionEnd.back)],
                    );
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given two Claude agents stopped at 17:00 on Claude at capacity, the first\'s try due at 17:01 and the second\'s at 17:02, the server down since 17:00:30,',
        () {
          late ResumeWorld before;
          late _Agent first;
          late _Agent second;

          setUpAll(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(at(17, 0)),
            );
            first = await atCapacity(
              before,
              's984-apart-first',
              stopped: at(17, 0),
            );
            second = await atCapacity(
              before,
              's984-apart-second',
              stopped: at(17, 0),
            );
            before.clock.moveTo(at(17, 0, 30));
            await before.close();
          });

          group(
            'when it starts again at 17:10 with the first\'s transcript held from being read,',
            () {
              late HeldReads reads;
              late ResumeWorld world;
              late DateTime secondWent;
              late List<List<String>> typedThen;

              setUpAll(() async {
                reads = holdingReadsOf(first.path);
                world = await startedAgain(
                  before,
                  now: at(17, 10),
                  held: reads,
                );
                await runsUntil(
                  world,
                  () => world.typedInto(second.agentId).isNotEmpty,
                  what: 'the second\'s try',
                );
                secondWent = world.clock.now();
                typedThen = [
                  world.typedInto(first.agentId),
                  world.typedInto(second.agentId),
                ];
              });

              test(
                'then the second gets "Continue where you stopped.", and the first nothing.',
                () {
                  expect(typedThen, [
                    <String>[],
                    [resumeNote],
                  ]);
                },
              );

              group('and that transcript is then read,', () {
                late DateTime? firstNext;

                setUpAll(() async {
                  reads.release();
                  await until(
                    () =>
                        world
                            .interruptionOf(first.chatId)
                            ?.nextTryAt
                            ?.isAfter(secondWent) ??
                        false,
                    what: 'the first\'s try timed after the second\'s',
                  );
                  firstNext = world.interruptionOf(first.chatId)?.nextTryAt;
                  await runsUntil(
                    world,
                    () => world.typedInto(first.agentId).isNotEmpty,
                    what: 'the first\'s try',
                  );
                });

                test(
                  'then the first\'s try is a minute after the second\'s.',
                  () {
                    expect(
                      firstNext,
                      secondWent.add(const Duration(minutes: 1)),
                    );
                  },
                );

                test(
                  'then the first gets "Continue where you stopped." too.',
                  () {
                    expect(world.typedInto(first.agentId), [resumeNote]);
                  },
                );
              });
            },
          );
        },
      );

      group(
        'Given two Claude agents stopped at 17:00 on Claude at capacity, the first\'s try due at 17:01 and the second\'s at 17:02, the server down since 17:00:30, '
        'and started again at 17:10 with both transcripts held from being read,',
        () {
          late HeldReads firsts;
          late HeldReads seconds;
          late ResumeWorld world;
          late _Agent first;
          late _Agent second;

          setUp(() async {
            final before = await ResumeWorld.start(
              builder,
              clock: FakeClock(at(17, 0)),
            );
            first = await atCapacity(
              before,
              's984-window-first',
              stopped: at(17, 0),
            );
            second = await atCapacity(
              before,
              's984-window-second',
              stopped: at(17, 0),
            );
            before.clock.moveTo(at(17, 0, 30));
            await before.close();
            firsts = holdingReadsOf(first.path);
            seconds = holdingReadsOf(second.path);
            world = await firsts.run(
              () => startedAgain(before, now: at(17, 10), held: seconds),
            );
            await untilDone(firsts.held, 'the start to reach the first\'s');
          });

          test(
            'when the second\'s is read 10 ms short of the wait for reads that end together, and the first\'s 20 ms after it, '
            'then the first\'s try goes in first, and the second\'s is a minute after it.',
            () async {
              final together = world.resume.inOrderWithin;
              const short = Duration(milliseconds: 10);
              final secondRead = at(17, 10).add(together - short);
              world.clock.moveTo(secondRead);
              seconds.release();
              await until(
                () => world.clock.waiting.contains(secondRead.add(together)),
                what: 'the second\'s to wait for the first\'s',
              );
              final firstRead = secondRead.add(short * 2);
              world.clock.moveTo(firstRead);
              firsts.release();
              await until(
                () => world.typedInto(first.agentId).isNotEmpty,
                what: 'the first\'s try',
              );

              expect(
                [
                  world.typedInto(first.agentId),
                  world.typedInto(second.agentId),
                  world.interruptionOf(second.chatId)?.nextTryAt,
                ],
                [
                  [resumeNote],
                  isEmpty,
                  firstRead.add(const Duration(minutes: 1)),
                ],
              );
            },
          );
        },
      );

      group(
        'Given two Claude agents stopped at 17:00 on Claude at capacity, the first\'s try due at 17:01 and the second\'s at 17:02, the server down since 17:00, '
        'and the first\'s agent gone on at 17:06, its turn ended at 17:07,',
        () {
          late ResumeWorld before;
          late _Agent wentOn;
          late _Agent stopped;

          setUp(() async {
            before = await ResumeWorld.start(
              builder,
              clock: FakeClock(at(17, 0)),
            );
            wentOn = await atCapacity(
              before,
              's984-went-on',
              stopped: at(17, 0),
            );
            stopped = await atCapacity(
              before,
              's984-beside',
              stopped: at(17, 0),
            );
            await before.close();
            await before.writes(wentOn.path, [
              claudePrompt('goes-on', 'Check the parser.', at(17, 6)),
              claudeReply(
                'parser',
                'The parser passes.',
                at(17, 6, 30),
                tokens: 2000,
              ),
              claudeTurnEnd('goes-on-end', at(17, 7)),
            ]);
            before.chats.terminals.status(wentOn.agentId, 'idle');
          });

          group(
            'when it starts again at 17:10, that transcript read only once the other got its try, and the time of its own try passes,',
            () {
              late List<Object?> whileUnread;
              late List<Object?> since;
              late Interruption? stop;

              setUp(() async {
                final reads = holdingReadsOf(wentOn.path);
                final world = await startedAgain(
                  before,
                  now: at(17, 10),
                  held: reads,
                );
                await runsUntil(
                  world,
                  () => world.typedInto(stopped.agentId).isNotEmpty,
                  what: 'the other\'s try',
                );
                whileUnread = world.typedInto(wentOn.agentId);
                reads.release();
                await until(
                  () => world.interruptionOf(wentOn.chatId) == null,
                  what: 'the stop of the one that went on over',
                );
                world.clock.moveTo(at(17, 20));
                try {
                  await until(
                    () => world.typedInto(wentOn.agentId).isNotEmpty,
                    within: absentFor,
                    what: 'something typed into the one that went on',
                  );
                } on TimeoutException {
                  // Nothing went in, as its turn since tells.
                }
                since = world.typedInto(wentOn.agentId);
                stop = world.interruptionOf(wentOn.chatId);
              });

              test('then nothing goes into the one that went on.', () {
                expect([whileUnread, since], [isEmpty, isEmpty]);
              });

              test('then the one that went on is stopped no more.', () {
                expect(stop, isNull);
              });
            },
          );
        },
      );

      group(
        'Given a Claude agent stopped at 17:00 on its usage limit until 19:30, another stopped at 17:00 on Claude at capacity, '
        'and the server started again at 17:10 with the other\'s transcript held from being read,',
        () {
          late ResumeWorld world;
          late _Agent limit;

          setUp(() async {
            final before = await ResumeWorld.start(
              builder,
              clock: FakeClock(at(17, 0)),
            );
            limit = await limited(
              before,
              's984-yours',
              stopped: at(17, 0),
              resets: at(19, 30),
              words: 'You\'ve hit your limit · resets 7:30pm',
            );
            final other = await atCapacity(
              before,
              's984-yours-other',
              stopped: at(17, 0),
            );
            await before.close();
            world = await startedAgain(
              before,
              now: at(17, 10),
              held: holdingReadsOf(other.path),
            );
          });

          test(
            'when you resume the one its limit holds, '
            'then it gets "Continue where you stopped." before its limit resets.',
            () async {
              await untilDone(
                world.resume.resumeNow(limit.chatId),
                'your Resume taken',
              );
              await runsUntil(
                world,
                () => world.typedInto(limit.agentId).isNotEmpty,
                what: 'its try',
              );

              expect(
                [
                  world.typedInto(limit.agentId),
                  world.clock.now().isBefore(at(19, 30)),
                ],
                [
                  [resumeNote],
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given two Claude chats, the first\'s agent last answered at 16:29, '
        'and the server started again with the second\'s transcript held from being read,',
        () {
          late ChatWorld world;
          late AgentView first;

          setUp(() async {
            final before = await ChatWorld.start(builder);
            first = await before.launch();
            await before.recordFor(first, [
              claudePrompt('u1', 'Check the parser.', at(16, 28)),
              claudeReply('r1', 'It passes.', at(16, 29), tokens: 2000),
              claudeTurnEnd('e1', at(16, 29)),
            ], session: 's984-answered');
            final second = await before.launch();
            final held = await before.recordFor(second, [
              claudePrompt('u1', 'Check the lexer.', at(16, 30)),
              claudeReply('r1', 'It passes.', at(16, 31), tokens: 2000),
              claudeTurnEnd('e1', at(16, 31)),
            ], session: 's984-held');
            await before.close();
            final reads = holdingReadsOf(held);
            world = await reads.run(
              () => ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
              ),
            );
            await untilDone(
              reads.held,
              'the start to reach the held transcript',
            );
          });

          test(
            'when it\'s asked when the first\'s agent last answered, '
            'then it says 16:29.',
            () async {
              DateTime? answered;
              await until(() async {
                answered = await world.list.lastAnswerOn(first.id, null);
                return answered != null;
              }, what: 'when it last answered');

              expect(answered?.toUtc(), at(16, 29));
            },
          );
        },
      );

      group(
        'Given a coordinator, its member "implementer" waiting on an Allow? for `git push origin main`, another chat, '
        'and the server started again with that other chat\'s transcript held from being read,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late Teammate member;
          late MemberAnswers answers;
          late String allow;

          setUp(() async {
            final roles = await teamRoles();
            final before = await ChatWorld.start(builder, roles: roles);
            coordinator = await coordinatorIn(before);
            member = await startIn(
              before,
              coordinator,
              'implementer',
              name: 'implementer',
            );
            await readyIn(before, member);
            await statusShown(
              before.agents,
              before.terminals,
              member.agent.id,
              'working',
            );
            // Its agent blocked, then its hook's ask, by an id that says when.
            await fleetShows(
              before.agents,
              member.agent.id,
              (view) => view.status?.state == AgentState.blocked,
              what: 'its agent blocked',
              report: () => before.terminals.status(
                member.agent.id,
                'blocked',
                kind: 'permission',
              ),
            );
            before.terminals.label(member.agent.id, {
              'ruddr.ask.a${DateTime.now().microsecondsSinceEpoch * 1000}':
                  jsonEncode({'tool': 'Bash', 'what': 'git push origin main'}),
            });
            ApprovalRequest? asked() => before.list
                .rowOf(member.chatId)
                ?.pendingApprovals
                .where((approval) => approval.kind != ApprovalKind.dialog)
                .firstOrNull;
            await until(() => asked() != null, what: 'the Allow? on its row');
            allow = asked()!.id;
            final other = await before.launch();
            final held = await before.recordFor(other, [
              claudePrompt('u1', 'Check the lexer.', at(16, 30)),
              claudeReply('r1', 'It passes.', at(16, 31), tokens: 2000),
              claudeTurnEnd('e1', at(16, 31)),
            ], session: 's984-other');
            await before.close();
            final reads = holdingReadsOf(held);
            world = await reads.run(
              () => ChatWorld.start(
                builder,
                roles: roles,
                core: before.core,
                terminals: before.terminals,
                waitsForHc: false,
              ),
            );
            final approvals = ApprovalService(
              agents: world.agents,
              ackWait: const Duration(milliseconds: 300),
            )..start();
            addTearDown(approvals.close);
            answers = MemberAnswers(
              withSession: world.withSession,
              team: world.team,
              agents: world.agents,
              approvals: approvals,
              list: world.list,
              asks: world.asks,
            );
          });

          test(
            'when the coordinator denies it at once, '
            'then hc has the deny for its hook.',
            () async {
              await untilDone(
                answers.deny(
                  coordinator.token,
                  'implementer',
                  allow,
                  'Not to main.',
                ),
                'the deny taken',
              );

              final labels =
                  world.terminals.records[member.agent.id]!['labels']! as Map;
              expect(labels['ruddr.reply.$allow'], 'deny');
            },
          );

          test(
            'when the coordinator forwards it at once, '
            'then it prints that it forwarded it.',
            () async {
              final line = await untilDone(
                answers.forward(
                  coordinator.token,
                  'implementer',
                  allow,
                  'It pushes to main: yours to allow.',
                ),
                'the forward taken',
              );

              expect(line, 'forwarded implementer\'s $allow');
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
