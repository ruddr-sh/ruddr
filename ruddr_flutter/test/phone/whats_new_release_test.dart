import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart' show RestLine;

import '../support/motion.dart';
import '../support/release_fixtures.dart';
import '../support/selection.dart' show paragraphOf;
import '../support/semantics.dart';
import '../support/system.dart';
import '../shell/changes_in_view_test.dart' show builtWithinView;
import '../shell/whats_new_test.dart' show inOrder;
import 'whats_new_test.dart' show startWith, tapWhatsNewInMachine;

/// Where the system's bar ends, which a sheet grown to the screen's top
/// stands under.
double _screensTop(WidgetTester tester) =>
    MediaQuery.paddingOf(tester.element(releaseSheet)).top;

/// Whether the sheet shows [words] whole on one line.
bool onOneLine(WidgetTester tester, String words) {
  final drawn = paragraphOf(tester, inSheet(words));
  return drawn.size.width >= drawn.getMaxIntrinsicWidth(double.infinity) - 0.5;
}

// What a release shows on the phone (A411; changelog.md, *Releases*; design
// page 107, *On the phone*): the desktop's What's new and Changes, in the
// sheet that rises after an update.
void main() {
  readsSemantics();

  group(
    'Given a phone that ran 1.0.0, starting on 1.1.0, which has five lines, one of them the desktop\'s alone, and 74 changes besides,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: [...PageReleases.v110, ...PageReleases.v100],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.android,
        );
      });

      testWidgets(
        'when it starts, '
        "then What's new shows the other four lines, in the order they were written, over 75 smaller changes, folded.",
        (tester) async {
          await startWith(tester, changes);

          expect(linesIn(tester), [
            PageReleases.tests,
            PageReleases.goal,
            PageReleases.answer,
            PageReleases.back,
          ]);
          expect(
            inOrder(tester, [
              inSheet(PageReleases.back),
              inSheet('75 smaller changes'),
            ]),
            isTrue,
          );
        },
      );

      testWidgets(
        "when the rest's line is tapped, "
        "then the desktop's line comes first under it, before the new changes.",
        (tester) async {
          await startWith(tester, changes);

          await tester.tap(inSheet('75 smaller changes'));
          await settle(tester);

          expect(
            inOrder(tester, [
              inSheet('75 smaller changes'),
              inSheet(PageReleases.keys),
              inSheet(PageReleases.reopens),
            ]),
            isTrue,
          );
        },
      );

      testWidgets(
        'when All changes is tapped, '
        'then Changes has a node for 1.1.0 and one for 1.0.0, 75 smaller changes folded in the first.',
        (tester) async {
          await startWith(tester, changes);

          await tester.tap(inSheet('All changes'));
          await settle(tester);

          expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
          expect(
            inOrder(tester, [
              inSheet('1.1.0'),
              inSheet('75 smaller changes'),
              inSheet('1.0.0'),
              inSheet(PageReleases.first),
            ]),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given a phone that ran 1.0.0, starting on 1.1.0, whose rest is one change for every device and one for Windows alone,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: [
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 3),
              lines: [entry('feat', 'Shows a map.')],
              rest: [
                entry('fix', 'Keeps the map sharp.'),
                entry('fix', 'Keeps its place by the clock.', only: 'windows'),
              ],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.android,
        );
      });

      testWidgets("when the rest's line, which counts one, is tapped, "
          'then the change for every device opens alone.', (tester) async {
        await startWith(tester, changes);

        await tester.tap(inSheet('1 smaller change'));
        await settle(tester);

        expect(linesIn(tester), ['Shows a map.', 'Keeps the map sharp.']);
      });

      group("when the rest's line is tapped,", () {
        late double stood, midway, grown;
        late ({double line, double foot}) before, after;
        late Duration moved;

        Future<void> tapRest(WidgetTester tester) async {
          double top() => tester.getTopLeft(releaseSheet).dy;
          // From the sheet's own top and foot, which move as it grows.
          ({double line, double foot}) read() {
            final sheet = tester.getRect(releaseSheet);
            return (
              line:
                  tester.getTopLeft(inSheet('1 smaller change')).dy - sheet.top,
              foot: sheet.bottom - tester.getBottomLeft(inSheet('Close')).dy,
            );
          }

          await startWith(tester, changes);
          stood = top();
          before = read();
          await tester.tap(inSheet('1 smaller change'));
          await tester.pump();
          await tester.pump(midMotion);
          midway = top();
          moved = await settle(tester);
          grown = top();
          after = read();
        }

        testWidgets(
          "then the sheet grows to the screen's top, lying between halfway.",
          (tester) async {
            await tapRest(tester);

            expect(grown, _screensTop(tester));
            expect(midway, inExclusiveRange(grown, stood));
          },
        );

        testWidgets(
          "then the line stays where it was under the sheet's top, and Close where it was over its foot.",
          (tester) async {
            await tapRest(tester);

            expect(after.line, moreOrLessEquals(before.line, epsilon: .01));
            expect(after.foot, moreOrLessEquals(before.foot, epsilon: .01));
          },
        );

        testWidgets("then the sheet settles within motion.md's limit.", (
          tester,
        ) async {
          await tapRest(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
        });
      });

      testWidgets('under reduced motion, '
          "when the rest's line is tapped, "
          "then the sheet stands at the screen's top in one frame.", (
        tester,
      ) async {
        setReducedMotion(tester);
        await startWith(tester, changes);

        await tester.tap(inSheet('1 smaller change'));
        await tester.pump();
        final first = tester.getTopLeft(releaseSheet).dy;
        await settle(tester);

        expect(
          (first: first, last: tester.getTopLeft(releaseSheet).dy),
          (first: _screensTop(tester), last: _screensTop(tester)),
        );
      });

      testWidgets("when the rest's line is tapped, and then Close, "
          'then the sheet goes back down, leaving Home.', (tester) async {
        await startWith(tester, changes);
        await tester.tap(inSheet('1 smaller change'));
        await settle(tester);

        await tester.tap(inSheet('Close'));
        await settle(tester);

        expect(releaseSheet, findsNothing);
        expect(find.byType(Home), findsOneWidget);
      });
    },
  );

  group('Given a phone started again on 1.1.0, the last build it ran,', () {
    late KnownChanges changes;

    setUp(() async {
      changes = await startedAs(
        'b110',
        carries: [...PageReleases.v110, ...PageReleases.v100],
        ran: {
          'b100': PageReleases.v100,
          'b110': [...PageReleases.v110, ...PageReleases.v100],
        },
        platform: TargetPlatform.android,
      );
    });

    testWidgets('when it starts, '
        "then no What's new shows.", (tester) async {
      await startWith(tester, changes);

      expect(releaseSheet, findsNothing);
    });

    testWidgets(
      "when Changes is opened from Machine's sheet, with the server on 1.0.1, "
      'then its head says that the server runs 1.0.1, beside Ruddr 1.1.0.',
      (tester) async {
        await startWith(
          tester,
          changes,
          backend: serverOn('1.0.1', change: 'Keeps its log short.'),
        );

        await tapWhatsNewInMachine(tester);
        await tester.tap(inSheet('All changes'));
        await settle(tester);

        expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
        expect(inSheet('the server runs 1.0.1'), findsOneWidget);
      },
    );

    testWidgets(
      "when Changes is opened from Machine's sheet, with the server on 1.0.1, "
      'then its head shows Ruddr 1.1.0 and what the server runs each whole on a line, neither cut nor broken.',
      (tester) async {
        await startWith(
          tester,
          changes,
          backend: serverOn('1.0.1', change: 'Keeps its log short.'),
        );

        await tapWhatsNewInMachine(tester);
        await tester.tap(inSheet('All changes'));
        await settle(tester);

        expect(
          (
            ruddr: onOneLine(tester, 'Ruddr 1.1.0'),
            server: onOneLine(tester, 'the server runs 1.0.1'),
          ),
          (ruddr: true, server: true),
        );
      },
    );

    testWidgets(
      "when Changes is opened from Machine's sheet, with the server on 1.1.0 too, "
      'then its head names Ruddr 1.1.0 alone.',
      (tester) async {
        await startWith(
          tester,
          changes,
          backend: serverOn('1.1.0', change: 'Keeps its log short.'),
        );

        await tapWhatsNewInMachine(tester);
        await tester.tap(inSheet('All changes'));
        await settle(tester);

        expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
        expect(
          find.descendant(
            of: releaseSheet,
            matching: find.textContaining('the server runs'),
          ),
          findsNothing,
        );
      },
    );

    testWidgets("when What's new is tapped in Machine's sheet, "
        'then it shows 1.1.0 with its rest folded, and not 1.0.0.', (
      tester,
    ) async {
      await startWith(tester, changes);

      await tapWhatsNewInMachine(tester);

      expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
      expect(inSheet('75 smaller changes'), findsOneWidget);
      expect(inSheet(PageReleases.first), findsNothing);
    });
  });

  group('Given a phone that ran no build, starting on 1.1.0,', () {
    late KnownChanges changes;

    setUp(() async {
      changes = await startedAs(
        'b110',
        carries: [...PageReleases.v110, ...PageReleases.v100],
        ran: {},
        platform: TargetPlatform.android,
      );
    });

    testWidgets('when it starts, '
        "then no What's new shows.", (tester) async {
      await startWith(tester, changes);

      expect(releaseSheet, findsNothing);
    });
  });

  group(
    'Given a phone that ran 1.0.0, starting on 1.2.0, with 1.1.0 between them, each with one change besides its line,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b120',
          carries: [
            ...release(
              '1.2.0',
              on: DateTime(2026, 11, 5),
              lines: [entry('feat', 'Shows a globe.')],
              rest: [entry('fix', 'Fixes a pole.')],
            ),
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 3),
              lines: [entry('feat', 'Shows a map.')],
              rest: [entry('fix', 'Fixes a tile.')],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.android,
        );
      });

      testWidgets(
        'when it starts, '
        "then What's new has a node for 1.2.0 and for 1.1.0, the newest first, each with its line and its rest folded, and none for 1.0.0.",
        (tester) async {
          await startWith(tester, changes);

          expect(linesIn(tester), ['Shows a globe.', 'Shows a map.']);
          expect(
            inOrder(tester, [
              inSheet('1.2.0'),
              inSheet('Shows a globe.'),
              inSheet('1.1.0'),
              inSheet('Shows a map.'),
            ]),
            isTrue,
          );
          expect(inSheet('1 smaller change'), findsNWidgets(2));
          expect(inSheet('1.0.0'), findsNothing);
        },
      );
    },
  );

  group(
    'Given a phone that ran 1.0.0, starting on 1.1.0, which has ten lines and no change besides,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: [
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 3),
              lines: [
                for (var n = 0; n < 10; n++) entry('feat', 'Draws map $n.'),
              ],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.android,
        );
      });

      testWidgets('when it starts, '
          "then What's new shows all ten, with no line for a rest.", (
        tester,
      ) async {
        await startWith(tester, changes);

        expect(linesIn(tester), [for (var n = 0; n < 10; n++) 'Draws map $n.']);
        expect(find.byType(RestLine), findsNothing);
      });
    },
  );

  group(
    'Given a phone that first ran 1.0.0, a release for Windows alone, starting on 1.1.0,',
    () {
      late KnownChanges changes;

      setUp(() async {
        final first = release(
          '1.0.0',
          on: DateTime(2026, 11, 3),
          lines: [
            entry('fix', 'Keeps the window on Windows.', only: 'windows'),
          ],
        );
        changes = await startedAs(
          'b110',
          carries: [
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 5),
              lines: [entry('feat', 'Shows a map.')],
            ),
            ...first,
          ],
          ran: {'b100': first},
          platform: TargetPlatform.android,
        );
      });

      testWidgets('when it starts, '
          "then What's new shows 1.1.0.", (tester) async {
        await startWith(tester, changes);

        expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
        expect(linesIn(tester), ['Shows a map.']);
      });
    },
  );

  group(
    'Given a phone that ran 1.0.0, starting on 1.1.0, out on Nov 3, whose lines are for Windows alone and whose rest landed on Oct 20,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: [
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 3),
              lines: [
                entry('feat', 'Snaps the window on Windows.', only: 'windows'),
              ],
              rest: [
                entry(
                  'fix',
                  'Keeps the map sharp.',
                  landed: DateTime(2026, 10, 20),
                ),
              ],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.android,
        );
      });

      testWidgets('when it starts, '
          "then 1.1.0's node says Nov 3, over its one smaller change.", (
        tester,
      ) async {
        await startWith(tester, changes);

        expect(
          inOrder(tester, [inSheet('Nov 3'), inSheet('1 smaller change')]),
          isTrue,
        );
        expect(inSheet('Oct 20'), findsNothing);
      });
    },
  );

  group(
    'Given a phone that ran 1.0.0, starting on 1.1.0, whose rest is 500 changes,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: [
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 3),
              lines: [entry('feat', 'Shows a map.')],
              rest: [
                for (var n = 0; n < 500; n++) entry('fix', 'Fixes tile $n.'),
              ],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.android,
        );
      });

      testWidgets(
        "when the rest's line is tapped, "
        'then each frame builds only the changes in view and a little past it.',
        (tester) async {
          await startWith(tester, changes);

          await tester.tap(inSheet('500 smaller changes'));
          await tester.pump();
          final built = await eachFrame(
            tester,
            motionLimit,
            () => linesIn(tester).length,
          );

          expect(linesIn(tester).take(2), ['Shows a map.', 'Fixes tile 0.']);
          expect(builtWithinView(tester), isTrue);
          expect(built, everyElement(lessThan(60)));
        },
      );
    },
  );
}
