import 'dart:async';
import 'dart:convert';
import 'dart:math';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/outside_sessions.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/team/tokens.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../agents/support/outside_homes.dart';
import '../chats/support/chat_world.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import 'support/team_support.dart';

/// A launch's token is made with its chat's secret, which the row keeps
/// from its insert, or its first load (SPEC §20): it holds for that chat
/// whichever of its launches hc runs, and nothing else passes for it.
void main() {
  withServerpod('The tokens\' secrets', (builder, _) {
    group('Given a coordinator and its token,', () {
      late ChatWorld world;
      late Teammate coordinator;

      setUpAll(() async {
        world = await teamWorld(builder);
        coordinator = await coordinatorIn(world);
      });

      test(
        'when a call carries that token with one character of its MAC changed, '
        'then it is refused as unauthorized.',
        () async {
          final token = coordinator.token;
          final at = token.length - 8;
          final changed =
              token.substring(0, at) +
              (token[at] == 'A' ? 'B' : 'A') +
              token.substring(at + 1);

          final failure = await failureOf(() => world.team.list(changed));

          expect(failure, agentError(AgentErrorKind.unauthorized, _refused));
        },
      );

      test(
        'when a call carries a token made with another secret for its handle, '
        'then it is refused as unauthorized.',
        () async {
          final secret = world.agents.chat(coordinator.chatId)!.tokenSecret!;
          final forged = newToken(_Fixed(), newTokenSecret(_Fixed()));
          final token = base64Url
              .encode([
                ...base64Url.decode(base64Url.normalize(tokenHandleOf(secret))),
                ...base64Url.decode(base64Url.normalize(forged)).sublist(8),
              ])
              .replaceAll('=', '');

          final failure = await failureOf(() => world.team.list(token));

          expect(failure, agentError(AgentErrorKind.unauthorized, _refused));
        },
      );
    });

    group('Given a chat row from before the tokens\' secrets, with none,', () {
      late int chatId;
      late AgentService agents;

      setUpAll(() async {
        chatId = (await Chat.db.insertRow(
          builder.build(),
          withState(
            Chat(
              agentKind: AgentKind.claude,
              cwd: '/scratch/app',
              createdAt: DateTime.utc(2026, 11, 8),
              avatarSeed: 'old chat',
            ),
            AgentColumns(
              endedAt: DateTime.utc(2026, 11, 8, 0, 1),
            ),
          ),
        )).id!;
        final core = await FakeHcCore.start();
        addTearDown(core.stop);
        agents = AgentService(
          gateway: HcGateway(
            socketPath: core.socketPath,
            filter: ServerHc.filter,
            requiredFeatures: ServerHc.requiredFeatures,
          ),
          hooksDirectory: '/srv/ruddr/hooks',
          withSession: <T>(action) => action(builder.build()),
        );
        addTearDown(agents.close);
      });

      group('when a server loads it,', () {
        late Chat? row;

        setUpAll(() async {
          await agents.start();
          row = await Chat.db.findById(builder.build(), chatId);
        });

        test('then the row has a secret on disk.', () {
          expect(row?.tokenSecret, matches(RegExp(r'^[A-Za-z0-9_-]{43}$')));
        });
      });
    });

    group(
      'Given a stuck Claude chat from before the tokens\' secrets, its replay run, its revival not written yet,',
      () {
        const session = '21210000-0000-4000-8000-000000000001';
        late FakeHcCore core;
        late int chatId;
        late String token;
        late Completer<void> release;
        late Future<Object?> replay;

        setUpAll(() async {
          final homes = await OutsideHomes.create();
          final folder = await homes.folder('no-secret');
          await homes.claudeSession(session, cwd: folder);
          chatId = (await Chat.db.insertRow(
            builder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.utc(2026, 11, 8),
                avatarSeed: 'old stuck chat',
                sessionId: session,
              ),
              AgentColumns(
                launchUnanswered: true,
                endedAt: DateTime.utc(2026, 11, 8, 0, 1),
              ),
            ),
          )).id!;
          core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core, outside: homes.sessions);
          Completer<void>? holdNext;
          var held = false;
          release = Completer<void>();
          addTearDown(() {
            if (!release.isCompleted) release.complete();
          });
          final normal = core.onCall;
          core.onCall = (method, params) {
            final answer = normal(method, params);
            if (method == 'terminal.run') {
              token = (params['env'] as Map)['RUDDR_TOKEN'] as String;
              holdNext = release;
            }
            return answer;
          };
          final agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) async {
              if (holdNext case final hold?) {
                holdNext = null;
                held = true;
                await hold.future;
              }
              return action(builder.build());
            },
            outside: OutsideSessions(
              homes: {
                AgentKind.claude: homes.claude,
                AgentKind.codex: homes.codex,
              },
            ),
          );
          addTearDown(agents.close);
          await agents.start();
          await until(() => agents.gateway.connected);
          replay = failureOf(
            () => agents.bringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            ),
          );
          await until(() => held);
        });

        group(
          'when another server loads the rows and adopts that agent,',
          () {
            late Object answer;

            setUpAll(() async {
              final restarted = AgentService(
                gateway: HcGateway(
                  socketPath: core.socketPath,
                  filter: ServerHc.filter,
                  requiredFeatures: ServerHc.requiredFeatures,
                ),
                hooksDirectory: '/srv/ruddr/hooks',
                withSession: <T>(action) => action(builder.build()),
              );
              addTearDown(restarted.close);
              await restarted.start();
              await until(() => restarted.agentOf(chatId)?.live ?? false);
              try {
                answer = await TeamService(agents: restarted).list(token);
              } on Object catch (error) {
                answer = error;
              }
              await restarted.close();
              release.complete();
              await replay;
            });

            test(
              'then the agent can call with the token it was launched with.',
              () {
                expect(answer, isA<List<TeamMemberView>>());
              },
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

const _refused =
    'this call carries no token of a live chat: only an agent the app '
    'started can call';

/// Bytes that are always 7: a secret and a nonce no launch drew.
final class _Fixed implements Random {
  @override
  int nextInt(int max) => 7;

  @override
  bool nextBool() => false;

  @override
  double nextDouble() => 0;
}
