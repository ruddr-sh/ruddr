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
/// its role's body; one whose session holds none, or older ones, in one
/// `<ruddr-skills>` block ahead of its next work, in the same message, and
/// never as a message of its own (S782): owed until hc takes it, so a
/// message hc refused takes it along again. The chat keeps the hash of the
/// skills its session holds.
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

        group('when its agent is ready, and you send it "Fix the parser.",', () {
          late List<String> atRest;
          late Chat stored;

          setUpAll(() async {
            await report(world, agent.id, 'idle');
            // A round trip after readiness: anything typed at once is in.
            await world.agents.gateway.get(agent.id);
            atRest = typedInto(world, agent.id);
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await until(
              () => world.agents.chat(agent.chatId)?.skillsHash != null,
            );
            stored = (await Chat.db.findById(
              sessionBuilder.build(),
              agent.chatId,
            ))!;
          });

          test('then nothing was typed into it at rest (S782).', () {
            expect(atRest, <String>[]);
          });

          test(
            'then it is typed the skills in a ruddr-skills block, then your message, in one.',
            () {
              expect(typedInto(world, agent.id), ['$taught\nFix the parser.']);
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
      'Given a Codex chat launched before its server had skills, given them ahead of your "Fix the parser.",',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
          await report(world, agent.id, 'idle');
          await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
          await until(
            () => world.agents.chat(agent.chatId)?.skillsHash != null,
          );
        });

        test(
          'when its agent works and is ready again, and you send it "And the next?", '
          'then that goes in alone.',
          () async {
            await report(world, agent.id, 'working');
            await report(world, agent.id, 'idle');
            await world.agents.sendToChat(agent.chatId, 'And the next?');
            await until(
              () => typedInto(world, agent.id).length > 1,
              what: 'both messages typed',
            );

            expect(typedInto(world, agent.id), [
              '$taught\nFix the parser.',
              'And the next?',
            ]);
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
          'when the ruddr skill\'s text changes to "## ruddr: Run your team.", its agent is ready, and you send it "Fix the parser.", '
          'then it is typed the skills as they are now, then your message.',
          () async {
            world.agents.taughtSkills = const TaughtSkills(
              ruddr: '## ruddr: Run your team.',
              quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
            );
            await report(world, agent.id, 'idle');
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            await until(() => typedInto(world, agent.id).isNotEmpty);

            expect(typedInto(world, agent.id), [
              '<ruddr-skills>\n'
                  '## ruddr: Run your team.\n'
                  '\n'
                  '## quiet: Work quietly in Ruddr.\n'
                  '\n'
                  'Work quietly.\n'
                  '</ruddr-skills>\n'
                  'Fix the parser.',
            ]);
          },
        );
      },
    );

    group(
      'Given a Codex chat launched before its server had skills, at rest, and hc failing to type into it,',
      () {
        late ChatWorld world;
        late AgentView agent;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          agent = await world.launch(kind: AgentKind.codex);
          world.agents.taughtSkills = skills;
          await report(world, agent.id, 'idle');
          world.terminals.refuseSend = 'internal';
        });

        group(
          'when you send it "Fix the parser.", hc refuses it, and you send it again once hc types,',
          () {
            Object? refused;
            late String? refusedHash;
            late List<String> typed;

            setUpAll(() async {
              try {
                await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              } on AgentException catch (error) {
                refused = error.kind;
              }
              refusedHash = world.agents.chat(agent.chatId)?.skillsHash;
              world.terminals.refuseSend = null;
              await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
              typed = typedInto(world, agent.id);
            });

            test(
              'then you\'re told it was refused, its skills owed still.',
              () {
                expect([refused, refusedHash], [isNotNull, null]);
              },
            );

            test('then they go in ahead of it again.', () {
              expect(typed, [
                '$taught\nFix the parser.',
                '$taught\nFix the parser.',
              ]);
            });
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
          'when its agent is ready, and you send it "Fix the parser.", '
          'then that goes in alone: its plugins teach it.',
          () async {
            await report(world, agent.id, 'idle');
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');

            expect(typedInto(world, agent.id), ['Fix the parser.']);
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
          'when your "Fix the parser." resumes it and its agent is ready, '
          'then its new terminal is typed the skills, then your message, in one.',
          () async {
            await world.agents.sendToChat(agent.chatId, 'Fix the parser.');
            final back = await world.readyBack(agent.chatId);
            await until(
              () => world.agents.chat(agent.chatId)?.skillsHash != null,
            );

            expect(
              [typedInto(world, agent.id), typedInto(world, back.id)],
              [
                <String>[],
                ['$taught\nFix the parser.'],
              ],
            );
          },
        );
      },
    );

    group(
      'Given a Codex chat given its skills ahead of your "Fix the parser.", on a server that stopped,',
      () {
        late PauseWorld before;
        late AgentView agent;

        setUpAll(() async {
          before = await PauseWorld.start(sessionBuilder);
          agent = await before.launch(kind: AgentKind.codex);
          before.agents.taughtSkills = skills;
          await before.status(agent.id, 'idle');
          await before.agents.sendToChat(agent.chatId, 'Fix the parser.');
          await until(
            () => before.agents.chat(agent.chatId)?.skillsHash != null,
          );
          await before.status(agent.id, 'working');
          await before.close();
        });

        test(
          'when the server starts again with them, its agent is ready, and you send it "And the next?", '
          'then that goes in alone.',
          () async {
            final after = await PauseWorld.start(
              sessionBuilder,
              core: before.core,
              terminals: before.terminals,
            );
            after.agents.taughtSkills = skills;
            await after.status(agent.id, 'idle');
            await after.agents.sendToChat(agent.chatId, 'And the next?');

            expect(after.typedInto(agent.id), [
              '$taught\nFix the parser.',
              'And the next?',
            ]);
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
          'when the agent that comes back for it is ready, '
          'then it is typed its skills, then the question, in one message.',
          () async {
            final back = await world.chats.readyBack(agent.chatId);
            await until(
              () => world.typedInto(back.id).isNotEmpty,
              what: 'its first message typed',
            );

            expect(world.typedInto(back.id), [
              '$taught\n'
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
