import 'dart:async';
import 'dart:io';

import 'package:ruddr_client/text_way.dart';
import 'package:ruddr_server/src/agents/taught_skills.dart';
import 'package:ruddr_server/src/agents/launch_recipe.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/folders.dart';
import '../roles/support/held_role_read.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show tokenOf;
import '../chats/support/compaction_world.dart'
    show codexPrompt, codexReply, codexTurnEnd;
import '../transcripts/support/fixtures.dart' show appendLines, writeLines;

/// The skills of a test's server: the ruddr skill's section and the quiet
/// skill's.
const _skills = TaughtSkills(
  ruddr: '## ruddr: Run your team through Ruddr.\n\nUse `ruddr agent ls`.',
  quiet: '## quiet: Work quietly in Ruddr.\n\nWork quietly.',
);

/// The skills a chat's own Codex agent is taught, typed in (S45).
const _taught =
    '<ruddr-skills>\n'
    '## ruddr: Run your team through Ruddr.\n'
    '\n'
    'Use `ruddr agent ls`.\n'
    '\n'
    '## quiet: Work quietly in Ruddr.\n'
    '\n'
    'Work quietly.\n'
    '</ruddr-skills>';

/// A role starting its agents fresh on a skills change (S125; agents.md,
/// Starts fresh): where S45 would give the skills a Codex session lacks
/// ahead of its next work, its agent starts fresh for that work instead, by
/// Start fresh's own path, its new session given them once, in its
/// developer instructions, and their hash kept; never resuming the earlier
/// session. At rest it goes on until that work comes (S782). One that can't
/// start fresh is given them with its work, as a role that never starts
/// fresh is. On Claude, whose skills come with each launch, it reads as
/// never.
void main() {
  withServerpod(
    'A role starting fresh on a skills change',
    (builder, _) {
      group(
        'Given Codex in the role reviewer, "You review the change.", whose file starts its agents fresh on a skills change, launched before its server had the skills "## ruddr: …" and "## quiet: …", reporting thread "s125-a", working,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
            );
            old = await codexIn(
              world,
              session: 's125-a',
              role: 'reviewer',
              state: 'working',
            );
            world.agents.taughtSkills = _skills;
          });

          group(
            'when its agent is ready, and you send it "Review the new patch.",',
            () {
              late List<List<String>> ranAtRest;
              late AgentView fresh;
              late List<String> run;
              late Chat row;

              setUpAll(() async {
                world.terminals.status(old.id, 'idle');
                await owesLaunch(world, old);
                ranAtRest = world.runsOf(old.chatId);
                await world.agents.sendToChat(
                  old.chatId,
                  'Review the new patch.',
                );
                await until(
                  () => world.agents.freshLinesOf(old.chatId).isNotEmpty,
                  what: 'its fresh start\'s line',
                );
                fresh = world.agents.agents.values.singleWhere(
                  (agent) => agent.chatId == old.chatId && agent.id != old.id,
                );
                await world.status(fresh.id, 'idle');
                await until(
                  () => world.typedInto(fresh.id).isNotEmpty,
                  what: 'your message in its new agent',
                );
                run = world.runsOf(old.chatId).last;
                row = (await Chat.db.findById(builder.build(), old.chatId))!;
              });

              test(
                'then it ran on at its rest, until your message (S782).',
                () {
                  expect(ranAtRest.length, 1);
                },
              );

              test(
                'then a new agent runs in its chat, on a new thread, given its role\'s body, then the ruddr and quiet skills, in its developer instructions.',
                () {
                  expect(
                    [
                      fresh.id != old.id,
                      run.contains('resume'),
                      _developerIn(run),
                    ],
                    [
                      true,
                      false,
                      [
                        'developer_instructions='
                            '${tomlString('You review the change.\n\n${_skills.textFor(quiet: true, way: TextWay.file)}')}',
                      ],
                    ],
                  );
                },
              );

              test(
                'then your message goes into the new agent alone, the earlier one typed nothing.',
                () {
                  expect(
                    [world.typedInto(old.id), world.typedInto(fresh.id)],
                    [
                      <String>[],
                      ['Review the new patch.'],
                    ],
                  );
                },
              );

              test(
                'then its chat shows the Start fresh line, and keeps no session for Undo.',
                () {
                  expect(
                    [
                      [
                        for (final line in world.agents.freshLinesOf(
                          old.chatId,
                        ))
                          line.kind,
                      ],
                      row.freshFrom,
                    ],
                    [
                      [ChatItemKind.startedFresh],
                      null,
                    ],
                  );
                },
              );

              test(
                'then its chat keeps the hash of the skills it was given.',
                () {
                  expect(
                    row.skillsHash,
                    TaughtSkills.hashOf(
                      _skills.textFor(quiet: true, way: TextWay.file),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file never starts its agents fresh, launched before its server had skills, reporting thread "s125-b", working,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'never',
                implementer: 'never',
              ),
            );
            agent = await codexIn(
              world,
              session: 's125-b',
              role: 'reviewer',
              state: 'working',
            );
            world.agents.taughtSkills = _skills;
          });

          test(
            'when its agent is ready, and you send it "Review the new patch.", '
            'then its skills go in ahead of it, in the session it ran, as S45 gives them.',
            () async {
              await world.status(agent.id, 'idle');
              await world.agents.sendToChat(
                agent.chatId,
                'Review the new patch.',
              );

              expect(
                [world.typedInto(agent.id), world.runsOf(agent.chatId).length],
                [
                  ['$_taught\nReview the new patch.'],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, and reporting no thread yet,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
            );
            agent = await world.agents.launch(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: await scratchFolder('s125-no-thread'),
                role: 'reviewer',
              ),
            );
            await until(() => world.agents.agents.containsKey(agent.id));
            world.agents.taughtSkills = _skills;
          });

          test(
            'when its agent is ready, and you send it "Review the new patch.", '
            'then its skills go in ahead of it, as it has no thread to leave.',
            () async {
              await world.status(agent.id, 'idle');
              await world.agents.sendToChat(
                agent.chatId,
                'Review the new patch.',
              );

              expect(
                [world.typedInto(agent.id), world.runsOf(agent.chatId).length],
                [
                  ['$_taught\nReview the new patch.'],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, reporting thread "s125-d", working, and its role\'s file\'s next read held,',
        () {
          late PauseWorld world;
          late AgentView old;
          late HeldRoleRead read;

          setUpAll(() async {
            read = HeldRoleRead();
            addTearDown(read.release);
            final roles = await _rolesSaying(
              reviewer: 'on-skills-change',
              implementer: 'never',
            );
            world = await read.run(
              () => PauseWorld.start(builder, roles: roles, relaunching: true),
            );
            old = await codexIn(
              world,
              session: 's125-d',
              role: 'reviewer',
              state: 'working',
            );
            world.agents.taughtSkills = _skills;
            read.arm('${roles.directory}/reviewer.md');
          });

          group(
            'when its agent is ready, you send it "Review the new patch." before that read ends, its turn on it ends after, and you send it "And its tests.",',
            () {
              late _Ended ended;

              setUpAll(() async {
                ended = _endedOf(world, old);
                await world.status(old.id, 'idle');
                await until(() => read.reached);
                final sent = world.agents.sendToChat(
                  old.chatId,
                  'Review the new patch.',
                );
                await pumpEventQueue();
                read.release();
                await sent;
                await world.status(old.id, 'working');
                await _turnEnds(world, old, 'Review the new patch.', ended);
                await world.status(old.id, 'idle');
                await workFor(world, old, words: 'And its tests.');
                await until(
                  () => world.agents.freshLinesOf(old.chatId).isNotEmpty,
                  what: 'its fresh start\'s line',
                );
              });

              test(
                'then its earlier agent is ended only once that turn ended in its transcript.',
                () {
                  expect(ended.afterTurnEnd, isTrue);
                },
              );

              test(
                'then a fresh agent runs, given the skills in its developer instructions, the earlier one typed your message alone.',
                () {
                  expect(
                    [
                      _developerIn(world.runsOf(old.chatId).last),
                      world.typedInto(old.id),
                    ],
                    [
                      [
                        'developer_instructions='
                            '${tomlString('You review the change.\n\n${_skills.textFor(quiet: true, way: TextWay.file)}')}',
                      ],
                      ['Review the new patch.'],
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, reporting thread "s125-e", working, your message "Review the patch." typed in, and its prompt in its transcript,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
            );
            old = await codexIn(
              world,
              session: 's125-e',
              role: 'reviewer',
              state: 'working',
            );
            await world.agents.sendToChat(old.chatId, 'Review the patch.');
            await appendLines(transcriptOf(world, old), [
              codexPrompt(
                'prompt-review',
                'Review the patch.',
                DateTime.now().toUtc(),
              ),
            ]);
            world.agents.taughtSkills = _skills;
          });

          group(
            'when hc says it\'s idle before its transcript marks that turn\'s end, the transcript marks it after, and you send it "And its tests.",',
            () {
              late _Ended ended;

              setUpAll(() async {
                ended = _endedOf(world, old);
                await world.status(old.id, 'idle');
                await _turnEnds(world, old, null, ended);
                await workFor(world, old, words: 'And its tests.');
                await until(
                  () => world.agents.freshLinesOf(old.chatId).isNotEmpty,
                  what: 'its fresh start\'s line',
                );
              });

              test(
                'then its earlier agent is ended only once that turn ended in its transcript.',
                () {
                  expect(ended.afterTurnEnd, isTrue);
                },
              );

              test(
                'then its earlier agent was typed your first message alone.',
                () {
                  expect(world.typedInto(old.id), ['Review the patch.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, reporting thread "s125-j", at rest, owed its fresh start,',
        () {
          late PauseWorld world;
          late Roles roles;
          late AgentView old;
          late StreamController<Object?> looks;

          setUpAll(() async {
            looks = StreamController<Object?>.broadcast();
            addTearDown(looks.close);
            roles = await _rolesSaying(
              reviewer: 'on-skills-change',
              implementer: 'never',
            );
            world = await PauseWorld.start(
              builder,
              roles: roles,
              relaunching: true,
              roleLooks: looks.stream,
            );
            old = await codexIn(
              world,
              session: 's125-j',
              role: 'reviewer',
              state: 'working',
            );
            world.agents.taughtSkills = _skills;
            await world.status(old.id, 'idle');
            await owesLaunch(world, old);
          });

          test(
            'when its role\'s file comes to say never, the minute\'s look comes, and you send it "Review the patch.", '
            'then its skills go in ahead of it, in the session it ran.',
            () async {
              await File('${roles.directory}/reviewer.md').writeAsString(
                '---\nagent: codex\nstarts-fresh: never\n---\n'
                'You review the change.\n',
              );
              looks.add(null);
              await until(
                () => !world.agents.recordOf(old.chatId)!.launchesFirst,
                what: 'its fresh start owed no longer',
              );
              await world.agents.sendToChat(old.chatId, 'Review the patch.');

              expect(
                [world.typedInto(old.id), world.runsOf(old.chatId).length],
                [
                  ['$_taught\nReview the patch.'],
                  1,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, reporting thread "s782-paused", at rest, owed its fresh start, and paused,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUp(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
            );
            old = await codexIn(
              world,
              session: 's782-paused',
              role: 'reviewer',
              state: 'working',
            );
            world.agents.taughtSkills = _skills;
            await world.status(old.id, 'idle');
            await owesLaunch(world, old);
            await world.pauses.pause(old.chatId);
          });

          test(
            'when you send it `/compact`, '
            'then its own thread comes back, and the command alone goes into it, its fresh start owed still.',
            () async {
              await world.agents.sendToChat(old.chatId, '/compact');
              final back = await world.readyResumed(old);
              await until(
                () => world.typedInto(back.id).isNotEmpty,
                what: 'the command in the agent that came back',
              );

              expect(
                [
                  world.runsOf(old.chatId).length,
                  world.runsOf(old.chatId).last,
                  world.typedInto(back.id),
                  world.agents.recordOf(old.chatId)!.owesLaunch,
                ],
                [
                  2,
                  containsAllInOrder(['resume', 's782-paused']),
                  ['/compact'],
                  true,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched under the launch before this one, before its server had skills, reporting thread "s125-k", at rest,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
            );
            old = await codexIn(
              world,
              session: 's125-k',
              role: 'reviewer',
              state: 'working',
            );
            world.terminals.label(old.id, {
              'ruddr.launch': '${LaunchRecipe.latestFor(AgentKind.codex) - 1}',
            });
            await until(() => world.agents.behind(old.chatId));
            world.agents.taughtSkills = _skills;
            await world.status(old.id, 'idle');
          });

          group(
            'when you send it "Review the patch.",',
            () {
              setUpAll(() async {
                await workFor(world, old, words: 'Review the patch.');
                await until(() => world.runsOf(old.chatId).length > 1);
              });

              test(
                'then its next agent runs on a new thread, the earlier session never resumed.',
                () {
                  expect(
                    [
                      world.runsOf(old.chatId).length,
                      world.runsOf(old.chatId)[1].contains('resume'),
                    ],
                    [2, false],
                  );
                },
              );

              test(
                'then that agent is given the skills in its developer instructions.',
                () {
                  expect(_developerIn(world.runsOf(old.chatId)[1]), [
                    'developer_instructions='
                        '${tomlString('You review the change.\n\n${_skills.textFor(quiet: true, way: TextWay.file)}')}',
                  ]);
                },
              );
            },
          );
        },
      );

      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, reporting thread "s125-i", idle, still running while its server stopped,',
        () {
          late PauseWorld after;
          late AgentView old;

          setUpAll(() async {
            final roles = await _rolesSaying(
              reviewer: 'on-skills-change',
              implementer: 'never',
            );
            final before = await PauseWorld.start(builder, roles: roles);
            old = await codexIn(
              before,
              session: 's125-i',
              role: 'reviewer',
              state: 'idle',
            );
            await before.close();
            await before.core.down();
            after = await PauseWorld.start(
              builder,
              roles: roles,
              core: before.core,
              terminals: before.terminals,
              waitForCore: false,
              relaunching: true,
            );
            after.agents.taughtSkills = _skills;
          });

          test(
            'when the server comes back with the skills, hc lists that agent idle, and you send it "Review the patch.", '
            'then it starts fresh, given the skills in its developer instructions.',
            () async {
              await after.core.listen();
              await workFor(after, old, words: 'Review the patch.');
              await until(
                () => after.agents.freshLinesOf(old.chatId).isNotEmpty,
              );

              expect(
                [
                  after.agents.freshLinesOf(old.chatId).length,
                  _developerIn(after.runsOf(old.chatId).last),
                ],
                [
                  1,
                  [
                    'developer_instructions='
                        '${tomlString('You review the change.\n\n${_skills.textFor(quiet: true, way: TextWay.file)}')}',
                  ],
                ],
              );
            },
          );
        },
      );
      group(
        'Given Codex in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, reporting thread "s125-f", working, and its mark to start fresh held once written,',
        () {
          late PauseWorld world;
          late AgentView old;
          final marked = Completer<void>();
          final goOn = Completer<void>();
          int? ownChat;

          setUpAll(() async {
            addTearDown(() {
              if (!goOn.isCompleted) goOn.complete();
            });
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                final written = await action(builder.build());
                // Its own chat's: the server takes up earlier tests' chats
                // too, as its records left them.
                if (written is Chat &&
                    written.id == ownChat &&
                    written.agentRecord != null &&
                    written.agentState.freshing &&
                    !marked.isCompleted) {
                  marked.complete();
                  await goOn.future;
                }
                return written;
              },
            );
            old = await codexIn(
              world,
              session: 's125-f',
              role: 'reviewer',
              state: 'working',
            );
            ownChat = old.chatId;
            world.agents.taughtSkills = _skills;
          });

          // Its record's moves go one at a time, each stored before the
          // next (S168; S156, A2): a message after the fresh start's mark
          // waits for the fresh agent, and none goes into the old one.
          group(
            'when its agent is ready, you send it "Review the patch.", and "And its tests." while that mark\'s write waits, and the write then lands,',
            () {
              late List<String> typedOld;
              late int runs;
              late int held;

              setUpAll(() async {
                await world.status(old.id, 'idle');
                await owesLaunch(world, old);
                final first = world.agents.sendToChat(
                  old.chatId,
                  'Review the patch.',
                );
                await until(() => marked.isCompleted);
                final second = world.agents.sendToChat(
                  old.chatId,
                  'And its tests.',
                );
                goOn.complete();
                await first;
                await second;
                await until(() => world.runsOf(old.chatId).length > 1);
                typedOld = world.typedInto(old.id);
                runs = world.runsOf(old.chatId).length;
                held = world.agents.recordOf(old.chatId)!.held;
              });

              test(
                'then its old agent is typed nothing, and a fresh one runs in its chat.',
                () {
                  expect([typedOld, runs], [isEmpty, 2]);
                },
              );

              test('then both your messages wait for the fresh agent.', () {
                expect(held, 2);
              });
            },
          );
        },
      );

      group(
        'Given a coordinator\'s Codex member in the role reviewer, whose file starts its agents fresh on a skills change, started with its task "Review the change" before its server had skills, reporting thread "s125-h",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'on-skills-change',
                implementer: 'never',
              ),
              relaunching: true,
            );
            coordinator = await world.launch();
            await world.status(coordinator.id, 'idle');
            final name = await world.team.start(
              tokenOf(world.core, coordinator.chatId),
              role: 'reviewer',
              name: 'reviewer',
              task: 'Review the change',
            );
            final member = world.agents.chats.values.singleWhere(
              (chat) =>
                  chat.coordinatorChatId == coordinator.chatId &&
                  chat.memberName == name,
            );
            await until(() => world.agentOf(member.id!) != null);
            agent = world.agentOf(member.id!)!;
            final path = '${await scratchFolder('s125-h')}/s125-h.jsonl';
            await writeLines(path, []);
            await world.labelSession(agent.id, sessionId: 's125-h', path: path);
            world.agents.taughtSkills = _skills;
          });

          test(
            'when its agent is first ready, its task going in then, '
            'then its agent goes on in the session it ran, typed its task alone.',
            () async {
              world.terminals.status(agent.id, 'idle');
              await until(
                () => world.typedInto(agent.id).isNotEmpty,
                what: 'its task typed in',
              );

              expect(
                [
                  world.typedInto(agent.id),
                  world.runsOf(agent.chatId).length,
                  world.agents.agentOf(agent.chatId)?.id,
                ],
                [
                  ['<hc from="${coordinator.id}">Review the change</hc>'],
                  1,
                  agent.id,
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator\'s Codex member in the role reviewer, whose file starts its agents fresh on a skills change, launched before its server had skills, reporting thread "s125-g", whose fresh start for them hc refused, and the server restarted since,',
        () {
          late PauseWorld after;
          late AgentView coordinator;
          late int member;

          setUpAll(() async {
            final roles = await _rolesSaying(
              reviewer: 'on-skills-change',
              implementer: 'never',
            );
            final before = await PauseWorld.start(
              builder,
              roles: roles,
              relaunching: true,
            );
            coordinator = await before.launch();
            await before.status(coordinator.id, 'idle');
            final name = await before.team.start(
              tokenOf(before.core, coordinator.chatId),
              role: 'reviewer',
              name: 'reviewer',
              task: 'Review the change',
            );
            member = before.agents.chats.values
                .singleWhere(
                  (chat) =>
                      chat.coordinatorChatId == coordinator.chatId &&
                      chat.memberName == name,
                )
                .id!;
            await until(() => before.agentOf(member) != null);
            final agent = before.agentOf(member)!;
            await before.status(agent.id, 'idle');
            await until(() => before.agents.waitingCount(member) == 0);
            final path = '${await scratchFolder('s125-g')}/s125-g.jsonl';
            final at = DateTime.now().toUtc();
            await writeLines(path, [
              codexPrompt('task', 'Review the change', at),
              codexReply('reviewed', 'Reviewed.', at),
              codexTurnEnd(at),
            ]);
            await before.labelSession(
              agent.id,
              sessionId: 's125-g',
              path: path,
            );
            await before.status(agent.id, 'working');
            before.agents.taughtSkills = _skills;
            before.terminals.refuseRun = 'spawn_failed';
            await before.status(agent.id, 'idle');
            await workFor(before, agent, words: 'Review the new patch.');
            await until(
              () => before.stateOf(member).pausedAt != null,
              what: 'its fresh start refused',
            );
            await before.close();
            before.terminals.refuseRun = null;
            after = await PauseWorld.start(
              builder,
              core: before.core,
              terminals: before.terminals,
              roles: roles,
              relaunching: true,
            );
            after.agents.taughtSkills = _skills;
          });

          group('when it resumes,', () {
            setUpAll(() async {
              await after.agents.resume(member);
              await until(() => after.agents.freshLinesOf(member).isNotEmpty);
            });

            test(
              'then its coordinator is owed no line of its fresh start.',
              () {
                expect(after.agents.freshOwedTo(coordinator.chatId), isEmpty);
              },
            );
          });
        },
      );

      group(
        'Given Claude in the role implementer, whose file starts its agents fresh on a skills change, reporting session "s125-c", its turn ended,',
        () {
          late PauseWorld world;
          late AgentView agent;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesSaying(
                reviewer: 'never',
                implementer: 'on-skills-change',
              ),
            );
            agent = await claudeIn(
              world,
              session: 's125-c',
              role: 'implementer',
              state: 'idle',
            );
          });

          test(
            'when the server asks when its agent starts fresh, '
            'then it never does, as Claude\'s skills come with each launch.',
            () async {
              expect(
                await world.agents.startsFresh(agent.chatId),
                StartsFresh.never,
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// The roles a test's chats take, in a folder of their own: the reviewer on
/// Codex, "You review the change.", and the implementer on Claude, "You
/// implement the task.", each starting its agents fresh as its file's
/// `starts-fresh:` says, [reviewer] and [implementer].
Future<Roles> _rolesSaying({
  required String reviewer,
  required String implementer,
}) async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  await File('${folder.path}/reviewer.md').writeAsString(
    '---\nagent: codex\nstarts-fresh: $reviewer\n---\nYou review the change.\n',
  );
  await File('${folder.path}/implementer.md').writeAsString(
    '---\nagent: claude\nstarts-fresh: $implementer\n---\n'
    'You implement the task.\n',
  );
  return Roles(directory: folder.path);
}

/// Whether an agent's turn's end was in its transcript ([_turnEnds]) as
/// hc was asked to end its terminal ([_endedOf]); null until it was.
final class _Ended {
  bool turnEnded = false;
  bool? afterTurnEnd;
}

/// Watches hc asked to end [agent]'s terminal from now on (mechanics
/// only).
_Ended _endedOf(PauseWorld world, AgentView agent) {
  final ended = _Ended();
  final calls = world.core.onCall;
  world.core.onCall = (method, params) {
    if (method == 'terminal.kill' && params['terminal'] == agent.id) {
      ended.afterTurnEnd ??= ended.turnEnded;
    }
    return calls(method, params);
  };
  return ended;
}

/// Ends [agent]'s turn in its transcript, after [prompt]'s line when
/// given: its reply, then its turn's end, as Codex writes them; noted in
/// [ended] once written.
Future<void> _turnEnds(
  PauseWorld world,
  AgentView agent,
  String? prompt,
  _Ended ended,
) async {
  final at = DateTime.now().toUtc();
  await appendLines(transcriptOf(world, agent), [
    if (prompt != null) codexPrompt('prompt-$at', prompt, at),
    codexReply('reply-$at', 'Reviewed.', at),
    codexTurnEnd(at),
  ]);
  ended.turnEnded = true;
}

/// The developer instructions in a Codex launch's [argv], as it passes
/// them.
List<String> _developerIn(List<String> argv) => [
  for (final arg in argv)
    if (arg.startsWith('developer_instructions=')) arg,
];
