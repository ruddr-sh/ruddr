import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../chats/support/compaction_world.dart'
    show claudeDequeue, claudeEnqueue, claudePrompt, claudeTurnEnd;
import '../chats/support/pause_chats.dart' show noEarlierChats;
import '../chats/support/pause_world.dart';
import '../chats/support/relaunch_fixtures.dart';
import '../hc/support/unsure_answers.dart' show typedBy;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/pull_world.dart' show claudeScreen;

/// Another agent's "Merge it.", as it's typed into the agent it's for.
const mail = '<hc from="t7">Merge it.</hc>';

/// A note of the server's, as it's typed.
const note = '<ruddr-watch>\nKeep the plan.\n</ruddr-watch>';

/// Which message a line of its agent's transcript shows went in (S857;
/// startup.md): the one typed for it, for yours, another agent's and Ruddr's own
/// alike. Its line proves it wherever it's read, as it comes or once the server
/// is back, and proves no other, though both say the same.
void main() {
  withServerpod(
    'The line of a message',
    (builder, _) {
      // The server's clock, which the test moves.
      late DateTime clock;
      late PauseWorld world;
      late AgentView agent;
      late List<String> typed;

      /// Starts a server, on [after]'s hc when given, as a restart does.
      Future<PauseWorld> server({PauseWorld? after}) => PauseWorld.start(
        builder,
        core: after?.core,
        terminals: after?.terminals,
        now: () => clock,
      );

      /// The asks of the messages typed into the agent that nothing shows it has
      /// yet, taken or in its queue, in order.
      List<int> onTheirWay() => [
        for (final ask in world.agents.recordOf(agent.chatId)!.liveAsks)
          if (ask.isTurn && ask.takenAt == null && ask.queuedAt == null) ask.id,
      ];

      /// Types into the agent by [sends], and gives its ask (mechanics only).
      Future<int> typing(Future<void> Function() sends) async {
        final before = onTheirWay();
        await sends();
        return onTheirWay().singleWhere((ask) => !before.contains(ask));
      }

      /// Adds [lines] to the agent's transcript, then its turn's end, two seconds
      /// on (mechanics only).
      Future<void> writes(List<String> lines) async {
        clock = clock.add(const Duration(seconds: 2));
        await appendLines(transcriptOf(world, agent), [
          ...lines,
          claudeTurnEnd('end-${clock.microsecondsSinceEpoch}', clock.toUtc()),
        ]);
      }

      /// Waits until the server read all that [writes] added (mechanics only).
      Future<void> read() async {
        final ended = await world.agents.until(
          agent.chatId,
          (record) =>
              record.liveTerminal?.endedAt?.isAtSameMomentAs(clock) ?? false,
          timeout: hangAfter,
        );
        if (ended == null) fail('the turn\'s end was never read');
      }

      /// Has the server stop, its agent's transcript written on by [lines], and
      /// start again (mechanics only).
      Future<void> restartsOver(List<String> lines) async {
        await world.close();
        await writes(lines);
        world = await server(after: world);
        // Its list tells that turn's end by itself, ahead of the lines before it:
        // those are read back once its record has how far, or none is awaited.
        await until(
          () => switch (world.agents.recordOf(agent.chatId)) {
            final record? =>
              (record.liveTerminal?.readToAt?.isAtSameMomentAs(clock) ??
                      false) ||
                  !record.liveAsks.any((ask) => ask.isTurn),
            null => false,
          },
          what: 'what was typed looked for in the lines before the start',
        );
      }

      /// When the agent's next line is written.
      DateTime next() => clock.add(const Duration(seconds: 1)).toUtc();

      group('Given a Claude chat at work, its box empty,', () {
        setUp(() async {
          // At the precision of a saved ask.
          clock = DateTime.fromMillisecondsSinceEpoch(
            DateTime.now().millisecondsSinceEpoch,
          );
          await noEarlierChats(builder);
          world = await server();
          agent = await claudeIn(
            world,
            session: 's857-${clock.microsecondsSinceEpoch}',
            state: 'idle',
          );
          world.terminals.screens[agent.id] = claudeScreen('');
          typed = typedBy(world.terminals);
          await world.status(agent.id, 'working');
          await appendLines(transcriptOf(world, agent), [
            claudePrompt('by-hand', 'Check the parser.', clock.toUtc()),
          ]);
          await world.agents.until(
            agent.chatId,
            (record) => record.liveTerminal?.begunAt != null,
            timeout: hangAfter,
          );
        });

        /// Sends the agent your "Go on." with the id [sendId].
        Future<void> sendsYours(String sendId) =>
            world.agents.sendToChat(agent.chatId, 'Go on.', sendId: sendId);

        /// Sends the agent another agent's "Merge it.".
        Future<void> sendsMail() =>
            world.agents.sendToChat(agent.chatId, 'Merge it.', caller: 't7');

        /// Types Ruddr's own note into the agent.
        Future<void> notes() => world.agents.typeFor(agent.chatId, note);

        test(
          'when you send "Go on." twice, as app-1 and app-2, and its transcript shows it once, '
          'then app-1 went in by that line, and app-2 is still on its way.',
          () async {
            await sendsYours('s857-1-${agent.chatId}');
            await sendsYours('s857-2-${agent.chatId}');
            await writes([claudePrompt('line-1', 'Go on.', next())]);
            await read();
            final sends = world.agents.sendOnce;
            final first = await sends.fateOf('s857-1-${agent.chatId}');
            final second = await sends.fateOf('s857-2-${agent.chatId}');

            expect(
              (first.chatItemId, second.kind, second.chatItemId),
              ('line-1', SendFateKind.saved, null),
            );
          },
        );

        test(
          'when you send "Go on." twice, as app-1 and app-2, and its transcript shows both at once, '
          'then each went in by its own line.',
          () async {
            await sendsYours('s857-7-${agent.chatId}');
            await sendsYours('s857-8-${agent.chatId}');
            await writes([
              claudePrompt('line-1', 'Go on.', next()),
              claudePrompt('line-2', 'Go on.', next()),
            ]);
            await read();
            final sends = world.agents.sendOnce;
            final first = await sends.fateOf('s857-7-${agent.chatId}');
            final second = await sends.fateOf('s857-8-${agent.chatId}');

            expect(
              (first.chatItemId, second.chatItemId),
              ('line-1', 'line-2'),
            );
          },
        );

        test(
          'when you send "Go on.", and its line is written while the server restarts, '
          'then it went in by that line, typed once.',
          () async {
            await sendsYours('s857-3-${agent.chatId}');
            await restartsOver([claudePrompt('line-1', 'Go on.', next())]);
            final fate = await world.agents.sendOnce.fateOf(
              's857-3-${agent.chatId}',
            );

            expect((fate.chatItemId, typed.join()), ('line-1', 'Go on.'));
          },
        );

        test(
          'when you send "Go on." twice, and Claude queues the first and then takes it, '
          'then the second is still on its way.',
          () async {
            await typing(() => sendsYours('s857-4-${agent.chatId}'));
            final second = await typing(
              () => sendsYours('s857-5-${agent.chatId}'),
            );
            final at = next();
            await writes([
              claudeEnqueue('Go on.', at),
              claudeDequeue(at),
              claudePrompt('line-1', 'Go on.', at),
            ]);
            await read();

            expect(onTheirWay(), [second]);
          },
        );

        test(
          'when you send "Go on." twice, Claude queues the first and then takes it, and the server restarts and reads that again, '
          'then the second is still on its way.',
          () async {
            await typing(() => sendsYours('s857-9-${agent.chatId}'));
            final second = await typing(
              () => sendsYours('s857-10-${agent.chatId}'),
            );
            final at = next();
            await writes([
              claudeEnqueue('Go on.', at),
              claudeDequeue(at),
              claudePrompt('line-1', 'Go on.', at),
            ]);
            await read();
            await restartsOver(const []);

            expect(onTheirWay(), [second]);
          },
        );

        test(
          'when you send "Go on.", and its transcript shows "Check it.", typed in its terminal by hand, '
          'then yours is still on its way.',
          () async {
            final yours = await typing(
              () => sendsYours('s857-6-${agent.chatId}'),
            );
            await writes([claudePrompt('line-1', 'Check it.', next())]);
            await read();

            expect(onTheirWay(), [yours]);
          },
        );

        test(
          'when another agent sends it "Merge it." twice, and its transcript shows it once, '
          'then the first went in, and the second is still on its way.',
          () async {
            await typing(sendsMail);
            final second = await typing(sendsMail);
            await writes([claudePrompt('line-1', mail, next())]);
            await read();

            expect(onTheirWay(), [second]);
          },
        );

        test(
          'when another agent sends it "Merge it.", and its line is written while the server restarts, '
          'then it went in, typed once.',
          () async {
            await sendsMail();
            await restartsOver([claudePrompt('line-1', mail, next())]);

            expect((onTheirWay().length, typed.join()), (0, mail));
          },
        );

        test(
          'when another agent sends it "Merge it." twice, and Claude queues the first and then takes it, '
          'then the second is still on its way.',
          () async {
            await typing(sendsMail);
            final second = await typing(sendsMail);
            final at = next();
            await writes([
              claudeEnqueue(mail, at),
              claudeDequeue(at),
              claudePrompt('line-1', mail, at),
            ]);
            await read();

            expect(onTheirWay(), [second]);
          },
        );

        test(
          'when another agent sends it "Merge it.", and its transcript shows "Check it.", typed in its terminal by hand, '
          'then that agent\'s is still on its way.',
          () async {
            final theirs = await typing(sendsMail);
            await writes([claudePrompt('line-1', 'Check it.', next())]);
            await read();

            expect(onTheirWay(), [theirs]);
          },
        );

        test(
          'when Ruddr types its note "Keep the plan." twice, and its transcript shows it once, '
          'then the first went in, and the second is still on its way.',
          () async {
            await typing(notes);
            final second = await typing(notes);
            await writes([claudePrompt('line-1', note, next())]);
            await read();

            expect(onTheirWay(), [second]);
          },
        );

        test(
          'when Ruddr types its note "Keep the plan.", and its line is written while the server restarts, '
          'then it went in, typed once.',
          () async {
            await notes();
            await restartsOver([claudePrompt('line-1', note, next())]);

            expect((onTheirWay().length, typed.join()), (0, note));
          },
        );

        test(
          'when Ruddr types its note "Keep the plan." twice, and Claude queues the first and then takes it, '
          'then the second is still on its way.',
          () async {
            await typing(notes);
            final second = await typing(notes);
            final at = next();
            await writes([
              claudeEnqueue(note, at),
              claudeDequeue(at),
              claudePrompt('line-1', note, at),
            ]);
            await read();

            expect(onTheirWay(), [second]);
          },
        );

        test(
          'when Ruddr types its note "Keep the plan.", and its transcript shows "Keep the plan.", typed in its terminal by hand, '
          'then Ruddr\'s is still on its way.',
          () async {
            final own = await typing(notes);
            await writes([claudePrompt('line-1', 'Keep the plan.', next())]);
            await read();

            expect(onTheirWay(), [own]);
          },
        );
      });
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
