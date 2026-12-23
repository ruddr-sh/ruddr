import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';

import '../shell/changes_in_view_test.dart' show changesScroll;
import '../support/licence_fixtures.dart';
import '../support/list_find.dart';
import '../support/motion.dart';
import '../support/phone.dart' show raiseKeyboard;
import '../support/release_fixtures.dart';
import '../support/semantics.dart';
import 'whats_new_test.dart' show startWith;

// Licences on the phone (A412; changelog.md, *Licences*; design page 107):
// in the sheet Changes rose in.

/// Opens Changes from What's new, then Licences from its head.
Future<void> _openLicences(WidgetTester tester) =>
    pressInSheet(tester, ['All changes', 'Licences']);

/// The button the sheet names [label].
Finder _button(String label) =>
    find.descendant(of: releaseSheet, matching: find.bySemanticsLabel(label));

/// Licences' title at its head.
final _licencesTitle = inSheet('Licences');

void main() {
  readsSemantics();

  group("Given a phone updated to 1.1.0, made with page 107's nine parts,", () {
    late KnownChanges changes;

    setUp(() async {
      changes = await startedAs(
        'b110',
        carries: [...PageReleases.v110, ...PageReleases.v100],
        ran: {'b100': PageReleases.v100},
        platform: TargetPlatform.android,
      );
      registryHolds(pageLicences);
    });

    testWidgets('when All changes is tapped, '
        'then Licences stands in its head, before its ✕.', (tester) async {
      await startWith(tester, changes);

      await pressInSheet(tester, ['All changes']);

      final door = tester.getRect(inSheet('Licences'));
      final close = tester.getRect(_button('Close'));
      expect(door.right, lessThan(close.left));
      expect(door.center.dy, closeTo(close.center.dy, 1));
    });

    testWidgets('when Licences is tapped in Changes, '
        "then the parts take Changes' place in its sheet.", (tester) async {
      await startWith(tester, changes);
      await pressInSheet(tester, ['All changes']);
      final before = tester.getRect(releaseSheet);

      await pressInSheet(tester, ['Licences']);

      expect(tester.getRect(releaseSheet), before);
      expect(inSheet('Changes'), findsNothing);
      expect(licenceSaid(tester, 'Geist'), 'OFL 1.1');
    });

    testWidgets(
      'when ‹ is tapped in Licences, opened with Changes scrolled down, '
      'then Changes is back, scrolled as it was.',
      (tester) async {
        await startWith(tester, changes);
        await pressInSheet(tester, ['All changes', '75 smaller changes']);
        await tester.drag(changesScroll, const Offset(0, -600));
        await settle(tester);
        final before = _placeOf(tester);
        await pressInSheet(tester, ['Licences']);

        await tester.tap(_button('Back to Changes'));
        await settle(tester);

        expect(before, greaterThan(0));
        expect(_placeOf(tester), before);
        expect(inSheet('Changes'), findsOneWidget);
      },
    );

    testWidgets("when the system's Back is pressed in Licences, "
        'then Changes is back in the sheet.', (tester) async {
      await startWith(tester, changes);
      await _openLicences(tester);

      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(inSheet('Changes'), findsOneWidget);
      expect(inSheet('Geist'), findsNothing);
    });

    testWidgets('when Geist is tapped, '
        'then its text stands under its row, which stays where it was.', (
      tester,
    ) async {
      await startWith(tester, changes);
      await _openLicences(tester);
      final row = tester.getRect(partRow('Geist'));

      await pressInSheet(tester, ['Geist']);

      final text = tester.getRect(
        inSheet(
          'Copyright 2024 The Geist Project Authors '
          '(https://github.com/vercel/geist-font.git)',
        ),
      );
      expect(tester.getRect(partRow('Geist')), row);
      expect(text.top, greaterThan(row.top));
      expect(text.bottom, lessThan(tester.getRect(partRow('iroh')).top));
    });

    testWidgets(
      "when Find's glass is tapped, the keyboard comes up and mit is typed, "
      "then Find has the title's room and the parts under MIT alone are left.",
      (tester) async {
        await startWith(tester, changes);
        await _openLicences(tester);
        final title = tester.getRect(_licencesTitle);
        final glass = tester.getRect(_button('Find'));

        await tester.tap(_button('Find'));
        await raiseKeyboard(tester, 300);
        await typeInFind(tester, releaseSheet, 'mit');

        final field = tester.getRect(findIn(releaseSheet));
        expect(field.left, closeTo(title.left, 1));
        expect(field.right, closeTo(glass.right, 1));
        expect(inSheet('elk'), findsOneWidget);
        expect(inSheet('flutter'), findsNothing);
      },
    );

    testWidgets(
      'when the list is pulled down from its top, past half the sheet, '
      'then the sheet goes.',
      (tester) async {
        await startWith(tester, changes);
        await _openLicences(tester);

        await tester.drag(licencesScroll, const Offset(0, 700));
        await settle(tester);

        expect(releaseSheet, findsNothing);
      },
    );
  });
}

/// How far Changes is scrolled, out of sight or not.
double _placeOf(WidgetTester tester) =>
    tester.state<ScrollableState>(changesScroll).position.pixels;
