import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/calls/call_service.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/team/member_asks.dart';
import 'package:ruddr_server/src/team/team_service.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../calls/support/call_world.dart';
import '../chats/support/chat_world.dart' show scratchGit;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';

void main() {
  withServerpod('Member ask delivery boundaries', (builder, _) {
    group(
      'Given a working coordinator with an open decision and its member,',
      () {
        late CallWorld world;
        late Teammate coordinator;
        late Teammate member;
        late int decisionId;

        setUpAll(() async {
          world = await CallWorld.start(
            builder,
            roles: await teamRoles(),
            typesNotes: true,
          );
          coordinator = await coordinatorIn(world.chats);
          member = await startIn(
            world.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
          await readyIn(world.chats, member);
          await world.statusOf(coordinator.agent, 'working');
          await world.statusOf(member.agent, 'working');
          await world.decisions.decisions.open(
            coordinator.token,
            topic: 'layout',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where?\n## A. Here\n## B. There',
          );
          decisionId = (await world.decisions.rowsOf(coordinator)).single.id!;
        });

        group('when the member asks mid-turn and its coordinator later goes idle,', () {
          late List<String> beforeIdle;
          late List<String> afterIdle;
          late String id;

          setUpAll(() async {
            id = await world.ask(member.agent, 'git push origin main');
            await world.made();
            await until(
              () => world.decisions.typedInto(coordinator.agent.id).isNotEmpty,
            );
            await until(
              () => world.chats.asks.of(CallType.approval, id)?.toldAt != null,
            );
            beforeIdle = world.decisions.typedInto(coordinator.agent.id);
            await world.statusOf(coordinator.agent, 'idle');
            await world.made();
            // Let readiness and its delivery queue finish before counting.
            await untilDone(
              world.decisions.decisions.get(decisionId).first,
              'a read of its decision',
            );
            await world.chats.agents.gateway.call('terminal.get', {
              'terminal': coordinator.agent.id,
            });
            afterIdle = world.decisions.typedInto(coordinator.agent.id);
          });

          test('then its line goes in mid-turn as a note does.', () {
            expect(beforeIdle, [
              '<ruddr-watch>\nimplementer asks to use Bash: git push origin main (approval $id) · '
                  'ruddr agent deny implementer $id · ruddr agent forward implementer $id\n</ruddr-watch>',
            ]);
          });

          test('then idle does not deliver the line again.', () {
            expect(afterIdle, [
              '<ruddr-watch>\nimplementer asks to use Bash: git push origin main (approval $id) · '
                  'ruddr agent deny implementer $id · ruddr agent forward implementer $id\n</ruddr-watch>',
            ]);
          });
        });
      },
    );

    group(
      'Given a persisted member ask still owed while its coordinator is blocked,',
      () {
        late CallWorld before;
        late Teammate coordinator;
        late String id;
        late int sentBefore;

        setUpAll(() async {
          before = await CallWorld.start(
            builder,
            roles: await teamRoles(),
            typesNotes: true,
          );
          coordinator = await coordinatorIn(before.chats);
          final member = await startIn(
            before.chats,
            coordinator,
            'implementer',
            name: 'implementer',
          );
          await readyIn(before.chats, member);
          await before.statusOf(coordinator.agent, 'blocked', kind: 'question');
          await before.statusOf(member.agent, 'working');
          before.chats.terminals.refuseSend = 'blocked';
          id = await before.ask(member.agent, 'git push origin main');
          await before.made();
          // Serialize behind delivery selection without giving the ask.
          await before.decisions.decisions.open(
            coordinator.token,
            topic: 'restart-barrier',
            kind: DecisionKind.one,
            waits: true,
            markdown: '# Where?\n## A. Here\n## B. There',
          );
          await before.chats.agents.gateway.call('terminal.get', {
            'terminal': coordinator.agent.id,
          });
          await until(
            () => before.chats.agents.unansweredIn(coordinator.agent.id) == 0,
          );
          sentBefore = before.decisions.typedInto(coordinator.agent.id).length;
          await before.calls.close();
          await before.decisions.decisions.close();
          await before.chats.close();
          before.chats.terminals.refuseSend = null;
          before.chats.terminals.status(coordinator.agent.id, 'idle');
        });

        group('when the server starts again and finds that coordinator idle,', () {
          late List<String> delivered;
          late bool stillOwed;

          setUpAll(() async {
            Future<T> withSession<T>(Future<T> Function(Session) action) =>
                action(builder.build());
            final gateway = HcGateway(
              socketPath: before.chats.core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            );
            final agents = AgentService(
              gateway: gateway,
              withSession: withSession,
              hooksDirectory: '/srv/ruddr/hooks',
            );
            final team = TeamService(agents: agents);
            final asks = MemberAsks(withSession: withSession, agents: agents);
            final decisions = DecisionService(
              directory: before.decisions.directory,
              withSession: withSession,
              team: team,
              agents: agents,
              asks: asks,
              environment: scratchGit,
            );
            final transcripts = TranscriptService(
              gateway: gateway,
              withSession: withSession,
              chatOf: agents.chat,
              addressOf: agents.addressOf,
            );
            agents.launchInTranscript = transcripts.launchIn;
            final list = ChatList(
              agents: agents,
              transcripts: transcripts,
              asks: asks,
            );
            final calls = CallService(
              withSession: withSession,
              agents: agents,
              list: list,
              decisions: decisions,
              transcripts: transcripts,
              asks: asks,
            );
            addTearDown(() async {
              await calls.close();
              await list.close();
              await decisions.close();
              await asks.close();
              await transcripts.close();
              await agents.close();
            });
            transcripts.start();
            await asks.start();
            await decisions.start();
            await agents.start();
            list.start();
            await calls.start();
            await calls.settled;
            try {
              await until(
                () =>
                    before.decisions.typedInto(coordinator.agent.id).length >
                    sentBefore,
              );
            } on TimeoutException {
              // Keep the observable missing delivery for the assertion.
            }
            delivered = before.decisions
                .typedInto(coordinator.agent.id)
                .skip(sentBefore)
                .toList();
            stillOwed = asks.owes(coordinator.chatId);
          });

          test(
            'then the persisted line reaches the ready coordinator without another event.',
            () {
              expect(delivered, [
                '<ruddr-watch>\nimplementer asks to use Bash: git push origin main (approval $id) · '
                    'ruddr agent deny implementer $id · ruddr agent forward implementer $id\n</ruddr-watch>',
              ], reason: 'still owed after startup: $stillOwed');
            },
          );
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
