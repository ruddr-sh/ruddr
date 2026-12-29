import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout, kLongPressTimeout;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show machineOf;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/providers_panel.dart'
    show AddSubscription;

import '../phone/unpair_test.dart' show comes;
import '../support/app.dart' show deliver;
import '../support/ask_once.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/captures.dart' show paintWindow;
import '../support/motion.dart'
    show drawnOpacityOf, eachFrame, motionLimit, pastEdgesOf;
import '../support/pages.dart' show FakePageWeb;
import '../support/templates.dart' show iconButtonSaying;
import '../support/terminal.dart'
    show clickIntoTerminal, keyBytes, terminalCellOf, terminalText;
import '../support/threads.dart' show restOn;
import 'grok_subscriptions_test.dart' show grok, grokFigure, withGrok;
import 'live_terminal_test.dart' show letItDraw;
import 'terminal_links_test.dart' show ctrlClickAt;

// Grok's subscriptions added and removed in Providers (S411; design page
// 83; subscriptions.md, *Grok's subscriptions*): a + on Grok's head signs
// one in in its terminal, which the server keeps named by its account,
// with its tier as read (grok-subs/p1 A, p2 A); Grok's logins combine in
// one row, each part its tier's room against Plus, one whose tier no plan
// names standing apart; and every subscription but Main has its Remove,
// asked once in place.

/// A Grok login's week, [used]% used, resetting at [resetsAt], read at
/// [readAt], on [tier] as its account names it, as the server sends it.
UsageWindow grokWeek(
  double used, {
  required String? tier,
  required DateTime resetsAt,
  required DateTime readAt,
}) => UsageWindow(
  vendor: grok,
  kind: UsageWindowKind.week,
  usedPercent: used,
  resetsAt: resetsAt,
  minutes: WindowLength.week,
  readAt: readAt,
  plan: tier,
);

/// Grok's Main, its [week], taking new chats.
Subscription grokMain(UsageWindow week) => Subscription(
  vendor: grok,
  name: 'Main',
  login: true,
  windows: [week],
  readAt: week.readAt,
  startsNew: true,
);

/// Grok's subscription [name] of id [id], its login file read apart, its
/// [week], [chats] running on it.
Subscription grokLogin(
  String name, {
  required int id,
  required UsageWindow week,
  int chats = 0,
}) => Subscription(
  vendor: grok,
  name: name,
  id: id,
  readApart: true,
  windows: [week],
  readAt: week.readAt,
  chats: chats,
);

/// The address Grok's sign-in prints once you picked how to sign in, made
/// up.
const grokSignInLink = 'https://accounts.x.ai/device?code=MADE-UP1';

/// What Grok's sign-in prints once you picked how to sign in, as 2.0.21
/// does (S411's probe), its address [grokSignInLink].
const grokLinkScreen =
    '\x1b[2J\x1b[H'
    'Open this URL in a browser to sign in:\r\n'
    '  $grokSignInLink\r\n'
    'Waiting for the sign-in to finish...\r\n';

/// Long-presses the head of [name]'s subscription in Providers' sheet, which
/// asks whether to remove it, and lets the question come.
Future<void> askOnPhone(WidgetTester tester, String name) async {
  await tester.longPress(inProvidersPanel(find.text(name)));
  await tester.pump(kLongPressTimeout);
  await tester.pump(motionLimit);
  await tester.pump();
}

void main() {
  final readAt = MachinePage.readAt.subtract(const Duration(minutes: 1));
  final nov18 = MachinePage.readAt.add(const Duration(days: 12));
  final nov20 = MachinePage.readAt.add(const Duration(days: 14));

  group(
    "Given Grok's Main alone, its week 40% used on Premium, read 1 min ago, resetting Nov 18, in the registry Claude, Codex and Grok,",
    () {
      late FakeBackend backend;

      setUp(() {
        final week = grokWeek(
          40,
          tier: 'Premium',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: withGrok(
            grokReadAt: readAt,
            grokWindows: [week],
            grokSubscriptions: [grokMain(week)],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Grok's figure and click + on Grok's head, "
        "then Add a Grok subscription stands in Providers' place, its terminal showing Grok's own menu as a sign-in of Grok's opens (grok-subs/p1 A).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);

          await tapInProviders(tester, addOn(tester, 'Grok'));

          expect(
            [
              inProvidersPanel(
                find.text('Add a Grok subscription'),
              ).evaluate().length,
              terminalText(
                tester,
                find.byType(AddSubscription),
              ).split('\n').first,
              backend.signInsOpened,
            ],
            [
              1,
              'Choose a sign-in method',
              [grok],
            ],
          );
        },
      );

      testWidgets(
        "when you click + on Grok's head, "
        'then its first step says to pick how to sign in below, as Grok asks it before its link (A449).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);

          await tapInProviders(tester, addOn(tester, 'Grok'));

          expect(
            inAdding(
              find.text(
                'Pick how to sign in below, then open the link Grok prints, '
                'here or on your phone.',
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you click + on Grok's head, and the server keeps sam@example.org, on Plus, its week unused, resetting Nov 20, "
        "then Providers comes back, Grok's row combined: its week 68% left in all, resetting Nov 18, Main and sam@example.org named under it (grok-subs/p2 A).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, addOn(tester, 'Grok'));

          backend.keepSignIn(
            account: 'sam@example.org',
            tier: 'Plus',
            used: 0,
            resetsAt: nov20,
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Grok')), [
            'Grok',
            '2 subscriptions · read 1 min ago',
            'Week',
            '68% left',
            'resets Nov 18',
            'Main · no chats',
            'sam@example.org · no chats',
          ]);
        },
      );

      testWidgets(
        "when you click + on Grok's head, the server keeps sam@example.org on Plus, and you click Grok's head, "
        'then each opens on its own week, Main on Premium, and sam@example.org on Plus, as read (grok-subs/p2 A).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, addOn(tester, 'Grok'));
          backend.keepSignIn(
            account: 'sam@example.org',
            tier: 'Plus',
            used: 0,
            resetsAt: nov20,
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Main')), [
            'Main',
            'Premium',
            'no chats',
            'Week',
            '60% left',
            'resets Nov 18',
            'sam@example.org',
            'Plus',
            'no chats',
            'Week',
            '100% left',
            'resets Nov 20',
          ]);
        },
      );

      testWidgets(
        "when you click + on Grok's head, then Cancel, "
        "then Providers comes back with Grok's Main alone, and the sign-in was let go before it ended, keeping nothing.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, addOn(tester, 'Grok'));

          await tapInProviders(tester, inAdding(find.text('Cancel')));

          expect(
            [
              find.byType(AddSubscription).evaluate().length,
              backend.signInsCancelled,
              [
                for (final each in backend.machine.subscriptionsOf(grok))
                  each.name,
              ],
            ],
            [
              0,
              [grok],
              ['Main'],
            ],
          );
        },
      );

      testWidgets(
        "when you click + on Grok's head, click into its terminal, and press ↓, then Enter, "
        "then the sign-in is sent ↓, then Enter, as a terminal sends them, to pick how to sign in (grok-subs/p1 A).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, addOn(tester, 'Grok'));

          await clickIntoTerminal(
            tester,
            find.byType(AddSubscription),
            kind: PointerDeviceKind.mouse,
          );
          await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
          await tester.sendKeyEvent(LogicalKeyboardKey.enter);
          await deliver(tester);

          expect(backend.signInTyped, [keyBytes.down, keyBytes.enter]);
        },
      );

      testWidgets(
        "when you click + on Grok's head, Grok prints its link, and you click the link with Ctrl held, "
        "then its page opens in Ruddr, and the sign-in goes on (grok-subs/p1 A).",
        (tester) async {
          final web = FakePageWeb();
          await showDesktop(
            tester,
            backend,
            overrides: [pageWebProvider.overrideWithValue(web)],
          );
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, addOn(tester, 'Grok'));
          backend.printOnSignIn(grokLinkScreen);
          await letItDraw(tester);

          await ctrlClickAt(
            tester,
            terminalCellOf(
              tester,
              find.byType(AddSubscription),
              grokSignInLink,
              at: 8,
            ),
          );

          expect(
            [web.shownSite.loads, backend.signInsCancelled],
            [
              [Uri.parse(grokSignInLink)],
              isEmpty,
            ],
          );
        },
      );

      testWidgets(
        "when you click + on Grok's head, and the server refuses the sign-in, saying sam@example.org is added already, "
        "then Add stays, its terminal ended, saying so under it as Claude's Add says a refusal.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, addOn(tester, 'Grok'));

          backend.refuseSignIn(
            const Refused('sam@example.org is added already'),
          );
          await deliver(tester);

          expect(
            inAdding(
              find.text("Couldn't add it · sam@example.org is added already"),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot on the phone and tap + on Grok's head, "
        "then Add a Grok subscription opens in the sheet, with its sign-in's terminal.",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);

          await tapInProviders(tester, addOn(tester, 'Grok'));

          expect(
            [
              inProvidersPanel(
                find.text('Add a Grok subscription'),
              ).evaluate().length,
              terminalText(
                tester,
                find.byType(AddSubscription),
              ).split('\n').first,
            ],
            [1, 'Choose a sign-in method'],
          );
        },
      );

      testWidgets(
        "when you tap + on Grok's head in the sheet, tap into its terminal, and tap ↓, then ⏎ on its keys, "
        "then the sign-in is sent ↓, then Enter, to pick how to sign in (grok-subs/p1 A).",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          await tapInProviders(tester, addOn(tester, 'Grok'));

          await tester.tapAt(
            terminalCellOf(
              tester,
              find.byType(AddSubscription),
              'Choose a sign-in method',
            ),
          );
          await tester.pump(kDoubleTapTimeout);
          await tester.tap(inAdding(find.text('↓')));
          await tester.tap(inAdding(find.text('⏎')));
          await deliver(tester);

          expect(backend.signInTyped, [keyBytes.down, keyBytes.enter]);
        },
      );

      testWidgets(
        "when you tap + on Grok's head in the sheet, Grok prints its link, and you tap the link, "
        "then its page opens, and the sign-in goes on (grok-subs/p1 A).",
        (tester) async {
          final web = FakePageWeb();
          await showPhone(
            tester,
            backend,
            overrides: [pageWebProvider.overrideWithValue(web)],
          );
          await openProvidersSheet(tester);
          await tapInProviders(tester, addOn(tester, 'Grok'));
          backend.printOnSignIn(grokLinkScreen);
          await letItDraw(tester);

          await tester.tapAt(
            terminalCellOf(
              tester,
              find.byType(AddSubscription),
              grokSignInLink,
              at: 8,
            ),
          );
          await tester.pump(kDoubleTapTimeout);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(
            [web.shownSite.loads, backend.signInsCancelled],
            [
              [Uri.parse(grokSignInLink)],
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    "Given Grok's Main and Second on Premium, their weeks 40% and 20% used, resetting Nov 18 and Nov 20, and Third on Plus, its week unused, resetting Nov 20, each read 1 min ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = grokWeek(
          40,
          tier: 'Premium',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: withGrok(
            grokReadAt: readAt,
            grokWindows: [main],
            grokSubscriptions: [
              grokMain(main),
              grokLogin(
                'Second',
                id: 4,
                week: grokWeek(
                  20,
                  tier: 'Premium',
                  resetsAt: nov20,
                  readAt: readAt,
                ),
              ),
              grokLogin(
                'Third',
                id: 5,
                week: grokWeek(
                  0,
                  tier: 'Plus',
                  resetsAt: nov20,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Grok's figure, "
        "then Grok's row reads its week 73% left in all, each part its tier's room against Plus, resetting with the soonest, Nov 18 (grok-subs/p2 A).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, grokFigure);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Grok')), [
            'Grok',
            '3 subscriptions · read 1 min ago',
            'Week',
            '73% left',
            'resets Nov 18',
            'Main · no chats',
            'Second · no chats',
            'Third · no chats',
          ]);
        },
      );

      testWidgets(
        'when the desktop shows, '
        "then the status bar reads Grok's week as its row does, 73% left in all.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(3, 5), ['73%', 'Nov 18']);
        },
      );

      testWidgets(
        "when you open Providers from Grok's figure and click Grok's head, "
        'then each opens on its own week, 60%, 80% and 100% left, its tier beside its name.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);

          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Main')), [
            'Main',
            'Premium',
            'no chats',
            'Week',
            '60% left',
            'resets Nov 18',
            'Second',
            'Premium',
            'no chats',
            'Week',
            '80% left',
            'resets Nov 20',
            'Third',
            'Plus',
            'no chats',
            'Week',
            '100% left',
            'resets Nov 20',
          ]);
        },
      );
    },
  );

  group(
    "Given Grok's Main on Premium, its week 40% used, and Second on SuperGrok, a tier no plan of Grok's names, its week 20% used, each read 1 min ago and resetting Nov 18,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = grokWeek(
          40,
          tier: 'Premium',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: withGrok(
            grokReadAt: readAt,
            grokWindows: [main],
            grokSubscriptions: [
              grokMain(main),
              grokLogin(
                'Second',
                id: 4,
                week: grokWeek(
                  20,
                  tier: 'SuperGrok',
                  resetsAt: nov18,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Grok's figure, "
        "then Grok's row combines Main alone, 60% left, and Second stands apart under it on its own week, its tier as read and counted apart (grok-subs/p2 A).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, grokFigure);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Grok')), [
            'Grok',
            '2 subscriptions · read 1 min ago',
            'Week',
            '60% left',
            'resets Nov 18',
            'Main · no chats',
            'Second',
            'SuperGrok',
            'counted apart',
            'no chats',
            'Week',
            '80% left',
            'resets Nov 18',
          ]);
        },
      );

      testWidgets(
        "when you open Providers from Grok's figure and rest on counted apart, "
        "then its tip says Grok doesn't publish SuperGrok's limits, so it's counted apart.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);

          await restOn(tester, inProvidersPanel(find.text('counted apart')));

          expect(
            find.text(
              "Grok doesn't publish the limits of SuperGrok, so it's counted apart",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Grok's Main and Second on Premium, their weeks 40% and 20% used, each read 1 min ago and resetting Nov 18, a chat running on Second,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = grokWeek(
          40,
          tier: 'Premium',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: withGrok(
            grokReadAt: readAt,
            grokWindows: [main],
            grokSubscriptions: [
              grokMain(main),
              grokLogin(
                'Second',
                id: 4,
                chats: 1,
                week: grokWeek(
                  20,
                  tier: 'Premium',
                  resetsAt: nov18,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you open Grok's row and rest on Second, "
        "then Second's ground shows under it whole, past its words on both sides as over them, as page 83's `.gs.hv` (A354).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

          await restOn(tester, inProvidersPanel(find.text('Second')));
          final painted = await paintWindow(tester);

          final second = inProvidersPanel(find.text('Second'));
          final ground = tester.getRect(groundUnder(tester, second));
          final over = groundOver(
            painted,
            ground,
            words: tester.getRect(second),
          );
          expect(
            (
              drawn: drawnOpacityOf(tester, groundUnder(tester, second)),
              past: pastEdgesOf(
                painted,
                ground: ground,
                view: tester.getRect(providersView),
              ),
            ),
            (
              drawn: 1.0,
              past: (start: over, end: over, top: null, bottom: null),
            ),
          );
        },
      );

      testWidgets(
        "when you open Grok's row, rest on Second and click its Remove, "
        'then it asks once, in place, whether to remove Second: Grok signs it out, Ruddr forgets its login, and its chat starts on Main from its next start.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
          await restOn(tester, inProvidersPanel(find.text('Second')));

          await tapInProviders(tester, iconButtonSaying('Remove Second'));

          expect(questionWords(tester), [
            'Remove Second?',
            'Grok signs it out, and Ruddr forgets its login. Its chat starts '
                'on Main from its next start.',
            'Cancel',
            'Remove',
          ]);
        },
      );

      testWidgets(
        "when you open Grok's row, rest on Second, click its Remove and move the pointer to its question, "
        'then its Remove still shows, the question its own.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
          final mouse = await restOn(
            tester,
            inProvidersPanel(find.text('Second')),
          );
          await tapInProviders(tester, iconButtonSaying('Remove Second'));

          await mouse.moveTo(
            tester.getCenter(inQuestion(find.text('Remove Second?'))),
          );
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();

          expect(iconButtonSaying('Remove Second'), findsOneWidget);
        },
      );

      testWidgets("when you open Grok's row, rest on Main, "
          'then Main has no Remove.', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, grokFigure);
        await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

        await restOn(tester, inProvidersPanel(find.text('Main')));

        expect(iconButtonSaying('Remove Main'), findsNothing);
      });

      testWidgets(
        "when you open Grok's row, rest on Second, click its Remove, then Remove, "
        'then the server removes Second, and Grok reads as one account again, its week under its head, no subscription named.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
          await restOn(tester, inProvidersPanel(find.text('Second')));
          await tapInProviders(tester, iconButtonSaying('Remove Second'));

          await tapInProviders(tester, inQuestion(find.text('Remove')));
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          final words = providersWords(tester);
          expect(
            [
              backend.removedSubscriptions,
              words.sublist(words.indexOf('Grok')),
            ],
            [
              [4],
              ['Grok', 'read 1 min ago', 'Week', '60% left', 'resets Nov 18'],
            ],
          );
        },
      );

      testWidgets(
        "when you long-press Second's head in Providers' sheet on the phone, "
        "then it asks at the screen's centre whether to remove Second, in the desktop's words (unpair/p1 B).",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

          await askOnPhone(tester, 'Second');

          expect(
            {
              'words': questionWords(tester),
              'centred': questionOffCentre(tester).distance < 1,
            },
            {
              'words': [
                'Remove Second?',
                'Grok signs it out, and Ruddr forgets its login. Its chat starts '
                    'on Main from its next start.',
                'Cancel',
                'Remove',
              ],
              'centred': true,
            },
          );
        },
      );

      testWidgets(
        "when you long-press Second's head in Providers' sheet on the phone, "
        'then the question fades in over the whole screen dimmed, growing at each frame to its size.',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

          await tester.longPress(inProvidersPanel(find.text('Second')));
          await tester.pump();
          final come = await eachFrame(
            tester,
            motionLimit,
            () => (
              opacity: drawnOpacityOf(tester, question),
              width: tester.getRect(questionBox).width,
            ),
          );

          expect(
            {'comes': comes(come), 'dimmed': screenDimmed(tester)},
            {'comes': (midway: true, back: false, whole: true), 'dimmed': true},
          );
        },
      );

      testWidgets(
        "when you long-press Second's head in Providers' sheet on the phone and tap Remove, "
        "then the server is asked to remove Second, and the question goes, Providers' sheet still open.",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));
          await askOnPhone(tester, 'Second');

          await tapInProviders(tester, inQuestion(find.text('Remove')));

          expect(
            {
              'removed': backend.removedSubscriptions,
              'question': question.evaluate().length,
              'sheet': providersPanel.evaluate().length,
            },
            {
              'removed': [4],
              'question': 0,
              'sheet': 1,
            },
          );
        },
      );
    },
  );

  testWidgets(
    "Given Claude's Main on Ultra, and Second, a token on Max with no chat on it, "
    "when you open Claude's row, rest on Second and click its Remove, "
    'then it asks whether to remove Second, Ruddr forgetting its token, with no word of chats.',
    (tester) async {
      final backend = FakeBackend(
        machine: ProvidersDrawn.machine.copyWith(
          subscriptions: PlansDrawn.secondOutOnly,
        ),
      );
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
      await restOn(tester, inProvidersPanel(find.text('Second')));

      await tapInProviders(tester, iconButtonSaying('Remove Second'));

      expect(questionWords(tester).sublist(0, 2), [
        'Remove Second?',
        'Ruddr forgets its token.',
      ]);
    },
  );

  testWidgets(
    "Given Grok's Main taking new chats, its week 60% left, its tier not read yet, read 1 min ago, "
    "when the next reading moves new chats to Second, its login not read yet, Main's read fine, "
    "then the status bar shows no figure of Main's for Grok, as its windows are Main's (S411; S383 round 3).",
    (tester) async {
      final main = grokWeek(40, tier: null, resetsAt: nov18, readAt: readAt);
      final backend = FakeBackend(
        described: FakeAgents.withGrok,
        machine: withGrok(
          grokReadAt: readAt,
          grokWindows: [main],
          grokSubscriptions: [grokMain(main)],
        ),
      );
      await showDesktop(tester, backend);

      await tellMachine(
        tester,
        backend,
        withGrok(
          grokReadAt: readAt,
          grokWindows: [],
          grokSubscriptions: [
            Subscription(
              vendor: grok,
              name: 'Main',
              login: true,
              windows: [main],
              readAt: readAt,
            ),
            const Subscription(
              vendor: grok,
              name: 'Second',
              id: 4,
              readApart: true,
              startsNew: true,
            ),
          ],
        ),
      );

      expect(barWords(tester), isNot(contains('60%')));
    },
  );

  testWidgets(
    "Given Grok's Main last showed 60% left, then hit its limit and its account read failed, "
    'when an unread Second is added and selected for new chats, '
    "then the status bar keeps Main's stale figure hidden (S383 round 3).",
    (tester) async {
      final readAt = MachinePage.readAt.subtract(const Duration(minutes: 11));
      final resetsAt = MachinePage.readAt.add(const Duration(days: 12));
      final month = wire.UsageWindow(
        vendor: wire.AgentKind.grok,
        kind: wire.UsageWindowKind.unknown,
        usedPercent: 40,
        resetsAt: resetsAt,
        minutes: 30 * 24 * 60,
        readAt: readAt,
      );
      final main = wire.ProviderSubscription(
        name: 'Main',
        startsNew: true,
        windows: [month],
        readAt: readAt,
      );
      final reported = wire.ProviderReading(
        vendor: wire.AgentKind.grok,
        state: wire.ProviderReadState.read,
        readAt: readAt,
        loginSubscriptions: [main],
      );
      final reading = wire.Machine(
        remaining: [month],
        providers: [reported],
        coreAnswers: true,
      );
      final backend = FakeBackend(
        described: FakeAgents.withGrok,
        machine: machineOf(reading),
      );
      await showDesktop(tester, backend);
      final exhausted = main.copyWith(
        outUntil: resetsAt,
        weekOutUntil: resetsAt,
      );
      final failed = reported.copyWith(
        state: wire.ProviderReadState.failed,
        failure: 'The stored login could not be read',
        failedAt: MachinePage.readAt,
        loginSubscriptions: [exhausted],
      );
      final noCurrentReading = reading.copyWith(
        remaining: [],
        providers: [failed],
      );
      await tellMachine(tester, backend, machineOf(noCurrentReading));

      await tellMachine(
        tester,
        backend,
        machineOf(
          noCurrentReading.copyWith(
            providers: [
              failed.copyWith(
                loginSubscriptions: [
                  exhausted.copyWith(startsNew: false),
                  wire.ProviderSubscription(
                    id: 4,
                    name: 'Second',
                    startsNew: true,
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      expect(barWords(tester), isNot(contains('60%')));
    },
  );

  group(
    "Given Grok's Main on Premium, its week 40% used, and amelia.hart.internal.project.account@research-team.example.org on Super, its week 20% used, a chat running on it, each read 1 min ago and resetting Nov 18,",
    () {
      const long =
          'amelia.hart.internal.project.account@research-team.example.org';
      late FakeBackend backend;

      setUp(() {
        final main = grokWeek(
          40,
          tier: 'Premium',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: withGrok(
            grokReadAt: readAt,
            grokWindows: [main],
            grokSubscriptions: [
              grokMain(main),
              grokLogin(
                long,
                id: 4,
                chats: 1,
                week: grokWeek(
                  20,
                  tier: 'Super',
                  resetsAt: nov18,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot on the phone and tap Grok's head, "
        'then its name gives way to its tier and its chat, which stand whole inside the sheet.',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);

          await tapInProviders(tester, inProvidersPanel(find.text('Grok')));

          final sheet = tester.getRect(providersPanel);
          final name = tester.getRect(inProvidersPanel(find.text(long)));
          final tier = tester.getRect(inProvidersPanel(find.text('Super')));
          final chat = tester.getRect(inProvidersPanel(find.text('1 chat')));
          expect(
            (
              inside: tier.right <= sheet.right && chat.right <= sheet.right,
              inOrder: name.right <= tier.left && tier.right <= chat.left,
            ),
            (inside: true, inOrder: true),
          );
        },
      );
    },
  );
}
