import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show
        claudeBackgroundCall,
        claudePrompt,
        claudeReply,
        claudeTaskNotice,
        claudeTaskStarted,
        claudeTurnEnd;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// Right after you answer an Allow?, its chat's row says its turn still
/// waits on you, as its machine knows it, until its agent is at work again:
/// never at rest, where the command you allowed would read as one it left
/// running (L603; shell.md, *A command it left running*).
void main() {
  withServerpod("An answered Allow?'s row", (sessionBuilder, _) {
    late ApprovalWorld world;
    late AgentView agent;
    late File transcript;
    late DateTime at;

    setUp(() async {
      world = await ApprovalWorld.start(sessionBuilder);
      world.hookTakesReplies();
      agent = await world.launch();
      transcript = await world.transcriptOf(agent);
      at = DateTime.now().toUtc();
    });

    ChatListRow row() => world.list.rowOf(agent.chatId)!;

    /// Its agent asks for [what] as call [call], at hc turn [turn]. Returns
    /// its Allow?'s id, once its row shows it.
    Future<String> asks(
      String call,
      String what, {
      required int turn,
    }) async {
      await world.write(transcript, [
        claudeBashCall('ask-$call', call, what, DateTime.now()),
      ]);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.runningCommand == what,
      );
      world.block(agent.id, turn: turn, what: what);
      final id = await world.ask(agent.id, what: what);
      await rowRead(
        world.list,
        agent.chatId,
        (row) => row.pendingApprovals.isNotEmpty && row.atWork == false,
      );
      return id;
    }

    /// Waits for its row to show no Allow?, its hook having taken your
    /// answer.
    Future<void> answered() => rowRead(
      world.list,
      agent.chatId,
      (row) => row.pendingApprovals.isEmpty,
    );

    group(
      'Given a Claude chat whose turn, on your message "Tag it now.", asks to run git tag v1.1,',
      () {
        late String id;

        setUp(() async {
          await world.write(transcript, [
            claudePrompt('prompt', 'Tag it now.', at),
          ]);
          world.terminals.status(agent.id, 'working');
          await rowRead(world.list, agent.chatId, (row) => row.atWork == true);
          id = await asks('tag', 'git tag v1.1', turn: 1);
        });

        test(
          'when you allow it and hc still says it asks, '
          'then its row, with no Allow?, still waits on you as the command runs.',
          () async {
            await world.approvals.answer(id, allow: true);
            await answered();

            expect(
              [row().runningCommand, row().atWork, row().waitsOnYou],
              ['git tag v1.1', false, true],
            );
          },
        );

        test('when you deny it and hc still says it asks, '
            'then its row, with no Allow?, still waits on you.', () async {
          await world.approvals.answer(id, allow: false);
          await answered();

          expect([row().atWork, row().waitsOnYou], [false, true]);
        });

        test(
          'when you allow it and hc says it works again, '
          'then each row told on the way waits on you or is at work, the last at work.',
          () async {
            final told = <(bool?, bool?)>[];
            final rows = world.list.changes.listen((event) {
              if (event.row case final row? when row.chatId == agent.chatId) {
                told.add((row.waitsOnYou, row.atWork));
              }
            });
            addTearDown(rows.cancel);
            await world.approvals.answer(id, allow: true);
            await answered();
            world.terminals.status(agent.id, 'working');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.atWork == true,
            );

            expect(told.toSet(), {(true, false), (false, true)});
            expect(told.last, (false, true));
          },
        );

        test(
          'when you allow it, it works again, and it asks to run git tag v1.2 beside it, which you allow too, '
          'then its row still waits on you as hc still says it asks.',
          () async {
            await world.approvals.answer(id, allow: true);
            await answered();
            world.terminals.status(agent.id, 'working');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.atWork == true,
            );
            final second = await asks('second', 'git tag v1.2', turn: 2);
            await world.approvals.answer(second, allow: true);
            await answered();

            expect(
              [row().runningCommand, row().atWork, row().waitsOnYou],
              ['git tag v1.2', false, true],
            );
          },
        );
      },
    );

    test(
      'Given a Claude chat whose turn, begun by its background job\'s notice, asks to run git tag v1.1, '
      'when you allow it and hc still says it asks, '
      'then its row, with no Allow?, still waits on you as the command runs.',
      () async {
        await world.write(transcript, [
          claudeTaskNotice('tests', 'The tests pass', at),
        ]);
        world.terminals.status(agent.id, 'working');
        await rowRead(world.list, agent.chatId, (row) => row.atWork == true);
        final id = await asks('tag', 'git tag v1.1', turn: 1);

        await world.approvals.answer(id, allow: true);
        await answered();

        expect(
          [row().runningCommand, row().atWork, row().waitsOnYou],
          ['git tag v1.1', false, true],
        );
      },
    );

    test(
      'Given a Claude chat that runs dart test in the background in its turn, '
      'when its turn ends with the command left running, '
      'then its row, neither at work nor waiting on you, names the command.',
      () async {
        await world.write(transcript, [
          claudePrompt('prompt', 'Run the tests.', at),
          claudeBackgroundCall('tests', 'dart test', at),
          claudeTaskStarted('tests', at),
        ]);
        world.terminals.status(agent.id, 'working');
        await rowRead(world.list, agent.chatId, (row) => row.atWork == true);

        final end = DateTime.now().toUtc();
        await world.write(transcript, [
          claudeReply('reply', 'They run.', end, tokens: 3000),
          claudeTurnEnd('end', end),
        ]);
        world.terminals.status(agent.id, 'idle');
        await rowRead(
          world.list,
          agent.chatId,
          (row) => row.atWork == false && row.status?.state == AgentState.idle,
        );

        expect(
          [row().runningCommand, row().atWork, row().waitsOnYou],
          ['dart test', false, false],
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
