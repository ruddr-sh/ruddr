import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/call_connections.dart' show CallConnections;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatDraft;
import 'package:ruddr_flutter/src/model/thread.dart' show YourImage;
import 'package:ruddr_flutter/src/shell/clock_icon.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/goes_on_closed.dart';
import 'package:ruddr_flutter/src/shell/new_chat.dart' show newChatProvider;
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/quick_note.dart' show quickNoteProvider;
import 'package:ruddr_flutter/src/shell/rail_state.dart' show ProjectPage;
import 'package:ruddr_flutter/src/shell/reopen.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:ruddr_flutter/src/shell/window_place.dart';

import '../support/app.dart';
import '../support/begun.dart' show heldIn, type;
import '../support/calls.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/clock_icon.dart';
import '../support/cut_off.dart' show CutOff, comeBack;
import '../support/decision_fixtures.dart';
import '../support/decision_panel.dart';
import '../support/drafts.dart'
    show HangingDraft, HeldPictures, UnreachableDrafts;
import '../support/fixtures.dart';
import '../support/images.dart' show chipOf, searchScreen, waitInComposer;
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/system_window.dart';
import '../support/thread_fixtures.dart' show Threaded;
import '../support/threads.dart' show showThreads;
import '../support/windows_notifications.dart';
import 'chat_name_test.dart' show clickName, nameField;
import 'not_sent_in_every_box_test.dart' show newThreadFields;
import 'package_notifications_test.dart' show startNotifications;
import 'page_edit_test.dart' show changeFirstItem;
import 'post_issue_test.dart'
    show fidelityCard, kestrelOnGitHub, kestrelsNotes, openPost;
import 'quick_note_test.dart' show openNoteDialog, titleField;
import 'window_closed_test.dart' show startClosed;

// A new version that comes while Ruddr's window is closed (platform.md, *With
// its window closed*; A546): Ruddr takes it by itself, and comes back closed,
// with nothing of yours lost.

/// Starts Ruddr as build b1, [install] beside it, on Search's chat, in [frame]
/// with [icon] by the clock, and [note] for what it says closed.
Future<void> startB1(
  WidgetTester tester, {
  required FakeInstall install,
  required WindowFrame frame,
  required FakeBackend backend,
  FakeClockIcon? icon,
  FakeClosedNote? note,
  SystemNotifications? notifications,
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      ...runningBuild('b1', install: install),
      ...byTheClock(icon ?? FakeClockIcon(), note: note),
      systemNotificationsProvider.overrideWithValue(notifications),
      ...overrides,
    ],
  );
  await showChat(tester, ChatState.search.id);
  await settle(tester);
}

/// Starts the new version as `main` starts it with what [install] was asked to
/// give it, its window closed.
Future<ClosingFrame> startNext(
  WidgetTester tester, {
  required FakeInstall install,
  required FakeBackend backend,
  SystemNotifications? notifications,
}) async {
  await tester.pumpWidget(const SizedBox());
  final frame = ClosingFrame(closed: true);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      ...startedWith(viewIn(install.starts.single)),
      ...byTheClock(FakeClockIcon()),
      systemNotificationsProvider.overrideWithValue(notifications),
    ],
  );
  await settle(tester);
  return frame;
}

/// No version started, and Ruddr not ended.
final nothingYet = isA<({List<List<String>> starts, List<FrameCall> ends})>()
    .having((stands) => stands.starts, 'versions started', isEmpty)
    .having((stands) => stands.ends, 'what the window was asked', isEmpty);

void main() {
  testWidgets('Given Ruddr closed by the clock, '
      'when a new version has been there for a minute, '
      'then it starts, to stay closed, and this one ends.', (tester) async {
    final install = FakeInstall(build: 'b1');
    final frame = ClosingFrame();
    await startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
    );
    frame.close();
    await settle(tester);

    install.install('b2');
    await deliver(tester);
    await tester.pump(renewsAfter);
    await settle(tester);

    expect(install.starts.single, contains('--closed'));
    expect(frame.calls, [FrameCall.quit]);
  });

  testWidgets('Given a new version there already, '
      'when you close Ruddr and open it within the minute, '
      'then it is as you left it, the new version waiting for Reopen.', (
    tester,
  ) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final icon = FakeClockIcon();
    await startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
      icon: icon,
    );

    frame.close();
    await tester.pump(renewsAfter ~/ 2);
    icon.pick(ClockPick.open);
    await tester.pump(renewsAfter);
    await settle(tester);

    expect(install.starts, isEmpty);
    expect(find.byType(ReopenButton), findsOneWidget);
  });

  group("Given Ruddr on b1, its window Windows' own,", () {
    late FakeInstall install;
    late FakeClockIcon icon;
    late SystemWindow window;

    setUp(() {
      install = FakeInstall(build: 'b1');
      icon = FakeClockIcon();
      window = SystemWindow();
    });

    /// Starts Ruddr in [frame], which has [window].
    Future<void> start(WidgetTester tester, WindowFrame frame) => startB1(
      tester,
      install: install,
      frame: frame,
      backend: callsBackend(),
      icon: icon,
    );

    /// Opens it by its icon, and has b2 there for as long as Ruddr waits before
    /// it takes one by itself.
    Future<void> openAsB2Comes(WidgetTester tester) async {
      icon.pick(ClockPick.open);
      await settle(tester);
      install.install('b2');
      await deliver(tester);
      await tester.pump(renewsAfter);
      await settle(tester);
    }

    testWidgets(
      'when it is minimized, closed from the taskbar and opened as b2 comes, '
      'then its window stays open, b2 waiting for your Reopen.',
      (tester) async {
        await start(tester, await openWindow(tester, window, KeptPlaces(null)));
        window
          ..minimized = true
          ..closeFromTaskbar();
        await settle(tester);

        await openAsB2Comes(tester);

        expect(
          (
            started: install.starts.length,
            hidden: window.hidden,
            ended: window.ended,
          ),
          (started: 0, hidden: false, ended: false),
        );
        expect(find.byType(ReopenButton), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );

    testWidgets(
      'when it started closed, left maximized, and is opened as b2 comes, '
      'then its window stays open, b2 waiting for your Reopen.',
      (tester) async {
        final places = KeptPlaces(
          const WindowPlace(
            Rect.fromLTWH(100, 100, 1280, 800),
            maximized: true,
          ),
        );
        await start(tester, await startClosed(tester, window, places));

        await openAsB2Comes(tester);

        expect(
          (
            started: install.starts.length,
            hidden: window.hidden,
            ended: window.ended,
          ),
          (started: 0, hidden: false, ended: false),
        );
        expect(find.byType(ReopenButton), findsOneWidget);
      },
      variant: TargetPlatformVariant.only(TargetPlatform.windows),
    );
  });

  group('Given Ruddr closed, about to start the new version there,', () {
    late FakeInstall install;
    late ClosingFrame frame;

    setUp(() {
      install = FakeInstall(build: 'b2');
      frame = ClosingFrame();
    });

    /// Closes it for as long as Ruddr waits before it takes one by itself, and
    /// opens it as Ruddr is to start it.
    Future<void> openAsItStarts(WidgetTester tester) async {
      await startB1(
        tester,
        install: install,
        frame: frame,
        backend: callsBackend(),
      );
      frame
        ..close()
        ..opensMeanwhile = true;
      await tester.pump(renewsAfter);
      await settle(tester);
    }

    testWidgets('when you open it just then, '
        'then it stays open, the new version waiting for Reopen.', (
      tester,
    ) async {
      await openAsItStarts(tester);

      expect((starts: install.starts, ends: frame.calls), nothingYet);
      expect(frame.closed.value, isFalse);
      expect(find.byType(ReopenButton), findsOneWidget);
    });

    testWidgets('when you open it just then and close it again for a minute, '
        'then the new version starts, to stay closed.', (tester) async {
      await openAsItStarts(tester);

      frame.close();
      await tester.pump(renewsAfter);
      await settle(tester);

      expect(install.starts.single, contains('--closed'));
    });
  });

  group('Given Ruddr on b1, holding what no other start of it would have,', () {
    late FakeInstall install;
    late ClosingFrame frame;

    setUp(() {
      install = FakeInstall(build: 'b1');
      frame = ClosingFrame();
    });

    /// Closes its window, and has b2 there for as long as Ruddr waits before
    /// it takes one by itself.
    Future<void> closeAsB2Comes(WidgetTester tester) async {
      frame.close();
      await settle(tester);
      install.install('b2');
      await deliver(tester);
      await tester.pump(renewsAfter);
      await settle(tester);
    }

    testWidgets(
      "when it is closed with an image in Search's box on its way to the server, "
      'then b2 waits until the server has it.',
      (tester) async {
        final backend = HeldPictures(chats: ChatState.atRest);
        await startB1(tester, install: install, frame: frame, backend: backend);
        waitInComposer(
          tester,
          ChatState.search.id,
          YourImage(name: 'search-light.png', bytes: searchScreen()),
        );
        await settle(tester);

        await closeAsB2Comes(tester);
        final before = install.starts.length;
        backend.letThrough();
        await deliver(tester);
        await tester.pump(renewsAfter);
        await settle(tester);

        expect(
          (before: before, after: install.starts.length),
          (before: 0, after: 1),
        );
      },
    );

    testWidgets(
      'when it is closed with "Both widths, please." in Search, an older write of its box lost as the connection went and came back, which can still get there, '
      'then b2 waits until it no longer can, the server left with "Both widths, please.".',
      (tester) async {
        final backend = HangingDraft(
          chats: ChatState.atRest,
          drafts: {ChatState.search.id: const ChatDraft(text: '', version: 0)},
        );
        await startB1(tester, install: install, frame: frame, backend: backend);
        await writeInComposer(tester, 'Both widths');
        await tester.pump(draftPause);
        await writeInComposer(tester, 'Both widths, please.');
        await tester.pump(draftPause);
        await deliver(tester);

        frame.close();
        await settle(tester);
        install.install('b2');
        await deliver(tester);
        // Lost so late that it can still get there as b2's minute is over.
        const canLand = CallConnections.callWithin;
        await tester.pump(renewsAfter - canLand ~/ 2);
        await backend.dropAndComeBack();
        await deliver(tester);
        await tester.pump(canLand ~/ 2);
        await settle(tester);
        final before = install.starts.length;
        backend.lands();
        await deliver(tester);
        await tester.pump(renewsAfter);
        await settle(tester);

        expect(
          (
            before: before,
            after: install.starts.length,
            server: backend.draftOf(ChatState.search.id)?.text,
          ),
          (before: 0, after: 1, server: 'Both widths, please.'),
        );
      },
    );

    testWidgets(
      'when it is closed with a title begun for a quick note with the connection gone, '
      'then b2 waits until the connection is back and the server has it.',
      (tester) async {
        final backend = CutOff(
          chats: ChatState.atRest,
          projects: Projects.all,
          clock: drawingClock(CallsPage.at),
        );
        await startB1(tester, install: install, frame: frame, backend: backend);
        backend.goAway();
        await settle(tester);
        containerOf(tester).read(quickNoteProvider.notifier)
          ..open()
          ..write('Ask about the filter')
          ..close();
        await tester.pump(draftPause);
        await settle(tester);

        await closeAsB2Comes(tester);
        final before = install.starts.length;
        await comeBack(tester, backend);
        await tester.pump(renewsAfter);
        await settle(tester);

        expect(
          (before: before, after: install.starts.length),
          (before: 0, after: 1),
        );
      },
    );

    testWidgets("when it is closed with words the server didn't get, "
        'then b2 waits for your Reopen.', (tester) async {
      await startB1(
        tester,
        install: install,
        frame: frame,
        backend: UnreachableDrafts(chats: ChatState.atRest),
      );
      await writeInComposer(tester, 'Try it with no filter');
      await tester.pump(draftPause);
      tester.takeException();

      await closeAsB2Comes(tester);

      expect((starts: install.starts, ends: frame.calls), nothingYet);
    });

    testWidgets('when it is closed with changes to a page not saved, '
        'then b2 waits for your Reopen.', (tester) async {
      final web = FakePageWeb();
      await startWithPage(
        tester,
        MarkdownPage.backend(),
        web,
        frame: frame,
        overrides: [
          ...runningBuild('b1', install: install),
          ...byTheClock(FakeClockIcon()),
        ],
      );
      await openPageExpanded(tester);
      await tester.tap(inLiveHead(find.text('Edit')));
      await letPageSettle(tester);
      await changeFirstItem(tester, web);

      await closeAsB2Comes(tester);

      expect((starts: install.starts, ends: frame.calls), nothingYet);
    });

    testWidgets('when it is closed with Post as an issue open, '
        'then b2 waits for your Reopen.', (tester) async {
      await startB1(
        tester,
        install: install,
        frame: frame,
        backend: kestrelsNotes(kestrelOnGitHub),
      );
      await showProject(tester, Projects.kestrel.id, page: ProjectPage.notes);
      await settle(tester);
      await openPost(tester, fidelityCard);

      await closeAsB2Comes(tester);

      expect((starts: install.starts, ends: frame.calls), nothingYet);
    });

    testWidgets("when it is closed with A picked in P8, which isn't answered, "
        'then b2 waits for your Reopen.', (tester) async {
      await showDecision(
        tester,
        DecisionsPage.backend(),
        DecisionsPage.p8.id,
        frame: frame,
        overrides: [
          ...runningBuild('b1', install: install),
          ...byTheClock(FakeClockIcon()),
        ],
      );
      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);

      await closeAsB2Comes(tester);

      expect((starts: install.starts, ends: frame.calls), nothingYet);
    });

    testWidgets("when it is closed with your answer to P8 on its way, "
        'then b2 waits until the server takes it.', (tester) async {
      final takes = Completer<void>();
      await showDecision(
        tester,
        DecisionsPage.backend()..decidedAfter = takes.future,
        DecisionsPage.p8.id,
        frame: frame,
        overrides: [
          ...runningBuild('b1', install: install),
          ...byTheClock(FakeClockIcon()),
        ],
      );
      await tester.tap(inPanel(find.text('Docked, with Pop out')));
      await settle(tester);
      await clickFoot(tester, 'Answer A');

      await closeAsB2Comes(tester);
      final before = install.starts.length;
      takes.complete();
      await deliver(tester);
      await tester.pump(renewsAfter);
      await settle(tester);

      expect(
        (before: before, after: install.starts.length),
        (before: 0, after: 1),
      );
    });

    testWidgets("when it is closed with another name typed for Search, "
        'then b2 waits for your Reopen.', (tester) async {
      await startB1(
        tester,
        install: install,
        frame: frame,
        backend: callsBackend(),
      );
      await clickName(tester, ChatState.search.name);
      await tester.enterText(nameField, 'Search, its empty state');

      await closeAsB2Comes(tester);

      expect((starts: install.starts, ends: frame.calls), nothingYet);
    });
  });

  testWidgets('Given words begun to Search as Ruddr was closed, '
      'when the new version it took is opened, '
      'then it is on Search, your words in its box.', (tester) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final backend = callsBackend();
    await startB1(tester, install: install, frame: frame, backend: backend);
    await writeInComposer(tester, 'Try it with no filter');
    frame.close();
    await tester.pump(renewsAfter);
    await settle(tester);

    final next = await startNext(tester, install: install, backend: backend);
    await next.bringForward();
    await settle(tester);

    expect(containerOf(tester).read(openChatIdProvider), ChatState.search.id);
    expect(
      tester.widget<EditableText>(composerField).controller.text,
      'Try it with no filter',
    );
  });

  testWidgets('Given words begun in a new chat as Ruddr was closed, '
      'when the new version it took is opened, '
      'then it is on that new chat, your words in its box.', (tester) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final backend = callsBackend();
    await startB1(tester, install: install, frame: frame, backend: backend);
    containerOf(tester).read(newChatProvider.notifier).open();
    await settle(tester);
    await writeInComposer(tester, 'Look into the slow start');
    await tester.pump(draftPause);
    await deliver(tester);
    frame.close();
    await tester.pump(renewsAfter);
    await settle(tester);

    final next = await startNext(tester, install: install, backend: backend);
    await next.bringForward();
    await settle(tester);

    expect(containerOf(tester).read(newChatProvider), isNotNull);
    expect(
      tester.widget<EditableText>(composerField).controller.text,
      'Look into the slow start',
    );
  });

  testWidgets("Given an image in Search's box as Ruddr was closed, "
      'when the new version it took is opened, '
      'then it is on Search, the image in its box.', (tester) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final backend = callsBackend();
    await startB1(tester, install: install, frame: frame, backend: backend);
    waitInComposer(
      tester,
      ChatState.search.id,
      YourImage(name: 'search-light.png', bytes: searchScreen()),
    );
    await settle(tester);
    frame.close();
    await tester.pump(renewsAfter);
    await settle(tester);

    final next = await startNext(tester, install: install, backend: backend);
    await next.bringForward();
    await settle(tester);

    expect(containerOf(tester).read(openChatIdProvider), ChatState.search.id);
    expect(chipOf('search-light.png'), findsOneWidget);
  });

  testWidgets("Given A picked and words begun in P8's box as Ruddr was closed, "
      'when the new version it took is opened, '
      'then P8 has A picked, your words in its box.', (tester) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final backend = DecisionsPage.backend();
    await showDecision(
      tester,
      backend,
      DecisionsPage.p8.id,
      frame: frame,
      overrides: [
        ...runningBuild('b1', install: install),
        ...byTheClock(FakeClockIcon()),
      ],
    );
    await tester.tap(inPanel(find.text('Docked, with Pop out')));
    await settle(tester);
    await writeInDecision(tester, 'Expand is enough.');
    frame.close();
    await tester.pump(renewsAfter);
    await settle(tester);

    final next = await startNext(tester, install: install, backend: backend);
    await next.bringForward();
    await settle(tester);

    expect(heldIn(tester, decisionWords), 'Expand is enough.');
    expect(footButton('Answer A'), findsOneWidget);
  });

  testWidgets('Given a title begun for a quick note as Ruddr was closed, '
      'when you open the note dialog in the new version it took, '
      'then it holds the title.', (tester) async {
    final install = FakeInstall(build: 'b2');
    final frame = ClosingFrame();
    final backend = callsBackend();
    await startB1(tester, install: install, frame: frame, backend: backend);
    containerOf(tester).read(quickNoteProvider.notifier)
      ..open()
      ..write('Ask about the filter')
      ..close();
    await settle(tester);
    frame.close();
    await tester.pump(renewsAfter);
    await settle(tester);

    final next = await startNext(tester, install: install, backend: backend);
    await next.bringForward();
    await settle(tester);
    await openNoteDialog(tester);

    expect(heldIn(tester, titleField), 'Ask about the filter');
  });

  testWidgets(
    "Given a title begun for a new thread of Design pages as Ruddr was closed, "
    'when you open its Threads in the new version it took, '
    'then the box for a new thread holds the title.',
    (tester) async {
      final install = FakeInstall(build: 'b2');
      final frame = ClosingFrame();
      final backend = Threaded.backend();
      await showThreads(
        tester,
        backend,
        frame: frame,
        overrides: [
          ...runningBuild('b1', install: install),
          ...byTheClock(FakeClockIcon()),
        ],
      );
      await type(tester, newThreadFields.first, 'Round 5');
      frame.close();
      await tester.pump(renewsAfter);
      await settle(tester);

      final next = await startNext(tester, install: install, backend: backend);
      await next.bringForward();
      await settle(tester);

      expect(heldIn(tester, newThreadFields.first), 'Round 5');
    },
  );

  testWidgets(
    "Given a call of Cadernos's in Windows' notifications from before Ruddr took a new version, "
    'when you open it, '
    'then the new one opens on Cadernos.',
    (tester) async {
      final windows = FakeWindowsToasts(tester.binding.defaultBinaryMessenger);
      final before = await startNotifications(from: null);
      await before.show(CallsPage.cadernosFinished);
      final install = FakeInstall(build: 'b2');
      final frame = ClosingFrame();
      final backend = callsBackend();
      await startB1(tester, install: install, frame: frame, backend: backend);
      frame.close();
      await tester.pump(renewsAfter);
      await settle(tester);
      final next = await startNext(
        tester,
        install: install,
        backend: backend,
        notifications: await startNotifications(from: null),
      );

      windows.click(openedPayload(CallsPage.cadernosFinished));
      await settle(tester);

      expect(next.closed.value, isFalse);
      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatState.cadernos.id,
      );
    },
  );
}
