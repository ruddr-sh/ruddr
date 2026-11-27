import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/roles/roles.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// A new chat started in a role (SPEC §19): its agent gets the role's body
/// as its own instructions, your first message goes in alone, the role's
/// model and effort apply on its own agent, and the request's own win.
void main() {
  withServerpod('Launching in a role', (sessionBuilder, _) {
    const body =
        'You coordinate this chat\'s work.\n\n'
        'Members write to you with `ruddr agent send coordinator`.';

    /// A service on a new fake core, connected, whose roles folder holds
    /// the coordinator, on Claude with opus at max, and a broken role;
    /// its agent homes start empty.
    Future<
      ({
        FakeHcCore core,
        FakeTerminals terminals,
        AgentService agents,
        String rolesFolder,
        OutsideHomes homes,
      })
    >
    start() async {
      final roles = await Directory.systemTemp.createTemp('roles.');
      addTearDown(() => roles.delete(recursive: true));
      await File('${roles.path}/coordinator.md').writeAsString(
        '---\nagent: claude\nmodel: opus\neffort: max\n---\n$body\n',
      );
      await File(
        '${roles.path}/broken.md',
      ).writeAsString('You have no frontmatter.\n');
      final homes = await OutsideHomes.create();
      final core = await FakeHcCore.start();
      addTearDown(core.stop);
      final terminals = FakeTerminals(core, outside: homes.sessions);
      final agents = AgentService(
        gateway: HcGateway(
          socketPath: core.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 10),
          maxBackoff: const Duration(milliseconds: 40),
        ),
        hooksDirectory: '/srv/ruddr/hooks',
        withSession: <T>(action) => action(sessionBuilder.build()),
        outside: OutsideSessions(
          homes: {AgentKind.claude: homes.claude, AgentKind.codex: homes.codex},
        ),
        roles: Roles(directory: roles.path),
      );
      await agents.start();
      addTearDown(agents.close);
      await until(() => agents.gateway.connected);
      return (
        core: core,
        terminals: terminals,
        agents: agents,
        rolesFolder: roles.path,
        homes: homes,
      );
    }

    /// A scratch folder for a launch.
    Future<String> folder() async {
      final folder = await Directory.systemTemp.createTemp('work.');
      addTearDown(() => folder.delete(recursive: true));
      return folder.path;
    }

    /// The argv of hc's last `terminal.run`.
    List<String> lastArgv(FakeHcCore core) => [
      for (final part
          in core.calls
                  .lastWhere((call) => call.$1 == 'terminal.run')
                  .$2['argv']
              as List)
        part as String,
    ];

    /// The texts hc was asked to type into [terminal], in order.
    List<String> typed(FakeHcCore core, String terminal) => [
      for (final (method, params) in core.calls)
        if (method == 'terminal.send' && params['terminal'] == terminal)
          params['text'] as String,
    ];

    group('Given the coordinator role, on Claude with opus at max,', () {
      late FakeHcCore core;
      late FakeTerminals terminals;
      late AgentService agents;

      setUpAll(() async {
        (:core, :terminals, :agents, rolesFolder: _, homes: _) = await start();
      });

      group(
        'when a Claude chat starts as coordinator with "Plan the parser" and its agent comes up idle,',
        () {
          late AgentView agent;
          late List<String> argv;
          late List<String> sent;
          late Chat? stored;

          setUpAll(() async {
            agent = await agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await folder(),
                role: 'coordinator',
                task: 'Plan the parser',
              ),
            );
            argv = lastArgv(core);
            await until(() => agents.agents.containsKey(agent.id));
            terminals.status(agent.id, 'idle');
            await until(() => typed(core, agent.id).isNotEmpty);
            sent = typed(core, agent.id);
            stored = await Chat.db.findById(
              sessionBuilder.build(),
              agent.chatId,
            );
          });

          test('then Claude runs with the role\'s model and effort.', () {
            expect(argv.sublist(10, 14), [
              '--model',
              'opus',
              '--effort',
              'max',
            ]);
          });

          test(
            'then Claude gets the role\'s body as its own instructions.',
            () {
              expect(argv.sublist(14), ['--append-system-prompt', body]);
            },
          );

          test('then your first message goes in alone.', () {
            expect(sent, ['Plan the parser']);
          });

          test('then the chat keeps the role and its body as it went in.', () {
            expect((stored?.role, stored?.roleBody), ('coordinator', body));
          });
        },
      );

      group(
        'when a chat starts as coordinator running on Codex and its agent comes up idle,',
        () {
          late List<String> argv;
          late List<String> sent;

          setUpAll(() async {
            final agent = await agents.launch(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: await folder(),
                role: 'coordinator',
                task: 'Plan the parser',
              ),
            );
            argv = lastArgv(core);
            await until(() => agents.agents.containsKey(agent.id));
            terminals.status(agent.id, 'idle');
            await until(() => typed(core, agent.id).isNotEmpty);
            sent = typed(core, agent.id);
          });

          test(
            'then Codex runs with the role\'s body as its developer instructions and with neither the role\'s model nor its effort.',
            () {
              expect(argv, [
                '/bin/bash',
                '-lic',
                r'exec "$0" "$@"',
                'codex',
                '--no-daemon',
                '-c',
                'check_for_update_on_startup=false',
                '-c',
                r'''developer_instructions="You coordinate this chat's work.\n\nMembers write to you with `ruddr agent send coordinator`."''',
              ]);
            },
          );

          test('then your first message goes in alone.', () {
            expect(sent, ['Plan the parser']);
          });
        },
      );

      group(
        'when a Claude chat starts without a first message and its agent comes up idle,',
        () {
          late List<String> argv;
          late List<String> sent;

          setUpAll(() async {
            final agent = await agents.launch(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await folder(),
                role: 'coordinator',
              ),
            );
            argv = lastArgv(core);
            await until(() => agents.agents.containsKey(agent.id));
            terminals.status(agent.id, 'idle');
            await until(
              () => agents.agents[agent.id]?.status?.state == AgentState.idle,
            );
            // A round trip after readiness lets any immediate send reach
            // the fake core before the absence of a first task is observed.
            await agents.gateway.get(agent.id);
            sent = typed(core, agent.id);
          });

          test('then Claude gets its role as instructions.', () {
            expect(argv.sublist(14), ['--append-system-prompt', body]);
          });

          test('then nothing is typed into the agent.', () {
            expect(sent, isEmpty);
          });
        },
      );

      test(
        'when a Claude chat starts as coordinator with haiku at low effort, '
        'then the request\'s model and effort win.',
        () async {
          await agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: await folder(),
              role: 'coordinator',
              model: 'haiku',
              effort: 'low',
              task: 'Plan the parser',
            ),
          );

          expect(lastArgv(core).sublist(10, 14), [
            '--model',
            'haiku',
            '--effort',
            'low',
          ]);
        },
      );
    });

    group('Given a Claude chat started in the coordinator role,', () {
      late AgentService agents;
      late String rolesFolder;
      late AgentView before;

      setUpAll(() async {
        (:agents, :rolesFolder, core: _, terminals: _, homes: _) =
            await start();
        before = await agents.launch(
          LaunchRequest(
            kind: AgentKind.claude,
            cwd: await folder(),
            role: 'coordinator',
            task: 'Plan the parser',
          ),
        );
      });

      group('when its file changes and another chat starts in it,', () {
        late Chat? first;
        late Chat? second;

        setUpAll(() async {
          await File('$rolesFolder/coordinator.md').writeAsString(
            '---\nagent: claude\n---\nYou lead this chat.\n',
          );
          final after = await agents.launch(
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: await folder(),
              role: 'coordinator',
              task: 'Plan the lexer',
            ),
          );
          first = agents.chat(before.chatId);
          second = agents.chat(after.chatId);
        });

        test('then the first chat keeps the body it started with.', () {
          expect(first?.roleBody, body);
        });

        test('then the second takes the role as its file holds it now.', () {
          expect(second?.roleBody, 'You lead this chat.');
        });
      });
    });

    group(
      'Given a server with the coordinator, a broken role and a Codex session outside it,',
      () {
        late FakeHcCore core;
        late AgentService agents;
        late String cwd;
        const thread = '0b0e5d9c-2020-4a1a-8a1a-000000000001';

        setUpAll(() async {
          final started = await start();
          core = started.core;
          agents = started.agents;
          cwd = await started.homes.folder('role-bring-in');
          await started.homes.codexRollout(thread, cwd: cwd);
        });

        /// What launching [request] came to, and whether it left a chat row
        /// or reached hc.
        Future<({Object outcome, bool newChat, bool ran})> refusal(
          LaunchRequest request,
        ) async {
          final chats = agents.chats.length;
          final runs = core.calls.where((c) => c.$1 == 'terminal.run').length;
          Object outcome;
          try {
            outcome = await agents.launch(request);
          } on Object catch (error) {
            outcome = error;
          }
          return (
            outcome: outcome,
            newChat: agents.chats.length != chats,
            ran: core.calls.where((c) => c.$1 == 'terminal.run').length != runs,
          );
        }

        test(
          'when a chat starts in a role with no file, '
          'then it is refused as invalid, with no chat and nothing run.',
          () async {
            final result = await refusal(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await folder(),
                role: 'tester',
                task: 'Test the parser',
              ),
            );

            expect(result.outcome, _invalid('no role tester'));
            expect((result.newChat, result.ran), (false, false));
          },
        );

        test(
          'when a chat starts in the broken role, '
          'then it is refused as invalid, with no chat and nothing run.',
          () async {
            final result = await refusal(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: await folder(),
                role: 'broken',
                task: 'Fix the parser',
              ),
            );

            expect(
              result.outcome,
              _invalid(
                'role broken can\'t be read: no frontmatter: the file starts '
                'with ---',
              ),
            );
            expect((result.newChat, result.ran), (false, false));
          },
        );

        test(
          'when a Codex session is brought in as coordinator, '
          'then it is refused as invalid, with no chat and nothing run.',
          () async {
            final result = await refusal(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: cwd,
                session: thread,
                role: 'coordinator',
              ),
            );

            expect(
              result.outcome,
              _invalid('a session comes in without a role'),
            );
            expect((result.newChat, result.ran), (false, false));
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

Matcher _invalid(String message) => isA<AgentException>()
    .having((e) => e.kind, 'kind', AgentErrorKind.invalid)
    .having((e) => e.message, 'message', message);
