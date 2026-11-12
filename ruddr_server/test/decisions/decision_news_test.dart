import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/decision_world.dart';

/// Where the live app's window goes: options A, the recommendation, and B.
const window =
    "# Where does the live app's window go?\n"
    "It's a frameless WebView2 with its own title bar and size presets.\n"
    '## A. Docked, with Pop out {rec}\n'
    'In the side panel, scaled to fit.\n'
    '## B. Always its own window\n'
    'Real size every time, snapped beside the app.';

/// A check that asks leave to merge.
const merge = '# Can I merge the picker branch into main?';

/// A chat's decisions are news for its row (S89; ChatListRow.newsAt): one
/// that opens, a check included, one its agent's reply puts back to you,
/// and one patched while it waits on you. Your answer and your note leave
/// it, and nothing takes it back.
void main() {
  withServerpod(
    'A chat\'s decisions as its news',
    (sessionBuilder, _) {
      /// [caller]'s chat's row in [world] now.
      ChatListRow rowOf(DecisionWorld world, Teammate caller) =>
          world.chats.list.rowOf(caller.chatId)!;

      group('Given a coordinator\'s chat made at 09:00,', () {
        var clock = DateTime.utc(2026, 11, 12, 9);
        late DecisionWorld world;
        late Teammate coordinator;

        setUp(() async {
          clock = DateTime.utc(2026, 11, 12, 9);
          world = await DecisionWorld.start(
            sessionBuilder,
            now: () => clock,
            chatsNow: () => clock,
            typesNotes: true,
          );
          coordinator = await world.coordinatorOf('app');
        });

        test(
          'when its agent opens shell/p1 "Where does the live app\'s window go?", waiting, at 09:05, '
          'then its row says it last had something for you at 09:05.',
          () async {
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );

            expect(
              rowOf(world, coordinator).newsAt,
              DateTime.utc(2026, 11, 12, 9, 5),
            );
          },
        );

        test(
          'when its agent opens the check merge/c1 "Can I merge the picker branch into main?" at 09:05, '
          'then its row says it last had something for you at 09:05.',
          () async {
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            await world.decisions.open(
              coordinator.token,
              topic: 'merge',
              kind: DecisionKind.check,
              waits: true,
              markdown: merge,
              checkAnswer: 'Approve',
            );

            expect(
              rowOf(world, coordinator).newsAt,
              DateTime.utc(2026, 11, 12, 9, 5),
            );
          },
        );
      });

      group(
        'Given a coordinator\'s chat made at 09:00, '
        'and its decision shell/p1 "Where does the live app\'s window go?", waiting, opened at 09:05,',
        () {
          var clock = DateTime.utc(2026, 11, 12, 9);
          late DecisionWorld world;
          late Teammate coordinator;
          late int decisionId;

          setUp(() async {
            clock = DateTime.utc(2026, 11, 12, 9);
            world = await DecisionWorld.start(
              sessionBuilder,
              now: () => clock,
              chatsNow: () => clock,
              typesNotes: true,
            );
            coordinator = await world.coordinatorOf('app');
            clock = DateTime.utc(2026, 11, 12, 9, 5);
            await world.decisions.open(
              coordinator.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: window,
            );
            decisionId = (await world.rowsOf(coordinator)).single.id!;
          });

          test(
            'when you answer A at 09:10, '
            'then its row still says it last had something for you at 09:05.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );

          test(
            'when you write the note "Does Pop out remember its size?" on A at 09:10, '
            'then its row still says it last had something for you at 09:05.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.note(
                decisionId,
                version: 1,
                pin: 'A',
                text: 'Does Pop out remember its size?',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );

          test(
            'when you answer A at 09:10, and its agent replies at 09:20, '
            'then its row says it last had something for you at 09:20.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              final answer = await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.decisions.reply(
                coordinator.token,
                'shell/p1',
                answer.id!,
                'Docked it is. Should Pop out keep its size?',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 20),
              );
            },
          );

          test(
            'when its agent patches block A at 09:10, '
            'then its row says it last had something for you at 09:10.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Expand {rec}\n'
                    'In the side panel, scaled to fit.\n',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 10),
              );
            },
          );

          test(
            'when you answer A at 09:10, and its agent patches block A at 09:20, '
            'then its row still says it last had something for you at 09:05.',
            () async {
              clock = DateTime.utc(2026, 11, 12, 9, 10);
              await world.decisions.answer(
                decisionId,
                version: 1,
                options: ['A'],
              );
              clock = DateTime.utc(2026, 11, 12, 9, 20);
              await world.decisions.patch(
                coordinator.token,
                'shell/p1',
                'A',
                '## A. Docked, with Expand {rec}\n'
                    'In the side panel, scaled to fit.\n',
              );

              expect(
                rowOf(world, coordinator).newsAt,
                DateTime.utc(2026, 11, 12, 9, 5),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
