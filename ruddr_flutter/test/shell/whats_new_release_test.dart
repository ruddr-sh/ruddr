import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/change.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/whats_new.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/buttons.dart' show paletteOf;
import '../support/keys.dart' show pressKey;
import '../support/motion.dart';
import '../support/release_fixtures.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;
import 'changes_in_view_test.dart' show builtWithinView, changesScroll;
import 'whats_new_test.dart' show appName, inOrder, startWith;

// What's new and Changes on a release (changelog.md, *Releases*; design page
// 107): its own lines in sight, the rest folded under them, and a node for
// each release.

/// A release's one line and its rest of three, a fix, a new one and a faster
/// one, as the build of 1.1.0 carries them, over 1.0.0.
final _small = [
  ...release(
    '1.1.0',
    on: DateTime(2026, 11, 3),
    lines: [entry('feat', 'Shows a map.')],
    rest: [
      entry('fix', 'Fixes a tile.'),
      entry('feat', 'Adds a legend.'),
      entry('perf', 'Draws tiles sooner.'),
    ],
  ),
  ...PageReleases.v100,
];

/// Starts the app on [changes] with a server that runs [version], whose own
/// list names [change].
Future<void> _startBeside(
  WidgetTester tester,
  KnownChanges changes, {
  required String version,
  required String change,
}) => startWith(tester, changes, backend: serverOn(version, change: change));

/// Closes the sheet.
Future<void> _close(WidgetTester tester) async {
  await tester.tap(inSheet('Close'));
  await settle(tester);
}

/// Opens Changes from the app's name.
Future<void> _openChanges(WidgetTester tester) async {
  await tester.tap(appName);
  await settle(tester);
}

void main() {
  group(
    'Given a desktop that ran 1.0.0 and 1.0.1, starting on 1.1.0, which has five lines and 74 changes besides,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: [
            ...PageReleases.v110,
            ...PageReleases.v101,
            ...PageReleases.v100,
          ],
          ran: {
            'b100': PageReleases.v100,
            'b101': [...PageReleases.v101, ...PageReleases.v100],
          },
          platform: TargetPlatform.windows,
        );
      });

      testWidgets(
        'when it starts, '
        "then What's new names Ruddr 1.1.0 in its head, over 1.1.0's node, which names its day.",
        (tester) async {
          await startWith(tester, changes);

          expect(
            inOrder(tester, [
              inSheet("What's new"),
              inSheet('1.1.0'),
              inSheet(PageReleases.tests),
            ]),
            isTrue,
          );
          expect(
            tester.getCenter(inSheet('Ruddr 1.1.0')).dy,
            closeTo(tester.getCenter(inSheet("What's new")).dy, 4),
          );
          expect(inSheet('Nov 3'), findsOneWidget);
        },
      );

      testWidgets(
        'when it starts, '
        "then What's new holds 1.1.0's lines alone, in the order they were written, and its rest folded under them, by its count.",
        (tester) async {
          await startWith(tester, changes);

          expect(linesIn(tester), [
            PageReleases.tests,
            PageReleases.goal,
            PageReleases.answer,
            PageReleases.keys,
            PageReleases.back,
          ]);
          expect(
            inOrder(tester, [
              inSheet(PageReleases.back),
              inSheet('74 smaller changes'),
              inSheet('All changes'),
            ]),
            isTrue,
          );
        },
      );

      testWidgets(
        'when All changes is clicked, '
        'then Changes has a node for each release, the newest first, down to 1.0.0, each with its lines and its rest folded.',
        (tester) async {
          await startWith(tester, changes);

          await tester.tap(inSheet('All changes'));
          await settle(tester);

          expect(
            inOrder(tester, [
              inSheet('1.1.0'),
              inSheet('74 smaller changes'),
              inSheet('1.0.1'),
              inSheet(PageReleases.place),
              inSheet('2 smaller changes'),
              inSheet('1.0.0'),
              inSheet(PageReleases.first),
            ]),
            isTrue,
          );
          expect(find.byType(RestLine), findsNWidgets(2));
        },
      );
    },
  );

  group(
    'Given a desktop that ran 1.0.0, starting on 1.1.0, whose rest is a fix, a new change and a faster one,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: _small,
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.windows,
        );
      });

      testWidgets(
        "when the rest's line is clicked, "
        'then its changes stand under it, the new first, then the fixed and the faster.',
        (tester) async {
          await startWith(tester, changes);

          await tester.tap(inSheet('3 smaller changes'));
          await settle(tester);

          expect(linesIn(tester), [
            'Shows a map.',
            'Adds a legend.',
            'Fixes a tile.',
            'Draws tiles sooner.',
          ]);
          expect(
            inOrder(tester, [
              inSheet('3 smaller changes'),
              inSheet('Adds a legend.'),
            ]),
            isTrue,
          );
        },
      );

      group("when the rest's line is clicked,", () {
        late ({Rect sheet, Rect line}) before, midway, after;
        late Duration moved;

        Future<void> clickRest(WidgetTester tester) async {
          ({Rect sheet, Rect line}) read() => (
            sheet: tester.getRect(releaseSheet),
            line: tester.getRect(inSheet('3 smaller changes')),
          );
          await startWith(tester, changes);
          before = read();
          await tester.tap(inSheet('3 smaller changes'));
          await tester.pump();
          await tester.pump(midMotion);
          midway = read();
          moved = await settle(tester);
          after = read();
        }

        testWidgets('then that line stays where it was, the whole way.', (
          tester,
        ) async {
          await clickRest(tester);

          expect((midway.line, after.line), (before.line, before.line));
        });

        testWidgets(
          'then the sheet keeps its top and grows down, lying between halfway.',
          (tester) async {
            await clickRest(tester);

            expect(
              (midway.sheet.top, after.sheet.top),
              (before.sheet.top, before.sheet.top),
            );
            expect(midway.sheet.height, greaterThan(before.sheet.height));
            expect(midway.sheet.height, lessThan(after.sheet.height));
          },
        );

        testWidgets("then the sheet settles within motion.md's limit.", (
          tester,
        ) async {
          await clickRest(tester);

          expect(moved, lessThanOrEqualTo(motionLimit));
        });
      });

      testWidgets('under reduced motion, '
          "when the rest's line is clicked, "
          'then the sheet reaches its height in one frame.', (tester) async {
        setReducedMotion(tester);
        await startWith(tester, changes);
        final closed = tester.getRect(releaseSheet);

        await tester.tap(inSheet('3 smaller changes'));
        await tester.pump();
        final first = tester.getRect(releaseSheet);
        await settle(tester);

        expect(first, tester.getRect(releaseSheet));
        expect(first.height, greaterThan(closed.height));
      });

      testWidgets("when the rest's line is clicked twice, "
          'then its changes are folded again, the sheet as it was.', (
        tester,
      ) async {
        await startWith(tester, changes);
        final before = tester.getRect(releaseSheet);

        await tester.tap(inSheet('3 smaller changes'));
        await settle(tester);
        final opened = linesIn(tester).length;
        await tester.tap(inSheet('3 smaller changes'));
        await settle(tester);

        expect(opened, 4);
        expect(linesIn(tester), ['Shows a map.']);
        expect(tester.getRect(releaseSheet), before);
      });

      testWidgets("when the rest's chevron is clicked, "
          'then its changes open.', (tester) async {
        await startWith(tester, changes);
        final line = tester.getRect(inSheet('3 smaller changes'));

        await tester.tapAt(line.centerLeft.translate(-16, 0));
        await settle(tester);

        expect(linesIn(tester), contains('Adds a legend.'));
      });

      testWidgets(
        "when its rest is opened, the sheet closed, and Changes opened from the app's name, "
        'then the rest is folded.',
        (tester) async {
          await startWith(tester, changes);
          await tester.tap(inSheet('3 smaller changes'));
          await settle(tester);
          final opened = linesIn(tester).length;

          await _close(tester);
          await _openChanges(tester);

          expect(opened, 4);
          expect(linesIn(tester), ['Shows a map.', PageReleases.first]);
        },
      );

      testWidgets('when its rest is opened and All changes clicked, '
          'then Changes has the rest folded.', (tester) async {
        await startWith(tester, changes);
        await tester.tap(inSheet('3 smaller changes'));
        await settle(tester);
        final opened = linesIn(tester).length;

        await tester.tap(inSheet('All changes'));
        await settle(tester);

        expect(opened, 4);
        expect(linesIn(tester), ['Shows a map.', PageReleases.first]);
      });

      testWidgets('when Tab and Enter are pressed, '
          "then the rest's changes open.", (tester) async {
        await startWith(tester, changes);

        await pressKey(tester, LogicalKeyboardKey.tab);
        await pressKey(tester, LogicalKeyboardKey.enter);
        await settle(tester);

        expect(linesIn(tester), contains('Adds a legend.'));
      });

      testWidgets('when Tab is pressed and Space twice, '
          "then the rest's changes are folded again.", (tester) async {
        await startWith(tester, changes);

        await pressKey(tester, LogicalKeyboardKey.tab);
        await pressKey(tester, LogicalKeyboardKey.space);
        await settle(tester);
        final opened = linesIn(tester).length;
        await pressKey(tester, LogicalKeyboardKey.space);
        await settle(tester);

        expect(opened, 4);
        expect(linesIn(tester), ['Shows a map.']);
      });

      testWidgets('when Tab is pressed, '
          "then the rest's words are in full ink, as under the pointer.", (
        tester,
      ) async {
        await startWith(tester, changes);
        final line = inSheet('3 smaller changes');
        final resting = tester.widget<Text>(line).style?.color;

        await pressKey(tester, LogicalKeyboardKey.tab);
        await settle(tester);

        final palette = paletteOf(tester, line);
        expect(
          (resting, tester.widget<Text>(line).style?.color),
          (palette.ink3, palette.ink),
        );
      });

      testWidgets("when the pointer rests on the rest's line, "
          'then its words are in full ink.', (tester) async {
        await startWith(tester, changes);
        final line = inSheet('3 smaller changes');

        await restOn(tester, line);
        await settle(tester);

        expect(
          tester.widget<Text>(line).style?.color,
          paletteOf(tester, line).ink,
        );
      });

      testWidgets(
        "when the rest's line is clicked, "
        'then a screen reader hears that it was folded, then that it is open.',
        (tester) async {
          final semantics = tester.ensureSemantics();
          await startWith(tester, changes);
          final line = find.bySemanticsLabel('3 smaller changes');
          final folded = tester.getSemantics(line);
          final wasFolded = isSemantics(
            isButton: true,
            hasExpandedState: true,
            isExpanded: false,
          ).matches(folded, {});

          await tester.tap(inSheet('3 smaller changes'));
          await settle(tester);

          expect(wasFolded, isTrue);
          expect(
            tester.getSemantics(line),
            isSemantics(
              isButton: true,
              hasExpandedState: true,
              isExpanded: true,
            ),
          );
          semantics.dispose();
        },
      );
    },
  );

  group(
    'Given a desktop that ran 1.0.0, starting on 1.1.0, whose 40 lines are more than the sheet shows,',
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
                for (var n = 0; n < 40; n++) entry('feat', 'Draws map $n.'),
              ],
              rest: [
                for (var n = 0; n < 30; n++) entry('fix', 'Fixes tile $n.'),
              ],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.windows,
        );
      });

      testWidgets(
        "when What's new is scrolled to the rest's line and that line clicked, "
        'then it stays where it was.',
        (tester) async {
          await startWith(tester, changes);
          final line = inSheet('30 smaller changes');
          await tester.scrollUntilVisible(
            line,
            300,
            scrollable: changesScroll,
            maxScrolls: 40,
          );
          await settle(tester);
          final before = tester.getRect(line);

          await tester.tap(line);
          await settle(tester);

          expect(tester.getRect(line), before);
        },
      );

      testWidgets(
        "when Page Down is pressed until What's new is at its end, then Tab, Enter and Page Down, "
        "then the rest's changes stand open under its line.",
        (tester) async {
          await startWith(tester, changes);
          final timeline = tester.state<ScrollableState>(changesScroll);
          final built = find.byType(RestLine).evaluate().length;

          for (var page = 0; timeline.position.extentAfter > 0; page++) {
            if (page == 20) throw StateError('Page Down never reached its end');
            await pressKey(tester, LogicalKeyboardKey.pageDown);
            await settle(tester);
          }
          await pressKey(tester, LogicalKeyboardKey.tab);
          await pressKey(tester, LogicalKeyboardKey.enter);
          await settle(tester);
          await pressKey(tester, LogicalKeyboardKey.pageDown);
          await settle(tester);

          expect(built, 0);
          expect(linesIn(tester), contains('Fixes tile 9.'));
        },
      );

      testWidgets(
        "when What's new is scrolled to the rest's line, that line clicked, and the sheet scrolled on, "
        'then the changes follow that line.',
        (tester) async {
          await startWith(tester, changes);
          final line = inSheet('30 smaller changes');
          await tester.scrollUntilVisible(
            line,
            300,
            scrollable: changesScroll,
            maxScrolls: 40,
          );
          await settle(tester);

          await tester.tap(line);
          await settle(tester);
          await tester.drag(changesScroll, const Offset(0, -200));
          await settle(tester);

          expect(
            inOrder(tester, [
              inSheet('Draws map 39.'),
              line,
              inSheet('Fixes tile 0.'),
            ]),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given a desktop that ran 1.0.0, starting on 1.1.0, which has ten lines and no change besides,',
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
          platform: TargetPlatform.windows,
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
    'Given a desktop that ran 1.0.0, starting on 1.2.0, with 1.1.0 between them, each with one change besides its line,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b120',
          carries: [
            ...release(
              '1.2.0',
              on: DateTime(2026, 11, 5),
              lines: [entry('feat', 'Shows a map.')],
              rest: [entry('fix', 'Fixes a tile.')],
            ),
            ...release(
              '1.1.0',
              on: DateTime(2026, 11, 3),
              lines: [entry('feat', 'Shows a table.')],
              rest: [entry('fix', 'Fixes a row.')],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.windows,
        );
      });

      testWidgets(
        'when it starts, '
        "then What's new names Ruddr 1.2.0 and has a node for 1.2.0 and for 1.1.0, the newest first, each with its line and its one smaller change, and none for 1.0.0.",
        (tester) async {
          await startWith(tester, changes);

          final rests = inSheet('1 smaller change');
          expect(inSheet('Ruddr 1.2.0'), findsOneWidget);
          expect(rests, findsNWidgets(2));
          expect(
            inOrder(tester, [
              inSheet('1.2.0'),
              inSheet('Shows a map.'),
              rests.first,
              inSheet('1.1.0'),
              inSheet('Shows a table.'),
              rests.last,
            ]),
            isTrue,
          );
          expect(inSheet('1.0.0'), findsNothing);
        },
      );

      testWidgets("when 1.1.0's rest is clicked, "
          'then its change opens, and the one of 1.2.0 stays folded.', (
        tester,
      ) async {
        await startWith(tester, changes);

        await tester.tap(inSheet('1 smaller change').last);
        await settle(tester);

        expect(linesIn(tester), [
          'Shows a map.',
          'Shows a table.',
          'Fixes a row.',
        ]);
      });
    },
  );

  group('Given a desktop that ran no build, starting on 1.1.0,', () {
    late KnownChanges changes;

    setUp(() async {
      changes = await startedAs(
        'b110',
        carries: _small,
        ran: {},
        platform: TargetPlatform.windows,
      );
    });

    testWidgets('when it starts, '
        "then no What's new shows.", (tester) async {
      await startWith(tester, changes);

      expect(releaseSheet, findsNothing);
    });
  });

  group('Given a desktop started again on 1.1.0, the last build it ran,', () {
    late KnownChanges changes;

    setUp(() async {
      changes = await startedAs(
        'b110',
        carries: _small,
        ran: {'b100': PageReleases.v100, 'b110': _small},
        platform: TargetPlatform.windows,
      );
    });

    testWidgets('when it starts, '
        "then no What's new shows.", (tester) async {
      await startWith(tester, changes);

      expect(releaseSheet, findsNothing);
    });

    testWidgets(
      "when the app's name is clicked, "
      "then Changes' head names Ruddr 1.1.0, and no server's version with a server that doesn't say what it runs.",
      (tester) async {
        await startWith(tester, changes);

        await _openChanges(tester);

        expect(inSheet('Changes'), findsOneWidget);
        expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
        expect(find.textContaining('the server runs'), findsNothing);
      },
    );

    testWidgets(
      "when the app's name is clicked, with the server on 1.0.1, "
      "then Changes' head says that the server runs 1.0.1, beside Ruddr 1.1.0.",
      (tester) async {
        await _startBeside(
          tester,
          changes,
          version: '1.0.1',
          change: 'Fixes a socket.',
        );

        await _openChanges(tester);

        expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
        expect(
          tester.getTopLeft(inSheet('the server runs 1.0.1')).dx,
          greaterThan(tester.getTopRight(inSheet('Ruddr 1.1.0')).dx),
        );
      },
    );

    testWidgets("when the app's name is clicked, with the server on 1.1.0 too, "
        "then Changes' head names Ruddr 1.1.0 alone.", (tester) async {
      await _startBeside(
        tester,
        changes,
        version: '1.1.0',
        change: 'Fixes a socket.',
      );

      await _openChanges(tester);

      expect(inSheet('Ruddr 1.1.0'), findsOneWidget);
      expect(find.textContaining('the server runs'), findsNothing);
    });

    testWidgets(
      "when the app's name is clicked, with a server whose list has a change of its own, "
      "then Changes lists the releases' lines alone, none of the server's.",
      (tester) async {
        await _startBeside(
          tester,
          changes,
          version: '1.1.1',
          change: 'Fixes a socket.',
        );

        await _openChanges(tester);

        expect(linesIn(tester), ['Shows a map.', PageReleases.first]);
      },
    );
  });

  group(
    'Given a desktop that ran 1.0.0 and heard its server on 1.1.0 before it updated, starting on 1.1.0,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b110',
          carries: _small,
          ran: {'b100': PageReleases.v100},
          heard: ServerChanges(
            build: 's110',
            version: '1.1.0',
            changes: [
              for (final change in changesIn(jsonEncode(_small)))
                Change(
                  file: change.file,
                  kind: change.kind,
                  text: change.text,
                  server: true,
                  version: change.version,
                ),
            ],
          ),
          platform: TargetPlatform.windows,
        );
      });

      testWidgets('when it starts, '
          "then What's new shows 1.1.0 still.", (tester) async {
        await startWith(tester, changes);

        expect(inSheet('1.1.0'), findsOneWidget);
        expect(linesIn(tester), ['Shows a map.']);
      });
    },
  );

  group(
    'Given a desktop that ran 0.330.0, the first release, starting on 0.331.0,',
    () {
      late KnownChanges changes;

      setUp(() async {
        final first = release(
          '0.330.0',
          on: DateTime(2026, 10, 1),
          lines: [entry('feat', 'Shows a list.')],
        );
        changes = await startedAs(
          'b331',
          carries: [
            ...release(
              '0.331.0',
              on: DateTime(2026, 11, 3),
              lines: [entry('feat', 'Shows a map.')],
              rest: [entry('fix', 'Fixes a tile.')],
            ),
            ...first,
          ],
          ran: {'b330': first},
          platform: TargetPlatform.windows,
        );
      });

      testWidgets('when All changes is clicked, '
          'then Changes ends at 0.330.0, which has its line and no rest.', (
        tester,
      ) async {
        await startWith(tester, changes);

        await tester.tap(inSheet('All changes'));
        await settle(tester);

        expect(
          inOrder(tester, [
            inSheet('0.331.0'),
            inSheet('1 smaller change'),
            inSheet('0.330.0'),
            inSheet('Shows a list.'),
          ]),
          isTrue,
        );
        expect(linesIn(tester).last, 'Shows a list.');
      });
    },
  );

  group(
    'Given a Mac that ran 1.0.0, starting on 1.0.1, a release for Windows alone,',
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          'b101',
          carries: [
            ...release(
              '1.0.1',
              on: DateTime(2026, 11, 3),
              lines: [
                entry('fix', 'Keeps the window on Windows.', only: 'windows'),
              ],
            ),
            ...PageReleases.v100,
          ],
          ran: {'b100': PageReleases.v100},
          platform: TargetPlatform.macOS,
        );
      });

      testWidgets('when it starts, '
          "then no What's new shows.", (tester) async {
        await startWith(tester, changes);

        expect(releaseSheet, findsNothing);
      });

      testWidgets(
        "when the app's name is clicked, "
        'then Changes has a node for 1.0.1, its name and its day alone, over the one for 1.0.0 with its line.',
        (tester) async {
          await startWith(tester, changes);

          await _openChanges(tester);

          expect(
            inOrder(tester, [
              inSheet('Ruddr 1.0.1'),
              inSheet('1.0.1'),
              inSheet('1.0.0'),
              inSheet(PageReleases.first),
            ]),
            isTrue,
          );
          expect(inSheet('Nov 3'), findsOneWidget);
          expect(linesIn(tester), [PageReleases.first]);
        },
      );
    },
  );

  group('Given a desktop started again on the last of 60 releases,', () {
    late KnownChanges changes;

    setUp(() async {
      final all = [
        for (var n = 59; n >= 0; n--)
          ...release(
            '1.$n.0',
            on: DateTime(2026, 11, 3),
            lines: [entry('feat', 'Draws map $n.')],
            rest: [entry('fix', 'Fixes tile $n.')],
          ),
      ];
      changes = await startedAs(
        'b159',
        carries: all,
        ran: {'b159': all},
        platform: TargetPlatform.windows,
      );
    });

    testWidgets("when the app's name is clicked, "
        "then Changes' foot says that older releases come as you scroll.", (
      tester,
    ) async {
      await startWith(tester, changes);

      await _openChanges(tester);

      expect(inSheet('Older releases as you scroll'), findsOneWidget);
    });
  });

  group(
    'Given a desktop that ran 1.0.0, starting on 1.1.0, whose rest is 500 changes,',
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
          platform: TargetPlatform.windows,
        );
      });

      testWidgets(
        "when the rest's line is clicked, "
        'then each frame builds only the changes in view and a little past it.',
        (tester) async {
          await startWith(tester, changes);

          await tester.tap(inSheet('500 smaller changes'));
          await tester.pump();
          var most = linesIn(tester).length;
          while (tester.hasRunningAnimations) {
            await tester.pump(const Duration(milliseconds: 16));
            most = math.max(most, linesIn(tester).length);
          }

          expect(linesIn(tester).take(2), ['Shows a map.', 'Fixes tile 0.']);
          expect(builtWithinView(tester), isTrue);
          expect(most, lessThan(60));
        },
      );
    },
  );

  group(
    'Given an install of the owner\'s, 1.1.0-14, over 1.1.0-13, which brought a fix and a new change,',
    () {
      late KnownChanges changes;

      setUp(() async {
        final before = {
          ...entry('feat', 'Shows a list.'),
          'file': '20261103090000-A1.md',
          'version': '1.1.0-13',
        };
        changes = await startedAs(
          '5ecfe92a1b2c3d4e5f60718293a4b5c6d7e8f901',
          carries: [
            {
              ...entry('fix', 'Fixes a tile.'),
              'file': '20261104090000-A2.md',
              'version': '1.1.0-14',
            },
            {
              ...entry('feat', 'Shows a map.'),
              'file': '20261104100000-A3.md',
              'version': '1.1.0-14',
            },
            before,
          ],
          ran: {
            'be20b11a1b2c3d4e5f60718293a4b5c6d7e8f902': [before],
          },
          platform: TargetPlatform.windows,
        );
      });

      testWidgets(
        'when it starts, '
        "then What's new counts its 2 changes, and lists each under 1.1.0-14 and its commit, with nothing folded.",
        (tester) async {
          await startWith(tester, changes);

          expect(inSheet('2 changes'), findsOneWidget);
          expect(inSheet('1.1.0-14'), findsOneWidget);
          expect(inSheet('5ecfe92'), findsOneWidget);
          expect(linesIn(tester), ['Shows a map.', 'Fixes a tile.']);
          expect(find.byType(RestLine), findsNothing);
        },
      );
    },
  );

  group(
    "Given an install of the owner's whose version, 1.1.0, reads as a release's,",
    () {
      late KnownChanges changes;

      setUp(() async {
        changes = await startedAs(
          '5ecfe92a1b2c3d4e5f60718293a4b5c6d7e8f901',
          carries: [
            {
              ...entry('fix', 'Fixes a tile.'),
              'file': '20261104090000-A2.md',
              'version': '1.1.0',
            },
          ],
          ran: {
            'be20b11a1b2c3d4e5f60718293a4b5c6d7e8f902': [
              {
                ...entry('feat', 'Shows a list.'),
                'file': '20261103090000-A1.md',
                'version': '1.0.0',
              },
            ],
          },
          platform: TargetPlatform.windows,
        );
      });

      testWidgets('when it starts, '
          "then What's new counts its change, as an install's.", (
        tester,
      ) async {
        await startWith(tester, changes);

        expect(inSheet('1 change'), findsOneWidget);
        expect(inSheet('Ruddr 1.1.0'), findsNothing);
        expect(inSheet('5ecfe92'), findsOneWidget);
      });
    },
  );

  group('Given a desktop running 1.0.0,', () {
    late KnownChanges changes;

    setUp(() async {
      changes = await startedAs(
        'b100',
        carries: PageReleases.v100,
        ran: {'b100': PageReleases.v100},
        platform: TargetPlatform.windows,
      );
    });

    /// Starts the app on 1.0.0 with a build installed that carries
    /// [installed].
    Future<void> startUnder(WidgetTester tester, List<Baked> installed) =>
        startWith(
          tester,
          changes,
          overrides: runningBuild(
            'b100',
            install: FakeInstall(
              build: 'b120',
              carries: changesIn(jsonEncode(installed)),
            ),
          ),
        );

    testWidgets(
      'when the pointer rests on Reopen with 1.1.0 installed, '
      "then its tip names Ruddr 1.1.0, over the release's lines and, in words with nothing to open, its 74 smaller changes.",
      (tester) async {
        await startUnder(tester, [...PageReleases.v110, ...PageReleases.v100]);

        await restOn(tester, find.byType(ReopenButton));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        expect(find.text('Ruddr 1.1.0'), findsOneWidget);
        expect(
          inOrder(tester, [
            find.text('Reopen brings'),
            find.text(PageReleases.tests),
            find.text(PageReleases.goal),
            find.text(PageReleases.answer),
            find.text(PageReleases.keys),
            find.text(PageReleases.back),
            find.text('74 smaller changes'),
          ]),
          isTrue,
        );
        expect(find.byType(ChangeLine), findsNWidgets(5));
        expect(find.byType(RestLine), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'when the pointer rests on Reopen with a 1.1.0 of 50 lines installed, more than the window has room for, '
      'then its tip stands within the window, and scrolls to its last words.',
      (tester) async {
        await startUnder(tester, [
          ...release(
            '1.1.0',
            on: DateTime(2026, 11, 3),
            lines: [
              for (var n = 0; n < 50; n++) entry('feat', 'Draws map $n.'),
            ],
            rest: [entry('fix', 'Fixes a tile.')],
          ),
          ...PageReleases.v100,
        ]);

        await restOn(tester, find.byType(ReopenButton));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);
        final tip = tester.getRect(find.byType(ReopenBrings));
        await tester.drag(find.text('Draws map 5.'), const Offset(0, -5000));
        await settle(tester);

        final window = tester.getRect(find.byType(WidgetsApp));
        expect(window.expandToInclude(tip), window);
        expect(
          tip.contains(tester.getCenter(find.text('1 smaller change'))),
          isTrue,
        );
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'when the pointer rests on Reopen with 1.1.0 installed, 1.0.1 between them, '
      "then its tip names Ruddr 1.1.0, over both releases' lines, the newest first, and one count of both rests.",
      (tester) async {
        await startUnder(tester, [
          ...PageReleases.v110,
          ...PageReleases.v101,
          ...PageReleases.v100,
        ]);

        await restOn(tester, find.byType(ReopenButton));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        expect(find.text('Ruddr 1.1.0'), findsOneWidget);
        expect(
          inOrder(tester, [
            find.text(PageReleases.back),
            find.text(PageReleases.place),
            find.text('76 smaller changes'),
          ]),
          isTrue,
        );
        expect(find.text(PageReleases.first), findsNothing);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  });
}
