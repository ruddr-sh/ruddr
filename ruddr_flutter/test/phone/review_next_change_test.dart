import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/review.dart';
import 'package:ruddr_flutter/src/shell/review_code.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/motion.dart';
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import 'review_phone_test.dart' show line42, marksOf, removed12;

// From one change to the next in a review on the phone (review-phone/p1 A,
// design page 134; review.md, *On the phone: the next change, Copy and
// Find*): the desktop's pill at a finger's size over the code's foot, going
// through the changes left of every file, its check marking the one in front
// of you, whose box is ringed; it steps aside for a note's sheet and for the
// keyboard, and goes once nothing is left.

/// The picker's second change's first changed line, its test's, and the
/// first line of a change an agent's commit writes between the picker's two.
const second = line42;
const inTest = 'void main() {';
const between = '  // Kept by the agent.';

/// The line of a second change in the picker's test.
const laterInTest = "  test('Given no model, …', () {});";

/// The picker's changes with one more between them, as the third commit
/// writes it while you review: on line 25, the second's lines pushed one
/// down.
final pickerSince = ReviewFile(
  path: ReviewPage.picker,
  changes: [
    ReviewPage.pickChange,
    const ReviewChange(
      id: 'c4',
      oldStart: 25,
      newStart: 25,
      newCount: 1,
      commits: [ReviewPage.third],
      lines: [
        ReviewLine(
          kind: ReviewLineKind.added,
          newLine: 25,
          text: between,
          commit: ReviewPage.third,
        ),
      ],
    ),
    ReviewPage.pushedDown(ReviewPage.keepChange, 1),
  ],
);

/// The picker's test, its one change, as the review has it.
const testFile = ReviewFile(
  path: ReviewPage.pickerTest,
  status: ReviewFileStatus.added,
  changes: [ReviewPage.testChange],
);

/// The pill's ‹, › and check, as they're named, and its check at rest.
Finder get before => inReview(find.bySemanticsLabel('Previous change'));
Finder get after => inReview(find.bySemanticsLabel('Next change'));
Finder get check => inReview(find.bySemanticsLabel('Mark and go to the next'));
Finder get checkAtRest =>
    inReview(find.bySemanticsLabel('Nothing to mark here'));

/// The lines of the phone's code whose change's box is ringed, by their
/// text.
List<String> ringed(WidgetTester tester) => [
  for (final line in tester.widgetList<ReviewPhoneLine>(
    inPhoneCode(find.byType(ReviewPhoneLine)),
  ))
    if (tester
        .widgetList<ReviewMarkBox>(
          find.descendant(
            of: find.byWidget(line),
            matching: find.byType(ReviewMarkBox),
          ),
        )
        .any((box) => box.front))
      line.row.line.text,
];

/// Taps [finder] and waits out what that moves, the code it goes to too.
Future<void> tapThrough(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// Opens the review [backend] has on the phone, [size] if given, and
/// picker.dart's code from its list.
Future<void> openPicker(
  WidgetTester tester,
  FakeBackend backend, {
  Size? size,
}) async {
  await openReviewOnPhone(tester, backend, size: size);
  await openOnPhone(tester, 'picker.dart');
  await settle(tester);
}

/// Where the glyph of [button] is drawn, inside its touch.
Rect glyphIn(WidgetTester tester, Finder button) =>
    tester.getRect(find.descendant(of: button, matching: find.byType(Glyph)));

/// Where the pill says where you are, as `1 of 3`.
Rect wordsIn(WidgetTester tester) => tester.getRect(
  find.descendant(
    of: reviewPill,
    matching: find.text(pillOf(tester), findRichText: true),
  ),
);

/// Whether [outer] holds [inner] whole.
bool holds(Rect outer, Rect inner) => outer.expandToInclude(inner) == outer;

void main() {
  readsSemantics();

  testWidgets(
    'Given a review on the phone, two changes left in picker.dart and one in picker_test.dart, '
    "when picker.dart's code opens from its list, "
    'then the pill reads 1 of 3, the first change ringed (review-phone/p1 A).',
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());

      await openOnPhone(tester, 'picker.dart');
      await settle(tester);

      expect(pillOf(tester), '1 of 3');
      expect(ringed(tester), [removed12]);
    },
  );

  group(
    "Given a review on the phone, two changes left in picker.dart and one in picker_test.dart, and picker.dart's code open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = ReviewPage.backend());

      testWidgets(
        "when the pill's check is tapped, "
        'then the server marks the first change reviewed, and the pill reads 1 of 2, the second change ringed.',
        (tester) async {
          await openPicker(tester, backend);

          await tapThrough(tester, check);

          expect(marksOf(backend), ['c1']);
          expect(pillOf(tester), '1 of 2');
          expect(ringed(tester), [second]);
        },
      );

      testWidgets(
        "when the pill's check is tapped, "
        'then the first change folds to its final code, its removed line gone, as by its box.',
        (tester) async {
          await openPicker(tester, backend);

          await tapThrough(tester, check);

          expect(phoneLine(removed12), findsNothing);
          expect(inPhoneCode(find.text('show diff')), findsOne);
        },
      );

      testWidgets(
        "when the pill's check is tapped twice, "
        'then picker_test.dart opens on its change, ringed, and the pill reads 1 of 1.',
        (tester) async {
          await openPicker(tester, backend);

          await tapThrough(tester, check);
          await tapThrough(tester, check);

          expect(marksOf(backend), ['c1', 'c2']);
          expect(ringed(tester), [inTest]);
          expect(pillOf(tester), '1 of 1');
        },
      );

      testWidgets(
        "when the pill's check is tapped three times, "
        'then every change is marked and the pill is gone, picker_test.dart still open.',
        (tester) async {
          await openPicker(tester, backend);

          await tapThrough(tester, check);
          await tapThrough(tester, check);
          await tapThrough(tester, check);

          expect(marksOf(backend), ['c1', 'c2', 'c3']);
          expect(reviewPill, findsNothing);
          expect(phoneText(inTest), findsOne);
        },
      );

      testWidgets(
        "when the pill's ‹ is tapped, "
        "then it goes round to the review's last change, picker_test.dart's, nothing marked.",
        (tester) async {
          await openPicker(tester, backend);

          await tapThrough(tester, before);

          expect(pillOf(tester), '3 of 3');
          expect(ringed(tester), [inTest]);
          expect(marksOf(backend), isEmpty);
        },
      );

      testWidgets("when the pill's › is tapped, "
          'then the second change is ringed, 2 of 3, nothing marked.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await tapThrough(tester, after);

        expect(pillOf(tester), '2 of 3');
        expect(ringed(tester), [second]);
        expect(marksOf(backend), isEmpty);
      });

      testWidgets("when the pill's › is tapped twice and then its ‹, "
          "then picker.dart is open again on its second change, 2 of 3.", (
        tester,
      ) async {
        await openPicker(tester, backend);

        await tapThrough(tester, after);
        await tapThrough(tester, after);
        await tapThrough(tester, before);

        expect(pillOf(tester), '2 of 3');
        expect(ringed(tester), [second]);
      });

      testWidgets("when the first change's own box is tapped, "
          'then the pill reads 1 of 2, the second change ringed.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await tapThrough(tester, phoneBoxOn(removed12));

        expect(pillOf(tester), '1 of 2');
        expect(ringed(tester), [second]);
      });

      testWidgets(
        "when both changes' own boxes are tapped, and then the pill's check, "
        'then the pill counts the one left in picker_test.dart, and its check rests, marking nothing you can’t see.',
        (tester) async {
          await openPicker(tester, backend);
          await tapThrough(tester, phoneBoxOn(removed12));
          await tapThrough(tester, phoneBoxOn(second));

          await tapThrough(tester, checkAtRest);

          expect(pillOf(tester), '1 of 1');
          expect(ringed(tester), isEmpty);
          expect(marksOf(backend), ['c1', 'c2']);
        },
      );

      testWidgets(
        "when both changes' own boxes are tapped, and then the pill's ›, "
        'then picker_test.dart opens on its change, ringed, its check back.',
        (tester) async {
          await openPicker(tester, backend);
          await tapThrough(tester, phoneBoxOn(removed12));
          await tapThrough(tester, phoneBoxOn(second));

          await tapThrough(tester, after);

          expect(ringed(tester), [inTest]);
          expect(check, findsOne);
        },
      );

      testWidgets(
        "when the pill's › is tapped, and its agent commits a change between the two, "
        'then you stand on the same change, 3 of 4 now.',
        (tester) async {
          await openPicker(tester, backend);
          await tapThrough(tester, after);

          backend.tellReview(
            ReviewPage.atThird(files: [pickerSince, testFile]),
          );
          await settle(tester);

          expect(pillOf(tester), '3 of 4');
          expect(ringed(tester), [second]);
        },
      );

      testWidgets('when Back brings its list, '
          "then the review's list has no pill.", (tester) async {
        await openPicker(tester, backend);

        await tester.binding.handlePopRoute();
        await settle(tester);

        expect(reviewList, findsOne);
        expect(reviewPill, findsNothing);
      });

      testWidgets('when a line is held, and a note opens on it, '
          "then the pill has stepped aside for its sheet.", (tester) async {
        await openPicker(tester, backend);

        await tester.longPress(phoneText(second));
        await settle(tester);

        expect(reviewSheet, findsOne);
        expect(reviewPill, findsNothing);
      });

      testWidgets(
        'when a note is begun on a line, and Back puts its sheet away, '
        'then the pill is back where you were, 1 of 3.',
        (tester) async {
          await openPicker(tester, backend);
          await tester.longPress(phoneText(second));
          await settle(tester);

          await tester.binding.handlePopRoute();
          await settle(tester);

          expect(pillOf(tester), '1 of 3');
          expect(opacityOf(tester, reviewPill), 1);
        },
      );

      testWidgets('when the keyboard rises over it, '
          'then the pill has stepped aside.', (tester) async {
        await openPicker(tester, backend);

        await raiseKeyboard(tester, 300);
        await settle(tester);

        expect(reviewPill, findsNothing);
      });

      testWidgets('when the keyboard rises over it and goes, '
          'then the pill is back.', (tester) async {
        await openPicker(tester, backend);
        await raiseKeyboard(tester, 300);
        await settle(tester);

        await lowerKeyboard(tester, 300);
        await settle(tester);

        expect(opacityOf(tester, reviewPill), 1);
      });

      testWidgets('when the keyboard rises over it, '
          'then midway the pill is fading out, still reading 1 of 3.', (
        tester,
      ) async {
        await openPicker(tester, backend);

        await raiseKeyboard(tester, 300, steps: 1);
        await tester.pump(midMotion);

        expect(opacityOf(tester, reviewPill), inExclusiveRange(0, 1));
        expect(pillOf(tester), '1 of 3');
      });

      testWidgets("when the pill's check is tapped until nothing is left, "
          'then midway the pill is fading out as it last read, 1 of 1.', (
        tester,
      ) async {
        await openPicker(tester, backend);
        await tapThrough(tester, check);
        await tapThrough(tester, check);

        await tester.tap(check);
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        expect(opacityOf(tester, reviewPill), inExclusiveRange(0, 1));
        expect(pillOf(tester), '1 of 1');
      });

      testWidgets(
        'when the pill takes you to picker_test.dart, '
        "then midway its code is fading in over picker.dart's (motion.md: another view fades in).",
        (tester) async {
          await openPicker(tester, backend);

          await tester.tap(before);
          await tester.pump();
          await tester.pump(midMotion);

          expect(phoneCode, findsExactly(2));
          expect(opacityOf(tester, phoneText(inTest)), inExclusiveRange(0, 1));
        },
      );

      testWidgets('when the pill takes you to picker_test.dart, '
          "then within motion.md's limit its code stands alone.", (
        tester,
      ) async {
        await openPicker(tester, backend);

        await tester.tap(before);
        await tester.pump();
        await tester.pump(motionLimit);

        expect(phoneCode, findsOne);
        expect(opacityOf(tester, phoneText(inTest)), 1);
      });

      testWidgets('when a screen reader taps ›, '
          'then it hears where you are now, 2 of 3.', (tester) async {
        await openPicker(tester, backend);

        await doByName(tester, 'Next change');

        final live = [
          for (final node in screenReaderNodes())
            if (node.flagsCollection.isLiveRegion) node.label,
        ];
        expect(live, ['2 of 3']);
      });
    },
  );

  testWidgets(
    "Given a review on the phone, one change left in all of it, and its file's code open, "
    "when the pill's › is tapped, "
    'then it stays on that change, 1 of 1.',
    (tester) async {
      await openPicker(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: const [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [ReviewPage.keepChange],
              ),
            ],
          ),
        ),
      );

      await tapThrough(tester, after);

      expect(pillOf(tester), '1 of 1');
      expect(ringed(tester), [second]);
    },
  );

  testWidgets(
    "Given a review on the phone, a generated file between picker.dart and its test, and picker.dart's code open on its second change, "
    "when the pill's › is tapped, "
    "then it goes to the test's, 3 of 3, the generated file passed by.",
    (tester) async {
      await openPicker(
        tester,
        ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: const [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [ReviewPage.pickChange, ReviewPage.keepChange],
              ),
              ReviewFile(
                path: 'lib/picker.g.dart',
                generated: true,
                changes: [
                  ReviewChange(
                    id: 'g1',
                    newStart: 1,
                    newCount: 1,
                    commits: [ReviewPage.second],
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 1,
                        text: 'generated();',
                        commit: ReviewPage.second,
                      ),
                    ],
                  ),
                ],
              ),
              testFile,
            ],
          ),
        ),
      );
      await tapThrough(tester, after);

      await tapThrough(tester, after);

      expect(pillOf(tester), '3 of 3');
      expect(ringed(tester), [inTest]);
    },
  );

  group(
    "Given a review on the phone, two changes left in picker.dart and two in picker_test.dart, and picker.dart's code open,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = ReviewPage.backend(
          review: ReviewPage.reviewOf(
            files: const [
              ReviewFile(
                path: ReviewPage.picker,
                changes: [ReviewPage.pickChange, ReviewPage.keepChange],
              ),
              ReviewFile(
                path: ReviewPage.pickerTest,
                changes: [
                  ReviewPage.testChange,
                  ReviewChange(
                    id: 'c5',
                    oldStart: 17,
                    newStart: 20,
                    newCount: 1,
                    commits: [ReviewPage.second],
                    lines: [
                      ReviewLine(
                        kind: ReviewLineKind.added,
                        newLine: 20,
                        text: laterInTest,
                        commit: ReviewPage.second,
                      ),
                    ],
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      testWidgets(
        "when both of picker.dart's changes are checked by their boxes, and then the pill's › is tapped, "
        'then picker_test.dart opens on its first change, ringed, 1 of 2.',
        (tester) async {
          await openPicker(tester, backend);
          await tapThrough(tester, phoneBoxOn(removed12));
          await tapThrough(tester, phoneBoxOn(second));

          await tapThrough(tester, after);

          expect(ringed(tester), [inTest]);
          expect(pillOf(tester), '1 of 2');
        },
      );

      testWidgets(
        "when both of picker.dart's changes are checked by their boxes, and then the pill's ‹ is tapped, "
        'then picker_test.dart opens on its last change, ringed, 2 of 2.',
        (tester) async {
          await openPicker(tester, backend);
          await tapThrough(tester, phoneBoxOn(removed12));
          await tapThrough(tester, phoneBoxOn(second));

          await tapThrough(tester, before);

          expect(ringed(tester), [laterInTest]);
          expect(pillOf(tester), '2 of 2');
        },
      );
    },
  );

  testWidgets(
    'Given a review on the phone, All changes open, two changes left in picker.dart and one in picker_test.dart, '
    "when the pill's › is tapped twice, "
    'then it stands on the last, 3 of 3, All changes still open.',
    (tester) async {
      await openReviewOnPhone(tester, ReviewPage.backend());
      await tester.tap(inReviewList(find.text('Commits')));
      await settle(tester);
      await tapThrough(tester, inReviewList(find.text('All changes')));

      await tapThrough(tester, after);
      await tapThrough(tester, after);

      expect(pillOf(tester), '3 of 3');
      expect(
        inPhoneCode(find.byType(ReviewHeadRow, skipOffstage: false)),
        findsWidgets,
      );
    },
  );

  testWidgets(
    "Given a review on the phone, its long lines not wrapped, and picker.dart's code scrolled sideways, "
    'when the pill takes you to picker_test.dart, '
    'then its lines stand from their start, where they stood before that scroll.',
    (tester) async {
      await openPicker(tester, ReviewPage.backend());
      await tapThrough(tester, reviewWrap);
      await tapThrough(tester, before);
      final start = tester.getTopLeft(phoneText(inTest)).dx;
      await tapThrough(tester, after);
      final unscrolled = tester.getTopLeft(phoneText(removed12)).dx;
      await tester.drag(phoneCode, const Offset(-60, 0));
      await settle(tester);
      final scrolled = tester.getTopLeft(phoneText(removed12)).dx;

      await tapThrough(tester, before);

      expect(scrolled, lessThan(unscrolled));
      expect(tester.getTopLeft(phoneText(inTest)).dx, start);
    },
  );

  testWidgets(
    "Given a review on the phone, its text at the phone's largest, on a small screen, "
    "when picker.dart's code opens, "
    'then ‹, where you are, › and the check stand in a row in the pill, whole and apart, the pill inside the screen.',
    (tester) async {
      setTextScale(tester, largestText);

      await openPicker(
        tester,
        ReviewPage.backend(),
        size: const Size(360, 640),
      );

      final pill = tester.getRect(reviewPill);
      final parts = [
        glyphIn(tester, before),
        wordsIn(tester),
        glyphIn(tester, after),
        glyphIn(tester, check),
      ];
      expect(
        [
          for (final (at, part) in parts.skip(1).indexed)
            parts[at].right <= part.left,
        ],
        [true, true, true],
      );
      expect(parts.every((part) => holds(pill, part)), isTrue);
      expect(holds(Offset.zero & const Size(360, 640), pill), isTrue);
    },
  );

  testWidgets('Given a review on the phone turned on its side, '
      "when picker.dart's code opens, "
      "then the pill stands whole over the code's foot, at its middle.", (
    tester,
  ) async {
    await openPicker(tester, ReviewPage.backend(), size: phoneSideways);

    final code = tester.getRect(phoneCode);
    final pill = tester.getRect(reviewPill);
    expect(holds(code, pill), isTrue);
    expect(pill.center.dx, moreOrLessEquals(code.center.dx, epsilon: 1));
  });

  testWidgets("Given a review on a small phone, and picker.dart's code open, "
      'when its code is taken to its foot, '
      'then its last line stands clear of the pill.', (tester) async {
    await openPicker(tester, ReviewPage.backend(), size: const Size(360, 640));

    codeScrollIn(tester, phoneCode).jumpTo(codeFootIn(tester, phoneCode));
    await settle(tester);

    expect(
      tester.getRect(phoneText('    _keep(model);')).bottom,
      lessThanOrEqualTo(tester.getRect(reviewPill).top),
    );
  });

  testWidgets(
    "Given a review on the phone, reduced motion, and picker.dart's code open, "
    'when the pill takes you to picker_test.dart, '
    'then the next frame shows its code alone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openPicker(tester, ReviewPage.backend());

      await tester.tap(before);
      await tester.pump();
      await tester.pump();

      expect(phoneCode, findsOne);
      expect(phoneText(inTest), findsOne);
      expect(moving(tester), isFalse);
    },
  );
}
