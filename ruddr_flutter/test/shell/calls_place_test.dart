import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/thread.dart' show AgentMessage;
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/pc_presence.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart' show moveAppTo;

/// Starts the app on [backend] in [frame], a desktop window, with the PC's
/// [presence] when given, and lets its first place reach the server.
Future<void> startOnDesktop(
  WidgetTester tester,
  FakeBackend backend, {
  required FakeFrame frame,
  FakePresence? presence,
}) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: frame,
    clock: drawingClock(CallsPage.at),
    overrides: [
      if (presence != null) pcPresenceProvider.overrideWithValue(presence),
    ],
  );
  await deliver(tester);
}

/// Starts the app on [backend] at the phone drawing's size, and lets its
/// first place reach the server.
Future<void> startOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(CallsPage.at));
  await deliver(tester);
}

/// Where the desktop app is on Windows, in front or behind, reading Search
/// or no chat.
AppPlace onWindows({required bool front, bool search = false}) => AppPlace(
  platform: TargetPlatform.windows,
  front: front,
  chat: search ? ChatState.search.id : null,
  reads: [if (search) conversationNamed(ChatState.search.id.value)],
);

void main() {
  testWidgets('Given a desktop window that has the focus, on a PC in use, '
      'when the app starts, '
      'then it tells the server it is in front on Windows, reading no chat.', (
    tester,
  ) async {
    final backend = callsBackend();

    await startOnDesktop(tester, backend, frame: FakeFrame());

    expect(backend.places, [onWindows(front: true)]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Given the desktop app in front, reading no chat, '
      "when Search's chat opens, "
      'then it tells the server it reads Search, in front.', (tester) async {
    final backend = callsBackend();
    await startOnDesktop(tester, backend, frame: FakeFrame());

    await showChat(tester, ChatState.search.id);

    expect(backend.places.last, onWindows(front: true, search: true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Given the desktop app in front, reading Search's chat, "
      'when its window loses the focus to another app, '
      'then it tells the server it is behind, on Search.', (tester) async {
    final backend = callsBackend();
    final frame = FakeFrame();
    await startOnDesktop(tester, backend, frame: frame);
    await showChat(tester, ChatState.search.id);

    frame.focused.value = false;
    await deliver(tester);

    expect(backend.places.last, onWindows(front: false, search: true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Given the desktop app behind another app, on Search's chat, "
      'when its window takes the focus back, '
      'then it tells the server it is in front again, on Search.', (
    tester,
  ) async {
    final backend = callsBackend();
    final frame = FakeFrame(focused: false);
    await startOnDesktop(tester, backend, frame: frame);
    await showChat(tester, ChatState.search.id);

    frame.focused.value = true;
    await deliver(tester);

    expect(backend.places.last, onWindows(front: true, search: true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Given the desktop app in front, reading Search's chat, "
      'when a minute passes with nothing changed, '
      'then it tells the server the same place again.', (tester) async {
    final backend = callsBackend();
    await startOnDesktop(tester, backend, frame: FakeFrame());
    await showChat(tester, ChatState.search.id);
    final told = backend.places.length;

    await tester.pump(placeAgain);
    await deliver(tester);

    expect(backend.places.skip(told), [onWindows(front: true, search: true)]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets(
    'Given a focused desktop window on a PC whose last input was just under 5 minutes ago, '
    'when 5 more seconds pass with no input, '
    'then the app tells the server it is behind.',
    (tester) async {
      final backend = callsBackend();
      final presence = FakePresence(
        idle: awayAfter - const Duration(seconds: 2),
      );
      await startOnDesktop(
        tester,
        backend,
        frame: FakeFrame(),
        presence: presence,
      );

      presence.idle = awayAfter + const Duration(seconds: 3);
      await tester.pump(presenceRead);
      await deliver(tester);

      expect(backend.places.last, onWindows(front: false));
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets('Given a focused desktop window on a PC in use, '
      'when its screen locks and 5 seconds pass, '
      'then the app tells the server it is behind.', (tester) async {
    final backend = callsBackend();
    final presence = FakePresence();
    await startOnDesktop(
      tester,
      backend,
      frame: FakeFrame(),
      presence: presence,
    );

    presence.locked = true;
    await tester.pump(presenceRead);
    await deliver(tester);

    expect(backend.places.last, onWindows(front: false));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Given a focused desktop window that draws no more frames, '
      "when its PC's screen locks and 5 seconds pass, "
      'then the app tells the server it is behind.', (tester) async {
    final backend = callsBackend();
    final presence = FakePresence();
    await startOnDesktop(
      tester,
      backend,
      frame: FakeFrame(),
      presence: presence,
    );
    addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
    await moveAppTo(tester, AppLifecycleState.hidden);

    presence.locked = true;
    await tester.binding.delayed(presenceRead);
    await tester.idle();

    expect(backend.places.last, onWindows(front: false));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Given a focused desktop window on a PC left for over 5 minutes, '
      'when its input comes back and 5 seconds pass, '
      'then the app tells the server it is in front again.', (tester) async {
    final backend = callsBackend();
    final presence = FakePresence(idle: awayAfter + const Duration(minutes: 1));
    await startOnDesktop(
      tester,
      backend,
      frame: FakeFrame(),
      presence: presence,
    );

    presence.idle = Duration.zero;
    await tester.pump(presenceRead);
    await deliver(tester);

    expect(backend.places, [onWindows(front: false), onWindows(front: true)]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets("Given the desktop app in front, reading Search's chat, "
      "when Larch's project view opens over it, "
      'then it tells the server it reads no chat.', (tester) async {
    final backend = callsBackend();
    await startOnDesktop(tester, backend, frame: FakeFrame());
    await showChat(tester, ChatState.search.id);

    await showProject(tester, Projects.larch.id);

    expect(backend.places.last, onWindows(front: true));
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('Given a desktop window on a Mac that has the focus, '
      'when the app starts, '
      'then it tells the server it is in front on macOS, reading no chat.', (
    tester,
  ) async {
    final backend = callsBackend();

    await startOnDesktop(tester, backend, frame: FakeFrame());

    expect(backend.places, [
      const AppPlace(platform: TargetPlatform.macOS, front: true),
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.macOS));

  testWidgets('Given a desktop window on Linux that has the focus, '
      'when the app starts, '
      'then it tells the server it is in front on Linux, reading no chat.', (
    tester,
  ) async {
    final backend = callsBackend();

    await startOnDesktop(tester, backend, frame: FakeFrame());

    expect(backend.places, [
      const AppPlace(platform: TargetPlatform.linux, front: true),
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.linux));

  testWidgets('Given the phone app shown on an iPhone, '
      'when it starts on Home, '
      'then it tells the server it is in front on iOS, reading no chat.', (
    tester,
  ) async {
    final backend = callsBackend();

    await startOnPhone(tester, backend);

    expect(backend.places, [
      const AppPlace(platform: TargetPlatform.iOS, front: true),
    ]);
  }, variant: TargetPlatformVariant.only(TargetPlatform.iOS));

  testWidgets('Given the phone app shown, '
      'when it starts on Home, '
      'then it tells the server it is in front on Android, reading no chat.', (
    tester,
  ) async {
    final backend = callsBackend();

    await startOnPhone(tester, backend);

    expect(backend.places, [
      const AppPlace(platform: TargetPlatform.android, front: true),
    ]);
  });

  testWidgets('Given the phone app in front on Home, '
      'when Android sends it to the background, '
      'then it tells the server it is behind.', (tester) async {
    final backend = callsBackend();
    await startOnPhone(tester, backend);

    await moveAppTo(tester, AppLifecycleState.paused);
    await deliver(tester);

    expect(
      backend.places.last,
      const AppPlace(platform: TargetPlatform.android, front: false),
    );
  });

  testWidgets('Given the phone app in the background, '
      'when you bring it back, '
      'then it tells the server it is in front again.', (tester) async {
    final backend = callsBackend();
    await startOnPhone(tester, backend);
    await moveAppTo(tester, AppLifecycleState.paused);
    await deliver(tester);

    await moveAppTo(tester, AppLifecycleState.resumed);
    await deliver(tester);

    expect(
      backend.places.last,
      const AppPlace(platform: TargetPlatform.android, front: true),
    );
  });

  group(
    "Given the phone app in front on Search's chat, its row telling of a reply that its thread hasn't,",
    () {
      final reply = AgentMessage(
        id: 'r1',
        at: CallsPage.at.add(const Duration(minutes: 1)),
        text: 'The second won.',
      );
      late FakeBackend backend;

      setUp(() => backend = callsBackend());

      Future<void> tellsAhead(WidgetTester tester) async {
        await startOnPhone(tester, backend);
        await showChat(tester, ChatState.search.id);
        await changeChat(
          tester,
          backend,
          ChatState.search.id,
          (chat) => chat.copyWith(line: reply),
        );
      }

      testWidgets('when nothing else comes, '
          'then it tells the server it is on Search, reading nothing (A674).', (
        tester,
      ) async {
        await tellsAhead(tester);

        expect(
          backend.places.last,
          AppPlace(
            platform: TargetPlatform.android,
            front: true,
            chat: ChatState.search.id,
          ),
        );
      });

      testWidgets('when the reply comes to its thread, '
          'then it tells the server it reads Search again (A674).', (
        tester,
      ) async {
        await tellsAhead(tester);

        backend.write(ChatState.search.id, [reply]);
        await deliver(tester);

        expect(
          backend.places.last,
          AppPlace(
            platform: TargetPlatform.android,
            front: true,
            chat: ChatState.search.id,
            reads: [conversationNamed(ChatState.search.id.value)],
          ),
        );
      });
    },
  );

  testWidgets(
    'Given the phone app in front on Home, '
    "when Search's decision opens on its own screen, "
    "then it tells the server it is on Search's chat, reading the decision (A674).",
    (tester) async {
      final backend = callsBackend();
      await startOnPhone(tester, backend);
      await readDecisions(tester);

      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).open(DecisionsPage.search.id);
      await deliver(tester);

      expect(
        backend.places.last,
        AppPlace(
          platform: TargetPlatform.android,
          front: true,
          chat: ChatState.search.id,
          reads: [decisionNamed(DecisionsPage.search.id.value)],
        ),
      );
    },
  );

  testWidgets(
    "Given a new chat's draft on the phone, and Search's decision in a toast over it, "
    'when you tap its Open, '
    "then the app tells the server it is on Search's chat, reading the decision (A674).",
    (tester) async {
      final backend = callsBackend();
      await startOnPhone(tester, backend);
      await readDecisions(tester);
      await tapPlus(tester);
      backend.call(shownAs(CallsPage.searchDecision, CallShow.toast));
      await deliver(tester);
      await tester.pump(motionLimit);

      await tester.tap(onToast(find.text('Open')));
      await deliver(tester);

      expect(
        backend.places.last,
        AppPlace(
          platform: TargetPlatform.android,
          front: true,
          chat: ChatState.search.id,
          reads: [decisionNamed(DecisionsPage.search.id.value)],
          shown: [CallsPage.searchDecision.id],
          asks: [CallsPage.searchDecision.id],
        ),
      );
    },
  );

  testWidgets(
    "Given the desktop app in front, reading Search's chat, "
    "when Observações's check opens expanded over the window, "
    "then it tells the server it is on Observações's chat, reading the check (A674).",
    (tester) async {
      final backend = callsBackend();
      await startOnDesktop(tester, backend, frame: FakeFrame());
      await readDecisions(tester);
      await showChat(tester, ChatState.search.id);

      openDecision(tester, DecisionsPage.screenCheck.id, expanded: true);
      await deliver(tester);
      await settle(tester);

      expect(
        backend.places.last,
        AppPlace(
          platform: TargetPlatform.windows,
          front: true,
          chat: ChatState.observacoes.id,
          reads: [decisionNamed(DecisionsPage.screenCheck.id.value)],
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given the desktop app in front, reading Search's chat in a window as wide as a drawing, "
    "when Observações's check opens docked beside it, "
    'then it tells the server it still reads Search, which shows beside the check.',
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = callsBackend();
      await startOnDesktop(tester, backend, frame: FakeFrame());
      await readDecisions(tester);
      await showChat(tester, ChatState.search.id);

      openDecision(tester, DecisionsPage.screenCheck.id);
      await deliver(tester);
      await settle(tester);

      expect(inChatArea('Search').hitTestable(), findsOneWidget);
      expect(
        backend.places.last,
        AppPlace(
          platform: TargetPlatform.windows,
          front: true,
          chat: ChatState.search.id,
          reads: [
            conversationNamed(ChatState.search.id.value),
            decisionNamed(DecisionsPage.screenCheck.id.value),
          ],
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );

  testWidgets(
    "Given the desktop app in front, reading Search's chat in a window snapped to half a screen, "
    "when Observações's check opens docked, in place of the chat, "
    "then it tells the server it is on Observações's chat, reading the check, not the Search it covers (A674).",
    (tester) async {
      setWindowSize(tester, halfScreenWindow);
      final backend = callsBackend();
      await startOnDesktop(tester, backend, frame: FakeFrame());
      await readDecisions(tester);
      await showChat(tester, ChatState.search.id);

      openDecision(tester, DecisionsPage.screenCheck.id);
      await deliver(tester);
      await settle(tester);

      expect(inChatArea('Search').hitTestable(), findsNothing);
      expect(
        backend.places.last,
        AppPlace(
          platform: TargetPlatform.windows,
          front: true,
          chat: ChatState.observacoes.id,
          reads: [decisionNamed(DecisionsPage.screenCheck.id.value)],
        ),
      );
    },
    variant: TargetPlatformVariant.only(TargetPlatform.windows),
  );
}
