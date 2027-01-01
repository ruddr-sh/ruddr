import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart'
    show AdaptiveTextSelectionToolbar;
import 'package:ruddr_flutter/src/shell/changes_state.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/whats_new.dart';

import '../shell/team_lines_test.dart' show clipboardOf;
import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/changes_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/pause_all.dart' show holdButton;
import '../support/phone.dart';
import '../support/selection.dart' show inMenu, longPressAt;
import '../support/standing_sheets.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

/// The first change What's new shows after the update that brought
/// 5ecfe92.
final firstChange = find.descendant(
  of: find.byType(WhatsNewSheet),
  matching: find.text(PageChanges.bold.text),
);

/// Starts the phone after the update that brought 5ecfe92, its live pages
/// drawn on the fake web.
Future<void> startAfterUpdate(WidgetTester tester) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: FakeBackend(chats: ChatState.atRest),
    overrides: [
      changesAtStartProvider.overrideWithValue(PageChanges.afterReopen),
      pageWebProvider.overrideWithValue(FakePageWeb()),
    ],
  );
  await settle(tester);
}

/// Holds a touch on the first word of [words] until it selects it, and
/// lifts it.
Future<void> longPressFirstWord(WidgetTester tester, Finder words) async {
  final touch = await longPressAt(
    tester,
    tester.getRect(words).topLeft + const Offset(8, 8),
  );
  await touch.up();
  await settle(tester);
}

void main() {
  testWidgets("Given Machine's sheet on the phone, "
      'when Pause all is held as long as a word is and let go, '
      'then no word of the sheet is selected.', (tester) async {
    await showPhone(tester, pairedWithStudio(MachineDrawn.pc));
    await openMachineSheet(tester);

    final hold = await longPressAt(
      tester,
      tester.getCenter(inMachinePanel(holdButton('Pause all'))),
    );
    await hold.up();
    await settle(tester);

    expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
  });

  group(
    "Given the phone starting after the update that brought 5ecfe92, What's new's sheet over Home,",
    () {
      testWidgets(
        "when the ground over its first change's words is long-pressed, "
        'then no word is selected.',
        (tester) async {
          await startAfterUpdate(tester);

          final hold = await longPressAt(
            tester,
            tester.getRect(firstChange).topLeft - const Offset(0, 6),
          );
          await hold.up();
          await settle(tester);

          expect(find.byType(AdaptiveTextSelectionToolbar), findsNothing);
        },
      );

      testWidgets(
        'when its first change\'s first word is long-pressed and Copy tapped, '
        'then the clipboard holds the word.',
        (tester) async {
          await startAfterUpdate(tester);
          final copied = clipboardOf(tester);

          await longPressFirstWord(tester, firstChange);
          await tester.tap(inMenu('Copy'));
          await tester.pump();

          expect(copied, ['Draws']);
        },
      );

      testWidgets(
        'when its first change\'s first word is long-pressed and Search tapped, '
        "then a live page of Google's results for the word opens.",
        (tester) async {
          await startAfterUpdate(tester);

          await longPressFirstWord(tester, firstChange);
          await tester.tap(inMenu('Search'));
          await settle(tester);

          expect(
            containerOf(tester).read(sidePanelProvider).webPage,
            Uri.parse('https://www.google.com/search?q=Draws'),
          );
        },
      );
    },
  );

  group(
    'Given Design pages with its threads on the phone, A context with no window whole on its Threads screen,',
    () {
      late FakeBackend backend;

      setUp(() => backend = Threaded.backend());

      testWidgets(
        'when the first word of your question in it is long-pressed and Copy tapped, '
        'then the clipboard holds the word.',
        (tester) async {
          await startThreadedPhone(tester, backend);
          await goThrough(tester, PanelKind.threads);
          await settle(tester);
          await tapThenSettle(tester, cardOf(Threaded.context));
          final yours = find.descendant(
            of: cardOf(Threaded.context),
            matching: find.text(Threaded.askContext.text, findRichText: true),
          );
          final copied = clipboardOf(tester);

          await longPressFirstWord(tester, yours);
          await tester.tap(inMenu('Copy'));
          await tester.pump();

          expect(copied, ['Before']);
        },
      );
    },
  );
}
