import 'package:ruddr_client/text_way.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/pause_world.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../state/support/state_world.dart';
import '../team/support/team_support.dart';

/// The skills of a test's server: the ruddr skill's section and the quiet
/// skill's.
const skills = TaughtSkills(
  ruddr: '## ruddr: Run your team through Ruddr.\n\nUse `ruddr agent ls`.',
  quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
);

/// The skills a chat's own Codex agent is taught, typed in.
const taught =
    '<ruddr-skills>\n'
    '## ruddr: Run your team through Ruddr.\n'
    '\n'
    'Use `ruddr agent ls`.\n'
    '\n'
    '## quiet: Work quietly in Ruddr.\n'
    '\n'
    'Work quietly.\n'
    '</ruddr-skills>';

/// The developer instructions in a Codex launch's [argv], as it passes
/// them.
List<String> developerIn(Object? argv) => [
  for (final arg in (argv! as List).cast<String>())
    if (arg.startsWith('developer_instructions=')) arg,
];

/// What the server typed into [agentId] on [world]'s core, in order.
List<String> typedInto(ChatWorld world, String agentId) => [
  for (final (terminal, text, _) in sends(world.core))
    if (terminal == agentId) text! as String,
];

/// Reports [agentId] [state] in hc, and waits for the fleet to show it.
Future<void> report(ChatWorld world, String agentId, String state) async {
  world.terminals.status(agentId, state);
  await until(() => world.agents.agents[agentId]?.status?.state.name == state);
}

/// A Codex agent the app launches is taught Claude's plugins' skills (S45;
/// strip.md, S45's rule): a new session in its developer instructions, after
/// its role's body; one whose session holds none, or older ones, typed in
/// once as one `<ruddr-skills>` message, as a note is: owed until hc takes
/// it, typed again once its agent is ready, never resuming a paused agent,
/// and ahead of what the decisions and the state type for it then. The chat
/// keeps the hash of the skills its session holds.
void main() {
  withServerpod('Codex taught its skills', (sessionBuilder, _) {
    group('Given a server whose skills are "## ruddr: …" and "## quiet: …",', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(
          sessionBuilder,
          roles: await teamRoles(),
        );
        world.agents.taughtSkills = skills;
      });

      group('when a Codex chat is launched, and its agent is ready,', () {
        late AgentView agent;

        setUpAll(() async {
          agent = await world.launch(kind: AgentKind.codex);
          await report(world, agent.id, 'idle');
          // A round trip after readiness: anything typed at once is in.
          await world.agents.gateway.get(agent.id);
        });

        test(
          'then its launch gives it the ruddr skill, then the quiet skill, in its developer instructions.',
          () {
            expect(developerIn(runOf(world.core, agent.chatId)['argv']), [
              'developer_instructions=${tomlString(skills.textFor(quiet: true, way: TextWay.file))}',
            ]);
          },
        );

        test('then nothing is typed into it.', () {
          expect(typedInto(world, agent.id), <String>[]);
        });
      });
    });

    group('Given a server with both skills and a reviewer role on Codex,', () {
      late ChatWorld world;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder, roles: await teamRoles());
        world.agents.taughtSkills = skills;
      });

      group(
        'when a coordinator starts its member "reviewer", on Codex in its role "You review the change.",',
        () {
          late Teammate member;

          setUpAll(() async {
            final coordinator = await coordinatorIn(world);
            member = await startIn(world, coordinator, 'reviewer');
          });

          test(
            'then the member\'s launch gives it its role\'s body, then the ruddr skill alone.',
            () {
              expect(developerIn(runOf(world.core, member.chatId)['argv']), [
                'developer_instructions='
                    '${tomlString('You review the change.\n\n${skills.ruddr}')}',
              ]);
            },
          );
        },
      );
    });

    group(
      'Given a Codex chat launched before its server had skills, its session holding none,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
        });

        group('when its agent is ready,', () {
          late Chat stored;

          setUpAll(() async {
            await report(world, agent.id, 'idle');
            await until(
              () => world.agents.chat(agent.chatId)?.skillsHash != null,
            );
            stored = (await Chat.db.findById(
              sessionBuilder.build(),
              agent.chatId,
            ))!;
          });

          test(
            'then it is typed the skills in a ruddr-skills block of its own.',
            () {
              expect(typedInto(world, agent.id), [taught]);
            },
          );

          test('then its chat keeps their hash, on disk.', () {
            expect(
              stored.skillsHash,
              TaughtSkills.hashOf(
                skills.textFor(quiet: true, way: TextWay.file),
              ),
            );
          });
        });
      },
    );

    group(
      'Given a Codex chat launched before its server had skills, taught them once its agent was ready,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
          await report(world, agent.id, 'idle');
          await until(
            () => world.agents.chat(agent.chatId)?.skillsHash != null,
          );
        });

        test(
          'when its agent works and is ready again, '
          'then nothing more is typed into it.',
          () async {
            await report(world, agent.id, 'working');
            await report(world, agent.id, 'idle');
            await world.agents.gateway.get(agent.id);

            expect(typedInto(world, agent.id), [taught]);
          },
        );
      },
    );

    group(
      'Given a Codex chat launched with the skills "## ruddr: …" and "## quiet: …" in its developer instructions,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          world.agents.taughtSkills = skills;
          agent = await world.launch(kind: AgentKind.codex);
        });

        test(
          'when the ruddr skill\'s text changes to "## ruddr: Run your team.", and its agent is ready, '
          'then it is typed the skills as they are now.',
          () async {
            world.agents.taughtSkills = const TaughtSkills(
              ruddr: '## ruddr: Run your team.',
              quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
            );
            await report(world, agent.id, 'idle');
            await until(() => typedInto(world, agent.id).isNotEmpty);

            expect(typedInto(world, agent.id), [
              '<ruddr-skills>\n'
                  '## ruddr: Run your team.\n'
                  '\n'
                  '## quiet: Work quietly in Ruddr.\n'
                  '\n'
                  'Work quietly.\n'
                  '</ruddr-skills>',
            ]);
          },
        );
      },
    );

    group(
      'Given a Codex chat launched before its server had skills, and hc refusing what is typed into it,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
          world.terminals.refuseSend = 'blocked';
        });

        group(
          'when its agent is ready, hc refuses the skills, and its agent is ready again,',
          () {
            late List<String> typed;
            late String? refusedHash;

            setUpAll(() async {
              final answered = world.agents.lanesAnswered.first;
              await report(world, agent.id, 'idle');
              await answered;
              await world.agents.gateway.get(agent.id);
              refusedHash = world.agents.chat(agent.chatId)?.skillsHash;
              world.terminals.refuseSend = null;
              await report(world, agent.id, 'working');
              await report(world, agent.id, 'idle');
              await until(
                () => world.agents.chat(agent.chatId)?.skillsHash != null,
              );
              typed = typedInto(world, agent.id);
            });

            test(
              'then the refusal leaves the skills owed and readiness retries them.',
              () {
                expect(refusedHash, isNull);
                expect(typed, [taught, taught]);
              },
            );
          },
        );
      },
    );

    group(
      'Given a Claude chat launched before its server had the skills "## ruddr: …" and "## quiet: …",',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch();
          world.agents.taughtSkills = skills;
        });

        test(
          'when its agent is ready, '
          'then nothing is typed into it: its plugins teach it.',
          () async {
            await report(world, agent.id, 'idle');
            await world.agents.gateway.get(agent.id);

            expect(typedInto(world, agent.id), <String>[]);
          },
        );
      },
    );

    group(
      'Given a Codex chat launched before its server had skills, paused on its thread,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          // Its pause rests it first, as its record's pause does (S168):
          // the skills come once it's paused.
          await world.pause(
            agent.chatId,
            session: '019a2b3c-0000-7000-8000-000000000045',
          );
          world.agents.taughtSkills = skills;
        });

        test(
          'when it resumes and its agent is ready, '
          'then the skills are typed into its new terminal once.',
          () async {
            await world.agents.resume(agent.chatId);
            final back = await world.readyBack(agent.chatId);
            await until(
              () => world.agents.chat(agent.chatId)?.skillsHash != null,
            );

            expect(
              [typedInto(world, agent.id), typedInto(world, back.id)],
              [
                <String>[],
                [taught],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat taught its skills once its agent was ready, on a server that stopped,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await PauseWorld.start(sessionBuilder);
          agent = await before.launch(kind: AgentKind.codex);
          before.agents.taughtSkills = skills;
          await before.status(agent.id, 'idle');
          await until(
            () => before.agents.chat(agent.chatId)?.skillsHash != null,
          );
          await before.status(agent.id, 'working');
          await before.close();
        });

        test(
          'when the server starts again with them, and its agent is ready, '
          'then nothing more is typed into it.',
          () async {
            final after = await PauseWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            after.agents.taughtSkills = skills;
            await after.status(agent.id, 'idle');
            await after.agents.gateway.get(agent.id);

            expect(after.typedInto(agent.id), [taught]);
          },
        );
      },
    );

    group(
      'Given a Codex chat in a project, launched before its server had skills, '
      'whose s24 holds your question q1 "How far is the review?", asked while it was paused,',
      () {
        late StateWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await StateWorld.start(
            sessionBuilder,
            clock: DateTime(2026, 11, 9, 17, 30),
          );
          agent = await world.chats.agents.launch(
            LaunchRequest(
              kind: AgentKind.codex,
              cwd: await scratchFolder('app'),
            ),
          );
          await until(() => world.chats.agents.agents.containsKey(agent.id));
          await world.state.set(
            tokenOf(world.chats.core, agent.chatId),
            's24',
            title: 'S24 · Pause one agent',
            markdown: 'Through the gate, in review',
          );
          await world.chats.pause(
            agent.chatId,
            session: '019a2b3c-0000-7000-8000-000000000046',
          );
          await world.state.ask(agent.chatId, 's24', 'How far is the review?');
          world.chats.agents.taughtSkills = skills;
        });

        test(
          'when it resumes and its agent is ready, '
          'then it is typed its skills, then the question.',
          () async {
            await world.chats.agents.resume(agent.chatId);
            final back = await world.chats.readyBack(agent.chatId);
            await until(() => world.typedInto(back.id).length == 2);

            expect(world.typedInto(back.id), [
              taught,
              '<ruddr-watch>\n'
                  's24 question q1 · “How far is the review?”\n'
                  '</ruddr-watch>',
            ]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
