import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart'
    show AgentColumns, RoleChoice;
import 'package:ruddr_server/src/agents/agent_machine.dart'
    as m
    show CompactionPhase, CompactionRec;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart' show tokenOf;
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show codexCompaction;
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart';

/// A chat takes a role after it's made (S133; SPEC §19, §8.6): you give it
/// one, or no role, and its agent takes it at its next launch, kept on its
/// row until then. A running one relaunches for it at its next idle
/// moment, on its own session, model and effort, as a role's change
/// relaunches it; a paused one takes it as it resumes; a Codex session,
/// which keeps the instructions it started with when resumed, compacts
/// once it's in, unless it has had no turn. Each launch from then carries
/// the role's instructions. A coordinator gives its own members a role
/// with `ruddr agent role`. A role neither its project nor you have, a
/// chat that has ended, and one on its way are refused.
void main() {
  withServerpod(
    'A chat takes a role after it\'s made',
    (builder, _) {
      group(
        'Given a working chat on Claude in no role, on claude-haiku-5-5 at low effort, reporting session "s133-plain", '
        'and the coordinator role on Claude, on opus at max, telling it "You coordinate this chat\'s work.",',
        () {
          late PauseWorld world;
          late AgentView old;
          late Chat before;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'coordinator':
                    '---\nagent: claude\nmodel: opus\neffort: max\n---\n'
                    'You coordinate this chat\'s work.\n',
              }),
              relaunching: true,
            );
            old = await claudeIn(
              world,
              session: 's133-plain',
              model: 'claude-haiku-5-5',
              effort: 'low',
              state: 'working',
            );
            before = world.chatOf(old.chatId);
          });

          group('when you give it the coordinator role, and then its turn ends,', () {
            late List<Object?> meanwhile;
            late ChatListRow? listedMeanwhile;
            late List<String> resumed;
            late Chat after;
            late AgentColumns afterState;
            late ChatListRow? listedAfter;

            setUpAll(() async {
              await world.agents.setRole(old.chatId, 'coordinator');
              final waiting = world.chatOf(old.chatId);
              meanwhile = [
                waiting.role,
                world.stateOf(old.chatId).takesRole?.role,
                world.runsOf(old.chatId).length,
              ];
              await until(
                () => world.list.rowOf(old.chatId)?.takesRole != null,
              );
              listedMeanwhile = world.list.rowOf(old.chatId);
              // Its rest relaunches it and ends its terminal: what's waited
              // on is the relaunch, what the rest causes (L229).
              world.terminals.status(old.id, 'done');
              await until(
                () =>
                    world.resumedAgentOf(old) != null &&
                    world.stateOf(old.chatId).hcAddress ==
                        world.resumedAgentOf(old)!.id,
              );
              resumed = world.runsOf(old.chatId).last;
              after = world.chatOf(old.chatId);
              afterState = world.stateOf(old.chatId);
              await until(
                () => world.list.rowOf(old.chatId)?.role == 'coordinator',
              );
              listedAfter = world.list.rowOf(old.chatId);
            });

            test(
              'then while its turn runs, its row in the chat list carries the coordinator role waiting, in no role still.',
              () {
                expect(
                  (listedMeanwhile?.role, listedMeanwhile?.takesRole?.role),
                  (null, 'coordinator'),
                );
              },
            );

            test(
              'then once it\'s back, its row in the chat list is in the coordinator role, none waiting.',
              () {
                expect(
                  (listedAfter?.role, listedAfter?.takesRole),
                  ('coordinator', null),
                );
              },
            );

            test(
              'then while its turn runs, it runs on in no role, the coordinator role waiting on its row.',
              () {
                expect(meanwhile, [null, 'coordinator', 1]);
              },
            );

            test(
              'then once its turn ends, it comes back on session "s133-plain" with the coordinator\'s instructions.',
              () {
                expect(
                  (
                    _after(resumed, '--resume'),
                    _after(resumed, '--append-system-prompt'),
                  ),
                  ('s133-plain', 'You coordinate this chat\'s work.'),
                );
              },
            );

            test(
              'then it comes back on claude-haiku-5-5 at low effort, as it ran, not on the role\'s opus at max.',
              () {
                expect(
                  (_after(resumed, '--model'), _after(resumed, '--effort')),
                  ('claude-haiku-5-5', 'low'),
                );
              },
            );

            test(
              'then its row says it\'s in the coordinator role with none waiting, its name, face and folder as they were.',
              () {
                expect(
                  [
                    after.role,
                    afterState.takesRole,
                    after.name,
                    after.avatarSeed,
                    after.cwd,
                  ],
                  [
                    'coordinator',
                    null,
                    before.name,
                    before.avatarSeed,
                    before.cwd,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given an idle chat on Claude in the coordinator role, reporting session "s133-cleared", '
        'the coordinator role on Claude telling it "You coordinate this chat\'s work.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'coordinator':
                    '---\nagent: claude\n---\nYou coordinate this chat\'s work.\n',
              }),
              relaunching: true,
            );
            old = await claudeIn(
              world,
              session: 's133-cleared',
              role: 'coordinator',
              state: 'idle',
            );
          });

          group('when you give it no role,', () {
            late List<String> resumed;
            late Chat after;
            late AgentColumns afterState;

            setUpAll(() async {
              await world.agents.setRole(old.chatId, null);
              await until(
                () =>
                    world.resumedAgentOf(old) != null &&
                    world.stateOf(old.chatId).hcAddress ==
                        world.resumedAgentOf(old)!.id,
              );
              resumed = world.runsOf(old.chatId).last;
              after = world.chatOf(old.chatId);
              afterState = world.stateOf(old.chatId);
            });

            test(
              'then it comes back on session "s133-cleared" with no role\'s instructions.',
              () {
                expect(
                  (
                    _after(resumed, '--resume'),
                    resumed.contains('--append-system-prompt'),
                  ),
                  ('s133-cleared', false),
                );
              },
            );

            test(
              'then its row says it\'s in no role, none waiting, with no instructions kept.',
              () {
                expect(
                  [after.role, afterState.takesRole, after.roleBody],
                  [
                    null,
                    null,
                    null,
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given an idle chat on Claude in no role, reporting session "s133-unknown", and the coordinator role alone,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'coordinator':
                    '---\nagent: claude\n---\nYou coordinate this chat\'s work.\n',
              }),
              relaunching: true,
            );
            old = await claudeIn(world, session: 's133-unknown', state: 'idle');
          });

          group('when you give it the role gardener,', () {
            late AgentException? error;
            late List<Object?> after;

            setUpAll(() async {
              error = await _refusalOf(
                () => world.agents.setRole(old.chatId, 'gardener'),
              );
              after = [
                world.stateOf(old.chatId).takesRole,
                world.chatOf(old.chatId).role,
                world.runsOf(old.chatId).length,
              ];
            });

            test('then it\'s refused as invalid, naming the role.', () {
              expect(
                (error?.kind, error?.message),
                (
                  AgentErrorKind.invalid,
                  'no role gardener',
                ),
              );
            });

            test(
              'then nothing waits on its row, and it runs on as it was.',
              () {
                expect(after, [null, null, 1]);
              },
            );
          });
        },
      );

      group(
        'Given a paused chat on Claude in no role, reporting session "s133-paused", '
        'and the coordinator role on Claude telling it "You coordinate this chat\'s work.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'coordinator':
                    '---\nagent: claude\n---\nYou coordinate this chat\'s work.\n',
              }),
              relaunching: true,
            );
            (old, _) = await world.pausedChat('s133-paused');
          });

          group('when you give it the coordinator role, and then resume it,', () {
            late List<Object?> meanwhile;
            late List<String> resumed;
            late Chat after;
            late AgentColumns afterState;

            setUpAll(() async {
              await world.agents.setRole(old.chatId, 'coordinator');
              meanwhile = [
                world.chatOf(old.chatId).role,
                world.stateOf(old.chatId).takesRole?.role,
                world.runsOf(old.chatId).length,
              ];
              await world.agents.resume(old.chatId);
              resumed = world.runsOf(old.chatId).last;
              after = world.chatOf(old.chatId);
              afterState = world.stateOf(old.chatId);
            });

            test(
              'then while it\'s paused, the coordinator role waits on its row and nothing runs.',
              () {
                expect(meanwhile, [null, 'coordinator', 1]);
              },
            );

            test(
              'then it resumes on session "s133-paused" with the coordinator\'s instructions.',
              () {
                expect(
                  (
                    _after(resumed, '--resume'),
                    _after(resumed, '--append-system-prompt'),
                  ),
                  ('s133-paused', 'You coordinate this chat\'s work.'),
                );
              },
            );

            test(
              'then its row says it\'s in the coordinator role, none waiting.',
              () {
                expect(
                  (after.role, afterState.takesRole),
                  ('coordinator', null),
                );
              },
            );
          });
        },
      );

      group(
        'Given an idle chat on Codex in no role, on gpt-6-luna at low effort, reporting thread "s133-codex" with one turn, '
        'and the reviewer role on Codex telling it "You review the change named below.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'reviewer':
                    '---\nagent: codex\n---\nYou review the change named below.\n',
              }),
              relaunching: true,
            );
            old = await codexIn(
              world,
              session: 's133-codex',
              model: 'gpt-6-luna',
              effort: 'low',
              state: 'idle',
            );
          });

          group(
            'when you give it the reviewer role, its agent, back, is idle, and its compaction line then comes,',
            () {
              late List<String> resumed;
              late List<String> typed;
              late List<m.CompactionPhase> phases;
              late List<CompactionCause?> causes;

              setUpAll(() async {
                final path = world
                    .agents
                    .gateway
                    .terminals[old.id]!
                    .labels['ruddr.transcript']!;
                await world.agents.setRole(old.chatId, 'reviewer');
                await until(() => world.resumedAgentOf(old) != null);
                final back = world.resumedAgentOf(old)!;
                // Its SessionStart hook labels its thread's rollout as it
                // resumes, before it's ready, as every Codex resumed does.
                await world.labelSession(
                  back.id,
                  sessionId: 's133-codex',
                  path: path,
                  source: 'resume',
                );
                await world.status(back.id, 'idle');
                resumed = world.runsOf(old.chatId).last;
                await until(
                  () => world.typedInto(back.id).contains('/compact'),
                );
                typed = world.typedInto(back.id);
                // Its resumed tail starts at the rollout's end some time after
                // its label: the line is written once it reads, so the tail
                // has it whatever the order (S231).
                await world.untilTailReads(old.chatId, path);
                await appendLines(path, [
                  codexCompaction('c-role', DateTime.now().toUtc()),
                ]);
                // Its line its proof, its only one: no work or rest of its
                // agent's comes, so the compaction ends on it or not at all
                // within the wait, never on its 10 minutes' limit (S231).
                final ended = await world.agents.until(
                  old.chatId,
                  (record) => !record.compactions.any((it) => it.open),
                  timeout: hangAfter,
                );
                phases = [
                  for (final it in ended?.compactions ?? <m.CompactionRec>[])
                    it.phase,
                ];
                causes = [
                  for (final item in (await world.streams.page(
                    old.chatId,
                  )).items)
                    if (item.kind == ChatItemKind.compaction)
                      item.compactionCause,
                ];
              });

              test(
                'then it comes back on thread "s133-codex", on gpt-6-luna at low effort, with the reviewer\'s instructions.',
                () {
                  expect(
                    [
                      _after(resumed, 'resume'),
                      _after(resumed, '-m'),
                      resumed.contains('model_reasoning_effort=low'),
                      resumed.contains(
                        'developer_instructions="You review the change named below."',
                      ),
                    ],
                    ['s133-codex', 'gpt-6-luna', true, true],
                  );
                },
              );

              test(
                'then once it\'s in, it\'s compacted, to act on the reviewer\'s instructions from then.',
                () {
                  expect(typed, ['/compact']);
                },
              );

              test('then its compaction ends on that line, seen.', () {
                expect(phases, [m.CompactionPhase.compacted]);
              });

              // Each line keeps its cause (compaction.md, Each compactor), a
              // Codex chat's switch off by default: a role's goes still.
              test(
                'then its compaction line says it was for its role.',
                () {
                  expect(causes, [CompactionCause.role]);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Codex in no role, reporting thread "s133-new", which has had no turn, '
        'and the reviewer role on Codex telling it "You review the change named below.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'reviewer':
                    '---\nagent: codex\n---\nYou review the change named below.\n',
              }),
              relaunching: true,
            );
            old = await world.agents.launch(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: (await scratchFolder()).path,
              ),
            );
            await until(() => world.agents.agents.containsKey(old.id));
            final path = '${(await scratchFolder()).path}/s133-new.jsonl';
            await writeLines(path, []);
            await world.labelSession(old.id, sessionId: 's133-new', path: path);
            await world.untilTailReads(old.chatId, path);
            await world.status(old.id, 'idle');
          });

          group(
            'when you give it the reviewer role, and its agent, back, is idle,',
            () {
              late List<String> resumed;
              late List<String> typed;

              setUpAll(() async {
                await world.agents.setRole(old.chatId, 'reviewer');
                final back = await world.readyResumed(old);
                resumed = world.runsOf(old.chatId).last;
                await until(
                  () => world.logLines.contains(
                    'chat ${old.chatId} has had no turn: it has nothing to '
                    'compact for its role',
                  ),
                );
                typed = world.typedInto(back.id);
              });

              test(
                'then it comes back on thread "s133-new" with the reviewer\'s instructions.',
                () {
                  expect(
                    (
                      _after(resumed, 'resume'),
                      resumed.contains(
                        'developer_instructions="You review the change named below."',
                      ),
                    ),
                    ('s133-new', true),
                  );
                },
              );

              test('then nothing is typed into it: it isn\'t compacted.', () {
                expect(typed, isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a paused chat on Claude in no role, reporting session "s133-lost", given the reviewer role on Claude telling it "Review this change.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'reviewer': '---\nagent: claude\n---\nReview this change.\n',
              }),
            );
            (old, _) = await world.pausedChat('s133-lost');
            await world.agents.setRole(old.chatId, 'reviewer');
          });

          group(
            'when hc runs its resume but its answer is lost, and hc reports the terminal on reconnecting,',
            () {
              late Chat row;
              late Chat kept;

              setUpAll(() async {
                final answer = world.core.onCall;
                world.core.onCall = (method, params) {
                  final result = answer(method, params);
                  if (method == 'terminal.run') {
                    world.core.subscribers.single.drop();
                    return FakeHcCore.noReply;
                  }
                  return result;
                };
                await _refusalOf(() => world.agents.resume(old.chatId));
                await until(
                  () =>
                      world.resumedAgentOf(old) != null &&
                      !world.stateOf(old.chatId).resuming,
                );
                row = world.chatOf(old.chatId);
                kept = (await Chat.db.findById(builder.build(), old.chatId))!;
              });

              test(
                'then the launch that joined has taken the reviewer role, in memory and on its row, none waiting.',
                () {
                  expect(
                    [
                      row.role,
                      world.stateOf(old.chatId).takesRole?.role,
                      kept.role,
                      kept.agentState.takesRole?.role,
                    ],
                    ['reviewer', null, 'reviewer', null],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Codex with one turn, reporting thread "s133-restart", given the reviewer role on Codex telling it "Review this change.", '
        'whose agent came back for it and stopped short of its compaction as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView old;
          late Roles roles;
          late String path;

          setUpAll(() async {
            roles = await _rolesWith({
              'reviewer': '---\nagent: codex\n---\nReview this change.\n',
            });
            before = await PauseWorld.start(
              builder,
              roles: roles,
              relaunching: true,
            );
            old = await codexIn(before, session: 's133-restart', state: 'idle');
            path = transcriptOf(before, old);
            await before.agents.setRole(old.chatId, 'reviewer');
            await until(
              () =>
                  before.resumedAgentOf(old) != null &&
                  before.logLines.contains(
                    'chat ${old.chatId} compacts to take its role\'s '
                    'instructions',
                  ),
            );
            await before.close();
          });

          // Every caller waits for its compaction's proof, a role's as well
          // (S190; compaction.md, One path): here its rest after its work.
          group(
            'when the server starts again, its agent is idle, you send it "Review the next change.", and its agent then works on its /compact and rests,',
            () {
              late List<String> typed;

              setUpAll(() async {
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  roles: roles,
                  relaunching: true,
                );
                final back = after.resumedAgentOf(old)!;
                await after.labelSession(
                  back.id,
                  sessionId: 's133-restart',
                  path: path,
                  source: 'resume',
                );
                await after.status(back.id, 'idle');
                await rowRead(
                  after.list,
                  old.chatId,
                  (row) =>
                      after.list.transcriptsRead(old.chatId) &&
                      row.lastTurnEndedAt != null,
                );
                await after.agents.sendToChat(
                  old.chatId,
                  'Review the next change.',
                );
                await until(
                  () => after.typedInto(back.id).contains('/compact'),
                );
                await after.status(back.id, 'working');
                await after.status(back.id, 'idle');
                await until(
                  () => after
                      .typedInto(back.id)
                      .contains('Review the next change.'),
                );
                typed = after.typedInto(back.id);
              });

              test(
                'then it\'s compacted for its role first, and your message goes in after.',
                () {
                  expect(typed, ['/compact', 'Review the next change.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a paused chat on Codex with one turn, reporting thread "s133-woken", given the reviewer role on Codex telling it "Review this change.",',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'reviewer': '---\nagent: codex\n---\nReview this change.\n',
              }),
              relaunching: true,
            );
            old = await codexIn(world, session: 's133-woken', state: 'idle');
            await world.pauses.pause(old.chatId);
            await world.agents.setRole(old.chatId, 'reviewer');
          });

          group(
            'when you send it "Review this patch.", which resumes it, its agent, back, is idle, and it then works on its /compact and rests,',
            () {
              late List<String> typed;

              setUpAll(() async {
                await world.agents.sendToChat(old.chatId, 'Review this patch.');
                final back = await world.readyResumed(old);
                await until(
                  () => world.typedInto(back.id).contains('/compact'),
                );
                await world.status(back.id, 'working');
                await world.status(back.id, 'idle');
                await until(
                  () => world.typedInto(back.id).contains('Review this patch.'),
                );
                typed = world.typedInto(back.id);
              });

              test(
                'then it\'s compacted for its role first, and your message goes in after.',
                () {
                  expect(typed, ['/compact', 'Review this patch.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Codex with one turn, reporting thread "s133-held-restart", given the reviewer role on Codex telling it "Review this change.", '
        'whose agent came back for it owing its compaction, and "Review the next patch." waiting for it as the server stopped,',
        () {
          late PauseWorld before;
          late AgentView old;
          late String address;
          late Roles roles;

          setUpAll(() async {
            roles = await _rolesWith({
              'reviewer': '---\nagent: codex\n---\nReview this change.\n',
            });
            before = await PauseWorld.start(
              builder,
              roles: roles,
              relaunching: true,
            );
            old = await codexIn(
              before,
              session: 's133-held-restart',
              state: 'idle',
            );
            final path = transcriptOf(before, old);
            await before.agents.setRole(old.chatId, 'reviewer');
            await until(
              () =>
                  before.resumedAgentOf(old) != null &&
                  before.stateOf(old.chatId).compactsForRole != null,
            );
            address = before.resumedAgentOf(old)!.id;
            await before.labelSession(
              address,
              sessionId: 's133-held-restart',
              path: path,
              source: 'resume',
            );
            await before.agents.sendToChat(
              old.chatId,
              'Review the next patch.',
            );
            await before.close();
          });

          group(
            'when its agent turns idle while the server is stopped, the server starts again, and its agent then works on its /compact and rests,',
            () {
              late List<String> typed;

              setUpAll(() async {
                before.terminals.status(address, 'idle');
                final after = await PauseWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  roles: roles,
                  relaunching: true,
                );
                await until(
                  () => after.typedInto(address).contains('/compact'),
                );
                await after.status(address, 'working');
                await after.status(address, 'idle');
                await until(
                  () => after
                      .typedInto(address)
                      .contains('Review the next patch.'),
                );
                typed = after.typedInto(address);
              });

              test(
                'then it\'s compacted for its role first, and the message that waited goes in after.',
                () {
                  expect(typed, ['/compact', 'Review the next patch.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given an idle chat on Codex with one turn, reporting thread "s133-race", given the reviewer role on Codex telling it "Review this change.", '
        'whose /compact for it went in, its row\'s write of that held,',
        () {
          late PauseWorld world;
          late AgentView old;
          late Completer<void> release;

          setUpAll(() async {
            release = Completer<void>();
            final writing = Completer<void>();
            var holding = false;
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'reviewer': '---\nagent: codex\n---\nReview this change.\n',
                'writer': '---\nagent: codex\n---\nWrite this change.\n',
              }),
              relaunching: true,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                // The first write of a chat's row after the /compact.
                if (holding && T == Chat) {
                  holding = false;
                  writing.complete();
                  await release.future;
                }
                return action(builder.build());
              },
            );
            old = await codexIn(world, session: 's133-race', state: 'idle');
            final path = transcriptOf(world, old);
            world.terminals.answeringSend = (terminal, text) {
              if (text == '/compact' && !writing.isCompleted) holding = true;
            };
            await world.agents.setRole(old.chatId, 'reviewer');
            final reviewer = await world.readyResumed(old);
            await untilDone(writing.future, 'the write of its compaction');
            await world.labelSession(
              reviewer.id,
              sessionId: 's133-race',
              path: path,
              source: 'resume',
            );
          });

          group(
            'when you give it the writer role while that write is held, the write then lands, the reviewer works on its /compact and rests, its agent comes back for it, works on its own /compact and rests, and you send it "Write the next change.",',
            () {
              late List<String> typed;

              setUpAll(() async {
                final reviewer = world.agentOf(old.chatId)!;
                // Its record's moves wait for the held write (S168): the
                // role is taken once it lands, and its relaunch once the
                // reviewer's compaction ended on its proof (S190).
                final taking = world.agents.setRole(old.chatId, 'writer');
                release.complete();
                await taking;
                await world.status(reviewer.id, 'working');
                // Its rest proves its compaction, and the writer's relaunch
                // ends its terminal: what's waited on is the relaunch, what
                // the rest causes (L229).
                world.terminals.status(reviewer.id, 'idle');
                await until(
                  () =>
                      world.resumedAgentOf(reviewer) != null &&
                      world.chatOf(old.chatId).role == 'writer',
                );
                final writer = world.resumedAgentOf(reviewer)!;
                await until(
                  () => world.logLines.contains(
                    'chat ${old.chatId}\'s /compact went in for its role',
                  ),
                );
                await world.status(writer.id, 'working');
                await world.status(writer.id, 'idle');
                await world.agents.sendToChat(
                  old.chatId,
                  'Write the next change.',
                );
                await until(
                  () => world
                      .typedInto(writer.id)
                      .contains('Write the next change.'),
                );
                typed = world.typedInto(writer.id);
              });

              test(
                'then the writer\'s launch is compacted for its own role first, and your message goes in after.',
                () {
                  expect(typed, ['/compact', 'Write the next change.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a paused chat on Codex with one turn, reporting thread "s133-early", given the reviewer role on Codex telling it "Review this change.",',
        () {
          late PauseWorld world;
          late AgentView old;
          late Completer<void> written;
          late Completer<void> release;
          var holding = false;

          setUpAll(() async {
            written = Completer<void>();
            release = Completer<void>();
            addTearDown(() {
              if (!release.isCompleted) release.complete();
            });
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'reviewer': '---\nagent: codex\n---\nReview this change.\n',
              }),
              relaunching: true,
              agentSessions: <T>(Future<T> Function(Session) action) async {
                // The resume's own write of its row, once hc ran it.
                if (holding && T == Chat) {
                  holding = false;
                  written.complete();
                  await release.future;
                }
                return action(builder.build());
              },
            );
            old = await codexIn(world, session: 's133-early', state: 'idle');
            await world.pauses.pause(old.chatId);
            await world.agents.setRole(old.chatId, 'reviewer');
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method == 'terminal.run') holding = true;
              return answer(method, params);
            };
          });

          group(
            'when you send it "Review this patch.", which resumes it, its agent, back, turns idle before its row says it\'s back, and it then works on its /compact and rests,',
            () {
              late List<String> typed;

              setUpAll(() async {
                await world.agents.sendToChat(old.chatId, 'Review this patch.');
                await untilDone(written.future, 'the resume\'s row write');
                final back = await world.readyResumed(old);
                release.complete();
                await until(
                  () => world.typedInto(back.id).contains('/compact'),
                );
                await world.status(back.id, 'working');
                await world.status(back.id, 'idle');
                await until(
                  () => world.typedInto(back.id).contains('Review this patch.'),
                );
                typed = world.typedInto(back.id);
              });

              test(
                'then it\'s compacted for its role first, and your message goes in after.',
                () {
                  expect(typed, ['/compact', 'Review this patch.']);
                },
              );
            },
          );
        },
      );

      group(
        'Given a chat on Claude in no role, reporting session "s133-ended", whose agent has ended, and the coordinator role,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'coordinator':
                    '---\nagent: claude\n---\nYou coordinate this chat\'s work.\n',
              }),
              relaunching: true,
            );
            old = await claudeIn(world, session: 's133-ended', state: 'idle');
            world.terminals.exit(old.id, exitCode: 0);
            await until(() => world.stateOf(old.chatId).endedAt != null);
          });

          group('when you give it the coordinator role,', () {
            late AgentException? error;
            late RoleChoice? waiting;

            setUpAll(() async {
              error = await _refusalOf(
                () => world.agents.setRole(old.chatId, 'coordinator'),
              );
              waiting = world.stateOf(old.chatId).takesRole;
            });

            test('then it\'s refused as stopped, the chat having ended.', () {
              expect(
                (error?.kind, error?.message),
                (
                  AgentErrorKind.stopped,
                  'chat ${old.chatId} has ended: a role is for a chat that '
                      'runs or is paused',
                ),
              );
            });

            test('then nothing waits on its row.', () {
              expect(waiting, isNull);
            });
          });
        },
      );

      group(
        'Given a paused chat on Claude in no role, reporting session "s133-held", whose resume hc holds, and the coordinator role,',
        () {
          late PauseWorld world;
          late AgentView old;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'coordinator':
                    '---\nagent: claude\n---\nYou coordinate this chat\'s work.\n',
              }),
              relaunching: true,
            );
            (old, _) = await world.pausedChat('s133-held');
            final held = Completer<void>();
            final answer = world.core.onCall;
            world.core.onCall = (method, params) {
              if (method == 'terminal.run') {
                return held.future.then((_) => answer(method, params));
              }
              return answer(method, params);
            };
            addTearDown(() async {
              world.core.onCall = answer;
              if (!held.isCompleted) held.complete();
            });
            unawaited(
              world.agents.resume(old.chatId).then((_) {}, onError: (_) {}),
            );
            await until(() => world.stateOf(old.chatId).resuming);
          });

          group('when you give it the coordinator role as it resumes,', () {
            late AgentException? error;
            late RoleChoice? waiting;

            setUpAll(() async {
              error = await _refusalOf(
                () => world.agents.setRole(old.chatId, 'coordinator'),
              );
              waiting = world.stateOf(old.chatId).takesRole;
            });

            test(
              'then it\'s refused as running, to give it a role once it stands.',
              () {
                expect(
                  (error?.kind, error?.message),
                  (
                    AgentErrorKind.running,
                    'chat ${old.chatId} is on its way: give it a role once it '
                        'stands',
                  ),
                );
              },
            );

            test('then nothing waits on its row.', () {
              expect(waiting, isNull);
            });
          });
        },
      );

      group(
        'Given a coordinator on Claude and its member implementer on Claude in the implementer role, idle, reporting session "s133-member", '
        'and the reviewer role on Codex telling it "You review the change named below.",',
        () {
          late PauseWorld world;
          late AgentView coordinator;
          late AgentView member;

          setUpAll(() async {
            world = await PauseWorld.start(
              builder,
              roles: await _rolesWith({
                'implementer':
                    '---\nagent: claude\n---\nYou implement the task.\n',
                'reviewer':
                    '---\nagent: codex\n---\nYou review the change named below.\n',
              }),
              relaunching: true,
            );
            coordinator = await claudeIn(
              world,
              session: 's133-lead',
              state: 'idle',
            );
            member = await memberIn(
              world,
              coordinator,
              role: 'implementer',
              task: 'Fix the parser',
              session: 's133-member',
            );
          });

          test(
            'when the member gives itself the reviewer role with `ruddr agent role`, '
            'then it\'s refused as invalid: only its coordinator gives members a role.',
            () async {
              final error = await _refusalOf(
                () => world.team.role(
                  tokenOf(world.core, member.chatId),
                  'implementer',
                  'reviewer',
                ),
              );

              expect(
                (error?.kind, error?.message),
                (
                  AgentErrorKind.invalid,
                  'only your coordinator gives members a role',
                ),
              );
            },
          );

          group(
            'when its coordinator gives it the reviewer role with `ruddr agent role implementer reviewer`,',
            () {
              late String line;
              late List<String> resumed;
              late Chat after;

              setUpAll(() async {
                line = await world.team.role(
                  tokenOf(world.core, coordinator.chatId),
                  'implementer',
                  'reviewer',
                );
                await until(
                  () =>
                      world.resumedAgentOf(member) != null &&
                      world.stateOf(member.chatId).hcAddress ==
                          world.resumedAgentOf(member)!.id,
                );
                resumed = world.runsOf(member.chatId).last;
                after = world.chatOf(member.chatId);
              });

              test(
                'then its line says the member takes it at its next idle moment.',
                () {
                  expect(
                    line,
                    'implementer takes reviewer at its next idle moment, '
                    'chat ${member.chatId}',
                  );
                },
              );

              test(
                'then the member comes back on Claude, on session "s133-member", with the reviewer\'s instructions.',
                () {
                  expect(
                    [
                      resumed.contains('claude'),
                      _after(resumed, '--resume'),
                      _after(resumed, '--append-system-prompt'),
                    ],
                    [true, 's133-member', 'You review the change named below.'],
                  );
                },
              );

              test(
                'then it\'s still implementer in its team, in the reviewer role, under its coordinator.',
                () {
                  expect(
                    [after.memberName, after.role, after.coordinatorChatId],
                    ['implementer', 'reviewer', coordinator.chatId],
                  );
                },
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// What [action] was refused with; null when it wasn't.
Future<AgentException?> _refusalOf(Future<Object?> Function() action) async {
  try {
    await action();
    return null;
  } on AgentException catch (error) {
    return error;
  }
}

/// The value after [flag] in [argv], or null.
String? _after(List<String> argv, String flag) {
  final at = argv.indexOf(flag);
  return at < 0 || at + 1 >= argv.length ? null : argv[at + 1];
}

/// A roles folder of its own holding [roles], each a role's name with its
/// file's text.
Future<Roles> _rolesWith(Map<String, String> roles) async {
  final folder = await Directory.systemTemp.createTemp('roles.');
  addTearDown(() => folder.delete(recursive: true));
  for (final MapEntry(:key, :value) in roles.entries) {
    await File('${folder.path}/$key.md').writeAsString(value);
  }
  return Roles(directory: folder.path);
}
