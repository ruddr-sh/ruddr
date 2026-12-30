import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/live_page_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show NewChatProjectChip;
import 'package:ruddr_flutter/src/shell/chat_name.dart' show NameField;
import 'package:ruddr_flutter/src/shell/keys_sheet.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show PageKey, SiteKey;
import 'package:ruddr_flutter/src/shell/rail_state.dart'
    show openProjectProvider;
import 'package:ruddr_flutter/src/shell/theme_choice.dart';

import '../shell/projects_rail_test.dart' show viewLink;
import '../shell/quick_note_test.dart' show noteDialog;
import '../shell/window_keys_test.dart' show clickComposer, withAllDoors;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/boxes_on_phone.dart' show openReviewNote;
import '../support/calls.dart' show containerOf;
import '../support/chat_find.dart' show chatFindCursor;
import '../support/fixtures.dart';
import '../support/keys.dart';
import '../support/list_find.dart' show findHasKeys;
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_send_notes.dart' show openPageOnPhone, pageWithNotes;
import '../support/semantics.dart' show readsSemantics;
import '../support/way_back.dart' show hearLeaving, phoneShows;
import 'home_find_test.dart' show homeGlass, typeIn;
import 'live_page_test.dart' show openArtifact, showDesignPages, shownPage;
import 'projects_test.dart' show homeChats, tapAndSettle;
import 'tablet_test.dart' show tablet;

// The window's keys on the phone and a tablet with a keyboard attached (A660;
// navigation.md, *Doors, menus and keys*): those that have a meaning on its
// screens work, wherever the focus is, a box or none, and the others do
// nothing there. Escape and Alt+← go back as its Back does, but never out of
// Ruddr. A desktop keeps every key it has (window_keys_test.dart).

/// Opens Design pages over Home on a phone or a tablet [size] large, no box
/// with the cursor.
Future<void> openOver(WidgetTester tester, Size size) async {
  await startPhoneWithPage(tester, withAllDoors(), FakePageWeb(), size: size);
  await showChat(tester, PagesPage.chat.id);
}

/// Opens it so, then puts the cursor in its box.
Future<void> openWriting(WidgetTester tester, Size size) async {
  await openOver(tester, size);
  await clickComposer(tester);
}

/// Presses [key], and waits out what it moves.
Future<void> press(
  WidgetTester tester,
  LogicalKeyboardKey key, {
  bool ctrl = false,
  bool shift = false,
  bool alt = false,
}) async {
  await pressKey(tester, key, ctrl: ctrl, shift: shift, alt: alt);
  await letPageSettle(tester);
}

/// Where the cursor stands in the words of [field].
int cursorIn(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.selection.baseOffset;

/// An iPhone, on which a keyboard's ⌥ goes by words.
final iPhone = TargetPlatformVariant.only(TargetPlatform.iOS);

/// Home, whose Find holds the cursor or not.
Finder get homeScreen => find.byType(Home);

/// What stands on the phone: what it shows, how many fields of a name, note
/// dialogs and new pages asked for are open, and the theme chosen.
typedef Stands = ({
  String shows,
  int names,
  int notes,
  String screen,
  ThemeChoice theme,
});

Stands standing(WidgetTester tester) => (
  shows: phoneShows(tester),
  names: find.byType(NameField).evaluate().length,
  notes: noteDialog.evaluate().length,
  screen: phoneStack(tester).last,
  theme: containerOf(tester).read(themeChoiceProvider),
);

/// Design pages as it opened, nothing over it.
const inDesignPages = (
  shows: 'Design pages',
  names: 0,
  notes: 0,
  screen: 'ChatScreen',
  theme: ThemeChoice.auto,
);

/// Presses each of the window's keys that are the desktop's alone, and gives
/// what stands after each.
Future<List<Stands>> pressDesktopsAlone(WidgetTester tester) async => [
  for (final (key, ctrl, shift) in const [
    (LogicalKeyboardKey.f2, false, false),
    (LogicalKeyboardKey.digit1, true, false),
    (LogicalKeyboardKey.digit2, true, false),
    (LogicalKeyboardKey.digit3, true, false),
    (LogicalKeyboardKey.digit4, true, false),
    (LogicalKeyboardKey.keyT, true, false),
    (LogicalKeyboardKey.backquote, true, false),
    (LogicalKeyboardKey.backquote, true, true),
    (LogicalKeyboardKey.keyN, true, true),
    (LogicalKeyboardKey.keyL, true, true),
    (LogicalKeyboardKey.tab, true, false),
    (LogicalKeyboardKey.tab, true, true),
  ])
    await () async {
      await press(tester, key, ctrl: ctrl, shift: shift);
      return standing(tester);
    }(),
];

/// Starts on Home on a phone or a tablet [size] large, Retry fix and Retry
/// backoff, archived, among its chats, both in pebble_sync.
Future<void> startOnHome(WidgetTester tester, Size size) async {
  setWindowSize(tester, size);
  await pumpApp(tester, backend: AgentsPage.backend(), onPhone: true);
  await letPageSettle(tester);
}

/// The keys Keys' sheet lists, by the heads it lists them under, each its
/// words, then its keys.
List<List<String>> keysListed(WidgetTester tester) => [
  for (final group in find.byType(KeysGroup).evaluate())
    [
      for (final text in tester.widgetList<Text>(
        find.descendant(
          of: find.byWidget(group.widget),
          matching: find.byType(Text),
        ),
      ))
        text.data!,
    ],
];

void main() {
  readsSemantics();

  group(
    'Given Design pages open over Home on a phone with a keyboard attached, no box with the cursor,',
    () {
      testWidgets("when Ctrl+N is pressed, "
          'then a new chat opens.', (tester) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyN, ctrl: true);

        expect(find.byType(NewChatProjectChip), findsOneWidget);
      });

      testWidgets("when Ctrl+F is pressed, "
          'then the Find of Design pages opens, the cursor in it.', (
        tester,
      ) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyF, ctrl: true);

        expect(
          (screen: phoneStack(tester).last, keys: chatFindCursor(tester).keys),
          (screen: 'FindScreen', keys: true),
        );
      });

      testWidgets("when Ctrl+K is pressed, "
          'then Home shows, in Chats, the cursor in its Find.', (tester) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);

        expect(
          (shows: phoneShows(tester), keys: findHasKeys(tester, homeScreen)),
          (shows: 'Home', keys: true),
        );
      });

      testWidgets("when Escape is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.escape);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Alt+← is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Ctrl+/ is pressed, "
          'then the sheet of its keys opens.', (tester) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);

        expect(find.byType(KeysSheet), findsOneWidget);
      });

      testWidgets("when Ctrl+/ and then Escape are pressed, "
          'then the sheet of its keys closes, Design pages still there.', (
        tester,
      ) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);
        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (
            sheet: find.byType(KeysSheet).evaluate().length,
            shows: phoneShows(tester),
          ),
          (sheet: 0, shows: 'Design pages'),
        );
      });

      testWidgets(
        "when F2, Ctrl+1 to 4, Ctrl+T, Ctrl+`, Ctrl+Shift+`, Ctrl+Shift+N, Ctrl+Shift+L, Ctrl+Tab and Ctrl+Shift+Tab are pressed in turn, "
        'then nothing opens, and the theme stays Auto.',
        (tester) async {
          await openOver(tester, phoneDrawing);

          final shown = await pressDesktopsAlone(tester);

          expect(shown, everyElement(inDesignPages));
          expect(shown, hasLength(12));
        },
      );
    },
  );

  group(
    'Given Design pages open over Home on a phone with a keyboard attached, its box with the cursor,',
    () {
      testWidgets("when Ctrl+N is pressed, "
          'then a new chat opens.', (tester) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyN, ctrl: true);

        expect(find.byType(NewChatProjectChip), findsOneWidget);
      });

      testWidgets("when Ctrl+F is pressed, "
          'then the Find of Design pages opens, the cursor in it.', (
        tester,
      ) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyF, ctrl: true);

        expect(
          (screen: phoneStack(tester).last, keys: chatFindCursor(tester).keys),
          (screen: 'FindScreen', keys: true),
        );
      });

      testWidgets("when Ctrl+K is pressed, "
          'then Home shows, in Chats, the cursor in its Find.', (tester) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);

        expect(
          (shows: phoneShows(tester), keys: findHasKeys(tester, homeScreen)),
          (shows: 'Home', keys: true),
        );
      });

      testWidgets("when Escape is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.escape);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Alt+← is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Ctrl+/ is pressed, "
          'then the sheet of its keys opens.', (tester) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);

        expect(find.byType(KeysSheet), findsOneWidget);
      });

      testWidgets("when Ctrl+/ and then Escape are pressed, "
          'then the sheet of its keys closes, Design pages still there.', (
        tester,
      ) async {
        await openWriting(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);
        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (
            sheet: find.byType(KeysSheet).evaluate().length,
            shows: phoneShows(tester),
          ),
          (sheet: 0, shows: 'Design pages'),
        );
      });

      testWidgets(
        "when F2, Ctrl+1 to 4, Ctrl+T, Ctrl+`, Ctrl+Shift+`, Ctrl+Shift+N, Ctrl+Shift+L, Ctrl+Tab and Ctrl+Shift+Tab are pressed in turn, "
        'then nothing opens, and the theme stays Auto.',
        (tester) async {
          await openWriting(tester, phoneDrawing);

          final shown = await pressDesktopsAlone(tester);

          expect(shown, everyElement(inDesignPages));
          expect(shown, hasLength(12));
        },
      );
    },
  );

  group(
    'Given Design pages open over Home on a tablet with a keyboard attached, no box with the cursor,',
    () {
      testWidgets("when Ctrl+N is pressed, "
          'then a new chat opens.', (tester) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyN, ctrl: true);

        expect(find.byType(NewChatProjectChip), findsOneWidget);
      });

      testWidgets("when Ctrl+F is pressed, "
          'then the Find of Design pages opens, the cursor in it.', (
        tester,
      ) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyF, ctrl: true);

        expect(
          (screen: phoneStack(tester).last, keys: chatFindCursor(tester).keys),
          (screen: 'FindScreen', keys: true),
        );
      });

      testWidgets("when Ctrl+K is pressed, "
          'then Home shows, in Chats, the cursor in its Find.', (tester) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);

        expect(
          (shows: phoneShows(tester), keys: findHasKeys(tester, homeScreen)),
          (shows: 'Home', keys: true),
        );
      });

      testWidgets("when Escape is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.escape);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Alt+← is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Ctrl+/ is pressed, "
          'then the sheet of its keys opens.', (tester) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);

        expect(find.byType(KeysSheet), findsOneWidget);
      });

      testWidgets("when Ctrl+/ and then Escape are pressed, "
          'then the sheet of its keys closes, Design pages still there.', (
        tester,
      ) async {
        await openOver(tester, tablet);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);
        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (
            sheet: find.byType(KeysSheet).evaluate().length,
            shows: phoneShows(tester),
          ),
          (sheet: 0, shows: 'Design pages'),
        );
      });

      testWidgets(
        "when F2, Ctrl+1 to 4, Ctrl+T, Ctrl+`, Ctrl+Shift+`, Ctrl+Shift+N, Ctrl+Shift+L, Ctrl+Tab and Ctrl+Shift+Tab are pressed in turn, "
        'then nothing opens, and the theme stays Auto.',
        (tester) async {
          await openOver(tester, tablet);

          final shown = await pressDesktopsAlone(tester);

          expect(shown, everyElement(inDesignPages));
          expect(shown, hasLength(12));
        },
      );
    },
  );

  group(
    'Given Design pages open over Home on a tablet with a keyboard attached, its box with the cursor,',
    () {
      testWidgets("when Ctrl+N is pressed, "
          'then a new chat opens.', (tester) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyN, ctrl: true);

        expect(find.byType(NewChatProjectChip), findsOneWidget);
      });

      testWidgets("when Ctrl+F is pressed, "
          'then the Find of Design pages opens, the cursor in it.', (
        tester,
      ) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyF, ctrl: true);

        expect(
          (screen: phoneStack(tester).last, keys: chatFindCursor(tester).keys),
          (screen: 'FindScreen', keys: true),
        );
      });

      testWidgets("when Ctrl+K is pressed, "
          'then Home shows, in Chats, the cursor in its Find.', (tester) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);

        expect(
          (shows: phoneShows(tester), keys: findHasKeys(tester, homeScreen)),
          (shows: 'Home', keys: true),
        );
      });

      testWidgets("when Escape is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.escape);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Alt+← is pressed, "
          'then Home shows, as after its Back.', (tester) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
      });

      testWidgets("when Ctrl+/ is pressed, "
          'then the sheet of its keys opens.', (tester) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);

        expect(find.byType(KeysSheet), findsOneWidget);
      });

      testWidgets("when Ctrl+/ and then Escape are pressed, "
          'then the sheet of its keys closes, Design pages still there.', (
        tester,
      ) async {
        await openWriting(tester, tablet);

        await press(tester, LogicalKeyboardKey.slash, ctrl: true);
        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (
            sheet: find.byType(KeysSheet).evaluate().length,
            shows: phoneShows(tester),
          ),
          (sheet: 0, shows: 'Design pages'),
        );
      });

      testWidgets(
        "when F2, Ctrl+1 to 4, Ctrl+T, Ctrl+`, Ctrl+Shift+`, Ctrl+Shift+N, Ctrl+Shift+L, Ctrl+Tab and Ctrl+Shift+Tab are pressed in turn, "
        'then nothing opens, and the theme stays Auto.',
        (tester) async {
          await openWriting(tester, tablet);

          final shown = await pressDesktopsAlone(tester);

          expect(shown, everyElement(inDesignPages));
          expect(shown, hasLength(12));
        },
      );
    },
  );

  group(
    'Given "Ship it" written in the box of Design pages on a phone with a keyboard attached,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withAllDoors());

      Future<void> write(WidgetTester tester) async {
        await startPhoneWithPage(
          tester,
          backend,
          FakePageWeb(),
          size: phoneDrawing,
        );
        await showChat(tester, PagesPage.chat.id);
        await tester.enterText(composerField, 'Ship it');
        await letPageSettle(tester);
      }

      testWidgets('when Ctrl+Enter is pressed, '
          'then it is sent.', (tester) async {
        await write(tester);

        await press(tester, LogicalKeyboardKey.enter, ctrl: true);

        expect(backend.sent, [(PagesPage.chat.id, 'Ship it')]);
      });

      testWidgets('when Enter is pressed, '
          'then nothing is sent.', (tester) async {
        await write(tester);

        await press(tester, LogicalKeyboardKey.enter);

        expect(backend.sent, isEmpty);
      });
    },
  );

  group(
    'Given "Ship it" written in the box of Design pages on a tablet with a keyboard attached,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withAllDoors());

      Future<void> write(WidgetTester tester) async {
        await startPhoneWithPage(tester, backend, FakePageWeb(), size: tablet);
        await showChat(tester, PagesPage.chat.id);
        await tester.enterText(composerField, 'Ship it');
        await letPageSettle(tester);
      }

      testWidgets('when Ctrl+Enter is pressed, '
          'then it is sent.', (tester) async {
        await write(tester);

        await press(tester, LogicalKeyboardKey.enter, ctrl: true);

        expect(backend.sent, [(PagesPage.chat.id, 'Ship it')]);
      });

      testWidgets('when Enter is pressed, '
          'then nothing is sent.', (tester) async {
        await write(tester);

        await press(tester, LogicalKeyboardKey.enter);

        expect(backend.sent, isEmpty);
      });
    },
  );

  testWidgets(
    'Given a page open on a phone with a keyboard attached, a note of yours on it waiting, '
    'when Ctrl+Enter is pressed, no box with the cursor, '
    "then the page's notes are sent.",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: pageWithNotes(1),
      );
      await openPageOnPhone(tester, backend, size: phoneDrawing);

      await press(tester, LogicalKeyboardKey.enter, ctrl: true);

      expect(backend.notesSent, [PagesPage.id]);
    },
  );

  testWidgets(
    'Given a page open on a tablet with a keyboard attached, a note of yours on it waiting, '
    'when Ctrl+Enter is pressed, no box with the cursor, '
    "then the page's notes are sent.",
    (tester) async {
      final backend = PagesPage.backend(
        row: PagesPage.together,
        view: pageWithNotes(1),
      );
      await openPageOnPhone(tester, backend, size: tablet);

      await press(tester, LogicalKeyboardKey.enter, ctrl: true);

      expect(backend.notesSent, [PagesPage.id]);
    },
  );

  group(
    'Given Home in Chats on a phone with a keyboard attached, Retry fix and Retry backoff, archived, in pebble_sync,',
    () {
      Future<void> lookFor(WidgetTester tester, String words) async {
        await startOnHome(tester, phoneDrawing);
        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await typeIn(tester, Home, words);
      }

      testWidgets('when Ctrl+F is pressed, '
          'then its Find has the cursor.', (tester) async {
        await startOnHome(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.keyF, ctrl: true);

        expect(findHasKeys(tester, homeScreen), isTrue);
      });

      testWidgets("when 'pebble_sync' is typed in its Find and Enter pressed, "
          'then Retry fix opens, the first found.', (tester) async {
        await lookFor(tester, 'pebble_sync');

        await press(tester, LogicalKeyboardKey.enter);

        expect(phoneShows(tester), 'Retry fix');
      });

      testWidgets(
        "when 'pebble_sync' is typed in its Find, then ↓ and Enter pressed, "
        'then Retry fix opens, the first ↓ goes to.',
        (tester) async {
          await lookFor(tester, 'pebble_sync');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.enter);

          expect(phoneShows(tester), 'Retry fix');
        },
      );

      testWidgets(
        "when 'pebble_sync' is typed in its Find, then ↓ twice and Enter pressed, "
        'then Retry backoff opens.',
        (tester) async {
          await lookFor(tester, 'pebble_sync');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.enter);

          expect(phoneShows(tester), 'Retry backoff');
        },
      );

      testWidgets("when 'pebble_sync' is typed in its Find and Escape pressed, "
          'then Find closes, every chat listed again, and Home stays.', (
        tester,
      ) async {
        final left = hearLeaving(tester);
        await startOnHome(tester, phoneDrawing);
        final before = homeChats(tester);
        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await typeIn(tester, Home, 'pebble_sync');

        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (glass: homeGlass.evaluate().length, shows: phoneShows(tester)),
          (glass: 1, shows: 'Home'),
        );
        expect(homeChats(tester), before);
        expect(left, isEmpty);
      });

      testWidgets('when Escape and then Alt+← are pressed, '
          'then Home stays, and Ruddr with it.', (tester) async {
        final left = hearLeaving(tester);
        await startOnHome(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.escape);
        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
        expect(left, isEmpty);
      });
    },
  );

  group(
    'Given Home in Chats on a tablet with a keyboard attached, Retry fix and Retry backoff, archived, in pebble_sync,',
    () {
      Future<void> lookFor(WidgetTester tester, String words) async {
        await startOnHome(tester, tablet);
        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await typeIn(tester, Home, words);
      }

      testWidgets('when Ctrl+F is pressed, '
          'then its Find has the cursor.', (tester) async {
        await startOnHome(tester, tablet);

        await press(tester, LogicalKeyboardKey.keyF, ctrl: true);

        expect(findHasKeys(tester, homeScreen), isTrue);
      });

      testWidgets("when 'pebble_sync' is typed in its Find and Enter pressed, "
          'then Retry fix opens, the first found.', (tester) async {
        await lookFor(tester, 'pebble_sync');

        await press(tester, LogicalKeyboardKey.enter);

        expect(phoneShows(tester), 'Retry fix');
      });

      testWidgets(
        "when 'pebble_sync' is typed in its Find, then ↓ and Enter pressed, "
        'then Retry fix opens, the first ↓ goes to.',
        (tester) async {
          await lookFor(tester, 'pebble_sync');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.enter);

          expect(phoneShows(tester), 'Retry fix');
        },
      );

      testWidgets(
        "when 'pebble_sync' is typed in its Find, then ↓ twice and Enter pressed, "
        'then Retry backoff opens.',
        (tester) async {
          await lookFor(tester, 'pebble_sync');

          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.arrowDown);
          await press(tester, LogicalKeyboardKey.enter);

          expect(phoneShows(tester), 'Retry backoff');
        },
      );

      testWidgets("when 'pebble_sync' is typed in its Find and Escape pressed, "
          'then Find closes, every chat listed again, and Home stays.', (
        tester,
      ) async {
        final left = hearLeaving(tester);
        await startOnHome(tester, tablet);
        final before = homeChats(tester);
        await press(tester, LogicalKeyboardKey.keyK, ctrl: true);
        await typeIn(tester, Home, 'pebble_sync');

        await press(tester, LogicalKeyboardKey.escape);

        expect(
          (glass: homeGlass.evaluate().length, shows: phoneShows(tester)),
          (glass: 1, shows: 'Home'),
        );
        expect(homeChats(tester), before);
        expect(left, isEmpty);
      });

      testWidgets('when Escape and then Alt+← are pressed, '
          'then Home stays, and Ruddr with it.', (tester) async {
        final left = hearLeaving(tester);
        await startOnHome(tester, tablet);

        await press(tester, LogicalKeyboardKey.escape);
        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
        expect(left, isEmpty);
      });
    },
  );

  testWidgets(
    'Given Home in Projects on a phone with a keyboard attached, Larch open, '
    "when Ctrl+F is pressed, 'kes' typed, then Enter pressed, "
    'then kestrel is open on Home, nothing over it, as after a tap on its row.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: TeamState.atRest),
        onPhone: true,
      );
      await tapAndSettle(tester, viewLink('Projects'));

      await press(tester, LogicalKeyboardKey.keyF, ctrl: true);
      await typeIn(tester, Home, 'kes');
      await press(tester, LogicalKeyboardKey.enter);

      expect(
        (
          open: containerOf(tester).read(openProjectProvider)?.name,
          shows: phoneStack(tester).join(', '),
        ),
        (open: 'kestrel', shows: 'Home'),
      );
    },
  );

  testWidgets(
    'Given Home in Projects on a tablet with a keyboard attached, Larch open, '
    "when Ctrl+F is pressed, 'kes' typed, then Enter pressed, "
    'then kestrel is open on Home, nothing over it, as after a tap on its row.',
    (tester) async {
      setWindowSize(tester, tablet);
      await pumpApp(
        tester,
        backend: FakeBackend(chats: TeamState.atRest),
        onPhone: true,
      );
      await tapAndSettle(tester, viewLink('Projects'));

      await press(tester, LogicalKeyboardKey.keyF, ctrl: true);
      await typeIn(tester, Home, 'kes');
      await press(tester, LogicalKeyboardKey.enter);

      expect(
        (
          open: containerOf(tester).read(openProjectProvider)?.name,
          shows: phoneStack(tester).join(', '),
        ),
        (open: 'kestrel', shows: 'Home'),
      );
    },
  );

  group(
    'Given a web page open over Design pages on a phone with a keyboard attached, gone on from its first address by a link of its own,',
    () {
      late FakePageWeb web;

      setUp(() => web = siteWeb());

      Future<void> goOn(WidgetTester tester) async {
        await showDesignPages(tester, web);
        await openArtifact(tester);
        web.shownSite.go(ClaudeArtifact.shared);
        await letPageSettle(tester);
      }

      testWidgets('when Alt+← is pressed, '
          'then it goes back to its first address, its screen still there.', (
        tester,
      ) async {
        await goOn(tester);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(
          (
            screen: find.byType(LivePageScreen).evaluate().length,
            at: shownPage(tester)?.url,
          ),
          (screen: 1, at: ClaudeArtifact.url),
        );
      });

      testWidgets('when Alt+← is pressed twice, '
          'then Design pages shows.', (tester) async {
        await goOn(tester);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);
        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneStack(tester).last, 'ChatScreen');
      });
    },
  );

  testWidgets(
    'Given a new note being written in a review on a phone with a keyboard attached, '
    'when Ctrl+K is pressed, '
    'then Home shows, the cursor in its Find.',
    (tester) async {
      final note = await openReviewNote(tester);
      await tester.showKeyboard(note.field);

      await press(tester, LogicalKeyboardKey.keyK, ctrl: true);

      expect(
        (shows: phoneShows(tester), keys: findHasKeys(tester, homeScreen)),
        (shows: 'Home', keys: true),
      );
    },
  );

  group(
    'Given Design pages open over Home on an iPhone with a keyboard attached,',
    () {
      testWidgets(
        "when 'Ship it' is written in its box and ⌥← is pressed, "
        'then the cursor goes back a word, before it, and Design pages stays.',
        (tester) async {
          await openWriting(tester, phoneDrawing);
          await tester.enterText(composerField, 'Ship it');
          await letPageSettle(tester);
          final from = cursorIn(tester, composerField);

          await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

          expect(
            (
              from: from,
              to: cursorIn(tester, composerField),
              shows: phoneShows(tester),
            ),
            (from: 'Ship it'.length, to: 'Ship '.length, shows: 'Design pages'),
          );
        },
        variant: iPhone,
      );

      testWidgets('when ⌥← is pressed, no box with the cursor, '
          'then Home shows, as after its Back.', (tester) async {
        await openOver(tester, phoneDrawing);

        await press(tester, LogicalKeyboardKey.arrowLeft, alt: true);

        expect(phoneShows(tester), 'Home');
      }, variant: iPhone);
    },
  );

  group(
    'Given a page of Design pages open on a phone with a keyboard attached, the keys in its own view,',
    () {
      late FakePageWeb web;

      setUp(() => web = FakePageWeb());

      Future<void> openIt(WidgetTester tester) async {
        await startPhoneWithPage(tester, withAllDoors(), web);
        await showChat(tester, PagesPage.chat.id);
        await openPageIn(tester);
      }

      testWidgets('when Ctrl+K is pressed, as its script hands it on, '
          'then Home shows, the cursor in its Find.', (tester) async {
        await openIt(tester);

        web.shown.tell(const PageKey(SiteKey.findChat));
        await letPageSettle(tester);

        expect(
          (shows: phoneShows(tester), keys: findHasKeys(tester, homeScreen)),
          (shows: 'Home', keys: true),
        );
      });

      testWidgets('when Ctrl+Shift+N is pressed, as its script hands it on, '
          'then no note dialog opens.', (tester) async {
        await openIt(tester);

        web.shown.tell(const PageKey(SiteKey.newNote));
        await letPageSettle(tester);

        expect(noteDialog, findsNothing);
      });
    },
  );

  testWidgets('Given Design pages open on a phone with a keyboard attached, '
      'when Ctrl+/ is pressed, '
      'then Keys lists the keys that work there, and no other.', (
    tester,
  ) async {
    await openOver(tester, phoneDrawing);

    await press(tester, LogicalKeyboardKey.slash, ctrl: true);

    expect(keysListed(tester), [
      [
        'ANYWHERE',
        ...['New chat', 'Ctrl+N'],
        ...['Find in the list', 'Ctrl+F'],
        ...['Find a chat', 'Ctrl+K'],
        ...['Show the keys', 'Ctrl+/'],
        ...['Go back', 'Alt+←'],
      ],
      [
        'IN A CHAT',
        ...['Find in this chat', 'Ctrl+F'],
        ...['Stage what you wrote', 'Ctrl+S'],
        ...['Send', 'Ctrl+Enter'],
      ],
      [
        'IN A PAGE',
        ...['Go to the address', 'Ctrl+L'],
        ...['Reload', 'Ctrl+R'],
        ...['Close', 'Ctrl+W'],
        ...['Forward', 'Alt+→'],
        ...['Send the notes that wait', 'Ctrl+Enter'],
        ...['Save what you wrote', 'Ctrl+S'],
        ...['Bold', 'Ctrl+B'],
        ...['Italic', 'Ctrl+I'],
      ],
    ]);
  });

  testWidgets('Given Design pages open on a tablet with a keyboard attached, '
      'when Ctrl+/ is pressed, '
      'then Keys lists the keys that work there, and no other.', (
    tester,
  ) async {
    await openOver(tester, tablet);

    await press(tester, LogicalKeyboardKey.slash, ctrl: true);

    expect(keysListed(tester), [
      [
        'ANYWHERE',
        ...['New chat', 'Ctrl+N'],
        ...['Find in the list', 'Ctrl+F'],
        ...['Find a chat', 'Ctrl+K'],
        ...['Show the keys', 'Ctrl+/'],
        ...['Go back', 'Alt+←'],
      ],
      [
        'IN A CHAT',
        ...['Find in this chat', 'Ctrl+F'],
        ...['Stage what you wrote', 'Ctrl+S'],
        ...['Send', 'Ctrl+Enter'],
      ],
      [
        'IN A PAGE',
        ...['Go to the address', 'Ctrl+L'],
        ...['Reload', 'Ctrl+R'],
        ...['Close', 'Ctrl+W'],
        ...['Forward', 'Alt+→'],
        ...['Send the notes that wait', 'Ctrl+Enter'],
        ...['Save what you wrote', 'Ctrl+S'],
        ...['Bold', 'Ctrl+B'],
        ...['Italic', 'Ctrl+I'],
      ],
    ]);
  });
}
