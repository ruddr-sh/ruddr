import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart'
    show AddSubscription;

import '../shell/codex_subscription_add_test.dart'
    show
        codexFigure,
        codexLogin,
        codexMain,
        codexSignInScreen,
        codexWeek,
        withCodex;
import '../support/app.dart' show deliver, openChat;
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;

// Captures of Codex's subscriptions added and weighed (A449), for the
// coordinator to hold to design page 83 (design/subscriptions/grok.html),
// as subscriptions.md's *Codex's subscriptions* has Add as Grok's: the +
// on Codex's head, Add in its code state with Codex's own sign-in, Added
// and combined, its head opened with each login's plan, one on a plan
// with no published figure standing apart, and Add's sheet on the phone.
// In the light theme, Providers opened from Codex's figure, over Search's
// chat.

/// Codex's Main on Plus, its week 40% used, resetting in 2d 20h, and
/// [others] after it, read just now.
Machine codexOnPlus({List<Subscription> others = const []}) {
  final main = codexWeek(
    40,
    plan: 'Plus',
    resetsAt: MachinePage.readAt.add(const Duration(days: 2, hours: 20)),
    readAt: MachinePage.readAt,
  );
  return withCodex(
    codexReadAt: MachinePage.readAt,
    codexWindows: [main],
    codexSubscriptions: [codexMain(main), ...others],
  );
}

/// Codex's login [name] of id [id] on [plan], its week [used]% used,
/// resetting in 6d 23h.
Subscription codexOn(
  String name, {
  required int id,
  required String plan,
  required double used,
}) => codexLogin(
  name,
  id: id,
  week: codexWeek(
    used,
    plan: plan,
    resetsAt: MachinePage.readAt.add(const Duration(days: 6, hours: 23)),
    readAt: MachinePage.readAt,
  ),
);

/// Starts the app as a desktop drawing on the shell page's chats and
/// [machine], its sign-in printing Codex's link and code, opens Search,
/// and opens Providers from Codex's figure: the backend.
Future<FakeBackend> openCodex(WidgetTester tester, Machine machine) async {
  setSystemBrightness(tester, Brightness.light);
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: {ChatState.search.id: ChatState.searchThread},
    machine: machine,
  )..signInScreen = codexSignInScreen;
  await showDesktop(tester, backend);
  openChat(tester, ChatState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await openProvidersPanel(tester, codexFigure);
  return backend;
}

void main() {
  testWidgets(
    "Given Search's chat with Codex's Main alone on Plus, in the light theme, "
    "when the pointer rests on Codex's + and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await openCodex(tester, codexOnPlus());

      await restOn(tester, addOn(tester, 'Codex'));
      final size = await captureWindow(tester, 'codex-plus.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat with Codex's Main alone on Plus, in the light theme, "
    "when Codex's + is clicked and the window is captured, "
    "then the capture shows Add a Codex subscription with Codex's sign-in in its terminal.",
    (tester) async {
      await openCodex(tester, codexOnPlus());

      await tapInProviders(tester, addOn(tester, 'Codex'));
      await captureWindow(tester, 'codex-code.light');

      expect(find.byType(AddSubscription), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Codex's Main alone on Plus, in the light theme, "
    'when the server keeps second@example.org on Plus from Add and the window is captured, '
    "then the capture shows Codex's week 80% left in all.",
    (tester) async {
      final backend = await openCodex(tester, codexOnPlus());
      await tapInProviders(tester, addOn(tester, 'Codex'));

      backend.keepSignIn(
        account: 'second@example.org',
        tier: 'Plus',
        used: 0,
        resetsAt: MachinePage.readAt.add(const Duration(days: 6, hours: 23)),
      );
      await deliver(tester);
      // The panel's change of place starts with its first frame, and its
      // rows' with the next.
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);
      await captureWindow(tester, 'codex-added.light');

      expect(inProvidersPanel(find.text('80% left')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Codex's Main on Plus and Second on Business, in the light theme, "
    "when Codex's head is clicked and the window is captured, "
    'then the capture shows each on its own week with its plan.',
    (tester) async {
      await openCodex(
        tester,
        codexOnPlus(
          others: [codexOn('Second', id: 4, plan: 'Business', used: 20)],
        ),
      );

      await tapInProviders(tester, inProvidersPanel(find.text('Codex')));
      await captureWindow(tester, 'codex-opened.light');

      expect(inProvidersPanel(find.text('Business')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Codex's Main on Plus and Second on Pro 200, in the light theme, "
    "when Providers shows Codex's row and the window is captured, "
    'then the capture shows Second apart under the row, counted apart.',
    (tester) async {
      await openCodex(
        tester,
        codexOnPlus(
          others: [codexOn('Second', id: 4, plan: 'Pro 200', used: 10)],
        ),
      );

      await captureWindow(tester, 'codex-apart.light');

      expect(inProvidersPanel(find.text('counted apart')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Codex's Main alone on Plus, on the phone, in the light theme, "
    "when the vendors' half of Home's foot is tapped, then Codex's +, and the screen is captured, "
    "then the capture shows Add's sheet with Codex's sign-in in its terminal.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        FakeBackend(machine: codexOnPlus())..signInScreen = codexSignInScreen,
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, addOn(tester, 'Codex'));
      await captureWindow(tester, 'codex-code-phone.light');

      expect(find.byType(AddSubscription), findsOneWidget);
    },
  );
}
