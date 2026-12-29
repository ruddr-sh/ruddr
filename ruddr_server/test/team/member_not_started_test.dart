import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../agents/support/timer_gate.dart';
import '../chats/support/chat_world.dart';
import '../decisions/support/decision_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/team_support.dart';

/// A member of New team's that couldn't start is said in its coordinator's
/// chat, which one and why, as a stop of a member's is (L698; agents.md,
/// Templates).
void main() {
  withServerpod('A member not started', (sessionBuilder, _) {
    /// Starts New team's team in [repository]: a coordinator on Claude, an
    /// implementer, and app-reviewer in the role reviewer.
    Future<AgentView> startTeam(ChatWorld world, String repository) =>
        world.team.startTeam(
          repository,
          TeamTemplate(
            name: 'build',
            coordinator: TeamTemplateAgent(agent: AgentKind.claude),
            members: [
              TeamTemplateAgent(role: 'implementer'),
              TeamTemplateAgent(name: 'app-reviewer', role: 'reviewer'),
            ],
            about: 'Builds the app.',
          ),
        );

    /// The members of the team of [lead], by their names.
    List<String?> membersOf(ChatWorld world, AgentView lead) => [
      for (final chat in world.agents.chats.values)
        if (chat.coordinatorChatId == lead.chatId) chat.memberName,
    ];

    group(
      'Given a repository, and hc, which refuses each launch after the second with "refused",',
      () {
        late DecisionWorld world;
        late String repository;

        setUpAll(() async {
          repository = await gitRepository(name: 'app');
          world = await DecisionWorld.start(
            sessionBuilder,
            typesNotes: true,
            roles: await teamRoles(),
          );
          final terminals = world.chats.terminals;
          var ran = 0;
          terminals.onRun = (_) {
            if (++ran == 2) terminals.refuseRun = 'spawn_failed';
          };
        });

        group(
          'when New team starts a coordinator, an implementer and app-reviewer, a reviewer, there, and the coordinator is ready,',
          () {
            late String told;
            late List<String?> members;

            setUpAll(() async {
              final lead = await startTeam(world.chats, repository);
              members = membersOf(world.chats, lead);
              world.chats.terminals.status(lead.id, 'idle');
              told = await world.nextWatch((
                agent: lead,
                chatId: lead.chatId,
                token: tokenOf(world.chats.core, lead.chatId),
              ));
            });

            test('then its team is the implementer alone.', () {
              expect(members, ['implementer']);
            });

            test(
              "then the coordinator's chat says that app-reviewer didn't start, why, and how to start it.",
              () {
                expect(
                  told,
                  "app-reviewer didn't start: refused · "
                  'ruddr agent start reviewer --name app-reviewer',
                );
              },
            );
          },
        );
      },
    );

    group(
      "Given a repository, and hc, which never answers New team's third launch,",
      () {
        late ChatWorld world;
        late String repository;
        late TimerGate deadline;
        late bool asked;

        setUpAll(() async {
          repository = await gitRepository(name: 'app');
          deadline = TimerGate(const Duration(hours: 1));
          world = await teamWorld(sessionBuilder, runTimeout: deadline.delay);
          final answer = world.core.onCall;
          var runs = 0;
          asked = false;
          world.core.onCall = (method, params) {
            if (method != 'terminal.run' || ++runs < 3) {
              return answer(method, params);
            }
            asked = true;
            return FakeHcCore.noReply;
          };
        });

        group(
          'when it starts a coordinator, an implementer and app-reviewer there, and the wait for that answer ends,',
          () {
            late AgentView lead;

            setUpAll(() async {
              final starting = deadline.run(() => startTeam(world, repository));
              await until(
                () => asked,
                what: "New team's third launch, which hc never answers",
              );
              deadline.fire();
              lead = await starting;
            });

            test(
              "then app-reviewer stays in the team, as hc may have run it, and the coordinator isn't told that it didn't start.",
              () {
                expect(
                  (
                    members: membersOf(world, lead).join(', '),
                    told: world.team.notStarted.owes(lead.chatId),
                  ),
                  (members: 'implementer, app-reviewer', told: false),
                );
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
