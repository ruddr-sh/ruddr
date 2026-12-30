import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../shell/history_by_sight_test.dart'
    show
        eachOlder,
        oldestStepDrawn,
        pagesCome,
        scrollUp,
        search,
        stepLine,
        threadView;
import '../shell/scrollbar_test.dart' show holdTheThumb;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/steps_history.dart';

// On the phone, a chat's history comes by what you see as the desktop's
// does (S598, A430): its pages by pieces, two screens ahead of you, and a
// run's rest a page at a time.

/// Opens Search on the phone, scrolls it up a screen and lets what it reads
/// come, then scrolls on, four screens more at most, with nothing else
/// [backend] sends come yet: how far it goes until what it read ends.
Future<double> scrollOnThroughWhatCame(
  WidgetTester tester,
  FakeBackend backend,
) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, onPhone: true);
  await showChat(tester, search);
  await scrollUp(
    tester,
    every: const Duration(milliseconds: 250),
    goesOn: (screens) => screens < 1,
  );
  await pagesCome(tester, backend.historyTakes);
  backend.historyTakes = const Duration(minutes: 1);
  final from = threadScrollIn(tester).pixels;
  await scrollUp(
    tester,
    every: const Duration(milliseconds: 250),
    goesOn: (screens) => screens < 4,
  );
  return threadScrollIn(tester).pixels - from;
}

void main() {
  group(
    "Given Search's history in S598's shape on the phone, fifty turns of 1,331 steps, more than ten of its screens hold, read twelve pieces a page, each page taking 200 ms, the six pieces above its turn in its model, open at its foot,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
                chats: ChatState.atRest,
                threads: {search: stepsTurns(50)},
              )
              ..historyPieces = 12
              ..historyTakes = const Duration(milliseconds: 200);
        fillAboveTurn(backend, search, pieces: 6);
      });

      testWidgets(
        'when you scroll up ten screens, one each quarter of a second, '
        'then each screen shows a turn older than the screen before it.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend, onPhone: true);
          await showChat(tester, search);

          final scrolled = await scrollUp(
            tester,
            every: const Duration(milliseconds: 250),
            goesOn: (screens) => screens < 10,
          );
          await pagesCome(tester, backend.historyTakes);

          expect(eachOlder(scrolled.oldest), List.filled(9, true));
        },
      );

      testWidgets(
        'when you scroll up ten screens, one each quarter of a second, '
        'then each page it reads is asked for by pieces.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend, onPhone: true);
          await showChat(tester, search);

          await scrollUp(
            tester,
            every: const Duration(milliseconds: 250),
            goesOn: (screens) => screens < 10,
          );
          await pagesCome(tester, backend.historyTakes);

          expect(
            backend.historyAsked[search]!.map((asked) => asked.pieces).toSet(),
            {true},
          );
        },
      );

      testWidgets(
        'when you scroll up a screen, what it reads comes, and you scroll on before anything else does, '
        'then you go two screens further through what came (A747).',
        (tester) async {
          final goes = await scrollOnThroughWhatCame(tester, backend);
          await pagesCome(tester, backend.historyTakes);

          expect(
            goes,
            greaterThanOrEqualTo(2 * threadScrollIn(tester).viewportDimension),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search's history in S598's shape on the phone, fifty turns of 1,331 steps, each answer a block of code in one line, wider than ten of its screens, read twelve pieces a page, open at its foot, "
    'when you scroll up a screen, what it reads comes, and you scroll on before anything else does, '
    'then you go two screens further through what came (A747).',
    (tester) async {
      final berths = [for (var n = 1; n <= 400; n++) '"berth $n"'].join(', ');
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          search: stepsTurns(
            50,
            answers: (turn) =>
                '```json\n{"turn": $turn, "free": [$berths]}\n```',
          ),
        },
      )..historyPieces = 12;
      fillAboveTurn(backend, search, pieces: 6);

      final goes = await scrollOnThroughWhatCame(tester, backend);
      await pagesCome(tester, backend.historyTakes);

      expect(
        goes,
        greaterThanOrEqualTo(2 * threadScrollIn(tester).viewportDimension),
      );
    },
  );

  group(
    "Given Search's history in S598's shape on the phone, three turns of 1,331 steps, its model holding the second turn's run above its turn as its last four steps and a rest of 1,327, that rest read fifty items a page, open at its foot, that run opened,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {search: stepsTurns(3)},
        )..historyPieces = 12;
        fillAboveTurn(backend, search, pieces: 6);
      });

      /// Opens Search on the phone, and in it the second turn's run, from
      /// its last step.
      Future<void> openSecondRun(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend, onPhone: true);
        await showChat(tester, search);
        await tester.tap(stepLine(2, stepsATurn));
        await settle(tester);
      }

      testWidgets(
        'when you tap its "1327 more" and what it reads comes, '
        'then it stops with steps of it still to read, two screens of those it read above the view.',
        (tester) async {
          await openSecondRun(tester);

          await tester.tap(find.text('1327 more'));
          await settle(tester);

          final oldest = oldestStepDrawn(tester, 2)!;
          final view = threadView(tester);
          expect(
            (
              unread: oldest > 1,
              above:
                  view.top - tester.getRect(stepLine(2, oldest)).top >=
                  2 * view.height,
            ),
            (unread: true, above: true),
          );
        },
      );

      testWidgets(
        'when you tap its "1327 more", what it reads comes, and you scroll up to the oldest step it read, '
        'then older steps of it come above that one.',
        (tester) async {
          await openSecondRun(tester);
          await tester.tap(find.text('1327 more'));
          await settle(tester);
          final read = oldestStepDrawn(tester, 2)!;

          final scroll = threadScrollIn(tester);
          scroll.jumpTo(
            scroll.pixels +
                threadView(tester).top -
                tester.getRect(stepLine(2, read)).top,
          );
          await settle(tester);

          expect(oldestStepDrawn(tester, 2)! < read, isTrue);
        },
      );

      testWidgets(
        'when you tap its "1327 more", what it reads comes, and you hold the thread\'s thumb and drag it up a screen, '
        'then no page is asked for while you hold it.',
        (tester) async {
          await openSecondRun(tester);
          await tester.tap(find.text('1327 more'));
          await settle(tester);
          final scroll = threadScrollIn(tester);
          scroll.jumpTo(scroll.pixels + 1);
          await tester.pump();
          final asked = backend.historyAsked[search]!.length;

          final thumb = await holdTheThumb(tester);
          await thumb.moveBy(Offset(0, -threadView(tester).height));
          await settle(tester);
          final whileHeld = backend.historyAsked[search]!.length - asked;
          await thumb.up();
          await settle(tester);

          expect(whileHeld, 0);
        },
      );
    },
  );
}
