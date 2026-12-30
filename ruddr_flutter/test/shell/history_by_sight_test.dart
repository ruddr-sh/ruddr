import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart'
    show OnItsWayFace, onItsWayAfter;
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadProvider;
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/steps_history.dart';
import 'chat_fill_test.dart' show holdRead;
import 'scrollbar_test.dart' show takeTheThumb;

// S598, the app's half (A430): a chat's history comes by what you see. A
// page is the pieces its thread draws, each long run folded as its last
// four steps and a rest; the next page comes two screens ahead of you, the
// face standing only where you outrun it; a run's rest is read a page at a
// time as you open it.

/// Search's chat.
final search = ChatState.search.id;

/// One frame of the scrolls below.
const frame = Duration(milliseconds: 16);

/// What a scroll up the open chat's thread saw: the oldest turn in sight
/// as each of its screens ended, and how many times the face at its top
/// stood, and left rising.
typedef Scrolled = ({List<int?> oldest, int stood, int rose});

/// Scrolls the open chat's thread up its view's height each [every], a
/// frame at a time between, while [goesOn] says, and tells what it saw.
Future<Scrolled> scrollUp(
  WidgetTester tester, {
  required Duration every,
  required bool Function(int screens) goesOn,
}) async {
  final oldest = <int?>[];
  var stood = 0;
  var rose = 0;
  var was = faceAtTop();
  for (var screens = 0; goesOn(screens); screens++) {
    final scroll = threadScrollIn(tester);
    scroll.jumpTo(
      math.min(
        scroll.pixels + scroll.viewportDimension,
        scroll.maxScrollExtent,
      ),
    );
    for (var at = Duration.zero; at < every; at += frame) {
      await tester.pump(frame);
      final now = faceAtTop();
      if (now.stands && !was.stands) stood++;
      if (now.leaves && !was.leaves) rose++;
      was = now;
    }
    oldest.add(
      turnsInSight(tester).fold<int?>(null, (oldest, turn) {
        return oldest == null || turn < oldest ? turn : oldest;
      }),
    );
  }
  return (oldest: oldest, stood: stood, rose: rose);
}

/// How many pages before its turn the open chat's thread took in.
int pagesTaken(WidgetTester tester, ChatId chat) => ProviderScope.containerOf(
  tester.element(find.byType(ThreadView)),
).read(threadProvider(chat)).pages;

/// Lets the page on its way to the open chat's thread come, each page
/// [takes] long, and those it reads ahead after it, until none is: no
/// wait outlives the test.
Future<void> pagesCome(WidgetTester tester, Duration takes) async {
  bool reading() => ProviderScope.containerOf(
    tester.element(find.byType(ThreadView)),
  ).read(threadProvider(search)).loadingOlder;
  for (var pages = 0; pages < 20 && reading(); pages++) {
    await tester.pump(takes);
    await tester.pump();
  }
}

/// Whether each turn in [oldest] is older than the one before it.
List<bool> eachOlder(List<int?> oldest) => [
  for (var at = 1; at < oldest.length; at++)
    switch ((oldest[at - 1], oldest[at])) {
      (final before?, final now?) => now < before,
      _ => false,
    },
];

/// What the open chat's thread draws of step [step] of turn [turn].
Finder stepLine(int turn, int step) => find.descendant(
  of: find.byType(ThreadView),
  matching: find.text(stepOf(turn, step), findRichText: true),
);

/// The oldest of turn [turn]'s steps the open chat's thread draws.
int? oldestStepDrawn(WidgetTester tester, int turn) {
  final said = RegExp('^Check $turn\\.(\\d+)\$');
  int? oldest;
  for (final element
      in find
          .descendant(
            of: find.byType(ThreadView),
            matching: find.textContaining(said, findRichText: true),
          )
          .evaluate()) {
    final text = switch (element.widget) {
      RichText(:final text) => text.toPlainText(),
      Text(:final data) => data ?? '',
      _ => '',
    };
    if (said.firstMatch(text) case final match?) {
      final step = int.parse(match.group(1)!);
      if (oldest == null || step < oldest) oldest = step;
    }
  }
  return oldest;
}

/// The open chat's thread's view, where it draws.
Rect threadView(WidgetTester tester) => tester.getRect(
  find
      .descendant(
        of: find.byType(ThreadView),
        matching: find.byType(Scrollable),
      )
      .first,
);

void main() {
  group(
    "Given Search's history in S598's shape, thirty turns of 1,331 steps, read twelve pieces a page, each page taking 200 ms, the six pieces above its turn in its model, open at its foot,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
                chats: ChatState.atRest,
                threads: {search: stepsTurns(30)},
              )
              ..historyPieces = 12
              ..historyTakes = const Duration(milliseconds: 200);
        fillAboveTurn(backend, search, pieces: 6);
      });

      testWidgets(
        'when you scroll up ten screens, one each quarter of a second, '
        'then each screen shows a turn older than the screen before it.',
        (tester) async {
          await pumpApp(tester, backend: backend);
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
        'then its agent\'s face never stands at its top.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, search);

          final scrolled = await scrollUp(
            tester,
            every: const Duration(milliseconds: 250),
            goesOn: (screens) => screens < 10,
          );
          await pagesCome(tester, backend.historyTakes);

          expect(
            (stood: scrolled.stood, rose: scrolled.rose),
            (stood: 0, rose: 0),
          );
        },
      );

      testWidgets(
        'when you scroll up ten screens, one each quarter of a second, '
        'then each page it reads is asked for by pieces.',
        (tester) async {
          await pumpApp(tester, backend: backend);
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
    },
  );

  group(
    "Given Search's history in S598's shape, thirty turns of 1,331 steps, read twelve pieces a page, each page taking 3 s, the six pieces above its turn in its model, open at its foot,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend =
            FakeBackend(
                chats: ChatState.atRest,
                threads: {search: stepsTurns(30)},
              )
              ..historyPieces = 12
              ..historyTakes = const Duration(seconds: 3);
        fillAboveTurn(backend, search, pieces: 6);
      });

      testWidgets(
        'when you scroll up a screen each quarter of a second until three pages have come, and the last rise ends, '
        'then its agent\'s face stood at its top once for each, and rose once for each.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, search);
          final before = pagesTaken(tester, search);

          final scrolled = await scrollUp(
            tester,
            every: const Duration(milliseconds: 250),
            goesOn: (_) => pagesTaken(tester, search) - before < 3,
          );
          var rose = scrolled.rose;
          var leaving = faceAtTop().leaves;
          for (var at = Duration.zero; at < motionLimit; at += frame) {
            await tester.pump(frame);
            final now = faceAtTop().leaves;
            if (now && !leaving) rose++;
            leaving = now;
          }
          // The page asked for after them comes, so that no wait outlives
          // the test.
          await tester.pump(const Duration(seconds: 3));

          expect((stood: scrolled.stood, rose: rose), (stood: 3, rose: 3));
        },
      );

      testWidgets(
        'when you scroll up to the top of what it holds, half a second passes, and its page comes, '
        'then the oldest answer you saw stays where it stood.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, search);
          final scroll = threadScrollIn(tester);

          scroll.jumpTo(scroll.maxScrollExtent);
          await tester.pump(onItsWayAfter);
          await tester.pump(motionLimit);
          final oldest = turnsInSight(tester).reduce(math.min);
          final stood = tester.getRect(
            find.text(answerOf(oldest), findRichText: true),
          );
          await tester.pump(const Duration(seconds: 3));
          await settle(tester);

          expect(
            tester.getRect(find.text(answerOf(oldest), findRichText: true)),
            stood,
          );
          await pagesCome(tester, backend.historyTakes);
        },
      );
    },
  );

  group(
    "Given Search's history in S598's shape, three turns of 1,331 steps, its model holding the second turn's run above its turn as its last four steps and a rest of 1,327, that rest read fifty items a page, open at its foot, that run opened,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: ChatState.atRest,
          threads: {search: stepsTurns(3)},
        )..historyPieces = 12;
        fillAboveTurn(backend, search, pieces: 6);
      });

      /// Opens Search, and in it the second turn's run, from its last step.
      Future<void> openSecondRun(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, search);
        await tester.tap(stepLine(2, stepsATurn));
        await settle(tester);
      }

      testWidgets(
        'when you click its "1327 more", '
        'then the first page it asks for ends where its four steps begin, as fifty items.',
        (tester) async {
          await openSecondRun(tester);

          await tester.tap(find.text('1327 more'));
          await tester.pump();

          expect(backend.historyAsked[search]!.first, (
            before:
                '${stepsTurns(3).indexWhere((item) => item.id == 'step-2-1328')}',
            pieces: false,
          ));
        },
      );

      testWidgets('when you click its "1327 more" and what it reads comes, '
          'then the four steps it showed stay where they stood.', (
        tester,
      ) async {
        await openSecondRun(tester);
        final stood = tester.getRect(stepLine(2, 1328));

        await tester.tap(find.text('1327 more'));
        await settle(tester);

        expect(tester.getRect(stepLine(2, 1328)), rectMoreOrLessEquals(stood));
      });

      testWidgets(
        'when you click its "1327 more" and what it reads comes, '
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
        'when you click its "1327 more", what it reads comes, and you scroll up to the oldest step it read, '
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
        'when you click its "1327 more", what it reads comes, and you take the thread\'s thumb and hold it at the top, '
        'then no page is asked for while you hold it, and the oldest step it drew stays the oldest.',
        (tester) async {
          await openSecondRun(tester);
          await tester.tap(find.text('1327 more'));
          await settle(tester);
          final scroll = threadScrollIn(tester);
          scroll.jumpTo(scroll.pixels + 1);
          await tester.pump();
          final asked = backend.historyAsked[search]!.length;
          final read = oldestStepDrawn(tester, 2)!;

          final thumb = await takeTheThumb(tester);
          await thumb.moveBy(Offset(0, -threadView(tester).height));
          await settle(tester);
          final whileHeld = (
            asked: backend.historyAsked[search]!.length - asked,
            oldest: oldestStepDrawn(tester, 2),
          );
          await thumb.up();
          await settle(tester);

          expect(
            (unread: read > 1, whileHeld: whileHeld),
            (unread: true, whileHeld: (asked: 0, oldest: read)),
          );
        },
      );

      group('its first page held on its way,', () {
        setUp(() {
          holdRead(backend, search);
        });

        testWidgets(
          'when you click its "1327 more", its page is asked for as the frame after shows its lines, and half a second passes, '
          "then its agent's face stands above the four steps it showed.",
          (tester) async {
            await openSecondRun(tester);

            await tester.tap(find.text('1327 more'));
            await tester.pump();
            await tester.pump();
            await tester.pump(onItsWayAfter);
            await tester.pump(motionLimit);

            expect(
              tester
                      .getRect(
                        find.descendant(
                          of: find.byType(InfoRun),
                          matching: find.byType(OnItsWayFace),
                        ),
                      )
                      .bottom <=
                  tester.getRect(stepLine(2, 1328)).top,
              isTrue,
            );
          },
        );
      });

      group("its history unreadable for now, as a transcript that's busy,", () {
        setUp(() {
          backend.historyRefusal = 'The transcript is busy.';
        });

        testWidgets('when you click its "1327 more", '
            "then it says it couldn't read its 1327 lines.", (tester) async {
          await openSecondRun(tester);

          await tester.tap(find.text('1327 more'));
          await settle(tester);

          expect(
            find.textContaining("Couldn't read 1327 lines", findRichText: true),
            findsOneWidget,
          );
        });

        testWidgets(
          'when you click its "1327 more", it can be read again, and you click why it couldn\'t, '
          'then the steps just above the four it showed come.',
          (tester) async {
            await openSecondRun(tester);
            await tester.tap(find.text('1327 more'));
            await settle(tester);

            backend.historyRefusal = null;
            await tester.tap(
              find.textContaining(
                "Couldn't read 1327 lines",
                findRichText: true,
              ),
            );
            await settle(tester);

            expect(stepLine(2, 1327), findsOneWidget);
          },
        );
      });
    },
  );

  group(
    "Given Search's thread on a server before S598, its pages fifty items, a run of 400 steps folded into its last, more than two screens of the view hold, one of the agent's messages after it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = foldedRunBefore(search, steps: 400, messages: 1);
      });

      testWidgets(
        'when you open its run, click its "396 more", what it reads comes, and you scroll up to the oldest step it read, '
        'then older steps of it come above that one.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, search);
          await settle(tester);
          await tester.tap(stepLine(1, 400));
          await settle(tester);
          await tester.tap(find.text('396 more'));
          await settle(tester);
          final read = oldestStepDrawn(tester, 1)!;

          final scroll = threadScrollIn(tester);
          scroll.jumpTo(
            scroll.pixels +
                threadView(tester).top -
                tester.getRect(stepLine(1, read)).top,
          );
          await settle(tester);

          expect(
            (unread: read > 1, older: oldestStepDrawn(tester, 1)! < read),
            (unread: true, older: true),
          );
        },
      );
    },
  );

  group(
    "Given Search's thread on a server before S598, its pages fifty items, a run of 120 steps folded into its last, 35 of the agent's messages after it, more than its view holds, open at its foot,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = foldedRunBefore(search, steps: 120, messages: 35);
      });

      testWidgets(
        "when you take the thread's thumb and drag it up over that run, holding it, "
        'then no page is asked for while you hold it.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await showChat(tester, search);
          await settle(tester);
          final asked = backend.historyAsked[search]?.length ?? 0;

          final thumb = await takeTheThumb(tester);
          await thumb.moveBy(Offset(0, -threadView(tester).height));
          await settle(tester);
          final whileHeld = (backend.historyAsked[search]?.length ?? 0) - asked;
          await thumb.up();
          await settle(tester);

          expect(whileHeld, 0);
        },
      );
    },
  );
}
