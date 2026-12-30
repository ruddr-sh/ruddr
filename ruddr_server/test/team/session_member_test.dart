import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A session from outside Ruddr comes in as a member of a coordinator's
/// team (S54): `ruddr agent start <role> --name <name> --session <id>`
/// resumes it under Ruddr's launch, in its own folder, as it ran, with no
/// first message, recorded under the coordinator's chat with the role and
/// name given; again, as often as it's asked.
void main() {
  withServerpod(
    'A session brought in as a member',
    (sessionBuilder, _) {
      var sessions = 0;

      /// A session id of its own for each scenario: the database is shared.
      String newSession() =>
          '5e55e540-5454-4a1a-8a1a-${'${++sessions}'.padLeft(12, '0')}';

      /// A team world reading [homes] for the sessions from outside.
      Future<ChatWorld> worldOn(
        OutsideHomes homes, {
        Duration runTimeout = const Duration(seconds: 60),
      }) => teamWorld(
        sessionBuilder,
        runTimeout: runTimeout,
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
      );

      group(
        'Given a coordinator, and a Claude session of the folder "server-work" that runs nowhere, on claude-opus-5-5 at xhigh in acceptEdits,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late Teammate coordinator;
          late String folder;
          late String session;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            folder = await homes.folder('server-work');
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Build the server',
              model: 'claude-opus-5-5',
              requestedModel: 'claude-opus-5-5',
              effort: 'xhigh',
              permissionMode: 'acceptEdits',
            );
          });

          group(
            'when the coordinator brings it in as "server-implementer", in the role "implementer", and you resume it,',
            () {
              late BringInOutcome outcome;
              late Chat member;
              late String? address;
              late Map<String, Object?> run;
              late List<String> members;

              setUpAll(() async {
                final brought = await world.team.bringInMember(
                  coordinator.token,
                  role: 'implementer',
                  name: 'server-implementer',
                  session: session,
                  kind: AgentKind.claude,
                );
                outcome = brought.outcome;
                member = memberNamed(
                  world,
                  coordinator.chatId,
                  'server-implementer',
                );
                await world.agents.resume(member.id!);
                address = world.agents.rowOf(member.id!)?.hcAddress;
                run = runOf(world.core, member.id!);
                await until(
                  () =>
                      world.list
                          .rowOf(coordinator.chatId)
                          ?.members
                          ?.isNotEmpty ??
                      false,
                );
                members = [
                  for (final member
                      in world.list.rowOf(coordinator.chatId)!.members!)
                    member.name,
                ];
              });

              test('then it says it brought the session in.', () {
                expect(outcome, BringInOutcome.broughtIn);
              });

              test(
                'then its chat is the coordinator\'s member server-implementer, in the role implementer, holding the session.',
                () {
                  expect(
                    (
                      member.coordinatorChatId,
                      member.memberName,
                      member.role,
                      member.sessionId,
                    ),
                    (
                      coordinator.chatId,
                      'server-implementer',
                      'implementer',
                      session,
                    ),
                  );
                },
              );

              test('then it resumes in the session\'s own folder.', () {
                expect(run['cwd'], folder);
              });

              test(
                'then it resumes on the session\'s model, effort and mode, with no role\'s instructions.',
                () {
                  final argv = (run['argv'] as List).cast<String>();
                  expect(
                    [
                      argv
                          .skipWhile((arg) => arg != '--model')
                          .take(6)
                          .toList(),
                      argv.contains('--append-system-prompt'),
                      argv.skipWhile((arg) => arg != '--resume').toList(),
                    ],
                    [
                      [
                        '--model',
                        'claude-opus-5-5',
                        '--effort',
                        'xhigh',
                        '--permission-mode',
                        'acceptEdits',
                      ],
                      false,
                      ['--resume', session],
                    ],
                  );
                },
              );

              test(
                'then hc runs it as a child of the coordinator\'s terminal, which it outlives, and of which hc types no notes into it.',
                () {
                  expect(
                    (run['parent'], run['outlive_parent'], run['no_notify']),
                    (coordinator.agent.id, true, true),
                  );
                },
              );

              test('then nothing is typed into it.', () {
                expect(
                  [
                    for (final (terminal, _, _) in sends(world.core))
                      if (terminal == address) terminal,
                  ],
                  isEmpty,
                );
              });

              test('then the coordinator\'s row lists it in its team.', () {
                expect(members, ['server-implementer']);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator\'s member "server-implementer" brought in from a Claude session,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late Teammate coordinator;
          late String session;

          setUp(() async {
            homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: await homes.folder('server-work'),
            );
            await world.team.bringInMember(
              coordinator.token,
              role: 'implementer',
              name: 'server-implementer',
              session: session,
              kind: AgentKind.claude,
            );
          });

          group('when the coordinator brings it in again,', () {
            late ({BringInOutcome outcome, String name, int chatId}) again;
            late int runs;

            setUp(() async {
              again = await world.team.bringInMember(
                coordinator.token,
                role: 'implementer',
                name: 'server-implementer',
                session: session,
                kind: AgentKind.claude,
              );
              runs = world.core.calls
                  .where((call) => call.$1 == 'terminal.run')
                  .length;
            });

            test('then it says the member is in already, in its chat.', () {
              expect(
                (again.outcome, again.chatId),
                (
                  BringInOutcome.alreadyIn,
                  memberNamed(
                    world,
                    coordinator.chatId,
                    'server-implementer',
                  ).id,
                ),
              );
            });

            test('then hc ran the coordinator alone.', () {
              expect(runs, 1);
            });
          });

          test(
            'when the coordinator brings in another session as "server-implementer", '
            'then it is refused, as a name taken in its team.',
            () async {
              final other = newSession();
              await homes.claudeSession(
                other,
                cwd: await homes.folder('other-work'),
              );

              final refusal = await world.team
                  .bringInMember(
                    coordinator.token,
                    role: 'implementer',
                    name: 'server-implementer',
                    session: other,
                    kind: AgentKind.claude,
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.message,
                'server-implementer is taken in your team: name another',
              );
            },
          );

          test(
            'when a second coordinator brings the session in as its "server-implementer", '
            'then it is refused, as the first\'s member.',
            () async {
              final second = await coordinatorIn(world);
              final member = memberNamed(
                world,
                coordinator.chatId,
                'server-implementer',
              );

              final refusal = await world.team
                  .bringInMember(
                    second.token,
                    role: 'implementer',
                    name: 'server-implementer',
                    session: session,
                    kind: AgentKind.claude,
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.message,
                'session $session is chat ${member.id}\'s, server-implementer',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator, and a Claude session of the folder "server-work" at rest in a process of its own, whose first launch hc never answers,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late Teammate coordinator;
          late String session;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            world = await worldOn(
              homes,
              runTimeout: const Duration(milliseconds: 200),
            );
            coordinator = await coordinatorIn(world);
            session = newSession();
            await homes.claudeSession(
              session,
              cwd: await homes.folder('server-work'),
            );
            await homes.claudeRuns(session);
            final answer = world.core.onCall;
            var first = true;
            world.core.onCall = (method, params) {
              if (method == 'terminal.run' && first) {
                first = false;
                return FakeHcCore.noReply;
              }
              return answer(method, params);
            };
          });

          group(
            'when the coordinator brings it in as "server-implementer", then again,',
            () {
              late Object? refusal;
              late ({BringInOutcome outcome, String name, int chatId}) again;
              late Map<String, Object?> run;

              setUpAll(() async {
                refusal = await world.team
                    .bringInMember(
                      coordinator.token,
                      role: 'implementer',
                      name: 'server-implementer',
                      session: session,
                      kind: AgentKind.claude,
                      stop: true,
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
                again = await world.team.bringInMember(
                  coordinator.token,
                  role: 'implementer',
                  name: 'server-implementer',
                  session: session,
                  kind: AgentKind.claude,
                );
                run = runOf(world.core, again.chatId);
              });

              test(
                'then the first fails, as hc is unavailable.',
                () {
                  expect(
                    refusal,
                    isA<AgentException>().having(
                      (error) => error.kind,
                      'kind',
                      AgentErrorKind.unavailable,
                    ),
                  );
                },
              );

              test(
                'then the second says it replayed the member\'s launch.',
                () {
                  expect(again.outcome, BringInOutcome.replayed);
                },
              );

              test(
                'then hc runs the second as a child of the coordinator\'s terminal, which it outlives, and of which hc types no notes into it.',
                () {
                  expect(
                    (run['parent'], run['outlive_parent'], run['no_notify']),
                    (coordinator.agent.id, true, true),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a coordinator, and a Codex thread of the folder "review-work" on gpt-6-luna with high effort, approving on request,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late Teammate coordinator;
          late String folder;
          late String thread;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            folder = await homes.folder('review-work');
            thread = newSession();
            await homes.codexRollout(
              thread,
              cwd: folder,
              turn: (
                model: 'gpt-6-luna',
                effort: 'high',
                approvalPolicy: 'on-request',
              ),
            );
          });

          group(
            'when the coordinator brings it in as "server-reviewer", in the role "reviewer", and you resume it,',
            () {
              late Map<String, Object?> run;

              setUpAll(() async {
                final brought = await world.team.bringInMember(
                  coordinator.token,
                  role: 'reviewer',
                  name: 'server-reviewer',
                  session: thread,
                  kind: AgentKind.codex,
                );
                await world.agents.resume(brought.chatId);
                run = runOf(world.core, brought.chatId);
              });

              test(
                'then Codex resumes the thread in its own folder, on its model, effort and approvals.',
                () {
                  final argv = (run['argv'] as List).cast<String>();
                  expect(
                    [
                      run['cwd'],
                      argv.contains('codex'),
                      argv.skipWhile((arg) => arg != '-m').take(2).toList(),
                      argv.contains('model_reasoning_effort=high'),
                      argv.skipWhile((arg) => arg != '-a').take(2).toList(),
                      argv.skipWhile((arg) => arg != 'resume').toList(),
                    ],
                    [
                      folder,
                      true,
                      ['-m', 'gpt-6-luna'],
                      true,
                      ['-a', 'on-request'],
                      ['resume', thread],
                    ],
                  );
                },
              );
            },
          );

          test(
            'when it brings the thread in with stop, '
            'then it is refused: Codex keeps no record of a running session.',
            () async {
              final refusal = await world.team
                  .bringInMember(
                    coordinator.token,
                    role: 'reviewer',
                    name: 'app-reviewer',
                    session: thread,
                    kind: AgentKind.codex,
                    stop: true,
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.message,
                'Codex keeps no record of a running session: stop it where it '
                'runs, then bring it in',
              );
            },
          );
        },
      );

      group(
        'Given a coordinator, and a Codex thread of the folder "held-work" that another process holds, as Codex Desktop\'s daemon holds one it opened,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late Teammate coordinator;
          late String thread;
          late OutsideProcess holder;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
            final folder = await homes.folder('held-work');
            thread = newSession();
            await homes.codexRollout(thread, cwd: folder);
            holder = await OutsideProcess.start(
              holding: '${homes.codex}/thread-writer-locks/$thread.lock',
            );
          });

          group(
            'when the coordinator brings it in as "held-reviewer", in the role "reviewer",',
            () {
              late Object? refusal;

              setUpAll(() async {
                refusal = await world.team
                    .bringInMember(
                      coordinator.token,
                      role: 'reviewer',
                      name: 'held-reviewer',
                      session: thread,
                      kind: AgentKind.codex,
                    )
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
              });

              test('then it is refused as running: it\'s open elsewhere.', () {
                expect(
                  refusal,
                  isA<AgentException>()
                      .having(
                        (error) => error.kind,
                        'kind',
                        AgentErrorKind.running,
                      )
                      .having(
                        (error) => error.message,
                        'message',
                        'it\'s open elsewhere: close it there first',
                      ),
                );
              });

              test('then the team gains no member for it.', () {
                expect(
                  world.agents.chats.values.where(
                    (chat) => chat.sessionId == thread,
                  ),
                  isEmpty,
                );
              });

              test('then hc runs nothing for it.', () {
                expect(
                  world.core.calls.where(
                    (call) =>
                        call.$1 == 'terminal.run' &&
                        (call.$2['argv'] as List).contains(thread),
                  ),
                  isEmpty,
                );
              });

              test('then the process that holds it runs on.', () {
                expect(holder.running, isTrue);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator in a world with no sessions from outside,',
        () {
          late OutsideHomes homes;
          late ChatWorld world;
          late Teammate coordinator;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            world = await worldOn(homes);
            coordinator = await coordinatorIn(world);
          });

          test(
            'when it brings in a session no transcript holds, '
            'then it is refused as not found.',
            () async {
              final missing = newSession();

              final refusal = await world.team
                  .bringInMember(
                    coordinator.token,
                    role: 'implementer',
                    name: 'ghost',
                    session: missing,
                    kind: AgentKind.claude,
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.kind,
                AgentErrorKind.notFound,
              );
            },
          );

          test(
            'when it brings a session in as "coordinator", '
            'then it is refused, as a name taken in its team.',
            () async {
              final refusal = await world.team
                  .bringInMember(
                    coordinator.token,
                    role: 'implementer',
                    name: 'coordinator',
                    session: newSession(),
                    kind: AgentKind.claude,
                  )
                  .then<Object?>((_) => null, onError: (Object error) => error);

              expect(
                (refusal as AgentException?)?.message,
                'coordinator is taken in your team: name another',
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
