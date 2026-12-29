import 'package:flutter/rendering.dart' show RenderParagraph;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/phone/project_screen.dart';
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail.dart' show ViewLinks;
import 'package:ruddr_flutter/src/widgets/buttons.dart'
    show Button, IconButtonGhost;

import '../shell/projects_rail_test.dart' show footNames, projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'home_swipe_test.dart' show swipeAcross;
import 'projects_test.dart' show homeChats, tapAndSettle;

// Find on Home's lists and a project's Overview on the phone (L391;
// navigation.md, *Doors, menus and keys*, the phone: every list Find):
// beside Home's Chats and Projects, as on every list's screen, its hint
// "Find" alone, since the list's title says what it finds, in Chats and in
// Projects, each keeping its own words; and over an Overview. A member
// that matches keeps its coordinator over it.

/// The Find of [screen], Home's or a list's screen's.
Finder findOf(Type screen) =>
    find.descendant(of: find.byType(screen), matching: find.byType(FindField));

/// Types [text] in [screen]'s Find, and lets what it narrows come to rest.
Future<void> typeIn(WidgetTester tester, Type screen, String text) async {
  await tester.enterText(
    find.descendant(of: findOf(screen), matching: find.byType(EditableText)),
    text,
  );
  await settle(tester);
}

/// The glass Home's Find stands as at rest, which opens it (L397).
Finder get homeGlass => find.descendant(
  of: find.byType(Home),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == 'Find',
  ),
);

/// The × of [screen]'s Find, which clears it.
Finder clearOf(Type screen) => find.descendant(
  of: findOf(screen),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == FindField.clearLabel,
  ),
);

/// The words [screen]'s Find holds, out of sight under its glass or not.
String wordsIn(WidgetTester tester, Type screen) => tester
    .widget<EditableText>(
      find.descendant(
        of: find.descendant(
          of: find.byType(screen),
          matching: find.byType(FindField),
          skipOffstage: false,
        ),
        matching: find.byType(EditableText),
        skipOffstage: false,
      ),
    )
    .controller
    .text;

/// Whether the hint of [screen]'s Find ends in …, cut short by its room.
bool cutShort(WidgetTester tester, Type screen) => tester
    .renderObject<RenderParagraph>(
      find.descendant(of: findOf(screen), matching: find.text('Find')),
    )
    .didExceedMaxLines;

/// The names of the rows of the Overview showing, top to bottom: each
/// coordinator's, then its members'.
List<String> overviewRows(WidgetTester tester) => [
  for (final row in tester.widgetList<TreeRow>(find.byType(TreeRow)))
    row.chat.name,
];

void main() {
  testWidgets('Given Search in Chats on the phone, '
      'when you open Find and type zzzquartz, '
      'then it says Nothing found and offers Clear.', (tester) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));

    await tapAndSettle(tester, homeGlass);
    await typeIn(tester, Home, 'zzzquartz');

    expect(find.text('Nothing found').hitTestable(), findsOneWidget);
    expect(find.widgetWithText(Button, 'Clear').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'Given Search in Chats on the phone and a Find for zzzquartz with no results, '
    'when you tap Clear under Nothing found, '
    'then the chat list shows Search again.',
    (tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: [ChatState.search]));
      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'zzzquartz');

      await tapAndSettle(tester, find.widgetWithText(Button, 'Clear'));

      expect(homeChats(tester), ['Search']);
      expect(find.text('Nothing found'), findsNothing);
    },
  );

  group(
    'Given the chats of five projects on the phone, with their teams, Home in Chats,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: TeamState.atRest));

      testWidgets(
        'when Home shows, '
        'then its Find stands as its glass, beside Chats and Projects in its app bar (L397).',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          final glass = tester.getRect(homeGlass);
          final links = tester.getRect(find.byType(ViewLinks));
          expect(findOf(Home), findsNothing);
          expect(glass.left, greaterThanOrEqualTo(links.right));
          expect(
            glass.center.dy,
            moreOrLessEquals(links.center.dy, epsilon: 1),
          );
        },
      );

      testWidgets("when you type 'Contag' in Home's Find, "
          'then Home lists Contagens alone.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, 'Contag');

        expect(homeChats(tester), ['Contagens']);
      });

      testWidgets(
        "when you type 'triager' in Home's Find, "
        "then Home lists Triage alone, the triager's coordinator, whose row holds its team.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'triager');

          expect(homeChats(tester), ['Triage']);
        },
      );

      testWidgets(
        "when you type 'header spacings' in Home's Find, "
        "then Home lists Home alone, whose latest words, 'Three header spacings captured.', hold them.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'header spacings');

          expect(homeChats(tester), ['Home']);
        },
      );

      testWidgets("when you type 'Contag' in Home's Find and then tap its ×, "
          'then Home lists every chat again, as before.', (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        final before = homeChats(tester);

        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, 'Contag');
        await tapAndSettle(tester, clearOf(Home));

        expect(homeChats(tester), before);
      });

      testWidgets(
        "when you type 'Contag' in Home's Find, swipe across the list to Projects and back to All, "
        "then Chats' Find still holds Contag.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'Contag');
          await swipeAcross(tester, -.8);
          await swipeAcross(tester, -.8);
          await swipeAcross(tester, .8);
          await swipeAcross(tester, .8);

          expect(wordsIn(tester, Home), 'Contag');
        },
      );
    },
  );

  group(
    'Given the chats of five projects on the phone, Home in Projects, Larch open,',
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: TeamState.atRest));

      testWidgets('when Projects shows, '
          "then Home's Find stands as its glass (L397).", (tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);

        await tapAndSettle(tester, viewLink('Projects'));

        expect(homeGlass, findsOneWidget);
        expect(findOf(Home), findsNothing);
      });

      testWidgets(
        "when you type 'sync' in Home's Find, "
        'then the projects at its foot are pebble_sync alone, folded or not.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          await tapAndSettle(tester, viewLink('Projects'));

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'sync');

          expect(footNames(tester), ['pebble_sync']);
        },
      );

      testWidgets("when you type 'sync' in Home's Find and then tap its ×, "
          'then every project stands at its foot again, as before.', (
        tester,
      ) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));
        final before = footNames(tester);

        await tapAndSettle(tester, homeGlass);
        await typeIn(tester, Home, 'sync');
        await tapAndSettle(tester, clearOf(Home));

        expect(footNames(tester), before);
      });

      testWidgets(
        "when you type 'sync' in Home's Find and swipe across the list back to All, "
        "then Chats' Find holds nothing, and Home lists every chat.",
        (tester) async {
          setPhoneDrawingSize(tester);
          await pumpApp(tester, backend: backend);
          final every = homeChats(tester);
          await tapAndSettle(tester, viewLink('Projects'));

          await tapAndSettle(tester, homeGlass);
          await typeIn(tester, Home, 'sync');
          await swipeAcross(tester, .8);
          await swipeAcross(tester, .8);

          expect(wordsIn(tester, Home), '');
          expect(homeChats(tester), every);
        },
      );
    },
  );

  group(
    "Given the chats of five projects on the phone, with their teams, Larch's Overview open,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: TeamState.atRest));

      Future<void> openOverview(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        await pumpApp(tester, backend: backend);
        await tapAndSettle(tester, viewLink('Projects'));
        await tapAndSettle(tester, projectView('Overview'));
      }

      testWidgets(
        'when the Overview shows, '
        "then its Find reads 'Find', whole, beside its title, as on Roles and teams.",
        (tester) async {
          await openOverview(tester);

          final field = tester.getRect(findOf(ProjectScreen));
          final title = tester.getRect(
            find.descendant(
              of: find.byType(ListScreen),
              matching: find.text('Overview'),
            ),
          );
          expect(
            find.descendant(
              of: findOf(ProjectScreen),
              matching: find.text('Find'),
            ),
            findsOneWidget,
          );
          expect(cutShort(tester, ProjectScreen), isFalse);
          expect(field.left, greaterThanOrEqualTo(title.right));
        },
      );

      testWidgets("when you type 'review' in its Find, "
          'then it shows the reviewer alone, under its coordinator, Search.', (
        tester,
      ) async {
        await openOverview(tester);

        await typeIn(tester, ProjectScreen, 'review');

        expect(overviewRows(tester), ['Search', 'reviewer']);
      });

      testWidgets("when you type 'Home' in its Find, "
          'then it shows Home alone.', (tester) async {
        await openOverview(tester);

        await typeIn(tester, ProjectScreen, 'Home');

        expect(overviewRows(tester), ['Home']);
      });

      testWidgets("when you type 'review' in its Find and then tap its ×, "
          'then it shows every chat and agent again, as before.', (
        tester,
      ) async {
        await openOverview(tester);
        final before = overviewRows(tester);

        await typeIn(tester, ProjectScreen, 'review');
        await tapAndSettle(tester, clearOf(ProjectScreen));

        expect(overviewRows(tester), before);
      });
    },
  );
}
