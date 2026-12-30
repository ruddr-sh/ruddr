import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../decisions/support/decision_world.dart';
import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../projects/support/rail_numbers_world.dart' show openPage;
import '../team/support/team_support.dart' show Teammate, gitRepository;

/// A chat's lines of its decisions and its pages are made one record's after
/// another as the server has just started, whatever else it does let in between
/// (S1008): all of a long chat's at once held everything for a quarter of a
/// second. The questions and words are made up.
void main() {
  withServerpod(
    'A chat\'s lines, as a started server makes them',
    (sessionBuilder, _) {
      group(
        'Given a coordinator with the questions shell/p1 "Which way?" and shell/p2 "Which tone?", its server started again, '
        'and the making of its chat\'s lines stopped once shell/p1\'s are made,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late List<int> ids;

          /// Set once shell/p1's lines are made, and what goes on past there.
          late Completer<void> stopped;
          late Completer<void> goesOn;

          setUp(() async {
            stopped = Completer();
            goesOn = Completer();
            var stops = false;
            world = await DecisionWorld.start(
              sessionBuilder,
              linesPace: () async {
                if (!stops) return;
                if (!stopped.isCompleted) stopped.complete();
                await untilDone(goesOn.future, 'the rest let on');
              },
            );
            addTearDown(() {
              if (!goesOn.isCompleted) goesOn.complete();
            });
            chat = await world.coordinatorOf('app');
            await world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which way?\n## A. Left {rec}\n## B. Right',
            );
            await world.decisions.open(
              chat.token,
              topic: 'shell',
              kind: DecisionKind.one,
              waits: true,
              markdown: '# Which tone?\n## A. Warm {rec}\n## B. Cold',
            );
            ids = [for (final row in await world.rowsOf(chat)) row.id!];
            await world.restart();
            stops = true;
          });

          test(
            'when both are patched meanwhile, and the rest are made, '
            'then the chat has each question\'s card and its patch, each once.',
            () async {
              final asked = world.decisions.chatLinesOf(chat.chatId);
              await untilDone(stopped.future, 'shell/p1\'s lines made');
              await world.decisions.patch(
                chat.token,
                'shell/p1',
                'A',
                '## A. Far left',
              );
              await world.decisions.patch(
                chat.token,
                'shell/p2',
                'A',
                '## A. Warmer',
              );
              goesOn.complete();
              final lines = await untilDone(asked, 'the chat\'s lines');

              final [way, tone] = ids;
              expect(
                [for (final line in lines) line.id],
                [
                  'decision:$way',
                  'decision:$tone',
                  'decision:$way:v2',
                  'decision:$tone:v2',
                ],
              );
            },
          );
        },
      );

      group(
        'Given a coordinator whose page design, its notes together, asks design/p1 "Which way?" and design/p2 "Which tone?", each with a note of yours waiting, its server started again, '
        'and the making of its chat\'s lines stopped once all three are made,',
        () {
          late DecisionWorld world;
          late Teammate chat;
          late int design;

          /// How many records' lines were made one at a time.
          late int made;

          /// Set once all three are made, and what goes on past there.
          late Completer<void> stopped;
          late Completer<void> goesOn;

          setUp(() async {
            made = 0;
            stopped = Completer();
            goesOn = Completer();
            var counts = false;
            world = await DecisionWorld.start(
              sessionBuilder,
              linesPace: () async {
                if (!counts || ++made != 3) return;
                stopped.complete();
                await untilDone(goesOn.future, 'the rest let on');
              },
            );
            addTearDown(() {
              if (!goesOn.isCompleted) goesOn.complete();
            });
            final repository = await gitRepository(name: 'app');
            chat = await world.coordinatorInRepository(repository);
            design = await openPage(world, chat, repository, 'design');
            for (final question in ['Which way?', 'Which tone?']) {
              await world.decisions.open(
                chat.token,
                topic: 'design',
                kind: DecisionKind.one,
                waits: true,
                markdown: '# $question\n## A. One {rec}\n## B. Two',
                pageOn: '#rules',
              );
            }
            for (final row in await world.rowsOf(chat)) {
              await world.decisions.note(
                row.id!,
                version: 1,
                pin: 'q',
                text: 'Why?',
              );
            }
            await world.restart();
            counts = true;
          });

          test(
            'when you have its notes go at once meanwhile, and the rest go on, '
            'then all three are made again one at a time.',
            () async {
              final asked = world.decisions.chatLinesOf(chat.chatId);
              await untilDone(stopped.future, 'all three made');
              await world.pages.setNotes(design, PageNotes.atOnce);
              goesOn.complete();
              await untilDone(asked, 'the chat\'s lines');

              expect(made, 6);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
