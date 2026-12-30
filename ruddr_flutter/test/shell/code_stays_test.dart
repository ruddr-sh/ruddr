import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show EditableText;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show CardHead;

import '../support/app.dart' show deliver;
import '../support/code_read.dart';
import '../support/decision_read.dart' show allAt, paragraphs, topsOf;
import '../support/motion.dart' show midMotion, settle;
import '../support/review_fixtures.dart' show ReviewPage;
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart' show setReducedMotion;
import 'review_card_test.dart' show boxInCode;
import 'review_notes_test.dart' show ctrlClick;

// The line you read in a review's code keeps its place on the screen,
// whatever changes around it (A575), as a decision's blocks do (A567): the
// one the pointer rests on first, else the first whole in sight.

void main() {
  readsSemantics();

  testWidgets(
    'Given your note on mooring 70 open in the code, not seen yet, and the code read from mooring 90 on, '
    'when the code is taken up to mooring 60 at once, 5 px down its view, '
    'then mooring 60 stands there (A641).',
    (tester) async {
      await openMoorings(tester, mooringsBackend(on: {'n1': 70}));
      await readLineAt(tester, reviewCode, mooring(90), under: 0);

      await jumpToLine(tester, reviewCode, mooring(60), under: 5);

      expect(
        topOf(tester, codeLine(mooring(60))) -
            codeViewIn(tester, reviewCode).top,
        moreOrLessEquals(5, epsilon: 1),
      );
    },
  );

  group('Given your note on mooring 60 open in the code,', () {
    late FakeBackend backend;

    setUp(() => backend = mooringsBackend(on: {'n1': 60}));

    testWidgets('and its last 60 px in sight over the lines you read, '
        'when its agent replies in three paragraphs, '
        'then mooring 61 stands where it stood in every frame.', (
      tester,
    ) async {
      await openMoorings(tester, backend);
      await readUnderThread(tester, 'n1', under: 60);
      final stood = topOf(tester, codeLine(mooring(61)));

      await agentReplies(tester, backend, 'n1', long: 3);
      final tops = await topsOf(tester, codeLine(mooring(61)));

      expect(tops, allAt(stood));
    });

    testWidgets(
      'and its last 60 px in sight over the lines you read, '
      'when you resolve it on your phone, '
      'then mooring 61 stands where it stood in every frame as the thread folds.',
      (tester) async {
        await openMoorings(tester, backend);
        await readUnderThread(tester, 'n1', under: 60);
        final stood = topOf(tester, codeLine(mooring(61)));

        await youResolveElsewhere(tester, backend, 'n1');
        final tops = await topsOf(tester, codeLine(mooring(61)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'and its last 60 px in sight over the lines you read, with motion reduced, '
      'when you resolve it on your phone, '
      'then mooring 61 stands where it stood in every frame.',
      (tester) async {
        setReducedMotion(tester);
        await openMoorings(tester, backend);
        await readUnderThread(tester, 'n1', under: 60);
        final stood = topOf(tester, codeLine(mooring(61)));

        await youResolveElsewhere(tester, backend, 'n1');
        final tops = await topsOf(tester, codeLine(mooring(61)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets('and the code scrolled 10 px past it, '
        'when you resolve it on your phone, '
        'then mooring 62 stands where it stood in every frame.', (
      tester,
    ) async {
      await openMoorings(tester, backend);
      await readUnderThread(tester, 'n1', under: -10);
      final stood = topOf(tester, codeLine(mooring(62)));

      await youResolveElsewhere(tester, backend, 'n1');
      final tops = await topsOf(tester, codeLine(mooring(62)));

      expect(tops, allAt(stood));
    });

    testWidgets('and the lines over it read, from mooring 52 on, '
        'when its agent replies in three paragraphs, '
        'then mooring 53 stands where it stood in every frame.', (
      tester,
    ) async {
      await openMoorings(tester, backend);
      await readLineAt(tester, reviewCode, mooring(52), under: -5);
      final stood = topOf(tester, codeLine(mooring(53)));

      await agentReplies(tester, backend, 'n1', long: 3);
      final tops = await topsOf(tester, codeLine(mooring(53)));

      expect(tops, allAt(stood));
    });

    testWidgets(
      'and the lines over it read, all of it in sight, the code back at mooring 52 in one go from mooring 78, '
      'when its agent replies in three paragraphs, '
      'then mooring 53 stands where it stood in every frame.',
      (tester) async {
        await openMoorings(tester, backend, tall: 900);
        await readLineAt(tester, reviewCode, mooring(52), under: -5);
        await readLineAt(tester, reviewCode, mooring(78), under: -5);
        await readLineAt(tester, reviewCode, mooring(52), under: -5);
        final stood = topOf(tester, codeLine(mooring(53)));

        await agentReplies(tester, backend, 'n1', long: 3);
        final tops = await topsOf(tester, codeLine(mooring(53)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'and the pointer at rest on mooring 62 under it, all of it in sight, '
      'when its agent replies in three paragraphs, '
      'then mooring 62 stands where it stood in every frame.',
      (tester) async {
        await openMoorings(tester, backend, tall: 900);
        await readLineAt(tester, reviewCode, mooring(52), under: -5);
        await restMouse(tester, codeLine(mooring(62)));
        final stood = topOf(tester, codeLine(mooring(62)));

        await agentReplies(tester, backend, 'n1', long: 3);
        final tops = await topsOf(tester, codeLine(mooring(62)));

        expect(tops, allAt(stood));
      },
    );

    Finder inNote(Finder finder) =>
        find.descendant(of: noteCardOf('n1'), matching: finder).first;

    testWidgets(
      'and the pointer at rest on its card, over the lines in sight, '
      'when its agent replies in three paragraphs, '
      "then the reply's first line stands in the code's view, clear of its card's head (A708).",
      (tester) async {
        await openMoorings(tester, backend);
        await readUnderThread(tester, 'n1', under: 100);
        await restMouseAt(
          tester,
          tester.getTopLeft(reviewCodeView) + const Offset(200, 40),
        );

        await agentReplies(tester, backend, 'n1', long: 3);
        await settle(tester);

        final view = tester.getRect(reviewCodeView);
        final head = tester.getSize(inNote(find.byType(CardHead)));
        final first = tester.getRect(inNote(find.textContaining('Reply, 1:')));
        expect(
          (
            underHead: first.top >= view.top + head.height - .5,
            overFoot: first.bottom <= view.bottom + .5,
          ),
          (underHead: true, overFoot: true),
        );
      },
    );
  });

  group(
    "Given a pull request's review, your note on mooring 60 open in the code, and Say why, too. written in its box,",
    () {
      late FakeBackend backend;

      setUp(() => backend = mooringsBackend(ofPull: true, on: {'n1': 60}));

      final box = find.descendant(
        of: noteCardOf('n1'),
        matching: find.byType(EditableText),
      );

      /// Opens the review where the note's card stands in its middle, and
      /// writes in its box.
      Future<void> write(WidgetTester tester) async {
        await openMoorings(tester, backend, tall: 900);
        await readUnderThread(tester, 'n1', under: 500);
        await tester.enterText(box, 'Say why, too.');
        await settle(tester);
      }

      testWidgets(
        'when its agent drafts the comment in two paragraphs, '
        'then the box stands where it stood in every frame as the draft opens over it (L736).',
        (tester) async {
          await write(tester);
          final stood = topOf(tester, box);

          await agentDrafts(tester, backend, 'n1', long: 2);
          final tops = await topsOf(tester, box);

          expect(tops, allAt(stood));
        },
      );

      testWidgets('and the pointer at rest on mooring 58 over it, '
          'when its agent drafts the comment in two paragraphs, '
          'then the box stands where it stood in every frame (L736).', (
        tester,
      ) async {
        await write(tester);
        await restMouse(tester, codeLine(mooring(58)));
        final stood = topOf(tester, box);

        await agentDrafts(tester, backend, 'n1', long: 2);
        final tops = await topsOf(tester, box);

        expect(tops, allAt(stood));
      });

      testWidgets('and with motion reduced, '
          'when its agent drafts the comment in two paragraphs, '
          'then the box stands where it stood (L736).', (tester) async {
        setReducedMotion(tester);
        await write(tester);
        final stood = topOf(tester, box);

        await agentDrafts(tester, backend, 'n1', long: 2);
        final tops = await topsOf(tester, box);

        expect(tops, allAt(stood));
      });

      testWidgets(
        'and the comment its agent drafted over it, '
        'when you delete the draft on your phone, '
        'then the box stands where it stood in every frame as the draft folds away (L736).',
        (tester) async {
          backend.draftInPageNote(ReviewPage.id, 'n1', paragraphs('Draft', 2));
          await write(tester);
          final stood = topOf(tester, box);

          await backend.dropDraft(ReviewPage.id, 'n1');
          await deliver(tester);
          final tops = await topsOf(tester, box);

          expect(tops, allAt(stood));
        },
      );
    },
  );

  group(
    "Given a new note's box you opened on mooring 60, its foot in sight over the lines you read,",
    () {
      late FakeBackend backend;

      setUp(() => backend = mooringsBackend());

      testWidgets(
        'when you press Escape, '
        'then mooring 62 stands where it stood in every frame as the box folds.',
        (tester) async {
          await openMoorings(tester, backend);
          await readLineAt(tester, reviewCode, mooring(52), under: -5);
          await ctrlClick(tester, mooring(60));
          await scrollPast(tester, reviewCode, boxInCode, left: 40);
          final stood = topOf(tester, codeLine(mooring(62)));

          await tester.sendKeyEvent(LogicalKeyboardKey.escape);
          await tester.pump();
          final tops = await topsOf(tester, codeLine(mooring(62)));

          expect(tops, allAt(stood));
        },
      );
    },
  );

  group('Given a change that takes out twelve ropes over mooring 41,', () {
    late FakeBackend backend;

    setUp(() => backend = mooringsBackend());

    testWidgets(
      'and the last three of them in sight over the lines you read, '
      'when you mark it reviewed on your phone, '
      'then mooring 41 stands where it stood in every frame as they fold away.',
      (tester) async {
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, rope(10), under: 0);
        final stood = topOf(tester, codeLine(mooring(41)));

        await reviewComes(tester, backend, mooringsReview(marked: {ropesOut}));
        final tops = await topsOf(tester, codeLine(mooring(41)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'and the last three of them in sight over the lines you read, with motion reduced, '
      'when you mark it reviewed on your phone, '
      'then mooring 41 stands where it stood in every frame.',
      (tester) async {
        setReducedMotion(tester);
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, rope(10), under: 0);
        final stood = topOf(tester, codeLine(mooring(41)));

        await reviewComes(tester, backend, mooringsReview(marked: {ropesOut}));
        final tops = await topsOf(tester, codeLine(mooring(41)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets('and the lines over them read, from mooring 30 on, '
        'when you mark it reviewed on your phone, '
        'then mooring 31 stands where it stood in every frame.', (
      tester,
    ) async {
      await openMoorings(tester, backend);
      await readLineAt(tester, reviewCode, mooring(30), under: -5);
      final stood = topOf(tester, codeLine(mooring(31)));

      await reviewComes(tester, backend, mooringsReview(marked: {ropesOut}));
      final tops = await topsOf(tester, codeLine(mooring(31)));

      expect(tops, allAt(stood));
    });

    testWidgets(
      'and the pointer at rest on mooring 43 under them, all in sight, '
      'when you mark it reviewed on your phone, '
      'then mooring 43 stands where it stood in every frame.',
      (tester) async {
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, mooring(36), under: -5);
        await restMouse(tester, codeLine(mooring(43)));
        final stood = topOf(tester, codeLine(mooring(43)));

        await reviewComes(tester, backend, mooringsReview(marked: {ropesOut}));
        final tops = await topsOf(tester, codeLine(mooring(43)));

        expect(tops, allAt(stood));
      },
    );
  });

  group('Given moorings.dart read in the review of its branch,', () {
    late FakeBackend backend;

    setUp(() => backend = mooringsBackend(on: {'n1': 60}));

    testWidgets('and mooring 100 in sight, '
        "when an agent's commit writes sixty lines over its first line, "
        'then mooring 100 stands where it stood, on line 160.', (tester) async {
      await openMoorings(tester, backend);
      await readLineAt(tester, reviewCode, mooring(100), under: 65);
      final stood = topOf(tester, codeLine(mooring(100)));

      await reviewComes(
        tester,
        backend,
        mooringsReview(on: {'n1': 60}, swells: 60),
      );

      expect(
        (
          by: (topOf(tester, codeLine(mooring(100))) - stood).round(),
          is160: codeLineAt(mooringsPath, 160).evaluate().length,
        ),
        (by: 0, is160: 1),
      );
    });

    testWidgets('and the pointer at rest on mooring 105, '
        "when an agent's commit writes five lines over mooring 100, in sight over it, "
        'then mooring 105 stands where it stood.', (tester) async {
      await openMoorings(tester, backend);
      await readLineAt(tester, reviewCode, mooring(95), under: -5);
      await restMouse(tester, codeLine(mooring(105)));
      final stood = topOf(tester, codeLine(mooring(105)));

      await reviewComes(
        tester,
        backend,
        mooringsReview(on: {'n1': 60}, swells: 5, over: 100),
      );

      expect(
        topOf(tester, codeLine(mooring(105))),
        moreOrLessEquals(stood, epsilon: .01),
      );
    });

    testWidgets(
      'and mooring 100 in sight, '
      "when an agent's commit writes sixty lines over its first line, the agent replies on mooring 60 while its lines are on their way, its diff comes and then its text, "
      'then mooring 100 stands where it stood in every frame from its diff on.',
      (tester) async {
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, mooring(100), under: 65);
        final stood = topOf(tester, codeLine(mooring(100)));

        await reviewComes(
          tester,
          backend,
          mooringsReview(on: {'n1': 60}, swells: 60, stage: CommitStage.coming),
        );
        await agentReplies(tester, backend, 'n1', long: 3);
        await reviewComes(
          tester,
          backend,
          mooringsReview(
            on: {'n1': 60},
            swells: 60,
            stage: CommitStage.linesAlone,
          ),
        );
        final byDiff = await topsOf(tester, codeLine(mooring(100)));
        await reviewComes(
          tester,
          backend,
          mooringsReview(on: {'n1': 60}, swells: 60),
        );
        final byText = await topsOf(tester, codeLine(mooring(100)));

        expect([...byDiff, ...byText], allAt(stood));
      },
    );

    testWidgets('and Threads shown in its list, '
        "when your note on mooring 60 is clicked there, and an agent's commit writes sixty lines over the file's first as the code goes to it, "
        'then mooring 60 shows a third down (A641).', (tester) async {
      await openMoorings(tester, backend);
      await readLineAt(tester, reviewCode, mooring(150), under: 65);
      await tester.tap(threadsKey);
      await settle(tester);

      await tester.tap(inReviewList(find.textContaining('moorings.dart')));
      await tester.pump();
      await tester.pump(midMotion);
      await reviewComes(
        tester,
        backend,
        mooringsReview(on: {'n1': 60}, swells: 60),
      );
      await settle(tester);

      expect(
        topOf(tester, codeLine(mooring(60))),
        aThirdDown(tester, reviewCode),
      );
    });

    testWidgets(
      'and mooring 100 in sight, its text still on its way behind its diff, '
      "when an agent's commit writes sixty lines over its first line, its diff comes and then its text, "
      'then mooring 100 stands where it stood in every frame from its diff on.',
      (tester) async {
        backend = mooringsBackend(
          on: {'n1': 60},
          stage: CommitStage.linesAlone,
        );
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, mooring(100), under: 65);
        final stood = topOf(tester, codeLine(mooring(100)));

        await reviewComes(
          tester,
          backend,
          mooringsReview(
            on: {'n1': 60},
            swells: 60,
            stage: CommitStage.linesAlone,
          ),
        );
        final byDiff = await topsOf(tester, codeLine(mooring(100)));
        await reviewComes(
          tester,
          backend,
          mooringsReview(on: {'n1': 60}, swells: 60),
        );
        final byText = await topsOf(tester, codeLine(mooring(100)));

        expect([...byDiff, ...byText], allAt(stood));
      },
    );

    testWidgets(
      'and mooring 100 in sight, '
      "when an agent's commit writes sixty lines over its first line, its text coming ahead of its diff, "
      'then mooring 100 stands where it stood in every frame from its diff on.',
      (tester) async {
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, mooring(100), under: 65);
        final stood = topOf(tester, codeLine(mooring(100)));

        await reviewComes(
          tester,
          backend,
          mooringsReview(
            on: {'n1': 60},
            swells: 60,
            stage: CommitStage.textAlone,
          ),
        );
        await reviewComes(
          tester,
          backend,
          mooringsReview(on: {'n1': 60}, swells: 60),
        );
        final tops = await topsOf(tester, codeLine(mooring(100)));

        expect(tops, allAt(stood));
      },
    );

    testWidgets(
      'and mooring 100 in sight, '
      "when an agent's commit writes sixty lines over its first line, you turn the wheel 90 px down while its lines are on their way, and they then come, "
      'then the code stands 90 px down, where you scrolled to.',
      (tester) async {
        await openMoorings(tester, backend);
        await readLineAt(tester, reviewCode, mooring(100), under: 65);
        final from = codeScrollOf(tester).pixels;

        await reviewComes(
          tester,
          backend,
          mooringsReview(on: {'n1': 60}, swells: 60, stage: CommitStage.coming),
        );
        await wheelBy(tester, reviewCode, 90);
        await reviewComes(
          tester,
          backend,
          mooringsReview(on: {'n1': 60}, swells: 60),
        );

        expect(
          codeScrollOf(tester).pixels - from,
          moreOrLessEquals(90, epsilon: 1),
        );
      },
    );

    testWidgets('and its first lines in sight, the code at its top, '
        "when an agent's commit writes sixty lines over its first line, "
        'then the first line it wrote shows at the top.', (tester) async {
      await openMoorings(tester, backend);
      final top = topOf(tester, codeLine(mooring(1)));

      await reviewComes(
        tester,
        backend,
        mooringsReview(on: {'n1': 60}, swells: 60),
      );

      expect(
        topOf(tester, codeLine(swell(1))),
        moreOrLessEquals(top, epsilon: .01),
      );
    });

    testWidgets('and the pointer at rest on mooring 5, the code at its top, '
        "when an agent's commit writes sixty lines over its first line, "
        'then mooring 5 stands where it stood.', (tester) async {
      await openMoorings(tester, backend);
      await restMouse(tester, codeLine(mooring(5)));
      final stood = topOf(tester, codeLine(mooring(5)));

      await reviewComes(
        tester,
        backend,
        mooringsReview(on: {'n1': 60}, swells: 60),
      );

      expect(
        topOf(tester, codeLine(mooring(5))),
        moreOrLessEquals(stood, epsilon: .01),
      );
    });

    testWidgets(
      'and your note open on mooring 1, the pointer at rest on mooring 3 under it, the code at its top, '
      'when you resolve the note on your phone, '
      'then mooring 1 stays at the top, no room opening over it (A412).',
      (tester) async {
        backend = mooringsBackend(on: {'n1': 1});
        await openMoorings(tester, backend);
        await restMouse(tester, codeLine(mooring(3)));
        final top = topOf(tester, codeLine(mooring(1)));

        await youResolveElsewhere(tester, backend, 'n1');
        final tops = await topsOf(tester, codeLine(mooring(1)));

        expect(tops, allAt(top));
      },
    );

    testWidgets('and the code scrolled to its foot, its last line at the top, '
        "when an agent's commit writes sixty lines over its first line, "
        'then its last line stands where it stood, the code at its foot.', (
      tester,
    ) async {
      await openMoorings(tester, backend);
      await toFoot(tester, reviewCode);
      final stood = topOf(tester, codeLine(mooring(200)));

      await reviewComes(
        tester,
        backend,
        mooringsReview(on: {'n1': 60}, swells: 60),
      );

      expect(
        (
          by: (topOf(tester, codeLine(mooring(200))) - stood).round(),
          short: shortOfFoot(tester, reviewCode).round(),
        ),
        (by: 0, short: 0),
      );
    });
  });
}
