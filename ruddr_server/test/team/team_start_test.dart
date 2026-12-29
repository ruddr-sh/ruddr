import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../agents/support/timer_gate.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A coordinator starts the members of its team through the agents' CLI
/// (SPEC §19, §20): each is a child of the coordinator's terminal, named in
/// the team, on its role's agent.
void main() {
  withServerpod('Starting members', (sessionBuilder, _) {
    group('Given a coordinator and the implementer and reviewer roles,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
      });

      group('when it starts an implementer with "Fix the parser",', () {
        late String name;
        late Chat member;
        late Map<String, Object?> run;

        setUpAll(() async {
          name = await world.team.start(
            coordinator.token,
            role: 'implementer',
            task: 'Fix the parser',
          );
          member = memberNamed(world, coordinator.chatId, name);
          run = runOf(world.core, member.id!);
        });

        test('then the member is named after its role.', () {
          expect(name, 'implementer');
        });

        test(
          'then hc runs it as a child of the coordinator\'s terminal, which it outlives, and of which hc types no notes into it.',
          () {
            expect(
              (
                run['parent'],
                run['outlive_parent'],
                run['no_notify'],
                run.containsKey('no_parent'),
              ),
              (coordinator.agent.id, true, true, false),
            );
          },
        );

        test(
          'then its chat keeps its coordinator, its name and its role.',
          () {
            expect(
              (member.coordinatorChatId, member.memberName, member.role),
              (coordinator.chatId, 'implementer', 'implementer'),
            );
          },
        );

        test(
          'then it runs on the role\'s agent, in the coordinator\'s folder.',
          () {
            expect(
              (member.agentKind, member.cwd),
              (AgentKind.claude, world.agents.chat(coordinator.chatId)!.cwd),
            );
          },
        );

        test('then its agent gets a token of its own.', () {
          expect(tokenOf(world.core, member.id!), isNot(coordinator.token));
        });
      });
    });

    group('Given a coordinator,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
      });

      test(
        'when it starts two implementers at once with no name, '
        'then they are implementer and implementer-2.',
        () async {
          final names = await Future.wait([
            world.team.start(coordinator.token, role: 'implementer', task: 'A'),
            world.team.start(coordinator.token, role: 'implementer', task: 'B'),
          ]);

          expect(names..sort(), ['implementer', 'implementer-2']);
        },
      );

      group('when two starts name a member "parser" at once,', () {
        late List<Object?> outcomes;

        setUp(() async {
          Future<Object?> start(String task) => world.team
              .start(
                coordinator.token,
                role: 'implementer',
                task: task,
                name: 'parser',
              )
              .then<Object?>((name) => name, onError: (Object error) => error);
          outcomes = await Future.wait([start('A'), start('B')]);
        });

        test('then one starts it.', () {
          expect(outcomes.whereType<String>(), ['parser']);
        });

        test('then the other is refused by that name.', () {
          expect(outcomes.whereType<AgentException>(), [
            agentError(
              AgentErrorKind.invalid,
              'parser is taken in your team: name another',
            ),
          ]);
        });
      });

      test(
        'when it starts a reviewer, '
        'then the reviewer runs on Codex, its role\'s agent.',
        () async {
          final reviewer = await startIn(world, coordinator, 'reviewer');

          expect(
            world.agents.chat(reviewer.chatId)!.agentKind,
            AgentKind.codex,
          );
        },
      );

      test(
        'when it names a member "coordinator", '
        'then the start is refused as taken, since members name it so.',
        () async {
          final failure = await failureOf(
            () => world.team.start(
              coordinator.token,
              role: 'implementer',
              task: 'A',
              name: 'coordinator',
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'coordinator is taken in your team: name another',
            ),
          );
        },
      );

      test(
        'when it names a member "The Parser", '
        'then the start is refused, as hc names are 1 to 32 of a-z 0-9 - _.',
        () async {
          final failure = await failureOf(
            () => world.team.start(
              coordinator.token,
              role: 'implementer',
              task: 'A',
              name: 'The Parser',
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'a name is 1 to 32 of a-z 0-9 - _, not The Parser',
            ),
          );
        },
      );

      test(
        'when it starts a member with no task, '
        'then the start is refused, naming how to pipe one in.',
        () async {
          final failure = await failureOf(
            () => world.team.start(
              coordinator.token,
              role: 'implementer',
              task: '  \n',
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'give the task: agent start implementer <<\'MD\'',
            ),
          );
        },
      );

      test(
        'when it starts a member in a role there\'s no file of, '
        'then the start is refused and nothing runs.',
        () async {
          final runs = world.core.calls.length;
          final failure = await failureOf(
            () => world.team.start(
              coordinator.token,
              role: 'designer',
              task: 'A',
            ),
          );

          expect(
            failure,
            agentError(AgentErrorKind.invalid, 'no role designer'),
          );
          expect(
            world.core.calls
                .skip(runs)
                .where((call) => call.$1 == 'terminal.run'),
            isEmpty,
          );
        },
      );
    });

    group('Given a coordinator whose implementer has ended,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world);
        await endIn(world, await startIn(world, coordinator, 'implementer'));
      });

      test(
        'when it starts another implementer, '
        'then the new one takes the name again.',
        () async {
          final name = await world.team.start(
            coordinator.token,
            role: 'implementer',
            task: 'Fix it again',
          );

          expect(name, 'implementer');
        },
      );
    });

    group('Given a coordinator with an implementer,', () {
      late ChatWorld world;
      late Teammate implementer;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        implementer = await startIn(
          world,
          await coordinatorIn(world),
          'implementer',
        );
      });

      test(
        'when the implementer starts a member of its own, '
        'then it is refused: teams are one level.',
        () async {
          final failure = await failureOf(
            () => world.team.start(
              implementer.token,
              role: 'reviewer',
              task: 'Review it',
            ),
          );

          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'a member starts no members: ask your coordinator',
            ),
          );
        },
      );
    });

    group('Given a chat whose agent has ended,', () {
      late ChatWorld world;
      late Teammate ended;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        ended = await coordinatorIn(world);
        await endIn(world, ended);
      });

      test(
        'when its token starts a member, '
        'then the call is refused as unauthorized.',
        () async {
          final failure = await failureOf(
            () => world.team.start(
              ended.token,
              role: 'implementer',
              task: 'A',
            ),
          );

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.unauthorized,
            ),
          );
        },
      );
    });

    group('Given a server whose chats hold no such token,', () {
      late ChatWorld world;

      setUp(() async {
        world = await teamWorld(sessionBuilder);
        await coordinatorIn(world);
      });

      test(
        'when a call carries a token no launch gave, '
        'then it is refused as unauthorized.',
        () async {
          final failure = await failureOf(() => world.team.list('made-up'));

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.unauthorized,
            ),
          );
        },
      );

      test(
        'when a call carries no token, '
        'then it is refused as unauthorized.',
        () async {
          final failure = await failureOf(() => world.team.list(''));

          expect(
            failure,
            isA<AgentException>().having(
              (error) => error.kind,
              'kind',
              AgentErrorKind.unauthorized,
            ),
          );
        },
      );
    });

    group('Given a coordinator whose start of "parser" hc never answers,', () {
      late ChatWorld world;
      late Teammate coordinator;
      late Object? lost;

      setUp(() async {
        final deadline = TimerGate(const Duration(hours: 1));
        world = await teamWorld(sessionBuilder, runTimeout: deadline.delay);
        coordinator = await coordinatorIn(world);
        final answer = world.core.onCall;
        var asked = false;
        world.core.onCall = (method, params) {
          if (method == 'terminal.run') {
            asked = true;
            return FakeHcCore.noReply;
          }
          return answer(method, params);
        };
        final launching = deadline.run(
          () => failureOf(
            () => world.team.start(
              coordinator.token,
              role: 'implementer',
              task: 'A',
              name: 'parser',
            ),
          ),
        );
        await until(() => asked);
        deadline.fire();
        lost = await launching;
        world.core.onCall = answer;
      });

      test(
        'when it starts "parser" again, '
        'then it is refused: the lost start keeps its row, and its name.',
        () async {
          final failure = await failureOf(
            () => world.team.start(
              coordinator.token,
              role: 'implementer',
              task: 'B',
              name: 'parser',
            ),
          );

          expect(lost, isNotNull);
          expect(
            world.agents
                .rowOf(memberNamed(world, coordinator.chatId, 'parser').id!)
                ?.endedAt,
            isNull,
          );
          expect(
            failure,
            agentError(
              AgentErrorKind.invalid,
              'parser is taken in your team: name another',
            ),
          );
        },
      );

      test(
        'when the rail reads the coordinator\'s row, '
        'then it lists "parser", whose start hc never answered.',
        () async {
          List<String> members() => [
            for (final member
                in world.list.rows
                        .firstWhere((row) => row.chatId == coordinator.chatId)
                        .members ??
                    <TeamMember>[])
              member.name,
          ];
          try {
            await until(() => members().contains('parser'));
          } on TimeoutException {
            // What the row lists is the outcome under test.
          }

          expect(members(), ['parser']);
        },
      );
    });

    group('Given a coordinator in a git repository,', () {
      late ChatWorld world;
      late Teammate coordinator;
      late String repository;

      setUp(() async {
        repository = await gitRepository();
        world = await teamWorld(sessionBuilder);
        coordinator = await coordinatorIn(world, cwd: repository);
      });

      test(
        'when it starts a reviewer in the worktree of feature/search, '
        'then the reviewer runs in that worktree, beside the repository.',
        () async {
          final name = await world.team.start(
            coordinator.token,
            role: 'reviewer',
            task: 'Review it',
            worktree: 'feature/search',
          );
          final member = memberNamed(world, coordinator.chatId, name);
          await until(() => world.agents.agentOf(member.id!) != null);

          expect(member.cwd, '$repository-feature-search');
        },
      );

      test(
        'and a worktree of feature/search whose folder you deleted by hand, '
        'when it starts a reviewer in it, '
        'then the reviewer runs in that folder, there again.',
        () async {
          final folder = await world.team.addWorktree(
            coordinator.token,
            'feature/search',
          );
          await Directory(folder).delete(recursive: true);

          final name = await world.team.start(
            coordinator.token,
            role: 'reviewer',
            task: 'Review it',
            worktree: 'feature/search',
          );

          final member = memberNamed(world, coordinator.chatId, name);
          expect(
            (member.cwd, Directory(folder).existsSync()),
            (folder, true),
          );
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
