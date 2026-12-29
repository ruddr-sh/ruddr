import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/rail.dart' show ViewLinks;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import 'find_widens_test.dart' show barFind, barTitle;
import 'home_find_test.dart' show clearOf, findOf, homeGlass, typeIn, wordsIn;
import 'projects_test.dart' show tapAndSettle;

// Home's Find on the phone stands as its glass beside Chats and Projects,
// which keep their width, a head too short for the field (L397; doors/p2 A,
// pin 4): a tap opens the field across the bar, with the focus and the
// keyboard, and an empty one gives way to its glass again as the keyboard
// goes down. A list's screen, whose title gives way, keeps its field.

/// Where Home's Chats and Projects stand, each by its words.
(Rect, Rect) linksOf(WidgetTester tester) {
  Rect rectOf(String words) => tester.getRect(
    find.descendant(of: find.byType(ViewLinks), matching: find.text(words)),
  );
  return (rectOf('Chats'), rectOf('Projects'));
}

/// How much of Home's Chats and Projects shows, from 0, gone, to 1, whole.
double linksShown(WidgetTester tester) => tester
    .widget<Opacity>(
      find
          .ancestor(of: find.byType(ViewLinks), matching: find.byType(Opacity))
          .first,
    )
    .opacity;

/// Whether the words of Home's Find have the focus.
bool findFocused(WidgetTester tester) => tester
    .widget<EditableText>(
      find.descendant(of: findOf(Home), matching: find.byType(EditableText)),
    )
    .focusNode
    .hasFocus;

void main() {
  group('Given the chats of five projects on the phone, Home in Chats,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: TeamState.atRest));

    testWidgets(
      'when Home shows 360 wide, '
      'then Find stands as its glass alone, after Chats and Projects, which stand whole.',
      (tester) async {
        setWindowSize(tester, const Size(360, 800));
        await pumpApp(tester, backend: backend);

        final (chats, projects) = linksOf(tester);
        expect(findOf(Home), findsNothing);
        expect(chats.right, lessThanOrEqualTo(projects.left));
        expect(
          projects.right,
          lessThanOrEqualTo(tester.getRect(homeGlass).left),
        );
        expect(linksShown(tester), 1);
      },
    );

    testWidgets(
      'when Home shows 412 wide, '
      'then Find stands as its glass alone, after Chats and Projects, which stand whole.',
      (tester) async {
        setWindowSize(tester, const Size(412, 915));
        await pumpApp(tester, backend: backend);

        final (chats, projects) = linksOf(tester);
        expect(findOf(Home), findsNothing);
        expect(chats.right, lessThanOrEqualTo(projects.left));
        expect(
          projects.right,
          lessThanOrEqualTo(tester.getRect(homeGlass).left),
        );
        expect(linksShown(tester), 1);
      },
    );

    testWidgets(
      "when you tap Find's glass 360 wide, "
      'then the field opens across the bar, where Chats stood, with the focus, Chats and Projects gone.',
      (tester) async {
        setWindowSize(tester, const Size(360, 800));
        await pumpApp(tester, backend: backend);
        final (chats, _) = linksOf(tester);
        final glass = tester.getRect(homeGlass);

        await tapAndSettle(tester, homeGlass);

        final field = tester.getRect(findOf(Home));
        expect(field.left, moreOrLessEquals(chats.left));
        expect(field.right, moreOrLessEquals(glass.right));
        expect(findFocused(tester), isTrue);
        expect(linksShown(tester), 0);
      },
    );

    testWidgets(
      "when you tap Find's glass with the keyboard coming up, type Contag, clear it with its × and the keyboard goes down, "
      'then Find stands as its glass again, and Chats and Projects whole.',
      (tester) async {
        setWindowSize(tester, const Size(360, 800));
        await pumpApp(tester, backend: backend);

        await tester.tap(homeGlass);
        await raiseKeyboard(tester, 300);
        await typeIn(tester, Home, 'Contag');
        await tapAndSettle(tester, clearOf(Home));
        await lowerKeyboard(tester, 300);
        await settle(tester);

        expect(homeGlass, findsOneWidget);
        expect(findOf(Home), findsNothing);
        expect(linksShown(tester), 1);
      },
    );

    testWidgets(
      "when you tap Find's glass with the keyboard coming up, type Contag and the keyboard goes down, "
      'then the field stays open across the bar, holding Contag.',
      (tester) async {
        setWindowSize(tester, const Size(360, 800));
        await pumpApp(tester, backend: backend);

        await tester.tap(homeGlass);
        await raiseKeyboard(tester, 300);
        await typeIn(tester, Home, 'Contag');
        await lowerKeyboard(tester, 300);
        await settle(tester);

        expect(homeGlass, findsNothing);
        expect(wordsIn(tester, Home), 'Contag');
        expect(linksShown(tester), 0);
      },
    );
  });

  testWidgets("Given Design pages' Pages open on the phone 360 wide, "
      'when it shows, '
      'then its Find stands as its field after the title, as before (L155).', (
    tester,
  ) async {
    await startPhoneWithPage(
      tester,
      KestrelPages.backend(),
      FakePageWeb(),
      size: const Size(360, 800),
    );
    await showChat(tester, PagesPage.chat.id);

    await goThrough(tester, PanelKind.pages);

    expect(
      find.descendant(
        of: find.byType(ListScreen),
        matching: find.byWidgetPredicate(
          (widget) => widget is IconButtonGhost && widget.label == 'Find',
        ),
      ),
      findsNothing,
    );
    expect(
      tester.getRect(barFind).left,
      greaterThanOrEqualTo(tester.getRect(barTitle).right),
    );
  });
}
