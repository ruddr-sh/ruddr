import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/phone/page_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../shell/projects_rail_test.dart' show viewLink;
import '../support/app.dart';
import '../support/chat_find.dart';
import '../support/files_fixtures.dart';
import '../support/fixtures.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/motion.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import '../support/way_back.dart';
import '../support/work_fixtures.dart';
import 'files_test.dart' show showFilesOnPhone;
import 'find_widens_test.dart'
    show openPagesOnThePhone, openProjectViewOnThePhone;
import 'home_find_test.dart' show homeGlass, typeIn, wordsIn;
import 'projects_test.dart' show homeChats;

// Android's Back closes the Find on show, words in it or not, before it goes
// back from the screen, as Escape does on the desktop (navigation.md, *the
// system's Back is Escape*; back/p1 A; L667). The keyboard takes a Back of
// its own first, which never reaches Ruddr. ← leaves with words in it, as ‹
// does.

/// How far apart two quick presses are.
const quick = Duration(milliseconds: 120);

/// Whether Ruddr last told Android that it takes Back itself: until it does,
/// Android leaves the app on its own.
bool Function() hearTakesBack(WidgetTester tester) {
  var takes = false;
  // The app tells Android only while it runs, in front or behind.
  tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
  final messenger = tester.binding.defaultBinaryMessenger;
  messenger.setMockMethodCallHandler(SystemChannels.platform, (call) async {
    if (call.method == 'SystemNavigator.setFrameworkHandlesBack') {
      takes = call.arguments as bool;
    }
    return null;
  });
  addTearDown(
    () => messenger.setMockMethodCallHandler(SystemChannels.platform, null),
  );
  return () => takes;
}

void main() {
  readsSemantics();

  group('Given the chats of five projects on the phone, Home in Chats,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: TeamState.atRest));

    Future<void> openFind(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await tapAndSettle(tester, homeGlass);
    }

    testWidgets(
      "when you type 'Contag' in Find and press Back, "
      'then Home stands whole, every chat listed, and the app is still open.',
      (tester) async {
        final left = hearLeaving(tester);
        await openFind(tester);
        final before = homeChats(tester);
        await typeIn(tester, Home, 'Contag');

        await backsInARow(tester, 1, apart: quick);

        expect(homeChats(tester), before);
        expect(homeGlass, findsOneWidget);
        expect(left, isEmpty);
      },
    );

    testWidgets(
      "when you type 'Contag' in Find and press Back twice, 120 ms apart, "
      'then the app leaves, once.',
      (tester) async {
        final left = hearLeaving(tester);
        await openFind(tester);
        await typeIn(tester, Home, 'Contag');

        await backsInARow(tester, 2, apart: quick);

        expect(left, hasLength(1));
        expect(homeGlass, findsOneWidget);
      },
    );

    testWidgets('when you open Find and press Back with nothing typed, '
        'then Find closes to its glass, and the app is still open.', (
      tester,
    ) async {
      final left = hearLeaving(tester);
      await openFind(tester);

      await backsInARow(tester, 1, apart: quick);

      expect(homeGlass, findsOneWidget);
      expect(left, isEmpty);
    });

    testWidgets("when you type 'Contag' in Find, "
        'then Ruddr has told Android that it takes Back.', (tester) async {
      final takesBack = hearTakesBack(tester);
      await openFind(tester);

      await typeIn(tester, Home, 'Contag');

      expect(takesBack(), isTrue);
    });

    testWidgets(
      "when you type 'Contag' in Find, open Contagens and press Back, "
      'then Home shows with Contag still in Find.',
      (tester) async {
        await openFind(tester);
        await typeIn(tester, Home, 'Contag');
        await tapAndSettle(tester, chatRowOf('Contagens'));

        await backsInARow(tester, 1, apart: quick);

        expect((phoneShows(tester), wordsIn(tester, Home)), ('Home', 'Contag'));
      },
    );
  });

  testWidgets(
    'Given the chats of five projects on the phone, Home in Projects, '
    "when you type 'Lar' in Find and press Back, "
    'then Find closes to its glass, and the app is still open.',
    (tester) async {
      final left = hearLeaving(tester);
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: FakeBackend(chats: TeamState.atRest));
      await tapAndSettle(tester, viewLink('Projects'));
      await tapAndSettle(tester, homeGlass);
      await typeIn(tester, Home, 'Lar');

      await backsInARow(tester, 1, apart: quick);

      expect(homeGlass, findsOneWidget);
      expect(left, isEmpty);
    },
  );

  group("Given kestrel's Notes open from Projects on the phone,", () {
    testWidgets("when you type 'need' in Find and press Back, "
        'then the Notes stay, Find empty.', (tester) async {
      await openProjectViewOnThePhone(tester, 'Notes');
      await typeIn(tester, ListScreen, 'need');

      await backsInARow(tester, 1, apart: quick);

      expect(
        (phoneShows(tester), wordsIn(tester, ListScreen)),
        ("kestrel's Notes", ''),
      );
    });

    testWidgets(
      "when you type 'need' in Find and press Back twice, 120 ms apart, "
      'then Home shows.',
      (tester) async {
        await openProjectViewOnThePhone(tester, 'Notes');
        await typeIn(tester, ListScreen, 'need');

        await backsInARow(tester, 2, apart: quick);

        expect(phoneShows(tester), 'Home');
      },
    );

    testWidgets('when you press Back with nothing in Find, '
        'then Home shows.', (tester) async {
      await openProjectViewOnThePhone(tester, 'Notes');

      await backsInARow(tester, 1, apart: quick);

      expect(phoneShows(tester), 'Home');
    });

    testWidgets("when you type 'need' in Find and tap ←, "
        'then Home shows.', (tester) async {
      await openProjectViewOnThePhone(tester, 'Notes');
      await typeIn(tester, ListScreen, 'need');

      await arrowsInARow(tester, 1, apart: quick);

      expect(phoneShows(tester), 'Home');
    });
  });

  testWidgets("Given kestrel's Overview open from Projects on the phone, "
      "when you type 'pages' in Find and press Back, "
      'then the Overview stays, Find empty.', (tester) async {
    await openProjectViewOnThePhone(tester, 'Overview');
    await typeIn(tester, ListScreen, 'pages');

    await backsInARow(tester, 1, apart: quick);

    expect(
      (phoneShows(tester), wordsIn(tester, ListScreen)),
      ("kestrel's Overview", ''),
    );
  });

  testWidgets("Given kestrel's Decisions open from Projects on the phone, "
      "when you type 'pages' in Find and press Back, "
      'then the Decisions stay, Find empty.', (tester) async {
    await openProjectViewOnThePhone(tester, 'Decisions');
    await typeIn(tester, ListScreen, 'pages');

    await backsInARow(tester, 1, apart: quick);

    expect(
      (phoneShows(tester), wordsIn(tester, ListScreen)),
      ("kestrel's Decisions", ''),
    );
  });

  testWidgets("Given Design pages' Pages open on the phone, "
      "when you type 'stand' in Find and press Back, "
      'then the Pages stay, Find empty.', (tester) async {
    await openPagesOnThePhone(tester);
    await typeIn(tester, ListScreen, 'stand');

    await backsInARow(tester, 1, apart: quick);

    expect(
      (phoneShows(tester), wordsIn(tester, ListScreen)),
      ("Design pages' Pages", ''),
    );
  });

  group("Given Design pages' Threads open on the phone,", () {
    Future<void> openThreads(WidgetTester tester) async {
      await startThreadedPhone(tester, Threaded.backend());
      await goThrough(tester, PanelKind.threads);
      await settle(tester);
    }

    testWidgets("when you type 'context' in Find and press Back, "
        'then the Threads stay, Find empty.', (tester) async {
      await openThreads(tester);
      await typeIn(tester, ListScreen, 'context');

      await backsInARow(tester, 1, apart: quick);

      expect(
        (phoneShows(tester), wordsIn(tester, ListScreen)),
        ('threads', ''),
      );
    });

    testWidgets(
      "when you type 'context' in Find, open A context with no window and press Back, "
      'then the Threads show with context still in Find.',
      (tester) async {
        await openThreads(tester);
        await typeIn(tester, ListScreen, 'context');
        await tapAndSettle(tester, cardOf(Threaded.context));

        await backsInARow(tester, 1, apart: quick);

        expect(
          (phoneShows(tester), wordsIn(tester, ListScreen)),
          ('threads', 'context'),
        );
      },
    );

    testWidgets('when you press Back with nothing in Find, '
        'then the chat shows.', (tester) async {
      await openThreads(tester);

      await backsInARow(tester, 1, apart: quick);

      expect(phoneShows(tester), 'Design pages');
    });
  });

  testWidgets("Given Design pages' Find open on the phone, "
      "when you type 'context' in it and press Back, "
      'then the chat shows.', (tester) async {
    await startThreadedPhone(tester, Threaded.backend());
    await chooseChatFind(tester);
    await lookInChat(tester, 'context');

    await backsInARow(tester, 1, apart: quick);

    expect(phoneShows(tester), 'Design pages');
  });

  testWidgets("Given kestrel's Files open on the phone, "
      "when you type 'socket' in Find and press Back, "
      'then the Files stay, Find empty.', (tester) async {
    await showFilesOnPhone(
      tester,
      CodeFiles.backend(
        chats: CodeWork.chats,
        worktrees: CodeFiles.worktrees,
        files: CodeFiles.files,
      ),
    );
    await typeIn(tester, ListScreen, 'socket');

    await backsInARow(tester, 1, apart: quick);

    expect(
      (phoneShows(tester), wordsIn(tester, ListScreen)),
      ("kestrel's Files", ''),
    );
  });
}
