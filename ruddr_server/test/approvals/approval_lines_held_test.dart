import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/approval_world.dart';

/// The lines of a chat's Allow?s that went are held once a page of it took
/// them (S808): each page takes them from there, with each that went since,
/// and asks the database for none.
void main() {
  withServerpod(
    'The held lines of the Allow?s that went',
    (builder, _) {
      late ApprovalWorld world;
      late AgentView agent;

      /// Denies an Allow? for [command] at hc's turn [turn], and waits for
      /// its line.
      Future<void> denied(String command, {required int turn}) async {
        world.block(agent.id, turn: turn);
        final id = await world.ask(agent.id, what: command);
        await world.approvals.answer(id, allow: false);
        await world.lineOnce(agent.chatId, id);
      }

      group(
        'Given a chat whose hook\'s Allow? for ls -la you denied, a page of it read since,',
        () {
          /// The commands whose lines a page of the chat shows now.
          Future<List<String?>> shown() async => [
            for (final line in await world.approvalLinesOf(agent.chatId))
              line.approval?.summary,
          ];

          setUp(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch();
            world.hookTakesReplies();
            await denied('ls -la', turn: 1);
          });

          test(
            'when a page of it is read while the database answers nothing, '
            'then it shows the line.',
            () async {
              world.holdLineWrites();

              expect(
                await untilDone(shown(), 'the page'),
                ['ls -la'],
              );
            },
          );

          test(
            'when one for make test goes too, '
            'then a page shows both, in the order they came.',
            () async {
              await denied('make test', turn: 2);

              expect(await shown(), ['ls -la', 'make test']);
            },
          );
        },
      );

      group(
        'Given a chat whose first Allow?, for ls -la, you denied, a page of it read before the database wrote its line,',
        () {
          setUp(() async {
            world = await ApprovalWorld.start(builder);
            agent = await world.launch();
            world
              ..hookTakesReplies()
              ..holdLineWrites(readsGo: true);
            await denied('ls -la', turn: 1);
            world.releaseLineWrites();
          });

          test(
            'when 256 more go, as many as the server keeps the lines of itself, '
            'then the chat\'s lines still have the first.',
            () async {
              for (var more = 1; more <= 256; more++) {
                await denied('step $more', turn: more + 1);
              }

              final lines = await world.lines.linesOf(agent.chatId);

              expect(
                (lines.first.approval?.summary, lines.length),
                ('ls -la', 257),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
