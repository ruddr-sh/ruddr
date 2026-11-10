import 'package:flutter/gestures.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/phone/app_bar.dart';
import 'package:ruddr_flutter/src/shell/call_toast.dart';
import 'package:ruddr_flutter/src/shell/chat_avatar.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/phone_decision.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/side_panel.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// The toast's Open.
final toastOpen = onToast(find.text('Open'));

/// Starts the app on [backend] in a desktop window that has the focus, and
/// opens Search's chat.
Future<void> readSearchOnDesktop(
  WidgetTester tester,
  FakeBackend backend,
) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(CallsPage.at),
  );
  await readDecisions(tester);
  await showChat(tester, ChatState.search.id);
}

/// Starts the app on [backend] at the phone drawing's size, on Home.
Future<void> showHomeOnPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, clock: drawingClock(CallsPage.at));
  await readDecisions(tester);
}

/// Makes [call] to the app, and lets its toast come in.
Future<void> callIn(WidgetTester tester, FakeBackend backend, Call call) async {
  backend.call(call);
  await tester.pump();
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Rests the mouse's pointer on the toast.
Future<TestGesture> hoverToast(WidgetTester tester) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: tester.getCenter(toastOpen));
  await tester.pump();
  return mouse;
}

void main() {
  testWidgets(
    "Given the desktop app in front on Search's chat, "
    "when Observações's check calls, "
    'then a toast shows Observações with its avatar and project, the check with its title, and Open.',
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);

      await callIn(tester, backend, CallsPage.listCheck);

      expect(
        onToast(find.text('Observações · field_notebook', findRichText: true)),
        findsOneWidget,
      );
      expect(onToast(find.byType(ChatAvatar)), findsOneWidget);
      expect(
        onToast(find.text('Ready to check · Observações list')),
        findsOneWidget,
      );
      expect(toastOpen, findsOneWidget);
    },
  );

  testWidgets("Given the desktop app in front on Search's chat, "
      "when Search's own decision calls, "
      'then no toast shows.', (tester) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);

    await callIn(
      tester,
      backend,
      shownAs(CallsPage.searchDecision, CallShow.toast),
    );

    expect(toastOpen, findsNothing);
  });

  testWidgets("Given Observações's toast over Search's chat, "
      'when its 6 seconds pass, '
      'then it is gone.', (tester) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);

    await tester.pump(CallToastLayer.stays);
    await tester.pump(motionLimit);

    expect(toastOpen, findsNothing);
  });

  testWidgets("Given Observações's toast over Search's chat, "
      'when the pointer rests on it past its 6 seconds, '
      'then it stays.', (tester) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);

    await hoverToast(tester);
    await tester.pump(CallToastLayer.stays);
    await tester.pump(motionLimit);

    expect(toastOpen, findsOneWidget);
  });

  testWidgets(
    "Given the pointer resting on Observações's toast past its 6 seconds, "
    'when the pointer leaves it and a little under 6 seconds pass, '
    'then the toast still shows.',
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      await callIn(tester, backend, CallsPage.listCheck);
      final mouse = await hoverToast(tester);
      await tester.pump(CallToastLayer.stays);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(CallToastLayer.stays - motionLimit);

      expect(toastOpen, findsOneWidget);
    },
  );

  testWidgets(
    "Given the pointer resting on Observações's toast past its 6 seconds, "
    'when the pointer leaves it and 6 seconds pass, '
    'then the toast is gone.',
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      await callIn(tester, backend, CallsPage.listCheck);
      final mouse = await hoverToast(tester);
      await tester.pump(CallToastLayer.stays);

      await mouse.moveTo(Offset.zero);
      await tester.pump();
      await tester.pump(CallToastLayer.stays);
      await tester.pump(motionLimit);

      expect(toastOpen, findsNothing);
    },
  );

  testWidgets("Given Observações's toast over Search's chat, "
      'when you click its Open, '
      "then Observações's chat opens with its check in the side panel.", (
    tester,
  ) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);

    await tester.tap(toastOpen);
    await tester.pump();
    await tester.pump(motionLimit);

    final container = containerOf(tester);
    expect(container.read(openChatIdProvider), ChatState.observacoes.id);
    expect(
      container.read(sidePanelProvider).decision,
      DecisionsPage.listCheck.id,
    );
  });

  testWidgets("Given Observações's toast over Search's chat, "
      'when you click its Open, '
      'then the toast is gone.', (tester) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);

    await tester.tap(toastOpen);
    await tester.pump();
    await tester.pump(motionLimit);

    expect(toastOpen, findsNothing);
  });

  testWidgets("Given Retry fix's Allow? in a toast over Search's chat, "
      'when you click its Open, '
      "then Retry fix's chat opens, with no decision in the side panel.", (
    tester,
  ) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.retryPush);

    await tester.tap(toastOpen);
    await tester.pump();
    await tester.pump(motionLimit);

    final container = containerOf(tester);
    expect(container.read(openChatIdProvider), ChatState.retryFix.id);
    expect(container.read(sidePanelProvider).decision, isNull);
  });

  testWidgets("Given Observações's toast over Search's chat, "
      "when Retry fix's Allow? calls, "
      "then the toast shows Retry fix's Allow? in its place.", (tester) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);

    await callIn(tester, backend, CallsPage.retryPush);

    expect(
      onToast(find.text('Allow? · git push origin fix/sync-retry')),
      findsOneWidget,
    );
    expect(
      onToast(find.text('Ready to check · Observações list')),
      findsNothing,
    );
  });

  testWidgets(
    "Given Retry fix's Allow? in the toast, in the place of Observações's check, "
    "when Retry fix's 6 seconds pass, "
    'then the toast is gone.',
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      await callIn(tester, backend, CallsPage.listCheck);
      await callIn(tester, backend, CallsPage.retryPush);

      await tester.pump(CallToastLayer.stays);
      await tester.pump(motionLimit);

      expect(toastOpen, findsNothing);
    },
  );

  testWidgets(
    "Given the desktop app in front on Search's chat, "
    "when Observações's check calls, "
    'then its toast rises into its place as it fades in, within the motion limit.',
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);

      backend.call(CallsPage.listCheck);
      await tester.pump();
      await tester.pump();
      await tester.pump(midMotion);
      final rising = (
        opacityOf(tester, toastOpen),
        tester.getTopLeft(toastOpen).dy,
      );
      await tester.pump(motionLimit);
      final standing = (
        opacityOf(tester, toastOpen),
        tester.getTopLeft(toastOpen).dy,
      );

      expect(rising.$1, inExclusiveRange(0, 1));
      expect(rising.$2, greaterThan(standing.$2));
      expect(standing.$1, 1);
    },
  );

  testWidgets("Given Observações's toast over Search's chat, "
      'when its 6 seconds pass, '
      'then it fades out where it stands, within the motion limit.', (
    tester,
  ) async {
    final backend = callsBackend();
    await readSearchOnDesktop(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);
    final standing = tester.getTopLeft(toastOpen).dy;

    await tester.pump(CallToastLayer.stays);
    await tester.pump(midMotion);
    final fading = (
      opacityOf(tester, toastOpen),
      tester.getTopLeft(toastOpen).dy,
    );
    await tester.pump(motionLimit);

    expect(fading.$1, inExclusiveRange(0, 1));
    expect(fading.$2, standing);
    expect(toastOpen, findsNothing);
  });

  testWidgets(
    "Given reduced motion and the desktop app in front on Search's chat, "
    "when Observações's check calls, "
    'then its toast shows whole at its place at once.',
    (tester) async {
      setReducedMotion(tester);
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);

      backend.call(CallsPage.listCheck);
      await tester.pump();
      await tester.pump();

      expect(opacityOf(tester, toastOpen), 1);
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets(
    'Given the phone app in front on Home, '
    "when Observações's check calls, "
    'then its toast shows under the app bar, across the screen inside its margins.',
    (tester) async {
      final backend = callsBackend();
      await showHomeOnPhone(tester, backend);

      await callIn(tester, backend, CallsPage.listCheck);

      final toast = tester.getRect(
        onToast(find.byKey(ValueKey(CallsPage.listCheck.id))),
      );
      final bar = tester.getRect(find.byType(PhoneAppBar).first);
      expect(toast.top, greaterThan(bar.bottom));
      expect(
        (toast.left, toast.right),
        (
          CallToastLayer.phoneMargin,
          phoneDrawing.width - CallToastLayer.phoneMargin,
        ),
      );
    },
  );

  testWidgets("Given the phone's toast of Observações's check over Home, "
      'when you tap its Open, '
      'then the check opens on its own screen.', (tester) async {
    final backend = callsBackend();
    await showHomeOnPhone(tester, backend);
    await callIn(tester, backend, CallsPage.listCheck);

    await tester.tap(toastOpen);
    await tester.pump();

    expect(
      containerOf(tester).read(phoneDecisionProvider),
      DecisionsPage.listCheck.id,
    );
  });

  testWidgets("Given the phone's toast of Retry fix's Allow? over Home, "
      'when you tap its Open, '
      "then Retry fix's chat opens.", (tester) async {
    final backend = callsBackend();
    await showHomeOnPhone(tester, backend);
    await callIn(tester, backend, CallsPage.retryPush);

    await tester.tap(toastOpen);
    await tester.pump();

    expect(containerOf(tester).read(openChatIdProvider), ChatState.retryFix.id);
  });

  testWidgets(
    "Given Search's decision on its own screen on the phone, and Retry fix's Allow? in a toast over it, "
    'when you tap its Open, '
    "then Retry fix's chat shows, with no decision over it.",
    (tester) async {
      final backend = callsBackend();
      await showHomeOnPhone(tester, backend);
      containerOf(
        tester,
      ).read(phoneDecisionProvider.notifier).open(DecisionsPage.search.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, CallsPage.retryPush);

      await tester.tap(toastOpen);
      await tester.pump();
      await tester.pump(motionLimit);

      final container = containerOf(tester);
      expect(
        (
          container.read(openChatIdProvider),
          container.read(phoneDecisionProvider),
        ),
        (ChatState.retryFix.id, null),
      );
    },
  );

  testWidgets(
    "Given Observações's check expanded over Search's chat, and Retry fix's Allow? in a toast, "
    'when you click its Open, '
    "then Retry fix's chat shows, with no panel over it.",
    (tester) async {
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      openDecision(tester, DecisionsPage.listCheck.id, expanded: true);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, CallsPage.retryPush);

      await tester.tap(toastOpen);
      await settle(tester);

      expect(
        containerOf(tester).read(openChatIdProvider),
        ChatState.retryFix.id,
      );
      expect(find.byType(Composer).hitTestable(), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat in a window as wide as a drawing, Observações's check docked beside it, and Retry fix's Allow? in a toast, "
    'when you click its Open, '
    "then Retry fix's chat shows, the check still beside it.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      openDecision(tester, DecisionsPage.listCheck.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, CallsPage.retryPush);

      await tester.tap(toastOpen);
      await settle(tester);

      expect(inChatArea('Retry fix').hitTestable(), findsOneWidget);
      expect(find.byType(SidePanelView).hitTestable(), findsOneWidget);
      expect(
        containerOf(tester).read(sidePanelProvider).decision,
        DecisionsPage.listCheck.id,
      );
    },
  );

  testWidgets(
    "Given Observações's check docked in place of Search's chat, in a window snapped to half a screen, and Retry fix's Allow? in a toast, "
    'when you click its Open, '
    "then Retry fix's chat shows, with no panel over it.",
    (tester) async {
      setWindowSize(tester, halfScreenWindow);
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      openDecision(tester, DecisionsPage.listCheck.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, CallsPage.retryPush);

      await tester.tap(toastOpen);
      await settle(tester);

      expect(inChatArea('Retry fix').hitTestable(), findsOneWidget);
      expect(find.byType(SidePanelView), findsNothing);
    },
  );

  testWidgets(
    "Given Observações's check docked in place of Search's chat, in a window snapped to half a screen, and Retry fix's Allow? in a toast, "
    'when you click its Open, '
    "then midway the check is sliding out of the chat's place to the window's right.",
    (tester) async {
      setWindowSize(tester, halfScreenWindow);
      final backend = callsBackend();
      await readSearchOnDesktop(tester, backend);
      openDecision(tester, DecisionsPage.listCheck.id);
      await tester.pump();
      await tester.pump(motionLimit);
      await callIn(tester, backend, CallsPage.retryPush);
      final rail = tester.getRect(find.byType(Rail)).right;
      final right = tester.getRect(find.byType(WindowBody)).right;

      await tester.tap(toastOpen);
      await tester.pump();
      await tester.pump(midMotion);

      expect(
        tester.getRect(find.byType(SidePanelView)).left,
        inExclusiveRange(rail, right),
      );
    },
  );
}
