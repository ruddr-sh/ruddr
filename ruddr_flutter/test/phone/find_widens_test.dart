import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/find_field.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../shell/projects_rail_test.dart' show projectView, viewLink;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/system.dart';

// Find in the phone's app bar (L155): while it holds words or has the
// keyboard, it widens over the bar's title, which fades as it goes, and
// once it holds none and the keyboard is down, it narrows back to where it
// stood, the title coming back. Decisions', Notes' and Pages' alike.

/// The app bar's Find.
Finder get barFind => find.descendant(
  of: find.byType(ListScreen),
  matching: find.byType(FindField),
);

/// The × of the app bar's Find, which clears it.
Finder get barClear => find.descendant(
  of: barFind,
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is IconButtonGhost && widget.label == FindField.clearLabel,
  ),
);

/// The app bar's title, the view's name over what it is of.
Finder get barTitle => find.descendant(
  of: find.byType(ListScreen),
  matching: find.byType(PhoneBarTitle),
);

/// How much of the bar's title shows, from 0, gone, to 1, whole.
double titleShown(WidgetTester tester) => tester
    .widget<Opacity>(
      find.ancestor(of: barTitle, matching: find.byType(Opacity)).first,
    )
    .opacity;

/// Where the bar's Find starts and ends, across the bar.
(double, double) findSpan(WidgetTester tester) {
  final rect = tester.getRect(barFind);
  return (rect.left, rect.right);
}

/// Where the bar's title starts.
double titleStart(WidgetTester tester) => tester.getTopLeft(barTitle).dx;

/// Types [text] in the bar's Find, and pumps the frame in which the bar
/// hears of it, a frame after the field changes.
Future<void> typeAndHear(WidgetTester tester, String text) async {
  await tester.enterText(
    find.descendant(of: barFind, matching: find.byType(EditableText)),
    text,
  );
  await tester.pump();
  await tester.pump();
}

/// Types [text] in the bar's Find, then pumps until its motion is midway.
Future<void> typeToMidway(WidgetTester tester, String text) async {
  await typeAndHear(tester, text);
  await tester.pump(midMotion);
}

/// The keyboard up, over the phone's lower half.
void keyboardUp(WidgetTester tester) =>
    tester.view.viewInsets = const FakeViewPadding(bottom: 400);

/// Opens Design pages' Pages on the phone.
Future<void> openPagesOnThePhone(WidgetTester tester) async {
  await startPhoneWithPage(tester, KestrelPages.backend(), FakePageWeb());
  await showChat(tester, PagesPage.chat.id);
  await goThrough(tester, PanelKind.pages);
}

/// Opens kestrel's [view] from Projects on the phone.
Future<void> openProjectViewOnThePhone(WidgetTester tester, String view) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(
      projects: [Projects.kestrel],
      notes: {Projects.kestrel.id: NotesState.notes},
    ),
  );
  await tapAndSettle(tester, viewLink('Projects'));
  await tapAndSettle(tester, projectView(view));
}

void main() {
  group("Given Design pages' Pages open on the phone,", () {
    testWidgets(
      'when you type stand in Find, '
      'then midway Find has widened part of the way over the title, which is fading.',
      (tester) async {
        await openPagesOnThePhone(tester);
        final title = titleStart(tester);
        final (resting, end) = findSpan(tester);

        await typeToMidway(tester, 'stand');

        expect(findSpan(tester).$1, inExclusiveRange(title, resting));
        expect(findSpan(tester).$2, end);
        expect(titleShown(tester), inExclusiveRange(0, 1));
      },
    );

    testWidgets(
      'when you type stand in Find, '
      'then at the end Find starts where the title started, and the title is gone.',
      (tester) async {
        await openPagesOnThePhone(tester);
        final title = titleStart(tester);
        final (_, end) = findSpan(tester);

        await typeAndHear(tester, 'stand');
        await settle(tester);

        expect(findSpan(tester), (title, end));
        expect(titleShown(tester), 0);
      },
    );

    testWidgets('when you tap Find and the keyboard comes up, '
        "then by motion.md's limit Find starts where the title started.", (
      tester,
    ) async {
      await openPagesOnThePhone(tester);
      final title = titleStart(tester);

      keyboardUp(tester);
      await tester.tap(barFind);
      await tester.pump();
      final moved = await settle(tester);

      expect(findSpan(tester).$1, title);
      expect(moved, lessThanOrEqualTo(motionLimit));
    });

    testWidgets('when you tap Find and no keyboard comes up, '
        'then Find stays where it stood.', (tester) async {
      await openPagesOnThePhone(tester);
      final before = findSpan(tester);

      await tester.tap(barFind);
      await settle(tester);

      expect(findSpan(tester), before);
    });

    testWidgets('when the keyboard goes down after you tapped Find, '
        'then midway Find narrows back, the title coming back.', (
      tester,
    ) async {
      await openPagesOnThePhone(tester);
      final title = titleStart(tester);
      final (resting, _) = findSpan(tester);
      keyboardUp(tester);
      await tester.tap(barFind);
      await settle(tester);

      tester.view.resetViewInsets();
      await tester.pump();
      await tester.pump(midMotion);

      expect(findSpan(tester).$1, inExclusiveRange(title, resting));
      expect(titleShown(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when you type stand in Find and clear it with its ×, '
        'then midway Find narrows back, the title coming back.', (
      tester,
    ) async {
      await openPagesOnThePhone(tester);
      final title = titleStart(tester);
      final (resting, _) = findSpan(tester);
      await typeToMidway(tester, 'stand');
      await settle(tester);

      await tester.tap(barClear);
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);

      expect(findSpan(tester).$1, inExclusiveRange(title, resting));
      expect(titleShown(tester), inExclusiveRange(0, 1));
    });

    testWidgets('when you type stand in Find and clear it with its ×, '
        'then at the end Find stands where it stood, and the title is whole.', (
      tester,
    ) async {
      await openPagesOnThePhone(tester);
      final before = findSpan(tester);
      await typeToMidway(tester, 'stand');
      await settle(tester);

      await tester.tap(barClear);
      await settle(tester);

      expect(findSpan(tester), before);
      expect(titleShown(tester), 1);
    });

    testWidgets('when you type stand in Find and clear it with its ×, '
        "then by motion.md's limit Find stands where it stood.", (
      tester,
    ) async {
      await openPagesOnThePhone(tester);
      final before = findSpan(tester);
      await typeAndHear(tester, 'stand');
      await settle(tester);

      await tester.tap(barClear);
      await tester.pump();
      await tester.pump();
      final moved = await settle(tester);

      expect(findSpan(tester), before);
      expect(moved, lessThanOrEqualTo(motionLimit));
    });
  });

  group(
    "Given Design pages' Pages open on the phone, the system asking for no animations,",
    () {
      testWidgets(
        'when you tap Find and the keyboard comes up, '
        'then one frame after, Find starts where the title started, and nothing moves.',
        (tester) async {
          setReducedMotion(tester);
          await openPagesOnThePhone(tester);
          final title = titleStart(tester);

          keyboardUp(tester);
          await tester.tap(barFind);
          await tester.pump();

          expect(findSpan(tester).$1, title);
          expect(moving(tester), isFalse);
        },
      );

      testWidgets(
        'when you type stand in Find and clear it with its ×, '
        'then one frame after the bar hears it, Find stands where it stood, and nothing moves.',
        (tester) async {
          setReducedMotion(tester);
          await openPagesOnThePhone(tester);
          final before = findSpan(tester);
          await typeAndHear(tester, 'stand');
          await settle(tester);

          await tester.tap(barClear);
          await tester.pump();
          await tester.pump();

          expect(findSpan(tester), before);
          expect(moving(tester), isFalse);
        },
      );
    },
  );

  testWidgets("Given kestrel's Notes open from Projects on the phone, "
      'when you type need in Find, '
      'then at the end Find starts where the title started.', (tester) async {
    await openProjectViewOnThePhone(tester, 'Notes');
    final title = titleStart(tester);

    await typeToMidway(tester, 'need');
    await settle(tester);

    expect(findSpan(tester).$1, title);
  });

  testWidgets("Given kestrel's Decisions open from Projects on the phone, "
      'when you type pages in Find, '
      'then at the end Find starts where the title started.', (tester) async {
    await openProjectViewOnThePhone(tester, 'Decisions');
    final title = titleStart(tester);

    await typeToMidway(tester, 'pages');
    await settle(tester);

    expect(findSpan(tester).$1, title);
  });
}
