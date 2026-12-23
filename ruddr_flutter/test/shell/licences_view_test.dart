import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show onItsWayAfter;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../support/changes_fixtures.dart';
import '../support/keys.dart' show pressKey;
import '../support/licence_fixtures.dart';
import '../support/links.dart';
import '../support/list_find.dart';
import '../support/motion.dart';
import '../support/release_fixtures.dart';
import '../support/selection.dart' show paragraphOf, selectThenRightClick;
import '../support/semantics.dart';
import 'changes_in_view_test.dart' show changesScroll;
import 'whats_new_test.dart' show appName, inOrder, sheet, startWith;

// Licences (A412; changelog.md, *Licences*; design page 107): what Ruddr is
// made with, by name, behind Licences in Changes' head, in the same sheet.

/// A desktop that starts again on 1.1.0, which it ran before: nothing shows
/// until Changes opens.
Future<KnownChanges> _onRelease() => startedAs(
  'b110',
  carries: [...PageReleases.v110, ...PageReleases.v100],
  ran: {
    'b110': [...PageReleases.v110, ...PageReleases.v100],
  },
  platform: TargetPlatform.windows,
);

/// Opens Changes from the app's name, then Licences from its head.
Future<void> _openLicences(WidgetTester tester) async {
  await tester.tap(appName);
  await settle(tester);
  await pressInSheet(tester, ['Licences']);
}

/// The first words of the texts page 107's parts have.
const _geistFirst =
    'Copyright 2024 The Geist Project Authors '
    '(https://github.com/vercel/geist-font.git)';
const _elkEpl = 'Eclipse Public License - v 2.0';

void main() {
  readsSemantics();

  group("Given a desktop on 1.1.0, made with page 107's nine parts,", () {
    late KnownChanges changes;

    setUp(() async {
      changes = await _onRelease();
      registryHolds(pageLicences);
    });

    testWidgets('when Changes opens, '
        'then Licences stands in its head, before its ✕.', (tester) async {
      await startWith(tester, changes);

      await tester.tap(appName);
      await settle(tester);

      final door = tester.getRect(inSheet('Licences'));
      final close = tester.getRect(
        find.descendant(of: sheet, matching: find.bySemanticsLabel('Close')),
      );
      expect(door.right, lessThan(close.left));
      expect(door.center.dy, closeTo(close.center.dy, 1));
    });

    testWidgets(
      'when Licences is clicked in Changes, '
      "then the parts take Changes' place in its sheet, by name, from A to Z whatever the case.",
      (tester) async {
        await startWith(tester, changes);
        await tester.tap(appName);
        await settle(tester);
        final before = tester.state(sheet);

        await pressInSheet(tester, ['Licences']);

        expect(tester.state(sheet), same(before));
        expect(inSheet('Changes'), findsNothing);
        expect(
          inOrder(tester, [
            for (final name in [
              'Licences',
              'cryptography',
              'elk',
              'firebase_messaging',
              'flutter',
              'Geist',
              'iroh',
              'JetBrains Mono',
              'mermaid_core',
              'mobile_scanner',
            ])
              inSheet(name),
          ]),
          isTrue,
        );
      },
    );

    testWidgets(
      'when Licences opens, '
      "then each part's row ends with its licence's name, and with both of one that has two.",
      (tester) async {
        await startWith(tester, changes);

        await _openLicences(tester);

        expect(
          {
            for (final name in ['cryptography', 'elk', 'flutter', 'Geist'])
              name: licenceSaid(tester, name),
          },
          {
            'cryptography': 'Apache 2.0',
            'elk': 'MIT · EPL 2.0',
            'flutter': 'BSD 3-Clause',
            'Geist': 'OFL 1.1',
          },
        );
      },
    );

    testWidgets(
      'when Geist is clicked, '
      'then its text stands under its row, over the next part, the row where it was.',
      (tester) async {
        await startWith(tester, changes);
        await _openLicences(tester);
        final row = tester.getRect(partRow('Geist'));

        await pressInSheet(tester, ['Geist']);

        expect(tester.getRect(partRow('Geist')), row);
        expect(
          inOrder(tester, [
            inSheet('Geist'),
            inSheet(_geistFirst),
            inSheet('iroh'),
          ]),
          isTrue,
        );
      },
    );

    testWidgets('when elk is clicked, '
        'then the texts of both its licences stand under its row.', (
      tester,
    ) async {
      await startWith(tester, changes);
      await _openLicences(tester);

      await pressInSheet(tester, ['elk']);

      expect(
        inOrder(tester, [
          inSheet('elk'),
          inSheet('MIT License'),
          inSheet(_elkEpl),
        ]),
        isTrue,
      );
    });

    testWidgets("when Geist is clicked with elk's texts open over it, "
        "then its own opens and elk's close.", (tester) async {
      await startWith(tester, changes);
      await _openLicences(tester);
      await pressInSheet(tester, ['elk']);

      await pressInSheet(tester, ['Geist']);

      expect(inSheet(_geistFirst), findsOneWidget);
      expect(inSheet(_elkEpl), findsNothing);
    });

    testWidgets("when Geist is clicked with its own text open, "
        'then its text closes.', (tester) async {
      await startWith(tester, changes);
      await _openLicences(tester);
      await pressInSheet(tester, ['Geist']);

      await pressInSheet(tester, ['Geist']);

      expect(inSheet(_geistFirst), findsNothing);
      expect(inSheet('Geist'), findsOneWidget);
    });

    testWidgets("when Geist is clicked, "
        'then midway its text is partly open, iroh on its way down under it.', (
      tester,
    ) async {
      await startWith(tester, changes);
      await _openLicences(tester);
      final from = tester.getTopLeft(inSheet('iroh')).dy;

      await tester.tap(inSheet('Geist'));
      await tester.pump();
      await tester.pump(midMotion);
      final midway = tester.getTopLeft(inSheet('iroh')).dy;
      await settle(tester);

      expect(midway, greaterThan(from));
      expect(midway, lessThan(tester.getTopLeft(inSheet('iroh')).dy));
    });

    testWidgets('when Licences is clicked in Changes, '
        'then midway Changes is still fading as Licences comes in.', (
      tester,
    ) async {
      await startWith(tester, changes);
      await tester.tap(appName);
      await settle(tester);

      await tester.tap(inSheet('Licences'));
      await tester.pump();
      await tester.pump(midMotion);
      final changing = _opacityOf(tester, 'Changes');
      final coming = _opacityOf(tester, 'cryptography');

      expect(changing, inExclusiveRange(0, 1));
      expect(coming, inExclusiveRange(0, 1));
      await settle(tester);
    });

    testWidgets('when mit is typed in Find, '
        'then the parts under MIT are left, and the count says how many.', (
      tester,
    ) async {
      await startWith(tester, changes);
      await _openLicences(tester);

      await typeInFind(tester, sheet, 'mit');

      expect(inSheet('elk'), findsOneWidget);
      expect(inSheet('iroh'), findsOneWidget);
      expect(inSheet('mermaid_core'), findsOneWidget);
      expect(inSheet('flutter'), findsNothing);
      expect(foundSaid(tester, sheet), '3 found');
    });

    testWidgets("when a part's name is typed in Find, "
        'then that part alone is left.', (tester) async {
      await startWith(tester, changes);
      await _openLicences(tester);

      await typeInFind(tester, sheet, 'mobile_sc');

      expect(inSheet('mobile_scanner'), findsOneWidget);
      expect(foundSaid(tester, sheet), '1 found');
    });

    testWidgets('when what no part has is typed in Find, '
        'then it says nothing was found, in a sheet as tall as it was.', (
      tester,
    ) async {
      await startWith(tester, changes);
      await _openLicences(tester);
      final before = tester.getRect(sheet);

      await typeInFind(tester, sheet, 'kestrel');

      expect(inSheet('Nothing found'), findsOneWidget);
      expect(tester.getRect(sheet), before);
    });

    testWidgets("when the address in Geist's text is clicked, "
        'then it opens in the browser.', (tester) async {
      final links = OpenedLinks();
      await startWith(tester, changes, overrides: [links.override]);
      await _openLicences(tester);
      await pressInSheet(tester, ['Geist']);

      await tester.tapOnText(
        find.textRange.ofSubstring('https://openfontlicense.org'),
      );
      await tester.pump();

      expect(links.opened, [
        (
          Uri.parse('https://openfontlicense.org'),
          LaunchMode.externalApplication,
        ),
      ]);
    });

    testWidgets(
      "when words in Geist's text are dragged across and right-clicked, "
      'then those words are selected.',
      (tester) async {
        await startWith(tester, changes);
        await _openLicences(tester);
        await pressInSheet(tester, ['Geist']);

        await selectThenRightClick(
          tester,
          inSheet(_geistFirst),
          'The Geist Project Authors',
        );

        final at = paragraphOf(tester, inSheet(_geistFirst)).selections.single;
        expect(
          _geistFirst.substring(at.start, at.end),
          'The Geist Project Authors',
        );
      },
    );
  });

  testWidgets(
    'Given an install on the last of 50 builds the device ran, Changes scrolled down, '
    'when Licences is clicked, then ‹, '
    'then Changes is back, scrolled as it was.',
    (tester) async {
      registryHolds(pageLicences);
      await startWith(tester, LongChanges.again(builds: 50, each: 10));
      await tester.tap(appName);
      await settle(tester);
      await tester.drag(changesScroll, const Offset(0, -900));
      await settle(tester);
      final before = _linesInView(tester);

      await pressInSheet(tester, ['Licences']);
      await tester.tap(
        find.descendant(
          of: sheet,
          matching: find.bySemanticsLabel('Back to Changes'),
        ),
      );
      await settle(tester);

      expect(before, isNotEmpty);
      expect(before.keys, isNot(contains(LongChanges.text(49, 0))));
      expect(_linesInView(tester), before);
      expect(inSheet('Changes'), findsOneWidget);
      expect(inSheet('cryptography'), findsNothing);
    },
  );

  group('Given a desktop on 1.1.0, made with 900 parts,', () {
    late KnownChanges changes;

    setUp(() async {
      changes = await _onRelease();
      registryHolds(manyParts(900));
    });

    testWidgets(
      'when Licences opens, '
      'then it builds the rows in its view and a little past it, not the last.',
      (tester) async {
        await startWith(tester, changes);

        await _openLicences(tester);

        expect(inSheet(partNamed(0)), findsOneWidget);
        expect(find.text(partNamed(899), skipOffstage: false), findsNothing);
      },
    );

    testWidgets('when Page Down is pressed twice in Licences, '
        'then its list has scrolled by them.', (tester) async {
      await startWith(tester, changes);
      await _openLicences(tester);

      await pressKey(tester, LogicalKeyboardKey.pageDown);
      await settle(tester);
      final once = _scrolledIn(tester, licencesScroll);
      await pressKey(tester, LogicalKeyboardKey.pageDown);
      await settle(tester);

      expect(once, greaterThan(0));
      expect(_scrolledIn(tester, licencesScroll), greaterThan(once));
    });

    testWidgets(
      "when a part is clicked with another's text open above it, the list scrolled past that text's height, "
      'then the row clicked stays where it was at every frame.',
      (tester) async {
        await startWith(tester, changes);
        await _openLicences(tester);
        await tester.drag(licencesScroll, const Offset(0, -900));
        await settle(tester);
        await pressInSheet(tester, [partNamed(35)]);
        final clicked = partRow(partNamed(36));
        await tester.ensureVisible(clicked);
        await settle(tester);
        final before = tester.getRect(clicked);

        await tester.tap(clicked);
        final tops = await eachFrame(
          tester,
          motionLimit,
          () => tester.getRect(clicked).top,
        );

        expect(tops, everyElement(closeTo(before.top, .5)));
        expect(inSheet('Copyright (c) 2026 Author 36'), findsOneWidget);
        expect(inSheet('Copyright (c) 2026 Author 35'), findsNothing);
      },
    );

    testWidgets(
      "when the second part is clicked with the first's text open above it, the list at its top, "
      'then its row stands where it does with nothing open.',
      (tester) async {
        await startWith(tester, changes);
        await _openLicences(tester);
        final at = tester.getRect(partRow(partNamed(1)));
        await pressInSheet(tester, [partNamed(0)]);

        await pressInSheet(tester, [partNamed(1)]);

        expect(tester.getRect(partRow(partNamed(1))), at);
      },
    );
  });

  testWidgets(
    'Given a part whose text is 400 paragraphs long, '
    'when its row is clicked, '
    'then it builds the paragraphs its view shows and a little past it, not the last.',
    (tester) async {
      registryHolds([
        licensed([
          'harbor',
        ], [for (var n = 0; n < 400; n++) _paragraph(n)].join('\n\n')),
        licensed(['tide'], LicenceTexts.mit('Ada')),
      ]);
      await startWith(tester, await _onReleaseIn(tester));
      await _openLicences(tester);

      await pressInSheet(tester, ['harbor']);

      expect(inSheet(_paragraph(0)), findsOneWidget);
      expect(find.text(_paragraph(399), skipOffstage: false), findsNothing);
    },
  );

  testWidgets('Given a registry that has not answered yet, '
      'when Licences opens, '
      'then it says it is reading the licences.', (tester) async {
    LicenseRegistry.reset();
    addTearDown(LicenseRegistry.reset);
    final entries = StreamController<LicenseEntry>();
    addTearDown(entries.close);
    LicenseRegistry.addLicense(() => entries.stream);
    await startWith(tester, await _onReleaseIn(tester));

    await tester.tap(appName);
    await settle(tester);
    await tester.tap(inSheet('Licences'));
    await tester.pump();
    await tester.pump(onItsWayAfter);
    await tester.pump(motionLimit);

    expect(
      find.descendant(
        of: sheet,
        matching: find.textContaining('Reading the licences'),
      ),
      findsOneWidget,
    );
  });
}

/// The [n]th paragraph of a long text.
String _paragraph(int n) => 'Paragraph $n of a licence long enough to scroll.';

/// [_onRelease] from inside a widget test, where only the real clock reads
/// a file.
Future<KnownChanges> _onReleaseIn(WidgetTester tester) async =>
    (await tester.runAsync(_onRelease))!;

/// How much of [words] in the sheet shows through what fades it.
double _opacityOf(WidgetTester tester, String words) => tester
    .widgetList<FadeTransition>(
      find.ancestor(of: inSheet(words), matching: find.byType(FadeTransition)),
    )
    .fold(1, (shown, fade) => shown * fade.opacity.value);

/// How far [scroll] is scrolled.
double _scrolledIn(WidgetTester tester, Finder scroll) =>
    tester.state<ScrollableState>(scroll).position.pixels;

/// The lines of Changes in its view, each by where its top stands.
Map<String, double> _linesInView(WidgetTester tester) {
  final view = tester.getRect(changesScroll);
  return {
    for (final text in linesIn(tester))
      if (tester.getRect(inSheet(text)) case final at when view.overlaps(at))
        text: at.top,
  };
}
