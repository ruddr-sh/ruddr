import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/found_agents.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/antigravity/antigravity_sessions.dart';
import 'package:ruddr_server/src/antigravity/antigravity_titles.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:ruddr_server/src/transcripts/session_titles.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../contract/support/kit.dart';
import '../grok/support/grok_kit.dart' show grokNode;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/fake_proc.dart';
import 'support/outside_homes.dart';

/// Grok's sessions and Antigravity's conversations run outside the app,
/// for Bring in (S388; other-agents.md, the agents' contract): each in the
/// repository of the folder its program's record of it names, titled as
/// its program titles it, and open while another of its program holds
/// it, by Grok's lease or Antigravity's presence lock, as S388's probe
/// read them: never stopped there, it comes in once closed, and once its
/// agent here loaded it (§8.5, In only once loaded): Grok once it holds
/// the session's lease, Antigravity once its status line names the
/// conversation. The records are written as each program writes them, in
/// scratch homes; the processes are made up in a scratch `/proc`, or
/// started by the test.
void main() {
  withServerpod(
    'Grok\'s and Antigravity\'s sessions, for Bring in',
    (sessionBuilder, _) {
      const counting = 'c0ffee00-0000-4000-8000-000000000388';
      const archived = 'c0ffee00-0000-4000-8000-000000000389';
      const tidying = 'c0ffee00-0000-4000-8000-00000000038a';
      const reopened = 'c0ffee00-0000-4000-8000-00000000038b';
      const resumed = 'c0ffee00-0000-4000-8000-00000000038c';
      const signedOut = 'c0ffee00-0000-4000-8000-0000000003a0';

      /// The sessions [homes]' Grok and Antigravity keep, read through the
      /// system's processes as [system] reads them, this machine's for none,
      /// Antigravity's titles read from its home, a session brought in
      /// having [loadWait] for its agent to load it.
      Future<({ChatWorld world, OutsideSessions outside})> worldOn(
        OutsideHomes homes, {
        SystemReader? system,
        Duration loadWait = const Duration(seconds: 60),
      }) async {
        final titles = SessionTitles({
          AgentKind.antigravity: AntigravityTitles(homes.antigravity),
        });
        addTearDown(titles.close);
        final outside = OutsideSessions(
          homes: {
            AgentKind.grok: homes.grok,
            AgentKind.antigravity: homes.antigravity,
          },
          system: system,
          titles: titles,
        );
        final world = await ChatWorld.start(
          sessionBuilder,
          outside: outside,
          sessionPoll: const Duration(milliseconds: 20),
          loadWait: loadWait,
        );
        return (world: world, outside: outside);
      }

      /// Whether chat [chatId]'s agent is in: in the fleet, live.
      bool inNow(ChatWorld world, int chatId) =>
          world.agents.agentOf(chatId)?.live ?? false;

      group(
        'Given the repository notes, Grok\'s session titled "Count the files" run in it at 10:00, one Grok archived there, '
        'and Antigravity\'s conversation titled "Tidy the notes" run in it at 9:00,',
        () {
          late FoundAgents found;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            final notes = await gitRepository(name: 'notes');
            await homes.grokSession(
              counting,
              cwd: notes,
              title: 'Count the files',
              at: DateTime.utc(2026, 12, 8, 10),
            );
            await homes.grokSession(
              archived,
              cwd: notes,
              title: 'Old work',
              archived: true,
              at: DateTime.utc(2026, 12, 8, 11),
            );
            await homes.antigravityConversation(
              tidying,
              cwd: notes,
              firstMessage: 'Tidy the notes folder.',
              at: DateTime.utc(2026, 12, 8, 9),
            );
            await homes.antigravityTitle(tidying, 'Tidy the notes');
            final (:world, :outside) = await worldOn(homes);
            found = FoundAgents(agents: world.agents, outside: outside);
          });

          group('when Bring in lists them,', () {
            late List<FoundRepository> listed;

            setUpAll(() async {
              listed = await found.list();
            });

            test(
              'then notes holds Grok\'s session and Antigravity\'s conversation, by their titles, the latest first, and not the archived one.',
              () {
                expect(
                  [
                    for (final repository in listed)
                      for (final agent in repository.agents)
                        (
                          repository.name,
                          agent.kind,
                          agent.session,
                          agent.title,
                        ),
                  ],
                  [
                    ('notes', AgentKind.grok, counting, 'Count the files'),
                    ('notes', AgentKind.antigravity, tidying, 'Tidy the notes'),
                  ],
                );
              },
            );

            test('then neither is open.', () {
              expect(
                [
                  for (final agent in listed.single.agents)
                    (agent.session, agent.state),
                ],
                [
                  (counting, SessionState.notRunning),
                  (tidying, SessionState.notRunning),
                ],
              );
            });
          });
        },
      );

      test(
        'Given the repository notes, Grok\'s session run in it whose lease another Grok holds open, '
        'and Antigravity\'s conversation run in it whose presence lock another agy holds open, '
        'when Bring in lists them, '
        'then each is open.',
        () async {
          final proc = await FakeProc.create();
          final homes = await OutsideHomes.create();
          final notes = await gitRepository(name: 'notes');
          await homes.grokSession(
            counting,
            cwd: notes,
            title: 'Count the files',
          );
          await homes.antigravityConversation(tidying, cwd: notes);
          final lease =
              '${homes.grok}/agent-host/session-leases/$counting.lock';
          final presence = '${homes.antigravity}/presence/$tidying.lock';
          await File(lease).create(recursive: true);
          await File(presence).create(recursive: true);
          await proc.process(
            7001,
            command: ['grok', '--resume', counting],
            holding: [lease],
          );
          await proc.process(7002, command: ['agy'], holding: [presence]);
          final (:world, :outside) = await worldOn(homes, system: proc.reader);
          final found = FoundAgents(agents: world.agents, outside: outside);

          final listed = await found.list();

          expect(
            {
              for (final agent in listed.single.agents)
                agent.session: agent.state,
            },
            {counting: SessionState.open, tidying: SessionState.open},
          );
        },
      );

      group(
        'Given Grok\'s session run in notes, open in another Grok, which holds its lease,',
        () {
          late ChatWorld world;
          late OutsideProcess grok;
          late String notes;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            notes = await gitRepository(name: 'notes');
            await homes.grokSession(
              counting,
              cwd: notes,
              title: 'Count the files',
            );
            grok = await OutsideProcess.start(
              holding: '${homes.grok}/agent-host/session-leases/$counting.lock',
            );
            (:world, outside: _) = await worldOn(homes);
          });

          group('when you bring it in,', () {
            late int chatId;

            setUpAll(() async {
              chatId = (await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.grok,
                  cwd: notes,
                  session: counting,
                ),
              )).chatId;
              await until(
                () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
              );
            });

            test(
              'then its chat waits for you to close it there, no agent run for it yet.',
              () {
                expect(
                  (
                    world.list.rowOf(chatId)?.comingIn,
                    world.runsOf(chatId).length,
                  ),
                  (ComingIn.onceClosed, 0),
                );
              },
            );

            test('then the Grok holding it still runs.', () {
              expect(grok.exitCode, isNull);
            });
          });
        },
      );

      test(
        'Given the repository notes, and Grok\'s session run in it that Grok hasn\'t titled, its store holding its first turn as Grok\'s kit recorded it, '
        'when Bring in lists them, '
        'then notes holds it named after its first message, with no closing full stop (L605), read from its store.',
        () async {
          const recorded = '8cd064c0-d6b0-4345-8351-548bfd753347';
          final homes = await OutsideHomes.create();
          await Link(
            '${homes.grok}/runtime/test/node/bin/node',
          ).create(grokNode(), recursive: true);
          final notes = await gitRepository(name: 'notes');
          await homes.grokSession(recorded, cwd: notes);
          await File(
            '${grokSessionFolder(homes.grok, recorded)}/session.sqlite',
          ).writeAsBytes(
            Kit.named('grok').bytes('history/turn/$recorded/session.sqlite'),
          );
          final (:world, :outside) = await worldOn(homes);

          final listed = await FoundAgents(
            agents: world.agents,
            outside: outside,
          ).list();

          expect(
            [
              for (final repository in listed)
                for (final agent in repository.agents)
                  (repository.name, agent.session, agent.title),
            ],
            [
              (
                'notes',
                recorded,
                'Run `ls` with your shell tool, then reply with how many '
                    'entries it lists',
              ),
            ],
          );
        },
      );

      group(
        'Given Grok\'s session titled "Count the files" run in notes, open in another Grok, which holds its lease, brought in and waiting for you to close it there,',
        () {
          late ChatWorld world;
          late OutsideProcess grok;
          late int chatId;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            final notes = await gitRepository(name: 'notes');
            await homes.grokSession(
              reopened,
              cwd: notes,
              title: 'Count the files',
            );
            grok = await OutsideProcess.start(
              holding: '${homes.grok}/agent-host/session-leases/$reopened.lock',
            );
            (:world, outside: _) = await worldOn(homes);
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.grok,
                cwd: notes,
                session: reopened,
              ),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
            );
          });

          test(
            'when you close it there, and the Grok it resumes holds the session\'s lease, '
            'then its chat\'s agent comes in, its row coming no longer.',
            () async {
              Process.killPid(grok.pid);
              await until(() => inNow(world, chatId), what: 'its agent in');
              await until(() => world.list.rowOf(chatId)?.comingIn == null);

              expect(world.list.rowOf(chatId)!.comingIn, isNull);
            },
          );
        },
      );

      group(
        'Given Grok\'s session titled "Count the files" run in notes, open in another Grok, which holds its lease, brought in and waiting for you to close it there, '
        'and the server\'s mirrors labelling each Grok terminal with the session its command line names, as `run` has them, and a second\'s wait for its agent to load it,',
        () {
          late ChatWorld world;
          late OutsideProcess grok;
          late int chatId;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            final notes = await gitRepository(name: 'notes');
            await homes.grokSession(
              signedOut,
              cwd: notes,
              title: 'Count the files',
            );
            grok = await OutsideProcess.start(
              holding:
                  '${homes.grok}/agent-host/session-leases/$signedOut.lock',
            );
            (:world, outside: _) = await worldOn(
              homes,
              loadWait: const Duration(seconds: 1),
            );
            final mirrors = TranscriptMirrors(
              gateway: world.agents.gateway,
              folder: await homes.folder('mirrors'),
              homes: {AgentKind.grok: homes.grok},
            )..start();
            addTearDown(mirrors.close);
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.grok,
                cwd: notes,
                session: signedOut,
              ),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
            );
          });

          group(
            'when you close it there, and the Grok it resumes stops at its sign-in, taking no lease,',
            () {
              late String ran;
              late bool cameIn;

              setUpAll(() async {
                String? started;
                world.terminals
                  ..nextLoads = false
                  ..onRun = (terminal) => started = terminal;
                Process.killPid(grok.pid);
                bool removed() => world.core.calls.any(
                  (call) =>
                      call.$1 == 'terminal.rm' &&
                      call.$2['terminal'] == started,
                );
                await until(
                  () => started != null && (inNow(world, chatId) || removed()),
                  what: 'its agent in, or its terminal removed',
                );
                ran = started!;
                cameIn = inNow(world, chatId);
              });

              test('then its chat\'s agent never comes in.', () {
                expect(cameIn, isFalse);
              });

              test('then the terminal it started is stopped and removed.', () {
                expect(
                  [
                    for (final call in world.core.calls)
                      if (call.$1 == 'terminal.kill' ||
                          call.$1 == 'terminal.rm')
                        (call.$1, call.$2['terminal']),
                  ],
                  [('terminal.kill', ran), ('terminal.rm', ran)],
                );
              });
            },
          );
        },
      );

      group(
        'Given Antigravity\'s conversation run in notes, open in another agy, which holds its presence lock,',
        () {
          late ChatWorld world;
          late OutsideProcess agy;
          late String notes;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            notes = await gitRepository(name: 'notes');
            await homes.antigravityConversation(tidying, cwd: notes);
            agy = await OutsideProcess.start(
              holding: '${homes.antigravity}/presence/$tidying.lock',
            );
            (:world, outside: _) = await worldOn(homes);
          });

          group('when you bring it in,', () {
            late int chatId;

            setUpAll(() async {
              chatId = (await world.agents.beginBringIn(
                LaunchRequest(
                  kind: AgentKind.antigravity,
                  cwd: notes,
                  session: tidying,
                ),
              )).chatId;
              await until(
                () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
              );
            });

            test(
              'then its chat waits for you to close it there, no agent run for it yet.',
              () {
                expect(
                  (
                    world.list.rowOf(chatId)?.comingIn,
                    world.runsOf(chatId).length,
                  ),
                  (ComingIn.onceClosed, 0),
                );
              },
            );

            test('then the agy holding it still runs.', () {
              expect(agy.exitCode, isNull);
            });
          });
        },
      );

      group(
        'Given Antigravity\'s conversation run in notes, open in another agy, which holds its presence lock, brought in and waiting for you to close it there,',
        () {
          late ChatWorld world;
          late OutsideHomes homes;
          late OutsideProcess agy;
          late int chatId;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            final notes = await gitRepository(name: 'notes');
            await homes.antigravityConversation(resumed, cwd: notes);
            agy = await OutsideProcess.start(
              holding: '${homes.antigravity}/presence/$resumed.lock',
            );
            (:world, outside: _) = await worldOn(homes);
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.antigravity,
                cwd: notes,
                session: resumed,
              ),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.comingIn == ComingIn.onceClosed,
            );
          });

          group(
            'when you close it there, and the agy it resumes names the conversation on its status line only later,',
            () {
              late (ComingIn?, bool) before;
              late ComingIn? after;

              setUpAll(() async {
                String? ran;
                world.terminals
                  ..nextLoads = false
                  ..onRun = (terminal) => ran = terminal;
                Process.killPid(agy.pid);
                await until(() => ran != null, what: 'the agy it resumes');
                before = (
                  world.list.rowOf(chatId)?.comingIn,
                  inNow(world, chatId),
                );
                world.terminals.label(ran!, {
                  'ruddr.s.$resumed': jsonEncode({
                    'session_id': resumed,
                    'transcript_path': antigravityTranscriptOf(
                      homes.antigravity,
                      resumed,
                    ),
                    'source': 'resume',
                  }),
                  'ruddr.started': resumed,
                });
                await until(() => inNow(world, chatId), what: 'its agent in');
                await until(() => world.list.rowOf(chatId)?.comingIn == null);
                after = world.list.rowOf(chatId)?.comingIn;
              });

              test(
                'then before its status line names it, its chat is still coming in, out of the fleet.',
                () {
                  expect([before.$1, before.$2], [isNotNull, false]);
                },
              );

              test(
                'then once it names it, its chat\'s agent is in, its row coming no longer.',
                () {
                  expect(after, isNull);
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
