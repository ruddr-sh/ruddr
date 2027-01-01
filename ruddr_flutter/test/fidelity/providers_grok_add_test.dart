import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart'
    show AddSubscription;

import '../shell/grok_subscription_add_test.dart'
    show grokLogin, grokMain, grokWeek;
import '../shell/grok_subscriptions_test.dart' show grokFigure, withGrok;
import '../support/app.dart' show deliver, openChat;
import '../support/ask_once.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import '../support/templates.dart' show iconButtonSaying;
import '../support/threads.dart' show restOn;

// Captures of Grok's subscriptions added and removed (S411), for the
// coordinator to hold to design page 83 (design/subscriptions/grok.html):
// `#grok`'s + on its head, Signing in with its terminal, Added, combined
// by tier, and Its head opened, each with its tier; `#remove`'s Resting on
// Second, Remove? and Removed; and Add's sheet on the phone. In the light
// theme, Providers opened from Grok's figure, over Search's chat.

/// Grok's Main and Second on Premium, their weeks 40% and 20% used,
/// resetting in 2d 20h, [chats] on Second, and [others] after them, read
/// just now.
Machine grokOnPremium({int chats = 0, List<Subscription> others = const []}) {
  final resetsAt = MachinePage.readAt.add(const Duration(days: 2, hours: 20));
  final main = grokWeek(
    40,
    tier: 'Premium',
    resetsAt: resetsAt,
    readAt: MachinePage.readAt,
  );
  return withGrok(
    grokReadAt: MachinePage.readAt,
    grokWindows: [main],
    grokSubscriptions: [
      grokMain(main),
      grokLogin(
        'Second',
        id: 4,
        chats: chats,
        week: grokWeek(
          20,
          tier: 'Premium',
          resetsAt: resetsAt,
          readAt: MachinePage.readAt,
        ),
      ),
      ...others,
    ],
  );
}

/// sam@example.org on Plus, its week unused, resetting in 6d 23h.
Subscription samOnPlus() => grokLogin(
  'sam@example.org',
  id: 5,
  week: grokWeek(
    0,
    tier: 'Plus',
    resetsAt: MachinePage.readAt.add(const Duration(days: 6, hours: 23)),
    readAt: MachinePage.readAt,
  ),
);

/// Starts the app as a desktop drawing on the shell page's chats and
/// [machine], with Grok in the registry, opens Search, and opens Providers
/// from Grok's figure: the backend.
Future<FakeBackend> openGrok(WidgetTester tester, Machine machine) async {
  setSystemBrightness(tester, Brightness.light);
  final backend = FakeBackend(
    chats: ChatState.chats,
    threads: {ChatState.search.id: ChatState.searchThread},
    machine: machine,
    described: FakeAgents.withGrok,
  );
  await showDesktop(tester, backend);
  openChat(tester, ChatState.search.id);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await openProvidersPanel(tester, grokFigure);
  return backend;
}

void main() {
  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, in the light theme, "
    "when the pointer rests on Grok's + and the window is captured, "
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      await openGrok(tester, grokOnPremium());

      await restOn(tester, addOn(tester, 'Grok'));
      final size = await captureWindow(tester, 'grok-plus.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, in the light theme, "
    "when Grok's + is clicked and the window is captured, "
    "then the capture shows Add a Grok subscription with its sign-in's terminal.",
    (tester) async {
      await openGrok(tester, grokOnPremium());

      await tapInProviders(tester, addOn(tester, 'Grok'));
      await captureWindow(tester, 'grok-code.light');

      expect(find.byType(AddSubscription), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, in the light theme, "
    'when the server keeps sam@example.org on Plus from Add and the window is captured, '
    "then the capture shows Grok's week 73% left in all.",
    (tester) async {
      final backend = await openGrok(tester, grokOnPremium());
      await tapInProviders(tester, addOn(tester, 'Grok'));

      backend.keepSignIn(
        account: 'sam@example.org',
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
      await captureWindow(tester, 'grok-added.light');

      expect(inProvidersPanel(find.text('73% left')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, and sam@example.org on Plus, in the light theme, "
    "when Grok's head is clicked and the window is captured, "
    'then the capture shows each on its own week with its tier.',
    (tester) async {
      await openGrok(tester, grokOnPremium(others: [samOnPlus()]));

      await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
      await captureWindow(tester, 'grok-opened.light');

      expect(inProvidersPanel(find.text('Plus')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, a chat on Second, its row opened, in the light theme, "
    'when the pointer rests on Second and the window is captured, '
    "then the capture shows Second's Remove.",
    (tester) async {
      await openGrok(tester, grokOnPremium(chats: 1));
      await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

      await restOn(tester, inProvidersPanel(find.text('Second')));
      await captureWindow(tester, 'remove-rest.light');

      expect(iconButtonSaying('Remove Second'), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, a chat on Second, its row opened, in the light theme, "
    "when Second's Remove is clicked and the window is captured, "
    'then the capture shows its question.',
    (tester) async {
      await openGrok(tester, grokOnPremium(chats: 1));
      await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
      await restOn(tester, inProvidersPanel(find.text('Second')));

      await tapInProviders(tester, iconButtonSaying('Remove Second'));
      await captureWindow(tester, 'remove-ask.light');

      expect(inQuestion(find.text('Remove Second?')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Search's chat with Grok's Main and Second on Premium, a chat on Second, its row opened, in the light theme, "
    'when Second is removed and the window is captured, '
    'then the capture shows Grok as one account, its week 60% left.',
    (tester) async {
      await openGrok(tester, grokOnPremium(chats: 1));
      await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
      await restOn(tester, inProvidersPanel(find.text('Second')));
      await tapInProviders(tester, iconButtonSaying('Remove Second'));

      await tapInProviders(tester, inQuestion(find.text('Remove')));
      await deliver(tester);
      // The panel's change of place starts with its first frame, and its
      // rows' with the next.
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);
      await tester.pump(motionLimit);
      await captureWindow(tester, 'remove-gone.light');

      expect(inProvidersPanel(find.text('60% left')), findsOneWidget);
    },
  );

  testWidgets(
    "Given Grok's Main and Second on Premium, on the phone, in the light theme, "
    "when the vendors' half of Home's foot is tapped, then Grok's +, and the screen is captured, "
    "then the capture shows Add's sheet with its sign-in's terminal.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhone(
        tester,
        FakeBackend(described: FakeAgents.withGrok, machine: grokOnPremium()),
      );
      await openProvidersSheet(tester);

      await tapInProviders(tester, addOn(tester, 'Grok'));
      await captureWindow(tester, 'grok-code-phone.light');

      expect(find.byType(AddSubscription), findsOneWidget);
    },
  );
}
