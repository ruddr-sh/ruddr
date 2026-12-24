import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/providers_panel.dart'
    show AddSubscription;
import 'package:ruddr_flutter/src/widgets/glyph.dart' show agentMarkOf;

import '../support/app.dart' show deliver;
import '../support/ask_once.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/pages.dart' show FakePageWeb;
import '../support/templates.dart' show iconButtonSaying;
import '../support/terminal.dart' show terminalCellOf, terminalText;
import '../support/threads.dart' show restOn;
import 'live_terminal_test.dart' show letItDraw;
import 'terminal_links_test.dart' show ctrlClickAt;

// Codex's subscriptions added, weighed and removed in Providers (A449;
// subscriptions.md, *Codex's subscriptions*; S572 its server's half): a +
// on Codex's head signs a ChatGPT login in in its terminal, whose link and
// code come at once (page 83's code state), and the server keeps it named
// by its account; each login on the plan its account reads, by OpenAI's
// name for it; Codex's logins combine in one row, Plus, Business,
// Enterprise and Edu each with Plus's room, as OpenAI's pricing page has
// them (learn.chatgpt.com/docs/pricing, read 2026-12-23), and one on a plan
// with no published figure stands apart; and every login but Main has its
// Remove.

/// Codex's figure on the status bar, its mark.
final codexFigure = agentMarkOf(FakeAgents.codex);

/// The address Codex's sign-in prints, OpenAI's own page for a device's
/// code.
const codexSignInLink = 'https://auth.openai.com/codex/device';

/// What Codex's sign-in prints at once, as 0.180's `login --device-auth`
/// does (`login/src/device_code_auth.rs`), its address [codexSignInLink]
/// and a made-up code.
const codexSignInScreen =
    '\r\nWelcome to Codex [v\x1b[90m0.180.0\x1b[0m]\r\n'
    "\x1b[90mOpenAI's command-line coding agent\x1b[0m\r\n"
    '\r\nFollow these steps to sign in with ChatGPT using device code '
    'authorization:\r\n'
    '\r\n1. Open this link in your browser and sign in to your account\r\n'
    '   \x1b[94m$codexSignInLink\x1b[0m\r\n'
    '\r\n2. Enter this one-time code \x1b[90m(expires in 15 minutes)'
    '\x1b[0m\r\n'
    '   \x1b[94mMADE-UP42\x1b[0m\r\n'
    '\r\n\x1b[90mContinue only if you started this login in Codex. If a '
    'website or another person gave you this code, cancel.\x1b[0m\r\n\r\n';

/// A Codex login's week, [used]% used, resetting at [resetsAt], read at
/// [readAt], on [plan] as the server names its account's plan.
UsageWindow codexWeek(
  double used, {
  required String plan,
  required DateTime resetsAt,
  required DateTime readAt,
}) => UsageWindow(
  vendor: AgentKind.codex,
  kind: UsageWindowKind.week,
  usedPercent: used,
  resetsAt: resetsAt,
  minutes: WindowLength.week,
  readAt: readAt,
  plan: plan,
);

/// Codex's Main, its [week], taking new chats.
Subscription codexMain(UsageWindow week) => Subscription(
  vendor: AgentKind.codex,
  name: 'Main',
  login: true,
  windows: [week],
  readAt: week.readAt,
  startsNew: true,
);

/// Codex's login [name] of id [id], read apart in its own home, its
/// [week].
Subscription codexLogin(
  String name, {
  required int id,
  required UsageWindow week,
}) => Subscription(
  vendor: AgentKind.codex,
  name: name,
  id: id,
  readApart: true,
  windows: [week],
  readAt: week.readAt,
);

/// The PC as drawn with Claude's week, Claude on Main alone, and Codex read
/// at [codexReadAt] with [codexSubscriptions], its own windows those of
/// the one its new chats start on, [codexWindows].
Machine withCodex({
  required List<Subscription> codexSubscriptions,
  required List<UsageWindow> codexWindows,
  required DateTime codexReadAt,
}) => MachineDrawn.pc.copyWith(
  remaining: [ProvidersDrawn.claudeWeek, ...codexWindows],
  providers: [
    ProviderReading(
      vendor: AgentKind.claude,
      readAt: ProvidersDrawn.claudeReadAt,
    ),
    ProviderReading(vendor: AgentKind.codex, readAt: codexReadAt),
  ],
  subscriptions: [
    Subscription(
      vendor: AgentKind.claude,
      name: 'Main',
      login: true,
      windows: [ProvidersDrawn.claudeWeek],
      readAt: ProvidersDrawn.claudeReadAt,
      startsNew: true,
    ),
    ...codexSubscriptions,
  ],
);

void main() {
  final readAt = MachinePage.readAt.subtract(const Duration(minutes: 1));
  final nov18 = MachinePage.readAt.add(const Duration(days: 12));
  final nov20 = MachinePage.readAt.add(const Duration(days: 14));

  group(
    "Given Codex's Main alone, its week 40% used on Plus, read 1 min ago, resetting Nov 18, its sign-in printing its link and its code at once, as Codex 0.180's does,",
    () {
      late FakeBackend backend;

      setUp(() {
        final week = codexWeek(
          40,
          plan: 'Plus',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          machine: withCodex(
            codexReadAt: readAt,
            codexWindows: [week],
            codexSubscriptions: [codexMain(week)],
          ),
        )..signInScreen = codexSignInScreen;
      });

      testWidgets(
        "when you open Providers from Codex's figure and click + on Codex's head, "
        "then Add a Codex subscription stands in Providers' place, its steps to open the link Codex prints and enter its code, with Cancel its one button (A449).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexFigure);

          await tapInProviders(tester, addOn(tester, 'Codex'));

          expect(providersWords(tester), [
            'Add a Codex subscription',
            '1',
            'Open the link Codex prints below, here or on your phone.',
            '2',
            'Enter its code, and sign in as the other account.',
            '3',
            'Ruddr keeps it once Codex reads it signed in.',
            'Ruddr keeps its login in a folder of its own and gives it only to '
                "the chats it starts on this subscription. Codex's settings and "
                'sessions stay one for all.',
            'Cancel',
          ]);
        },
      );

      testWidgets(
        "when you click + on Codex's head, "
        "then Codex's sign-in opens in Add's terminal, its link and its code printed whole there.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexFigure);

          await tapInProviders(tester, addOn(tester, 'Codex'));

          final lines = terminalText(
            tester,
            find.byType(AddSubscription),
          ).split('\n');
          expect(
            [
              backend.signInsOpened,
              lines.contains('   $codexSignInLink'),
              lines.contains('   MADE-UP42'),
            ],
            [
              [AgentKind.codex],
              true,
              true,
            ],
          );
        },
      );

      testWidgets(
        "when you click + on Codex's head, and you click Codex's link with Ctrl held, "
        'then its page opens in Ruddr, and the sign-in goes on.',
        (tester) async {
          final web = FakePageWeb();
          await showDesktop(
            tester,
            backend,
            overrides: [pageWebProvider.overrideWithValue(web)],
          );
          await openProvidersPanel(tester, codexFigure);
          await tapInProviders(tester, addOn(tester, 'Codex'));
          await letItDraw(tester);

          await ctrlClickAt(
            tester,
            terminalCellOf(
              tester,
              find.byType(AddSubscription),
              codexSignInLink,
              at: 8,
            ),
          );

          expect(
            [web.shownSite.loads, backend.signInsCancelled],
            [
              [Uri.parse(codexSignInLink)],
              isEmpty,
            ],
          );
        },
      );

      testWidgets(
        "when you click + on Codex's head, and the server keeps second@example.org, on Plus, its week unused, resetting Nov 20, "
        "then Providers comes back, Codex's row combined: its week 80% left in all, resetting Nov 18, Main and second@example.org named under it.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexFigure);
          await tapInProviders(tester, addOn(tester, 'Codex'));

          backend.keepSignIn(
            account: 'second@example.org',
            tier: 'Plus',
            used: 0,
            resetsAt: nov20,
          );
          await deliver(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Codex')), [
            'Codex',
            '2 subscriptions · read 1 min ago',
            'Week',
            '80% left',
            'resets Nov 18',
            'Main · no chats',
            'second@example.org · no chats',
          ]);
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot on the phone and tap + on Codex's head, "
        'then Add a Codex subscription opens in the sheet, its steps to open the link Codex prints and enter its code (A449).',
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);

          await tapInProviders(tester, addOn(tester, 'Codex'));

          expect(
            [
              for (final words in [
                'Add a Codex subscription',
                'Open the link Codex prints below, here or on your phone.',
                'Enter its code, and sign in as the other account.',
              ])
                inProvidersPanel(find.text(words)).evaluate().length,
            ],
            [1, 1, 1],
          );
        },
      );

      testWidgets(
        "when you tap + on Codex's head in the sheet, and you tap Codex's link, "
        'then its page opens, and the sign-in goes on.',
        (tester) async {
          final web = FakePageWeb();
          await showPhone(
            tester,
            backend,
            overrides: [pageWebProvider.overrideWithValue(web)],
          );
          await openProvidersSheet(tester);
          await tapInProviders(tester, addOn(tester, 'Codex'));
          await letItDraw(tester);

          await tester.tapAt(
            terminalCellOf(
              tester,
              find.byType(AddSubscription),
              codexSignInLink,
              at: 8,
            ),
          );
          await tester.pump(kDoubleTapTimeout);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(
            [web.shownSite.loads, backend.signInsCancelled],
            [
              [Uri.parse(codexSignInLink)],
              isEmpty,
            ],
          );
        },
      );
    },
  );

  group(
    "Given Codex's Main and Second, both on Plus, their weeks 40% and 20% used, resetting Nov 18 and Nov 20, each read 1 min ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = codexWeek(
          40,
          plan: 'Plus',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          machine: withCodex(
            codexReadAt: readAt,
            codexWindows: [main],
            codexSubscriptions: [
              codexMain(main),
              codexLogin(
                'Second',
                id: 4,
                week: codexWeek(
                  20,
                  plan: 'Plus',
                  resetsAt: nov20,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Codex's figure, "
        "then Codex's row reads its week 70% left in all, each part a Plus's room, resetting with the soonest, Nov 18 (A449).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, codexFigure);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Codex')), [
            'Codex',
            '2 subscriptions · read 1 min ago',
            'Week',
            '70% left',
            'resets Nov 18',
            'Main · no chats',
            'Second · no chats',
          ]);
        },
      );

      testWidgets(
        "when you open Providers from Codex's figure and click Codex's head, "
        'then each opens on its own week, 60% and 80% left, its plan beside its name, Plus.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexFigure);

          await tapInProviders(tester, inProvidersPanel(find.text('Codex')));

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Main')), [
            'Main',
            'Plus',
            'no chats',
            'Week',
            '60% left',
            'resets Nov 18',
            'Second',
            'Plus',
            'no chats',
            'Week',
            '80% left',
            'resets Nov 20',
          ]);
        },
      );

      testWidgets(
        "when you open Codex's row, rest on Second and click its Remove, "
        'then it asks once whether to remove Second, Codex signing it out first.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexFigure);
          await tapInProviders(tester, inProvidersPanel(find.text('Codex')));
          await restOn(tester, inProvidersPanel(find.text('Second')));

          await tapInProviders(tester, iconButtonSaying('Remove Second'));

          expect(questionWords(tester), [
            'Remove Second?',
            'Codex signs it out, and Ruddr forgets its login.',
            'Cancel',
            'Remove',
          ]);
        },
      );

      testWidgets(
        "when you open Codex's row, rest on Second, click its Remove, then Remove, "
        'then the server removes Second, and Codex reads as one account again, its week under its head, no subscription named.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexFigure);
          await tapInProviders(tester, inProvidersPanel(find.text('Codex')));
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
              words.sublist(words.indexOf('Codex')),
            ],
            [
              [4],
              ['Codex', 'read 1 min ago', 'Week', '60% left', 'resets Nov 18'],
            ],
          );
        },
      );
    },
  );

  group(
    "Given Codex's Main on Plus and Second on Business, their weeks 40% and 20% used, resetting Nov 18 and Nov 20, each read 1 min ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = codexWeek(
          40,
          plan: 'Plus',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          machine: withCodex(
            codexReadAt: readAt,
            codexWindows: [main],
            codexSubscriptions: [
              codexMain(main),
              codexLogin(
                'Second',
                id: 4,
                week: codexWeek(
                  20,
                  plan: 'Business',
                  resetsAt: nov20,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Codex's figure, "
        "then Codex's row reads its week 70% left in all, Business's room the same as Plus's, as OpenAI's pricing page has it (A449).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, codexFigure);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Codex')), [
            'Codex',
            '2 subscriptions · read 1 min ago',
            'Week',
            '70% left',
            'resets Nov 18',
            'Main · no chats',
            'Second · no chats',
          ]);
        },
      );
    },
  );

  group(
    "Given Codex's Main on Plus, its week 40% used, and Second on Pro 200, a plan OpenAI's pricing page gives no figure for, its week 10% used, each read 1 min ago and resetting Nov 18,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = codexWeek(
          40,
          plan: 'Plus',
          resetsAt: nov18,
          readAt: readAt,
        );
        backend = FakeBackend(
          machine: withCodex(
            codexReadAt: readAt,
            codexWindows: [main],
            codexSubscriptions: [
              codexMain(main),
              codexLogin(
                'Second',
                id: 4,
                week: codexWeek(
                  10,
                  plan: 'Pro 200',
                  resetsAt: nov18,
                  readAt: readAt,
                ),
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Codex's figure, "
        "then Codex's row combines Main alone, 60% left, and Second stands apart under it on its own week, its plan as read and not combined (A449).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, codexFigure);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Codex')), [
            'Codex',
            '2 subscriptions · read 1 min ago',
            'Week',
            '60% left',
            'resets Nov 18',
            'Main · no chats',
            'Second',
            'Pro 200',
            'not combined',
            'no chats',
            'Week',
            '90% left',
            'resets Nov 18',
          ]);
        },
      );

      testWidgets(
        'when the desktop shows, '
        "then the status bar reads Codex's week as its row does, 60% left, Main's alone.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(2, 4), ['60%', 'Nov 18']);
        },
      );

      testWidgets(
        "when you tap the vendors' half of Home's foot on the phone, "
        "then the sheet's Codex row combines Main alone, 60% left, and Second stands apart under it on Pro 200, not combined (A449).",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Codex')), [
            'Codex',
            '2 subscriptions · read 1 min ago',
            'Week',
            '60% left',
            'Nov 18',
            'Main · no chats',
            'Second',
            'Pro 200',
            'not combined',
            'no chats',
            'Week',
            '90% left',
            'Nov 18',
          ]);
        },
      );
    },
  );
}
