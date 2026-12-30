import 'package:ruddr_server/src/decisions/decision_service.dart'
    show DecisionService;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/call_world.dart';

/// Which calls are over (A650), as a phone asks of the notifications it
/// still shows, on the calls' stream (A643): those that wait for you no more,
/// by the rule that tells a pushed call gone (S112), and no other.
void main() {
  withServerpod('Which calls are over', (sessionBuilder, _) {
    group(
      'Given a coordinator\'s waiting decision "Where does the window go?" that called,',
      () {
        late CallWorld world;
        late Teammate caller;
        late int call;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          caller = await world.decisions.coordinatorOf('app');
          await world.statusOf(caller.agent, 'working');
          await world.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          await world.endTurnOf(caller.agent);
          call = (await world.made())
              .singleWhere((made) => made.type == CallType.decision)
              .id!;
        });

        test(
          'when a phone asks of its call, '
          'then none is over.',
          () async {
            final over = await phoneAsks(world, [call]);

            expect(over, isEmpty);
          },
        );

        test(
          'when its agent settles it on A, and a phone asks of its call, '
          'then that call is over.',
          () async {
            await world.decisions.decisions.settle(caller.token, 'shell/p1', [
              'A',
            ]);
            await world.made();

            final over = await phoneAsks(world, [call]);

            expect(over, [call]);
          },
        );

        test(
          'when an agent\'s Allow? for "git push" calls and is answered, the server starts again, its decisions not read yet, and a phone asks of both calls, '
          'then the Allow?\'s alone is over: nothing tells of the decision yet.',
          () async {
            final agent = await world.launch();
            await world.ask(agent, 'git push');
            final ask = (await world.made()).last.id!;
            world.hookTakes(agent, 'allow');
            await world.statusOf(agent, 'working');
            await world.made();
            final unread = DecisionService(
              directory: world.decisions.directory,
              withSession: world.chats.withSession,
              team: world.chats.team,
            );
            await world.restart(decisions: unread);

            final phone = watchAs(
              world,
              phoneAt(front: true, asks: [call, ask]),
            );
            await until(
              () => phone.gones.isNotEmpty,
              what: 'the phone hearing of a call that is over',
            );

            expect(phone.gones, [ask]);
          },
        );

        test(
          'when a phone asks of a number that no call has, '
          'then none is over.',
          () async {
            final over = await phoneAsks(world, [call + 1000]);

            expect(over, isEmpty);
          },
        );
      },
    );

    group(
      'Given a chat whose turns of your prompts "Fix the parser" and "Fix the lexer" each called, the first seen before the second ended,',
      () {
        late CallWorld world;
        late int first;
        late int second;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder);
          final agent = await world.launch();
          final transcript = await world.transcriptOf(agent);
          Future<int> turnOf(String prompt, {required DateTime at}) async {
            final end = at.add(const Duration(seconds: 2));
            await world.write(agent, transcript, [
              claudePrompt('u-$prompt', prompt, at),
              claudeReply(
                'r-$prompt',
                'Done.',
                at.add(const Duration(seconds: 1)),
                tokens: 3000,
              ),
              claudeTurnEnd('e-$prompt', end),
            ], end: end);
            return (await world.made()).last.id!;
          }

          final at = DateTime.now().toUtc();
          first = await turnOf('Fix the parser', at: at);
          await world.chats.agents.seen(agent.chatId);
          await until(
            () => world.chats.list.rowOf(agent.chatId)?.seenAt != null,
            what: 'its row saying when you saw it',
          );
          second = await turnOf(
            'Fix the lexer',
            at: at.add(const Duration(minutes: 1)),
          );
        });

        test(
          'when a phone asks of both, '
          'then the first alone is over.',
          () async {
            final over = await phoneAsks(world, [first, second]);

            expect(over, [first]);
          },
        );
      },
    );

    group(
      'Given a settled decision, "Where does the window go?", and a chat whose agent hit the error "API Error: 500", each of which called, '
      'and a server that starts again before hc tells it how its agents are,',
      () {
        late CallWorld world;
        late int settled;
        late int stop;

        setUp(() async {
          final before = await CallWorld.start(sessionBuilder);
          final caller = await before.decisions.coordinatorOf('app');
          await before.statusOf(caller.agent, 'working');
          await before.decisions.decisions.open(
            caller.token,
            topic: 'shell',
            kind: DecisionKind.one,
            waits: true,
            markdown:
                '# Where does the window go?\n## A. Beside the chat\n## B. Below it',
          );
          await before.endTurnOf(caller.agent);
          settled = (await before.made())
              .singleWhere((made) => made.type == CallType.decision)
              .id!;
          await before.decisions.decisions.settle(caller.token, 'shell/p1', [
            'A',
          ]);
          final agent = await before.launch();
          await before.statusOf(agent, 'error', msg: 'API Error: 500');
          stop = (await before.made())
              .singleWhere((made) => made.type == CallType.stopped)
              .id!;
          final terminal = before.chats.terminals.records[agent.id]!;
          await before.stop();
          await before.chats.close();
          final hc = await FakeHcCore.start();
          addTearDown(hc.stop);
          hc
            ..terminals = [Map.of(terminal)]
            ..holdSubscribeReply = true;
          world = await CallWorld.start(
            sessionBuilder,
            core: hc,
            waitsForHc: false,
          );
        });

        test(
          'when a phone asks of both calls, '
          'then the decision\'s alone is over: nothing tells of the stop yet.',
          () async {
            final phone = watchAs(
              world,
              phoneAt(front: true, asks: [stop, settled]),
            );
            await until(
              () => phone.gones.isNotEmpty,
              what: 'the phone hearing of a call that is over',
            );

            expect(phone.gones, [settled]);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
