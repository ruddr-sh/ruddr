import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/login_folders.dart';
import 'package:ruddr_server/src/projects/agent_keeps.dart';
import 'package:ruddr_server/src/projects/repositories.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../machine/support/subscriptions.dart';
import '../projects/support/no_projects.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart';
import '../transcripts/support/fixtures.dart' show scratchFolder;
import 'support/fake_terminals.dart';
import 'support/outside_homes.dart';

/// Ruddr's own rules for a Codex member's `ruddr unit` verbs, its sends and
/// the navigator's `ruddr rows` (S107, L161, S372), `rules/ruddr.rules` in
/// Codex's home beside the owner's: there as each Codex starts, which reads
/// them only then, written by its launch and by nothing else (S952).
void main() {
  withServerpod('A Codex\'s rules', (sessionBuilder, _) {
    setUp(() => noProjects(sessionBuilder));

    /// What Ruddr's rules held as hc ran each terminal, in order; null for
    /// none there.
    late List<String?> atRuns;

    /// Keeps [atRuns] from now on: what [codexHome] has as [core] is asked to
    /// run each terminal (mechanics only).
    void readsAtRuns(FakeHcCore core, String codexHome) {
      atRuns = [];
      final answer = core.onCall;
      core.onCall = (method, params) {
        if (method == 'terminal.run') atRuns.add(_rulesIn(codexHome));
        return answer(method, params);
      };
    }

    group('Given a computer where no Codex ran yet,', () {
      late String codexHome;
      late ChatWorld world;

      setUp(() async {
        final home = (await scratchFolder()).path;
        codexHome = '$home/.codex';
        world = await ChatWorld.start(
          sessionBuilder,
          home: home,
          homes: {AgentKind.codex: codexHome},
          roles: await teamRoles(),
          keeps: AgentKeeps.of(
            const {},
            home,
            repositories: Repositories(environment: scratchGit),
          ),
        );
        readsAtRuns(world.core, codexHome);
      });

      test(
        'when a Claude chat starts, '
        'then nothing is made for Codex.',
        () async {
          await world.launch(kind: AgentKind.claude);

          expect(Directory(codexHome).existsSync(), isFalse);
        },
      );

      test(
        'when a Codex chat starts, '
        'then the members\' rules are there as it runs: next, show, done, ask, findings, pass and try, agent send to any target, and rows add, mark and ls.',
        () async {
          await world.launch(kind: AgentKind.codex);

          expect(
            atRuns.single,
            'prefix_rule(pattern=["ruddr", "unit", '
            '["next", "show", "done", "ask", "findings", "pass", "try"]], '
            'decision="allow")\n'
            'prefix_rule(pattern=["ruddr", "agent", "send"], '
            'decision="allow")\n'
            'prefix_rule(pattern=["ruddr", "rows", ["add", "mark", "ls"]], '
            'decision="allow")\n',
          );
        },
      );

      test(
        'when two Codex chats start at once, '
        'then the rules are there, whole, as each runs.',
        () async {
          await Future.wait([
            world.launch(kind: AgentKind.codex),
            world.launch(kind: AgentKind.codex),
          ]);

          expect(atRuns, [_rules, _rules]);
        },
      );

      test(
        'when a coordinator on Claude starts its Codex reviewer, '
        'then the rules are there as the reviewer runs.',
        () async {
          final coordinator = await coordinatorIn(world);

          await startIn(world, coordinator, 'reviewer');

          expect(atRuns, [null, _rules]);
        },
      );
    });

    group(
      'Given a Codex home with the owner\'s team.rules, and a ruddr.rules from launch 25, `ruddr agent compact`\'s among its rules,',
      () {
        const team =
            'prefix_rule(pattern=["python3", "team.py", "mail"], '
            'decision="allow")\n';
        late String codexHome;
        late ChatWorld world;

        setUp(() async {
          codexHome = '${(await scratchFolder()).path}/.codex';
          await Directory('$codexHome/rules').create(recursive: true);
          await File('$codexHome/rules/team.rules').writeAsString(team);
          await File('$codexHome/rules/ruddr.rules').writeAsString(
            '${_rules}prefix_rule(pattern=["ruddr", "agent", "compact"], '
            'decision="allow")\n',
          );
          world = await ChatWorld.start(
            sessionBuilder,
            homes: {AgentKind.codex: codexHome},
          );
          readsAtRuns(world.core, codexHome);
        });

        test(
          'when a Codex chat starts, '
          'then ruddr.rules is today\'s as it runs, and team.rules as it was.',
          () async {
            await world.launch(kind: AgentKind.codex);

            expect(
              [
                atRuns.single,
                File('$codexHome/rules/team.rules').readAsStringSync(),
              ],
              [_rules, team],
            );
          },
        );
      },
    );

    group(
      'Given Codex signed in on Main, whose home has no rules yet, and on a second login, which new chats start on,',
      () {
        late String second;
        late ChatWorld world;

        setUp(() async {
          final main = '${(await scratchFolder()).path}/.codex';
          await Directory(main).create();
          final logins = LoginFolders((await scratchFolder()).path);
          second = await logins.make(AgentKind.codex);
          final login = await File('$second/auth.json').writeAsString('{}');
          final subscriptions = await keptSubscriptions(
            sessionBuilder,
            logins: logins,
          );
          final added = await subscriptions.addLogin(
            AgentKind.codex,
            'Second',
            login.path,
          );
          world = await ChatWorld.start(
            sessionBuilder,
            homes: {AgentKind.codex: main},
            subscriptions: subscriptions,
          );
          world.agents.startsOn = (kind, {model}) async => added.id;
          readsAtRuns(world.core, second);
        });

        test(
          'when a Codex chat starts for the first time, '
          'then the second login\'s own home has the rules, Main\'s, as it runs.',
          () async {
            await world.launch(kind: AgentKind.codex);

            expect(atRuns, [_rules]);
          },
        );
      },
    );

    group('Given a paused Codex chat, and its rules gone since,', () {
      late ChatWorld world;
      late AgentView chat;

      setUp(() async {
        final codexHome = '${(await scratchFolder()).path}/.codex';
        world = await ChatWorld.start(
          sessionBuilder,
          homes: {AgentKind.codex: codexHome},
        );
        chat = await world.launch(kind: AgentKind.codex);
        await world.pause(
          chat.chatId,
          session: '0b0e5d9c-aaaa-4a1a-8a1a-000000009521',
        );
        await Directory(codexHome).delete(recursive: true);
        readsAtRuns(world.core, codexHome);
      });

      test('when you resume it, '
          'then the rules are there as it runs.', () async {
        await world.agents.resume(chat.chatId);

        expect(atRuns, [_rules]);
      });

      test('when you start it fresh, '
          'then the rules are there as it runs.', () async {
        await world.agents.startFresh(chat.chatId);

        expect(atRuns, [_rules]);
      });
    });

    group(
      'Given a Codex chat whose launch hc never answered, and no rules in Codex\'s home,',
      () {
        const thread = '0b0e5d9c-aaaa-4a1a-8a1a-000000009522';
        late AgentService agents;
        late String folder;

        setUp(() async {
          final homes = await OutsideHomes.create();
          folder = await homes.folder('codex-rules-replay');
          await homes.codexRollout(thread, cwd: folder);
          await Chat.db.insertRow(
            sessionBuilder.build(),
            withState(
              Chat(
                agentKind: AgentKind.codex,
                cwd: folder,
                createdAt: DateTime.utc(2026, 12, 29),
                avatarSeed: 'unanswered chat',
                sessionId: thread,
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 12, 29, 0, 1),
              ),
            ),
          );
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) => action(sessionBuilder.build()),
            outside: OutsideSessions(homes: {AgentKind.codex: homes.codex}),
            homes: {AgentKind.codex: homes.codex},
          );
          addTearDown(agents.close);
          await agents.start();
          await until(
            () => agents.gateway.connected,
            what: 'the agents to reach hc',
          );
          readsAtRuns(core, homes.codex);
        });

        test(
          'when its session is brought in again, '
          'then the rules are there as it runs.',
          () async {
            await agents.bringIn(
              LaunchRequest(
                kind: AgentKind.codex,
                cwd: folder,
                session: thread,
              ),
            );

            expect(atRuns, [_rules]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// What `rules/ruddr.rules` holds in [codexHome]; null for none there.
String? _rulesIn(String codexHome) {
  final file = File('$codexHome/rules/ruddr.rules');
  return file.existsSync() ? file.readAsStringSync() : null;
}

/// The rules a launch writes.
const _rules =
    'prefix_rule(pattern=["ruddr", "unit", '
    '["next", "show", "done", "ask", "findings", "pass", "try"]], '
    'decision="allow")\n'
    'prefix_rule(pattern=["ruddr", "agent", "send"], '
    'decision="allow")\n'
    'prefix_rule(pattern=["ruddr", "rows", ["add", "mark", "ls"]], '
    'decision="allow")\n';
