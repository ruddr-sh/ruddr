import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/page.dart';
import 'package:ruddr_flutter/src/shell/chat_pages.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;

import '../support/app.dart';
import '../support/find_letters.dart';
import '../support/fixtures.dart' show Projects;
import '../support/list_spots_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/work_fixtures.dart';

// Find in a chat's Pages keeps up with your typing, however many pages there
// are (A711): each letter builds the rows in sight and a few past them, in
// each style and on both devices, though it finds hundreds.

/// Where you type what Pages' Find looks for.
Finder get findField => find.descendant(
  of: find.byType(PagesFind),
  matching: find.byType(EditableText),
);

/// Every row of a page or an artifact the list builds, in the list style.
Finder get rows =>
    find.descendant(of: pagesList, matching: find.byType(ListedRow));

/// What those rows are called, down the list.
List<String> titles(WidgetTester tester) => [
  for (final row in tester.widgetList<ListedRow>(rows)) row.title,
];

/// Every picture of one it builds, in the two others.
Finder get pictures => find.descendant(
  of: pagesList,
  matching: find.byWidgetPredicate(
    (widget) => widget is PagePicture || widget is ArtifactPicture,
  ),
);

/// Shows Design pages and goes through its door to Pages.
Future<void> openDesignPages(WidgetTester tester) async {
  await showChat(tester, CodeWork.designPages.id);
  await letPageSettle(tester);
  await goThrough(tester, PanelKind.pages);
}

/// Lets what comes in come to rest, a frame at a time for as long as one motion
/// may take, and gives the most of [built] there were in any of them.
Future<int> mostAsItRests(WidgetTester tester, Finder built) async {
  var most = built.evaluate().length;
  for (var at = Duration.zero; at < motionLimit; at += _frame) {
    await tester.pump(_frame);
    most = math.max(most, built.evaluate().length);
  }
  await settle(tester);
  return math.max(most, built.evaluate().length);
}

const _frame = Duration(milliseconds: 16);

/// The pages and the artifacts whose pictures [backend] was asked for.
Set<Object> pictured(FakeBackend backend) => {
  for (final (page, _, _) in backend.picturesAsked) page.value,
  for (final (_, artifact, _) in backend.artifactPicturesAsked) artifact,
};

/// How many of [built] stand side by side on each line, down the list.
List<int> aLine(WidgetTester tester, Finder built) {
  final tops = <double, int>{};
  for (final box in tester.renderObjectList<RenderBox>(built)) {
    final top = box.localToGlobal(Offset.zero).dy.roundToDouble();
    tops[top] = (tops[top] ?? 0) + 1;
  }
  return [for (final top in tops.keys.toList()..sort()) tops[top]!];
}

void main() {
  group(
    'Given Design pages with 200 pages and 100 artifacts, and Brief with 60 more pages, all named Part, in kestrel,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = LongLists.withPages(own: 200, others: 60, artifacts: 100);
      });

      group("Design pages' Pages open on the desktop as a list,", () {
        testWidgets('when part is typed in Find a letter at a time, '
            'then no letter builds a quarter of the 360 it finds.', (
          tester,
        ) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);

          final most = await typeLetters(
            tester,
            'part',
            field: findField,
            built: rows,
          );

          expect(most, inExclusiveRange(0, 360 / 4));
        });

        testWidgets('when part is typed in Find, then part-190.html, '
            'then Part 190 alone stands in the next frame.', (tester) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);
          await tester.enterText(findField, 'part');
          await settle(tester);

          await tester.enterText(findField, 'part-190.html');
          await tester.pump();

          expect(titles(tester), ['Part 190']);
        });

        testWidgets(
          'when part is typed in Find, then part- with Part_old folding away, then part-190.html, '
          'then Part 190 alone stands in the next frame.',
          (tester) async {
            backend.agentPages = [
              ...backend.agentPages,
              AgentPage(
                id: const PageId(7000),
                project: Projects.kestrel.id,
                topic: 'part_old',
                title: 'Part_old',
                chat: CodeWork.designPages.id,
                file: 'docs/part_old.html',
                latestVersion: 1,
                seenVersion: 1,
                openedAt: CodeWork.now,
              ),
            ];
            await startOnKestrel(tester, backend);
            await openDesignPages(tester);
            await tester.enterText(findField, 'part');
            await settle(tester);
            await tester.enterText(findField, 'part-');
            await tester.pump();
            await tester.pump(_frame);
            final folding = titles(tester);

            await tester.enterText(findField, 'part-190.html');
            await tester.pump();

            expect(folding, contains('Part_old'));
            expect(titles(tester), ['Part 190']);
          },
        );

        testWidgets('when part is typed in Find a letter at a time, '
            'then it says that it found all 360.', (tester) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);

          await typeLetters(tester, 'part', field: findField, built: rows);

          expect(
            find.descendant(
              of: find.byType(PagesFind),
              matching: find.text('360 found'),
            ),
            findsOneWidget,
          );
        });

        testWidgets(
          "when its 195 more are opened and it's scrolled far down them, part-190.html typed in Find, and Find cleared, "
          'then it stands where you left it.',
          (tester) async {
            await startOnKestrel(tester, backend);
            await openDesignPages(tester);
            final list = listUnder(pagesList);
            await tapAndSettle(tester, pagesList, '195 more');
            await tester.drag(list, const Offset(0, -4000));
            await settle(tester);
            final left = standsAt(tester, list);

            await tester.enterText(findField, 'part-190.html');
            await settle(tester);
            await tester.enterText(findField, '');
            await settle(tester);

            expect(
              (at: standsAt(tester, list), scrolled: left > 0),
              (at: left, scrolled: true),
            );
          },
        );
      });

      group("Design pages' Pages open on the desktop as pictures,", () {
        setUp(() => backend.pagesStyles[false] = PagesStyle.pictures);

        testWidgets('when part is typed in Find a letter at a time, '
            'then no letter builds a quarter of the 360 it finds.', (
          tester,
        ) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);

          final most = await typeLetters(
            tester,
            'part',
            field: findField,
            built: pictures,
          );

          expect(most, inExclusiveRange(0, 360 / 4));
        });

        testWidgets('when part is typed in Find a letter at a time, '
            "then not a quarter of the 360 pictures it finds are asked for.", (
          tester,
        ) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);

          await typeLetters(tester, 'part', field: findField, built: pictures);

          expect(pictured(backend).length, inExclusiveRange(0, 360 / 4));
        });
      });

      group("Design pages' Pages open on the desktop as the gallery,", () {
        setUp(() => backend.pagesStyles[false] = PagesStyle.gallery);

        testWidgets('when part is typed in Find a letter at a time, '
            'then no letter builds a quarter of the 360 it finds.', (
          tester,
        ) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);

          final most = await typeLetters(
            tester,
            'part',
            field: findField,
            built: pictures,
          );

          expect(most, inExclusiveRange(0, 360 / 4));
        });

        testWidgets('when part is typed in Find a letter at a time, '
            'then its tiles stand two a line.', (tester) async {
          await startOnKestrel(tester, backend);
          await openDesignPages(tester);

          await typeLetters(tester, 'part', field: findField, built: pictures);

          expect(aLine(tester, pictures).toSet(), {2});
        });
      });

      group(
        "Design pages' Pages open on the desktop as pictures, its artifacts still being read after half a second,",
        () {
          late Completer<void> held;

          setUp(() => backend.pagesStyles[false] = PagesStyle.pictures);

          /// Holds its artifacts' read, in the test, whose frames hear of it
          /// as it completes.
          void holdArtifacts() {
            held = Completer<void>();
            backend.linksHeld = held.future;
            addTearDown(() => held.isCompleted ? null : held.complete());
          }

          testWidgets('when chart is typed in Find and the artifacts come, '
              'then no frame builds a quarter of the 100 it finds.', (
            tester,
          ) async {
            holdArtifacts();
            await startOnKestrel(tester, backend);
            await openDesignPages(tester);
            await tester.pump(onItsWayAfter);
            await tester.enterText(findField, 'chart');
            await letPageSettle(tester);

            held.complete();
            await deliver(tester);
            final most = await mostAsItRests(tester, pictures);

            expect(most, inExclusiveRange(0, 100 / 4));
          });

          testWidgets('when chart is typed in Find and the artifacts come, '
              'then not a quarter of the 100 pictures are asked for.', (
            tester,
          ) async {
            holdArtifacts();
            await startOnKestrel(tester, backend);
            await openDesignPages(tester);
            await tester.pump(onItsWayAfter);
            await tester.enterText(findField, 'chart');
            await letPageSettle(tester);

            held.complete();
            await deliver(tester);
            await settle(tester);

            expect(
              backend.artifactPicturesAsked.toSet().length,
              inExclusiveRange(0, 100 / 4),
            );
          });
        },
      );

      testWidgets("Design pages' Pages open on the phone as a list, "
          'when part is typed in Find a letter at a time, '
          'then no letter builds a quarter of the 360 it finds.', (
        tester,
      ) async {
        await startOnKestrelPhone(tester, backend);
        await openDesignPages(tester);

        final most = await typeLetters(
          tester,
          'part',
          field: findField,
          built: rows,
        );

        expect(most, inExclusiveRange(0, 360 / 4));
      });

      group("Design pages' Pages open on the phone as pictures,", () {
        setUp(() => backend.pagesStyles[true] = PagesStyle.pictures);

        testWidgets('when part is typed in Find a letter at a time, '
            'then no letter builds a quarter of the 360 it finds.', (
          tester,
        ) async {
          await startOnKestrelPhone(tester, backend);
          await openDesignPages(tester);

          final most = await typeLetters(
            tester,
            'part',
            field: findField,
            built: pictures,
          );

          expect(most, inExclusiveRange(0, 360 / 4));
        });

        testWidgets('when part is typed in Find a letter at a time, '
            'then not a quarter of the 360 pictures it finds are asked for.', (
          tester,
        ) async {
          await startOnKestrelPhone(tester, backend);
          await openDesignPages(tester);

          await typeLetters(tester, 'part', field: findField, built: pictures);

          expect(pictured(backend).length, inExclusiveRange(0, 360 / 4));
        });
      });

      group("Design pages' Pages open on the phone as the gallery,", () {
        setUp(() => backend.pagesStyles[true] = PagesStyle.gallery);

        testWidgets('when part is typed in Find a letter at a time, '
            'then no letter builds a quarter of the 360 it finds.', (
          tester,
        ) async {
          await startOnKestrelPhone(tester, backend);
          await openDesignPages(tester);

          final most = await typeLetters(
            tester,
            'part',
            field: findField,
            built: pictures,
          );

          expect(most, inExclusiveRange(0, 360 / 4));
        });

        testWidgets('when part is typed in Find a letter at a time, '
            'then not a quarter of the 360 pictures it finds are asked for.', (
          tester,
        ) async {
          await startOnKestrelPhone(tester, backend);
          await openDesignPages(tester);

          await typeLetters(tester, 'part', field: findField, built: pictures);

          expect(pictured(backend).length, inExclusiveRange(0, 360 / 4));
        });
      });
    },
  );
}
