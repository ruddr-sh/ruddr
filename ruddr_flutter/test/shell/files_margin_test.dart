import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/acts.dart' show actsProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_acts.dart' show naming;
import 'package:ruddr_flutter/src/shell/files_view.dart' show FilesCode;
import 'package:ruddr_flutter/src/shell/margin.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show Button;

import '../support/builds.dart' show buildsOf;
import '../support/calls.dart' show containerOf;
import '../support/decision_panel.dart' show wordsIn;
import '../support/descendant.dart';
import '../support/files_fixtures.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/same_threads.dart';
import '../support/semantics.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show ctrlClickLine, showKestrelFiles, socketPathRows;

// Files' margin beside a file (A498): it stands as a page's margin does,
// under the same head and the same filter. It comes in by itself for a
// thread that waits open, and Threads in the file's head brings it for
// resolved ones alone.

/// What [finder] finds in Files' margin.
Finder inFilesMargin(Finder finder) =>
    descendant(of: filesMargin, matching: finder);

/// The card in Files' margin of the thread that starts with [words].
Finder cardOn(String words) => find.ancestor(
  of: inFilesMargin(find.text(words)),
  matching: find.byType(MarginThreadCard),
);

/// Threads in the file's head, which stands there while the margin doesn't.
Finder get threadsInHead => inFilesCode(find.widgetWithText(Button, 'Threads'));

/// Opens socket_path.dart in kestrel's Files on the desktop, on [backend].
Future<void> openSocketPath(WidgetTester tester, FakeBackend backend) async {
  await showKestrelFiles(tester, backend);
  await openInTree(tester, socketPathRows);
}

void main() {
  readsSemantics();

  group(
    "Given two threads on socket_path.dart in kestrel's Files on the desktop, both resolved,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = fileWith(const [
          (words: 'Round the corners.', stands: Stands.resolved),
          (words: 'Shorten the title.', stands: Stands.resolved),
        ]),
      );

      testWidgets('when socket_path.dart is opened, '
          'then its margin stays away, Threads in its head with no count.', (
        tester,
      ) async {
        await openSocketPath(tester, backend);

        expect(filesMargin, findsNothing);
        expect(wordsIn(tester, threadsInHead).join(' '), 'Threads');
      });

      testWidgets(
        'when socket_path.dart is opened and Threads in its head clicked, '
        'then its margin says how to pin a note, under Open.',
        (tester) async {
          await openSocketPath(tester, backend);

          await tester.tap(threadsInHead);
          await letPageSettle(tester);

          expect(
            (
              head: wordsIn(
                tester,
                inFilesMargin(find.byType(MarginHead)),
              ).join(' '),
              says: wordsIn(
                tester,
                inFilesMargin(find.byType(MarginEmpty)),
              ).join(' '),
            ),
            (
              head: 'Threads 0',
              says:
                  'Click the + beside a line to pin a note to it, or Ctrl+click it.',
            ),
          );
        },
      );
    },
  );

  group(
    "Given two threads on socket_path.dart in kestrel's Files on the desktop, one its agent answered and one resolved, and the file open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = fileWith(const [
          (words: 'Which chats wait on you?', stands: Stands.waiting),
          (words: 'Round the corners.', stands: Stands.resolved),
        ]),
      );

      testWidgets(
        'when its margin comes in, '
        "then the open one's card, on line 1, stands clear under Open, Resolved and All.",
        (tester) async {
          await openSocketPath(tester, backend);

          expect(
            tester.getTopLeft(cardOn('Which chats wait on you?')).dy,
            greaterThan(
              tester
                  .getBottomLeft(inFilesMargin(find.byType(ThreadsFilterTabs)))
                  .dy,
            ),
          );
        },
      );

      testWidgets("when its margin's × is clicked, "
          'then the margin goes, Threads in the head counting the open one.', (
        tester,
      ) async {
        await openSocketPath(tester, backend);

        await tester.tap(inFilesMargin(findTip('Back to the file')));
        await letPageSettle(tester);

        expect(filesMargin, findsNothing);
        expect(wordsIn(tester, threadsInHead).join(' '), 'Threads 1');
      });

      testWidgets('when the open one is clicked and Resolved chosen, '
          'then the resolved one stands alone, at its line.', (tester) async {
        await openSocketPath(tester, backend);
        await tester.tap(cardOn('Which chats wait on you?'));
        await letPageSettle(tester);

        await tester.tap(inFilesMargin(find.text('Resolved')));
        await letPageSettle(tester);

        expect(
          cardsSaid(tester, filesMargin).join(' / '),
          'Round the corners.',
        );
        expect(
          tester.widget<MarginThreadCard>(cardOn('Round the corners.')).look,
          ThreadCardLook.line,
        );
      });

      testWidgets('when the open one is clicked and its Resolve pressed, '
          "then midway its card is folding away, gone by motion.md's limit.", (
        tester,
      ) async {
        await openSocketPath(tester, backend);
        final card = cardOn('Which chats wait on you?');
        await tester.tap(card);
        await letPageSettle(tester);
        final whole = foldedHeight(tester, card);

        await tester.tap(
          find.descendant(of: card, matching: findTip('Resolve')),
        );
        await tester.pump();
        await tester.pump(midMotion);
        final midway = foldedHeight(tester, card);
        await settle(tester);

        expect(midway, inExclusiveRange(0, whole));
        expect(card, findsNothing);
      });

      testWidgets('when the open one is clicked and its Resolve pressed, '
          'then the margin stays, saying how to pin a note.', (tester) async {
        await openSocketPath(tester, backend);
        final card = cardOn('Which chats wait on you?');
        await tester.tap(card);
        await letPageSettle(tester);

        await tester.tap(
          find.descendant(of: card, matching: findTip('Resolve')),
        );
        await letPageSettle(tester);

        expect(
          wordsIn(tester, filesMargin),
          contains(
            'Click the + beside a line to pin a note to it, or Ctrl+click it.',
          ),
        );
      });
    },
  );

  testWidgets(
    "Given a note on socket_path.dart in kestrel's Files on the desktop, which the server holds, "
    'when a new note is started on its line 4, '
    'then its margin comes with no count at its head and no words for none.',
    (tester) async {
      final held = Completer<void>();
      addTearDown(held.complete);
      final backend = fileWith(const [
        (words: 'Round the corners.', stands: Stands.answered),
      ])..filesNotesHeld = held.future;
      await openSocketPath(tester, backend);

      await ctrlClickLine(
        tester,
        'String hcSocketPath(Map<String, String> environment) {',
      );

      expect(
        (
          head: wordsIn(
            tester,
            inFilesMargin(find.byType(MarginHead)),
          ).join(' '),
          none: inFilesMargin(find.byType(MarginEmpty)).evaluate().length,
          box: inFilesMargin(newNoteCard).evaluate().length,
        ),
        (head: 'Threads', none: 0, box: 1),
      );
    },
  );

  testWidgets(
    "Given a note on socket_path.dart in kestrel's Files on the desktop, its margin beside it, "
    'when you rename a chat and the server has yet to take it, '
    "then the file's code builds no more.",
    (tester) async {
      final backend = fileWith(const [
        (words: 'Round the corners.', stands: Stands.answered),
      ]);
      await openSocketPath(tester, backend);
      final acts = containerOf(tester).read(actsProvider.notifier);
      final taken = Completer<void>();
      addTearDown(taken.complete);

      final builds = await buildsOf<FilesCode>(() async {
        unawaited(
          acts.act([
            naming(CodeWork.optimizer.id, 'Tide tables'),
          ], () => taken.future),
        );
        await letPageSettle(tester);
      });

      expect(builds, 0);
    },
  );
}

/// How tall [card] shows, as far as it folded.
double foldedHeight(WidgetTester tester, Finder card) => tester
    .getSize(find.ancestor(of: card, matching: find.byType(Grow)).first)
    .height;
