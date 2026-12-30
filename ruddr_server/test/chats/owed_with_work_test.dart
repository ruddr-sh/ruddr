import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' as m;
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../routines/support/routine_world.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart';
import '../units/support/unit_world.dart';
import 'support/compaction_world.dart'
    show codexPrompt, codexReply, codexTurnEnd;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';
import 'support/version_moves.dart' show stopped;

/// The skills Ruddr's server gives, the ruddr skill's text [ruddr].
TaughtSkills _skills(String ruddr) =>
    TaughtSkills(ruddr: '## ruddr: $ruddr', quiet: '## quiet: Work quietly.');

/// Those skills as they go into an agent.
String _given(String ruddr) =>
    '<ruddr-skills>\n## ruddr: $ruddr\n\n## quiet: Work quietly.\n'
    '</ruddr-skills>';

/// An agent at rest stays at rest (S782; startup.md, *The agents after a
/// restart*): what Ruddr has for it, its skills as text or a launch of its
/// own, begins no turn, and goes in with the next thing that gives it work,
/// ahead of it and once: a message of yours or of another agent's, a wake, a
/// routine.
void main() {
  withServerpod(
    'What an agent is owed comes with its work',
    (builder, _) {
      /// Your settings' model for each agent that takes its skills as text,
      /// resting with [session] in [world].
      Future<AgentView> restingOn(
        PauseWorld world,
        AgentKind kind,
        String session,
      ) => switch (kind) {
        AgentKind.grok => grokIn(world, session: session, state: 'idle'),
        _ => codexIn(world, session: session, state: 'idle'),
      };

      group(
        'Given Codex at rest on thread "s782-codex", its session given the skills as they read "Run your team.",',
        () {
          late PauseWorld world;
          late AgentView agent;
          late int before;

          setUp(() async {
            world = await PauseWorld.start(builder, relaunching: true);
            world.agents.taughtSkills = _skills('Run your team.');
            agent = await restingOn(
              world,
              AgentKind.codex,
              's782-codex-${++_runs}',
            );
            await world.agents.sendToChat(agent.chatId, 'Look at the parser.');
            await until(
              () => world.agents.chat(agent.chatId)?.skillsHash != null,
              what: 'its skills given',
            );
            final at = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('u1', world.typedInto(agent.id).single, at),
              codexReply('r1', 'Looked.', at),
              codexTurnEnd(at),
            ]);
            await world.status(agent.id, 'done');
            before = world.typedInto(agent.id).length;
          });

          test(
            'when they come to read "Ask through Ruddr.", then "Work through Ruddr.", and you send it "And the next?", then "And the last?", '
            'then the newest go in once, ahead of the first.',
            () async {
              world.agents.taughtSkills = _skills('Ask through Ruddr.');
              world.agents.taughtSkills = _skills('Work through Ruddr.');
              await world.agents.sendToChat(agent.chatId, 'And the next?');
              await world.agents.sendToChat(agent.chatId, 'And the last?');

              expect(world.typedInto(agent.id).sublist(before), [
                '${_given('Work through Ruddr.')}\nAnd the next?',
                'And the last?',
              ]);
            },
          );

          test(
            'when they come to read "Work through Ruddr.", and you send it `/goal Land the parser`, then "And the next?", '
            'then the command goes in alone, and they go in ahead of your message.',
            () async {
              world.agents.taughtSkills = _skills('Work through Ruddr.');
              await world.agents.sendToChat(
                agent.chatId,
                '/goal Land the parser',
              );
              await world.agents.sendToChat(agent.chatId, 'And the next?');

              expect(world.typedInto(agent.id).sublist(before), [
                '/goal Land the parser',
                '${_given('Work through Ruddr.')}\nAnd the next?',
              ]);
            },
          );

          test(
            'when they come to read "Work through Ruddr.", you send it "And the next?", and its agent takes it, '
            'then its thread shows your words alone, and Ruddr\'s line of the skills.',
            () async {
              world.agents.taughtSkills = _skills('Work through Ruddr.');
              await world.agents.sendToChat(agent.chatId, 'And the next?');
              final path = transcriptOf(world, agent);
              final at = DateTime.now().toUtc();
              await appendLines(path, [
                codexPrompt('u2', world.typedInto(agent.id).last, at),
                codexReply('r2', 'Next.', at),
                codexTurnEnd(at),
              ]);
              final page = await world.streams.page(agent.chatId);
              final items = [
                for (final item in page.items) (item.kind, item.text),
              ];

              expect(items.sublist(items.length - 3), [
                (ChatItemKind.userText, 'And the next?'),
                (
                  ChatItemKind.notice,
                  'Ruddr\'s skills, taught at its relaunch',
                ),
                (ChatItemKind.assistantText, 'Next.'),
              ]);
            },
          );

          test(
            'when they come to read "Work through Ruddr." while it works, and its turn ends, '
            'then nothing is typed into it.',
            () async {
              await world.status(agent.id, 'working');
              world.agents.taughtSkills = _skills('Work through Ruddr.');
              await world.status(agent.id, 'idle');
              await world.agents.gateway.get(agent.id);

              expect(world.typedInto(agent.id).length - before, 0);
            },
          );

          test(
            'when they come to read "Work through Ruddr.", and another agent sends it "The release is cut.", '
            'then they go in ahead of that agent\'s message, outside its name.',
            () async {
              final other = await world.launch();
              world.agents.taughtSkills = _skills('Work through Ruddr.');
              await world.agents.sendToChat(
                agent.chatId,
                'The release is cut.',
                caller: other.id,
              );

              expect(
                world.typedInto(agent.id).last,
                '${_given('Work through Ruddr.')}\n'
                '<hc from="${other.id}">The release is cut.</hc>',
              );
            },
          );
        },
      );

      group(
        'Given Codex at rest in the reviewer role, its session given the skills as they read "Run your team.", by a server whose looks at its chats in a role come as told,',
        () {
          late PauseWorld world;
          late File role;
          late StreamController<Object?> looks;
          late AgentView agent;
          late int before;

          setUp(() async {
            role = File('${(await scratchFolder()).path}/reviewer.md');
            await role.writeAsString('---\nagent: codex\n---\nYou review.\n');
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            world = await PauseWorld.start(
              builder,
              roles: Roles(directory: role.parent.path),
              relaunching: true,
              roleLooks: looks.stream,
            );
            world.agents.taughtSkills = _skills('Run your team.');
            agent = await codexIn(
              world,
              session: 's782-looks-${++_runs}',
              role: 'reviewer',
              state: 'idle',
            );
            await world.agents.sendToChat(agent.chatId, 'Look at the parser.');
            await until(
              () => world.agents.chat(agent.chatId)?.skillsHash != null,
              what: 'its skills given',
            );
            final at = DateTime.now().toUtc();
            await appendLines(transcriptOf(world, agent), [
              codexPrompt('u1', world.typedInto(agent.id).single, at),
              codexReply('r1', 'Looked.', at),
              codexTurnEnd(at),
            ]);
            await world.status(agent.id, 'done');
            before = world.typedInto(agent.id).length;
          });

          test(
            'when they come to read "Ask through Ruddr.", then "Work through Ruddr.", a look finds its role\'s file edited to leave out Codex\'s apps, and you send it "And the next?", '
            'then nothing goes into it at rest, and once it\'s back, the newest go in once, ahead of your words.',
            () async {
              world.agents.taughtSkills = _skills('Ask through Ruddr.');
              world.agents.taughtSkills = _skills('Work through Ruddr.');
              await role.writeAsString(
                '---\nagent: codex\nfeatures-off: apps\n---\nYou review.\n',
              );
              looks.add(null);
              await workFor(world, agent, words: 'And the next?');
              await backAgain(world, agent);
              final back = world.resumedAgentOf(agent)!;
              await world.status(back.id, 'idle');
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'your message in',
              );

              expect(
                [
                  world.typedInto(agent.id).sublist(before),
                  world.typedInto(back.id),
                ],
                [
                  <String>[],
                  ['${_given('Work through Ruddr.')}\nAnd the next?'],
                ],
              );
            },
          );
        },
      );

      group(
        'Given Grok at rest on session c0ffee00-0000-4000-8000-000000000782, which was given no skills,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(builder, relaunching: true);
            agent = await restingOn(
              world,
              AgentKind.grok,
              'c0ffee00-0000-4000-8000-000000000782',
            );
          });

          test(
            'when Ruddr has some for it, and you send it "Look at the parser.", '
            'then they go in ahead of it, in the same message, and nothing before it.',
            () async {
              world.agents.taughtSkills = _skills('Run your team.');
              await world.status(agent.id, 'done');
              await world.agents.gateway.get(agent.id);
              await world.agents.sendToChat(
                agent.chatId,
                'Look at the parser.',
              );

              expect(world.typedInto(agent.id), [
                '${_given('Run your team.')}\nLook at the parser.',
              ]);
            },
          );
        },
      );

      group(
        'Given Codex at rest, given no skills, whose routine "The week\'s posts", "Write the week\'s posts.", comes on Sundays at 10:00,',
        () {
          late RoutineWorld world;
          late RoutineChat chat;

          setUpAll(() async {
            world = await RoutineWorld.start(
              builder,
              now: DateTime.utc(2026, 12, 24, 9),
            );
            chat = await world.chat('s782-routine', kind: AgentKind.codex);
            await world.routines.set(
              chat.token,
              'The week\'s posts',
              '0 10 * * 0',
              'Write the week\'s posts.',
            );
          });

          test(
            'when Ruddr has some for it, and Sunday comes to 10:00, '
            'then they go in ahead of the run, once.',
            () async {
              world.chats.agents.taughtSkills = _skills('Run your team.');
              await world.clockAt(DateTime.utc(2026, 12, 27, 10));
              await until(
                () => world.chats.typedInto(chat.agentId).isNotEmpty,
                what: 'the run typed in',
              );
              final typed = world.chats.typedInto(chat.agentId);

              expect(typed, hasLength(1));
              expect(
                typed.single,
                allOf(
                  startsWith('${_given('Run your team.')}\n<ruddr-routine'),
                  contains('Write the week\'s posts.'),
                ),
              );
            },
          );
        },
      );

      group(
        'Given a coordinator on Claude at rest on session "s782-wake", its launch behind, which asked to be woken at 10:05, the units\' clock and timers held by the test at 10:00,',
        () {
          late HeldTimers timers;
          late DateTime now;
          late UnitWorld world;
          late Teammate coordinator;
          late List<int> launched;

          setUpAll(() async {
            timers = HeldTimers();
            now = DateTime.utc(2026, 12, 2, 10);
            world = await UnitWorld.start(
              builder,
              now: () => now,
              timers: timers,
            );
            coordinator = await world.coordinator();
            await world.chats.recordFor(
              coordinator.agent,
              const [],
              session: 's782-wake',
            );
            await world.wakes.at(coordinator.token, '10:05');
            await world.status(coordinator, 'idle');
            await world.chats.agents.readBackground(coordinator.chatId);
            await world.chats.agents.owe(
              coordinator.chatId,
              m.OwedLaunch.behind,
            );
            await until(
              () => world.chats.agents
                  .recordOf(coordinator.chatId)!
                  .launchesFirst,
              what: 'its launch known, its tasks read',
            );
            launched = [_runsOf(world, coordinator.chatId)];
          });

          group('when 10:05 comes, and its agent is back and ready,', () {
            late AgentView back;
            late List<String> typed;

            setUpAll(() async {
              now = DateTime.utc(2026, 12, 2, 10, 5);
              timers.fireWithin(const Duration(minutes: 5));
              final agents = world.chats.agents;
              await until(
                () =>
                    agents.agentOf(coordinator.chatId) != null &&
                    agents.agentOf(coordinator.chatId)!.id !=
                        coordinator.agent.id,
                what: 'its agent back',
              );
              launched.add(_runsOf(world, coordinator.chatId));
              back = agents.agentOf(coordinator.chatId)!;
              world.chats.terminals.status(back.id, 'idle');
              typed = await untilTyped(world, back.id);
            });

            test('then it launched once, for the wake.', () {
              expect(launched, [1, 2]);
            });

            test(
              'then the wake\'s line goes into the agent that came back, once.',
              () {
                expect(typed, [
                  matches(
                    RegExp(
                      r"^<ruddr-watch>\nwake w\d+ · it's 10:05\n</ruddr-watch>$",
                    ),
                  ),
                ]);
              },
            );
          });
        },
      );

      group(
        'Given Claude at rest on session "s782-goal", its launch behind,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUp(() async {
            final before = await PauseWorld.start(builder);
            agent = await claudeIn(
              before,
              session: 's782-goal-${++_runs}',
              state: 'done',
            );
            asLaunchedUnder(before, agent, 1);
            await before.close();
            world = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              relaunching: true,
            );
            await owesLaunch(world, agent);
          });

          test(
            'when you send it `/goal Land the parser`, which begins work, '
            'then it comes back first, and the command goes into the agent that came back, once.',
            () async {
              await world.agents.sendToChat(
                agent.chatId,
                '/goal Land the parser',
              );
              final back = await world.readyResumed(agent);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'the command in the agent that came back',
              );

              expect(
                [world.typedInto(agent.id), world.typedInto(back.id)],
                [
                  <String>[],
                  ['/goal Land the parser'],
                ],
              );
            },
          );

          test(
            'when you send it `/compact`, which begins none, '
            'then the command goes in as it runs, and nothing relaunches.',
            () async {
              await world.agents.sendToChat(agent.chatId, '/compact');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'the command typed in',
              );

              expect(
                [world.typedInto(agent.id), stopped(world, agent.id)],
                [
                  ['/compact'],
                  false,
                ],
              );
            },
          );

          test(
            'when you send it "Look at the parser." and its agent is still coming back, '
            'then the message shows as one that waits, never as sent.',
            () async {
              final waits = await world.agents.sendToChat(
                agent.chatId,
                'Look at the parser.',
              );

              expect(
                [
                  waits,
                  world.agents.waitingCount(agent.chatId),
                  world.typedInto(agent.id),
                ],
                [true, 1, <String>[]],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The chats so far, which name each one's own session, as one session runs
/// in one chat alone (§8.5).
var _runs = 0;

/// How many times [world]'s hc was asked to run an agent for chat [chatId].
int _runsOf(UnitWorld world, int chatId) => [
  for (final (method, params) in world.chats.core.calls)
    if (method == 'terminal.run' &&
        (params['labels'] as Map?)?['ruddr.chat'] == '$chatId')
      params,
].length;

/// What was typed into [agentId] on [world]'s core, once something was.
Future<List<String>> untilTyped(UnitWorld world, String agentId) async {
  List<String> typed() => [
    for (final (method, params) in world.chats.core.calls)
      if (method == 'terminal.send' && params['terminal'] == agentId)
        params['text']! as String,
  ];
  await until(() => typed().isNotEmpty, what: 'a line typed into $agentId');
  return typed();
}
