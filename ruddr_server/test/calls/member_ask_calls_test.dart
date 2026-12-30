import 'dart:io';

import 'package:ruddr_server/src/approvals/approval_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/member_answers.dart';
import 'package:test/test.dart';

import '../contract/support/kit.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// A member's asks go through its coordinator (S55's rule): its Allow?
/// and its stop reach its coordinator once, as a `<ruddr-watch>` line, and
/// call only once forwarded, or at once while the coordinator isn't
/// running.
void main() {
  withServerpod('A member\'s asks', (sessionBuilder, _) {
    /// A call world whose chats start in the team's roles, what each agent
    /// is owed typed in with [typesNotes].
    Future<CallWorld> worldOf({bool typesNotes = false}) async =>
        CallWorld.start(
          sessionBuilder,
          roles: await teamRoles(),
          typesNotes: typesNotes,
        );

    /// [coordinator]'s member "implementer", ready and working.
    Future<Teammate> implementerOf(
      CallWorld world,
      Teammate coordinator,
    ) async {
      final member = await startIn(
        world.chats,
        coordinator,
        'implementer',
        name: 'implementer',
      );
      await readyIn(world.chats, member);
      await world.statusOf(member.agent, 'working');
      return member;
    }

    /// The coordinator's answers, as `run` wires them, with [approvals].
    MemberAnswers answersIn(CallWorld world, ApprovalService approvals) =>
        MemberAnswers(
          withSession: <T>(action) => action(sessionBuilder.build()),
          team: world.chats.team,
          agents: world.chats.agents,
          approvals: approvals,
          list: world.chats.list,
          asks: world.chats.asks,
        );

    /// The approval service, started, closed after the test or group.
    ApprovalService approvalsIn(CallWorld world) {
      final approvals = ApprovalService(
        agents: world.chats.agents,
        ackWait: const Duration(milliseconds: 300),
      )..start();
      addTearDown(approvals.close);
      return approvals;
    }

    /// The calls made in [world] of [type] for chat [chatId].
    Future<List<Call>> callsOf(
      CallWorld world,
      CallType type,
      int chatId,
    ) async => [
      for (final call in await world.made())
        if (call.type == type && call.chatId == chatId) call,
    ];

    group('Given a coordinator and its working member "implementer",', () {
      late CallWorld world;
      late Teammate coordinator;
      late Teammate member;

      setUpAll(() async {
        world = await worldOf(typesNotes: true);
        coordinator = await coordinatorIn(world.chats);
        member = await implementerOf(world, coordinator);
      });

      group('when the member asks to run "git push origin main",', () {
        late String id;
        late List<Call> calls;
        late String watched;
        late List<(String, String?)> approvals;
        late DateTime? forYou;

        setUpAll(() async {
          id = await world.ask(member.agent, 'git push origin main');
          calls = await callsOf(world, CallType.approval, member.chatId);
          watched = await world.decisions.nextWatch(coordinator);
          approvals = [
            for (final approval
                in world.chats.list.rowOf(member.chatId)!.pendingApprovals)
              (approval.id, approval.forward),
          ];
          forYou = world.chats.list.rowOf(member.chatId)!.forYouAt;
        });

        test('then no call is made for it.', () {
          expect(calls, isEmpty);
        });

        test(
          'then the member\'s row has no event for you: its Allow? is its coordinator\'s (S211).',
          () {
            expect(forYou, isNull);
          },
        );

        test(
          'then the coordinator is typed its line, with the commands that answer it.',
          () {
            expect(
              watched,
              'implementer asks to use Bash: git push origin main (approval $id) · '
              'ruddr agent deny implementer $id · '
              'ruddr agent forward implementer $id',
            );
          },
        );

        test(
          'then the member\'s row still shows the Allow?, with no forward.',
          () {
            expect(approvals, [(id, null)]);
          },
        );
      });
    });

    group(
      'Given a coordinator, idle, and its working member "implementer",',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          await world.statusOf(coordinator.agent, 'idle');
        });

        test(
          'when the member asks to run "git push origin main", '
          'then its line is typed into the coordinator once.',
          () async {
            final id = await world.ask(member.agent, 'git push origin main');
            await until(
              () => world.decisions.typedInto(coordinator.agent.id).isNotEmpty,
            );
            await world.made();

            expect(world.decisions.typedInto(coordinator.agent.id), [
              '<ruddr-watch>\n'
                  'implementer asks to use Bash: git push origin main (approval $id) · '
                  'ruddr agent deny implementer $id · '
                  'ruddr agent forward implementer $id\n'
                  '</ruddr-watch>',
            ]);
          },
        );
      },
    );

    group(
      'Given a member\'s Allow? to run "git push origin main" whose line was typed into its coordinator,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late String id;
        late MemberAnswers answers;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          answers = answersIn(world, approvalsIn(world));
          id = await world.ask(member.agent, 'git push origin main');
          await world.made();
          await world.decisions.nextWatch(coordinator);
        });

        group(
          'when the coordinator forwards it with "It pushes to main: yours to allow.",',
          () {
            late String line;
            late List<Call> calls;
            late List<(String, String?)> approvals;
            late ChatListRow row;
            late DateTime? forwarded;

            setUpAll(() async {
              line = await answers.forward(
                coordinator.token,
                'implementer',
                id,
                'It pushes to main: yours to allow.',
              );
              calls = await callsOf(world, CallType.approval, member.chatId);
              approvals = [
                for (final approval
                    in world.chats.list.rowOf(member.chatId)!.pendingApprovals)
                  (approval.id, approval.forward),
              ];
              row = world.chats.list.rowOf(member.chatId)!;
              forwarded = world.chats.asks
                  .of(CallType.approval, id)
                  ?.forwardedAt
                  ?.toUtc();
            });

            test('then it prints that it forwarded it.', () {
              expect(line, 'forwarded implementer\'s $id');
            });

            test('then one approval call is made, naming the Allow?.', () {
              expect([for (final call in calls) call.approvalId], [id]);
            });

            test(
              'then the member\'s row\'s news and its event for you are both when it was forwarded: it came to you then (S211).',
              () {
                expect((row.newsAt, row.forYouAt), (forwarded, forwarded));
              },
            );

            test(
              'then the member\'s row shows the Allow? with the coordinator\'s note.',
              () {
                expect(approvals, [(id, 'It pushes to main: yours to allow.')]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a member\'s own dialog for "git push", its hook silent, whose line was typed into its coordinator, idle,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late String id;
        late ApprovalService approvals;

        setUp(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          await world.statusOf(coordinator.agent, 'idle');
          approvals = approvalsIn(world);
          id = await world.showDialog(member.agent, 'git push');
          await until(
            () => world.decisions.typedInto(coordinator.agent.id).isNotEmpty,
            what: 'its line, typed into the coordinator',
          );
        });

        test(
          'when its hook asks for "git push origin main" after all, '
          'then the coordinator is typed no second line.',
          () async {
            await world.ask(member.agent, 'git push origin main');
            await world.made();

            expect(world.decisions.typedInto(coordinator.agent.id), [
              contains('(approval $id)'),
            ]);
          },
        );

        test(
          'when its hook asks after all, and the coordinator denies it by the id its line gave, '
          'then the hook has the Deny with its reason.',
          () async {
            await world.ask(member.agent, 'git push origin main');

            await answersIn(
              world,
              approvals,
            ).deny(coordinator.token, 'implementer', id, 'Not to main.');

            final labels =
                (world.chats.terminals.records[member.agent.id]!['labels']!
                        as Map)
                    .cast<String, String>();
            expect(
              {
                for (final MapEntry(:key, :value) in labels.entries)
                  if (key.startsWith('ruddr.reply.') ||
                      key.startsWith('ruddr.why.'))
                    key.split('.')[1]: value,
              },
              {
                'reply': 'deny',
                'why': 'Denied by your coordinator: Not to main.',
              },
            );
          },
        );
      },
    );

    group(
      'Given a member "implementer", whose chat you titled "Push the tags", and its Allow? its coordinator forwarded,',
      () {
        late CallWorld world;
        late Teammate member;
        late String id;

        setUp(() async {
          world = await worldOf();
          final coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          await world.chats.agents.rename(member.chatId, 'Push the tags');
          await until(
            () =>
                world.chats.list.rowOf(member.chatId)?.name == 'Push the tags',
            what: 'its title on the rail\'s row',
          );
          id = await world.ask(member.agent, 'git push origin main');
          await world.made();
          await answersIn(
            world,
            approvalsIn(world),
          ).forward(coordinator.token, 'implementer', id, 'Yours.');
          await callsOf(world, CallType.approval, member.chatId);
        });

        test(
          'when the phone reads its call, '
          'then the call\'s head names it "implementer", as the rail does.',
          () async {
            final call = await world.calls.read(
              member.chatId,
              CallType.approval,
              approvalId: id,
            );

            expect(call?.chatName, 'implementer');
          },
        );
      },
    );

    group('Given a member\'s Allow? its coordinator forwarded,', () {
      late CallWorld world;
      late Teammate coordinator;
      late String id;
      late MemberAnswers answers;

      setUpAll(() async {
        world = await worldOf();
        coordinator = await coordinatorIn(world.chats);
        final member = await implementerOf(world, coordinator);
        answers = answersIn(world, approvalsIn(world));
        id = await world.ask(member.agent, 'git push origin main');
        await world.made();
        await answers.forward(coordinator.token, 'implementer', id, 'Yours.');
      });

      test(
        'when the coordinator forwards it again, '
        'then it prints that it was forwarded already.',
        () async {
          final line = await answers.forward(
            coordinator.token,
            'implementer',
            id,
            'Yours, again.',
          );

          expect(line, 'forwarded already');
        },
      );
    });

    group(
      'Given a coordinator, its member "implementer" with an Allow?, and its member "reviewer",',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate reviewer;
        late String id;
        late MemberAnswers answers;

        setUpAll(() async {
          world = await worldOf();
          coordinator = await coordinatorIn(world.chats);
          final member = await implementerOf(world, coordinator);
          reviewer = await startIn(world.chats, coordinator, 'reviewer');
          answers = answersIn(world, approvalsIn(world));
          id = await world.ask(member.agent, 'git push origin main');
          await world.made();
        });

        test(
          'when "reviewer" forwards implementer\'s Allow?, '
          'then it is refused: only the coordinator answers.',
          () async {
            final refusal = await failureOf(
              () =>
                  answers.forward(reviewer.token, 'implementer', id, 'Yours.'),
            );

            expect(
              refusal,
              agentError(
                AgentErrorKind.invalid,
                'only implementer\'s coordinator answers its asks',
              ),
            );
          },
        );
      },
    );

    group(
      'Given a coordinator and its working member "implementer", the coordinator\'s terminal gone,',
      () {
        late CallWorld world;
        late Teammate member;

        setUpAll(() async {
          world = await worldOf();
          final coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          await endIn(world.chats, coordinator);
        });

        group('when the member asks to run "git push origin main",', () {
          late String id;
          late List<Call> calls;
          late List<String?> forwards;

          setUpAll(() async {
            id = await world.ask(member.agent, 'git push origin main');
            calls = await callsOf(world, CallType.approval, member.chatId);
            await until(
              () =>
                  world.chats.list
                      .rowOf(member.chatId)
                      ?.pendingApprovals
                      .any((approval) => approval.forward != null) ??
                  false,
            );
            forwards = [
              for (final approval
                  in world.chats.list.rowOf(member.chatId)!.pendingApprovals)
                approval.forward,
            ];
          });

          test('then one approval call is made, naming the Allow?.', () {
            expect([for (final call in calls) call.approvalId], [id]);
          });

          test('then its forward says its coordinator isn\'t running.', () {
            expect(forwards, ['Its coordinator isn\'t running']);
          });
        });
      },
    );

    group(
      'Given a member\'s Allow? whose line its coordinator wasn\'t given,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late String id;

        setUpAll(() async {
          world = await worldOf();
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          id = await world.ask(member.agent, 'git push origin main');
          await world.made();
        });

        group('when the coordinator\'s chat is paused,', () {
          late List<Call> calls;
          late List<String?> forwards;

          setUpAll(() async {
            await world.decisions.pause(coordinator, session: 's55-paused');
            await until(
              () =>
                  world.chats.list
                      .rowOf(member.chatId)
                      ?.pendingApprovals
                      .any((approval) => approval.forward != null) ??
                  false,
            );
            calls = await callsOf(world, CallType.approval, member.chatId);
            forwards = [
              for (final approval
                  in world.chats.list.rowOf(member.chatId)!.pendingApprovals)
                approval.forward,
            ];
          });

          test('then one approval call is made, naming the Allow?.', () {
            expect([for (final call in calls) call.approvalId], [id]);
          });

          test('then its forward says its coordinator is paused.', () {
            expect(forwards, ['Its coordinator is paused']);
          });
        });
      },
    );

    group(
      'Given a member\'s Allow? whose line was typed into its coordinator,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          await world.ask(member.agent, 'git push origin main');
          await world.made();
          await world.decisions.nextWatch(coordinator);
        });

        test(
          'when the coordinator\'s chat is paused, '
          'then no call is made: the Allow? stays the coordinator\'s.',
          () async {
            await world.decisions.pause(coordinator, session: 's55-told');
            await until(
              () =>
                  world.chats.list.rowOf(coordinator.chatId)?.pausedAt != null,
            );

            expect(
              await callsOf(world, CallType.approval, member.chatId),
              isEmpty,
            );
          },
        );
      },
    );

    group(
      'Given a member\'s Allow? that went to you while its coordinator was paused,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          await world.decisions.pause(coordinator, session: 's55-away');
          await until(
            () => world.chats.list.rowOf(coordinator.chatId)?.pausedAt != null,
          );
          await world.ask(member.agent, 'git push origin main');
          await world.made();
        });

        test(
          'when the coordinator is back and ready, and the member asks to run "git status", '
          'then what is typed into it is the second ask\'s line alone: the first Allow? stays yours.',
          () async {
            await world.chats.agents.resume(coordinator.chatId);
            final back = await world.decisions.readyBack(coordinator.chatId);
            final second = await world.ask(member.agent, 'git status');

            expect(
              await world.decisions.nextWatch((
                agent: back,
                chatId: coordinator.chatId,
                token: tokenOf(world.chats.core, coordinator.chatId),
              )),
              'implementer asks to use Bash: git status (approval $second) · '
              'ruddr agent deny implementer $second · '
              'ruddr agent forward implementer $second',
            );
          },
        );
      },
    );

    group('Given a coordinator and its working member "implementer",', () {
      late CallWorld world;
      late Teammate coordinator;
      late Teammate member;

      setUpAll(() async {
        world = await worldOf(typesNotes: true);
        coordinator = await coordinatorIn(world.chats);
        member = await implementerOf(world, coordinator);
      });

      group('when the member reports the error "API Error: 529",', () {
        late List<Call> calls;
        late String watched;
        late String stop;

        setUpAll(() async {
          await world.statusOf(member.agent, 'error', msg: 'API Error: 529');
          calls = await callsOf(world, CallType.stopped, member.chatId);
          watched = await world.decisions.nextWatch(coordinator);
          final row = await MemberAsk.db.findFirstRow(
            sessionBuilder.build(),
            where: (t) =>
                t.chatId.equals(member.chatId) &
                t.type.equals(CallType.stopped),
          );
          stop = 's${row!.id}';
        });

        test('then no stopped call is made.', () {
          expect(calls, isEmpty);
        });

        test(
          'then the coordinator is typed its line, naming the stop by its id.',
          () {
            expect(
              watched,
              'implementer stopped: an error: API Error: 529 (stop $stop) · '
              'ruddr agent forward implementer $stop',
            );
          },
        );
      });
    });

    group(
      'Given a member stopped by the error "API Error: 529", its line given,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late MemberAnswers answers;
        late String stop;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          answers = answersIn(world, approvalsIn(world));
          await world.statusOf(member.agent, 'error', msg: 'API Error: 529');
          await world.made();
          await world.decisions.nextWatch(coordinator);
          final row = await MemberAsk.db.findFirstRow(
            sessionBuilder.build(),
            where: (t) =>
                t.chatId.equals(member.chatId) &
                t.type.equals(CallType.stopped),
          );
          stop = 's${row!.id}';
        });

        group(
          'when the coordinator forwards the stop with "Out of my hands.",',
          () {
            late String line;
            late List<Call> calls;
            late String? stopForward;

            setUpAll(() async {
              line = await answers.forward(
                coordinator.token,
                'implementer',
                stop,
                'Out of my hands.',
              );
              calls = await callsOf(world, CallType.stopped, member.chatId);
              stopForward = world.chats.list.rowOf(member.chatId)!.stopForward;
            });

            test('then it prints that it forwarded it.', () {
              expect(line, 'forwarded implementer\'s $stop');
            });

            test('then one stopped call is made.', () {
              expect(calls, hasLength(1));
            });

            test('then the member\'s row shows the stop with the note.', () {
              expect(stopForward, 'Out of my hands.');
            });
          },
        );
      },
    );

    group(
      'Given a member whose stop by an error cleared and came back,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late MemberAnswers answers;
        late String first;

        setUpAll(() async {
          world = await worldOf();
          coordinator = await coordinatorIn(world.chats);
          final member = await implementerOf(world, coordinator);
          answers = answersIn(world, approvalsIn(world));
          await world.statusOf(member.agent, 'error', msg: 'API Error: 529');
          await world.made();
          final row = await MemberAsk.db.findFirstRow(
            sessionBuilder.build(),
            where: (t) =>
                t.chatId.equals(member.chatId) &
                t.type.equals(CallType.stopped),
          );
          first = 's${row!.id}';
          await world.statusOf(member.agent, 'working');
          await world.statusOf(member.agent, 'error', msg: 'API Error: 529');
          await world.made();
        });

        test(
          'when the coordinator forwards the first stop, '
          'then it prints that it went.',
          () async {
            final line = await answers.forward(
              coordinator.token,
              'implementer',
              first,
              'Out of my hands.',
            );

            expect(line, '$first went');
          },
        );
      },
    );

    group(
      'Given a member\'s Allow? to run "rm -rf build" whose line its coordinator was given,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late String id;
        late MemberAnswers answers;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          answers = answersIn(world, approvalsIn(world));
          id = await world.ask(member.agent, 'rm -rf build');
          await world.made();
          await world.decisions.nextWatch(coordinator);
        });

        group(
          'when the coordinator denies it with "Stay inside build/." and the hook takes it,',
          () {
            late String line;
            late Map<String, String> written;

            setUpAll(() async {
              world.chats.terminals.onLabel = (terminal, labels) {
                if (terminal != member.agent.id ||
                    !labels.containsKey('ruddr.reply.$id')) {
                  return;
                }
                written = labels;
                // The hook's ack, as it takes the deny.
                world.chats.terminals.label(terminal, {
                  'ruddr.ack.$id': 'deny',
                  'ruddr.ask.$id': '',
                  'ruddr.reply.$id': '',
                  'ruddr.why.$id': '',
                });
              };
              addTearDown(() => world.chats.terminals.onLabel = null);
              line = await answers.deny(
                coordinator.token,
                'implementer',
                id,
                'Stay inside build/.',
              );
            });

            test('then it prints that it denied it.', () {
              expect(line, 'denied implementer\'s $id');
            });

            test(
              'then its reply carried the reason, as what Claude reads.',
              () {
                expect(written, {
                  'ruddr.reply.$id': 'deny',
                  'ruddr.why.$id':
                      'Denied by your coordinator: Stay inside build/.',
                });
              },
            );
          },
        );
      },
    );

    group(
      'Given a member blocked on Claude\'s own dialog, its screen Claude\'s tool prompt as its kit recorded it, its cursor on "1. Yes", "4. No" over "Esc to cancel", its line given to its coordinator,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late String id;
        late MemberAnswers answers;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          member = await implementerOf(world, coordinator);
          answers = answersIn(world, approvalsIn(world));
          world.chats.terminals.screens[member.agent.id] =
              Kit.named('claude').json('screens/permission.json')['text']!
                  as String;
          await world.statusOf(member.agent, 'blocked', kind: 'permission');
          await until(
            () =>
                world.chats.list
                    .rowOf(member.chatId)
                    ?.pendingApprovals
                    .any((approval) => approval.kind == ApprovalKind.dialog) ??
                false,
          );
          id = world.chats.list
              .rowOf(member.chatId)!
              .pendingApprovals
              .single
              .id;
          await world.made();
          await world.decisions.nextWatch(coordinator);
        });

        group(
          'when the coordinator denies it with "Ask me first." and Claude leaves its dialog,',
          () {
            late String line;
            late List<String> pressed;
            late List<(Object?, Object?, Object?)> typed;

            setUpAll(() async {
              final denying = answers.deny(
                coordinator.token,
                'implementer',
                id,
                'Ask me first.',
              );
              await until(
                () => world.chats.terminals.pressed.contains(
                  '${member.agent.id} esc',
                ),
              );
              world.chats.terminals.status(member.agent.id, 'idle');
              line = await denying;
              pressed = world.chats.terminals.pressed;
              List<(Object?, Object?, Object?)> reasons() => [
                for (final send in sends(world.chats.core))
                  if (send.$1 == member.agent.id && send.$2 == 'Ask me first.')
                    send,
              ];
              await until(() => reasons().isNotEmpty, what: 'the reason in');
              typed = reasons();
            });

            test('then it prints that it denied it.', () {
              expect(line, 'denied implementer\'s $id');
            });

            test(
              'then the dialog read Esc, its own cancel, never Down to "4. No" off the Yes its cursor rests on, as Deny chooses by the options\' words since S226 (51b47c7d).',
              () {
                expect(pressed, ['${member.agent.id} esc']);
              },
            );

            test(
              'then the reason went into the member from the coordinator\'s terminal.',
              () {
                expect(typed, [
                  (member.agent.id, 'Ask me first.', coordinator.agent.id),
                ]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a coordinator and its Antigravity member "scout", blocked on its own dialog asking to run `touch notes.txt`, and which asks what to do instead and tells hc it\'s working again as 4 goes in,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late AgentView scout;
        late String id;
        late MemberAnswers answers;

        setUpAll(() async {
          world = await worldOf(typesNotes: true);
          coordinator = await coordinatorIn(world.chats);
          answers = answersIn(world, approvalsIn(world));
          final folder = await Directory.systemTemp.createTemp('scout.');
          addTearDown(() => folder.delete(recursive: true));
          scout = await world.chats.agents.launchMember(
            LaunchRequest(kind: AgentKind.antigravity, cwd: folder.path),
            coordinatorChatId: coordinator.chatId,
            name: 'scout',
            parent: coordinator.agent.id,
          );
          await world.statusOf(scout, 'idle');
          final terminals = world.chats.terminals;
          terminals.screens[scout.id] =
              Kit.named('antigravity').json('screens/permission.json')['text']!
                  as String;
          terminals
            ..onKeys = (terminal, keys) {
              if (terminal != scout.id || keys.single != '4') return;
              terminals.screens[terminal] =
                  '● Ran (touch notes.txt)\n\n'
                  'What should Antigravity CLI do instead?\n> ';
              terminals.status(terminal, 'working');
            }
            ..status(
              scout.id,
              'blocked',
              kind: 'permission',
              msg: 'Approve Bash: touch notes.txt',
              turn: 5,
            );
          List<ApprovalRequest> pending() =>
              world.chats.list.rowOf(scout.chatId)?.pendingApprovals ?? [];
          await until(() => pending().isNotEmpty, what: 'its card');
          id = pending().single.id;
        });

        test(
          'when the coordinator denies it with "Ask me first.", '
          'then the reason goes into the member once, as the coordinator\'s message.',
          () async {
            List<(Object?, Object?, Object?)> into() => [
              for (final send in sends(world.chats.core))
                if (send.$1 == scout.id) send,
            ];

            await answers.deny(
              coordinator.token,
              'scout',
              id,
              'Ask me first.',
            );
            await until(() => into().isNotEmpty, what: 'the reason in');

            expect(into(), [
              (scout.id, 'Ask me first.', coordinator.agent.id),
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
