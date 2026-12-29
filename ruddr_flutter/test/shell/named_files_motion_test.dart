import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/captures.dart' show paintWindow, pixelsApart;
import '../support/motion.dart';
import '../support/named_files.dart';
import '../support/pages.dart';
import '../support/semantics.dart';
import '../support/steps_history.dart' show threadScrollIn;
import '../support/system.dart';
import 'named_files_test.dart' show showDesignPages;

// How the chip of a file named in words comes (A529; small-r6/p1 B;
// motion.md, *A file named in words*): at once, as a pick's does, only the
// lines of its own message wrapping anew; from its first frame for one told
// of before; and its ground eases under the pointer.

/// What gateway.dart's chip paints.
Future<List<Color>> chipOf(WidgetTester tester) async {
  final chip = tester.getRect(fileChip('gateway.dart'));
  return (await paintWindow(tester)).within(chip);
}

/// The answer above, among [count] others after it, each a line.
List<ThreadItem> answerThen(int count) => [
  NamedFilesPage.answered,
  for (var at = 0; at < count; at++)
    AgentMessage(
      id: 'after-$at',
      at: DateTime(2026, 11, 6, 15, 33, at),
      messageId: 'after-$at',
      text: 'Step $at is done.',
    ),
];

void main() {
  readsSemantics();

  group(
    'Given an answer in sight that names gateway.dart and a report by its path, and a line under it, the server yet to tell,',
    () {
      late FakeBackend backend;
      late Completer<void> tells;

      setUp(() {
        tells = Completer.sync();
        backend = NamedFilesPage.backend(items: answerThen(1))
          ..filesNamedAfter = tells.future;
      });

      testWidgets('when the server tells that gateway.dart is a file, '
          'then its chip stands whole from its first frame.', (tester) async {
        await showDesignPages(tester, backend);

        tells.complete();
        await framesUntilFound(tester, fileChip('gateway.dart'));
        final first = await chipOf(tester);
        await settle(tester);
        final whole = await chipOf(tester);

        expect(pixelsApart(first, whole), 0);
      });

      testWidgets(
        'when the server tells of its files, '
        'then its own lines wrap anew, and the line under it stays where it is.',
        (tester) async {
          await showDesignPages(tester, backend);
          final before = (
            its: wordsAt(tester, 'beside it'),
            under: wordsAt(tester, 'Step 0 is done.'),
          );

          tells.complete();
          await letPageSettle(tester);

          expect(wordsAt(tester, 'beside it'), isNot(before.its));
          expect(wordsAt(tester, 'Step 0 is done.'), before.under);
        },
      );
    },
  );

  testWidgets(
    'Given a thread scrolled up to its first lines, a long answer that names a file 40 times just under the window, the server yet to tell, '
    'when the server tells of the file, '
    'then the line you read stays where it is.',
    (tester) async {
      final tells = Completer<void>.sync();
      final backend = NamedFilesPage.backend(
        items: [
          for (var at = 0; at < 40; at++)
            AgentMessage(
              id: 'before-$at',
              at: DateTime(2026, 11, 6, 9, at),
              messageId: 'before-$at',
              text: 'Step $at is done.',
            ),
          AgentMessage(
            id: 'names',
            at: DateTime(2026, 11, 6, 10),
            messageId: 'names',
            text: List.filled(40, '`${NamedFilesPage.report}`').join(' and '),
          ),
          for (var at = 40; at < 80; at++)
            AgentMessage(
              id: 'after-$at',
              at: DateTime(2026, 11, 6, 11, at - 40),
              messageId: 'after-$at',
              text: 'Step $at is done.',
            ),
        ],
      )..filesNamedAfter = tells.future;
      await showDesignPages(tester, backend);
      final thread = threadScrollIn(tester);
      // Up until the answer is under the window, still built there.
      final foot = tester.getRect(find.byType(Scrollable).first).bottom;
      while (tester.any(find.textContaining('Step 40 is')) ||
          !tester.any(find.textContaining('Step 39 is')) ||
          wordsAt(tester, 'Step 39 is').bottom < foot - 40) {
        thread.jumpTo(thread.pixels + 40);
        await tester.pump();
      }
      await letPageSettle(tester);
      final before = (
        read: wordsAt(tester, 'Step 30 is done.'),
        whole: thread.maxScrollExtent,
      );

      tells.complete();
      await letPageSettle(tester);

      expect(thread.maxScrollExtent, lessThan(before.whole));
      expect(wordsAt(tester, 'Step 30 is done.'), before.read);
    },
  );

  testWidgets(
    'Given an answer that named gateway.dart as you read it, at the foot of a long thread scrolled to its first answer, '
    'when the thread is scrolled back to its foot, '
    "then gateway.dart's chip stands from its first frame.",
    (tester) async {
      await showDesignPages(
        tester,
        NamedFilesPage.backend(
          items: [
            for (var at = 0; at < 60; at++)
              AgentMessage(
                id: 'long-$at',
                at: DateTime(2026, 11, 6, 9, at),
                messageId: 'long-$at',
                text: 'Answer $at.\n\nNothing else changed.',
              ),
            NamedFilesPage.answered,
          ],
        ),
      );
      final thread = threadScrollIn(tester);
      final foot = thread.pixels;
      thread.jumpTo(thread.maxScrollExtent);
      await letPageSettle(tester);
      final away = chipsShown(tester).length;

      thread.jumpTo(foot);
      await tester.pump();
      final first = [for (final chip in chipsShown(tester)) chip.name];

      expect(away, 0);
      expect(first, contains('gateway.dart'));
    },
  );

  group("Given an answer that names gateway.dart, its chip in sight,", () {
    /// Shows it, and puts the mouse on the chip.
    Future<List<Color>> restsOnIt(WidgetTester tester) async {
      await showDesignPages(tester, NamedFilesPage.backend());
      final bare = await chipOf(tester);
      final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.addPointer(
        location: tester.getCenter(fileChip('gateway.dart')),
      );
      await tester.pump();
      return bare;
    }

    testWidgets('when the mouse comes over it, '
        'then its ground eases in.', (tester) async {
      final bare = await restsOnIt(tester);
      await tester.pump(midMotion);
      final midway = await chipOf(tester);
      await settle(tester);
      final whole = await chipOf(tester);

      expect(
        pixelsApart(bare, midway),
        allOf(greaterThan(0), lessThan(pixelsApart(bare, whole))),
      );
    });

    testWidgets("when the mouse comes over it, the system's animations off, "
        'then its ground stands whole at once.', (tester) async {
      setReducedMotion(tester);
      final bare = await restsOnIt(tester);
      await tester.pump();
      final first = await chipOf(tester);
      await settle(tester);
      final whole = await chipOf(tester);

      expect(pixelsApart(bare, first), greaterThan(0));
      expect(pixelsApart(first, whole), 0);
    });
  });
}
