import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/wire.dart' show agentsOf;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart' show agentMarkOf;

import '../support/fixtures.dart' show Projects;
import '../support/limits_fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/picker_fixtures.dart';
import '../phone/agent_sheet_test.dart' show openSheet;
import '../phone/compaction_test.dart' show openOnPhone;
import 'agent_card_test.dart' show openCard;
import 'subscription_pick_test.dart'
    show clickInCard, footOf, openOn, subscriptionTab, subscriptionTabs;
import '../support/keys.dart' show findTip;

// Grok's subscriptions in the app (S383; other-agents.md, *The contract*),
// as Claude's are: each one's rows in Providers, and a chat's on its card,
// where a pick moves it, on the desktop and the phone. Grok's are login
// files, each read on its own: one whose tier wasn't read, as here, is on
// no plan, and keeps its own bar, with no plan chip; S411's tests add one
// from Providers, and combine them by their tiers
// (grok_subscription_add_test.dart). Its Second as the server sends it is
// read apart from its Main's account ([Subscription.readApart]).

const grok = AgentKind('grok');

/// Grok's figure on the status bar, its mark.
final grokFigure = agentMarkOf(FakeAgents.grok);

/// A Grok login's month, [used]% used, resetting at [resetsAt], read at
/// [readAt], as the server sends it: a window of no name, a month long;
/// among the machine's own, of the subscription [subscription] names by
/// its id, Main's for none (S411).
UsageWindow grokMonth(
  double used, {
  required DateTime resetsAt,
  required DateTime readAt,
  int? subscription,
}) => UsageWindow(
  vendor: grok,
  kind: UsageWindowKind.other,
  usedPercent: used,
  resetsAt: resetsAt,
  minutes: 30 * 24 * 60,
  readAt: readAt,
  subscription: subscription,
);

/// The PC as drawn with Claude's week, Claude on Main alone, and Grok
/// read at [grokReadAt] with [grokSubscriptions], its own windows those of
/// the one its new chats start on, [grokWindows].
Machine withGrok({
  required List<Subscription> grokSubscriptions,
  required List<UsageWindow> grokWindows,
  required DateTime grokReadAt,
}) => MachineDrawn.pc.copyWith(
  remaining: [ProvidersDrawn.claudeWeek, ...grokWindows],
  providers: [
    ProviderReading(
      vendor: AgentKind.claude,
      readAt: ProvidersDrawn.claudeReadAt,
    ),
    ProviderReading(vendor: grok, readAt: grokReadAt),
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
    ...grokSubscriptions,
  ],
);

/// The PC as [withGrok] draws it, Grok's Main with its month [mainUsed]%
/// used, taking new chats, and Second, read under its own login, its month
/// [secondUsed]% used, both read at [readAt] and resetting 12 days after
/// the machine page's reading.
Machine grokMainAndSecond({
  required double mainUsed,
  required double secondUsed,
  required DateTime readAt,
}) {
  final resetsAt = MachinePage.readAt.add(const Duration(days: 12));
  final mainMonth = grokMonth(mainUsed, resetsAt: resetsAt, readAt: readAt);
  return withGrok(
    grokReadAt: readAt,
    grokWindows: [mainMonth],
    grokSubscriptions: [
      Subscription(
        vendor: grok,
        name: 'Main',
        login: true,
        windows: [mainMonth],
        readAt: readAt,
        startsNew: true,
      ),
      Subscription(
        vendor: grok,
        name: 'Second',
        id: 4,
        readApart: true,
        windows: [grokMonth(secondUsed, resetsAt: resetsAt, readAt: readAt)],
        readAt: readAt,
      ),
    ],
  );
}

/// A Grok chat in Design pages' place, running on [subscription].
Chat grokChatOn(String subscription) => Chat(
  id: PickerPage.designPages.id,
  name: 'Design pages',
  project: Projects.kestrel.name,
  projectId: Projects.kestrel.id,
  palette: Projects.kestrel.palette,
  folder: Projects.kestrel.folder,
  agentId: 't3',
  kind: grok,
  word: 'idle',
  latest: 'On it.',
  latestAt: DateTime(2026, 11, 27, 11),
  seed: 'aa53',
  subscription: subscription,
);

/// The fake with a Grok chat in Design pages' place running on Main, and
/// Grok's Second out of [window] until [until], as the server names it
/// (S421).
FakeBackend grokSecondOut({
  required RoomWindow window,
  required DateTime until,
}) => FakeBackend(
  chats: [grokChatOn('Main'), ...PickerPage.others],
  threads: {PickerPage.designPages.id: PickerPage.thread},
  described: FakeAgents.withGrok,
  machine: ProvidersDrawn.machine.copyWith(
    subscriptions: [
      const Subscription(vendor: grok, name: 'Main', login: true),
      Subscription(
        vendor: grok,
        name: 'Second',
        id: 4,
        outUntil: until,
        weekOutUntil: until,
        weekOutWindow: window,
      ),
    ],
  ),
);

/// How many times the open card's tab [name] sits in a tip that reads
/// [tip]: one while that tab, and not another, says it.
int tabsWithTip(WidgetTester tester, String name, String tip) => find
    .ancestor(of: subscriptionTab(name), matching: findTip(tip))
    .evaluate()
    .length;

void main() {
  group(
    "Given Claude on Main alone, and Grok's Main, its month 40% used, and Second, its month 20% used, both read 1 min ago and resetting Nov 18, new chats starting on Main, in the registry Claude, Codex and Grok,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: grokMainAndSecond(
            mainUsed: 40,
            secondUsed: 20,
            readAt: MachinePage.readAt.subtract(const Duration(minutes: 1)),
          ),
        );
      });

      testWidgets(
        "when you open Providers from Grok's figure, "
        "then Grok's head says its 2 subscriptions, and under it Main stands with its month's 60% left, then Second with its own month's 80% left.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, grokFigure);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Grok')), [
            'Grok',
            '2 subscriptions · read 1 min ago',
            'Main',
            'no chats',
            'Month',
            '60% left',
            'resets Nov 18',
            'Second',
            'no chats',
            'Month',
            '80% left',
            'resets Nov 18',
          ]);
        },
      );

      testWidgets(
        'when you open Providers, '
        "then Add a subscription stands on Claude's head, on Codex's and on Grok's (grok-subs/p1 A; A449).",
        (tester) async {
          await showDesktop(tester, backend);

          await shiftClickProviders(tester, claudeMark);

          final heads = [
            for (final vendor in ['Claude', 'Codex', 'Grok'])
              tester.getRect(inProvidersPanel(find.text(vendor))),
          ];
          expect(
            [
              for (final element in addSubscriptionButton.evaluate())
                heads.indexWhere((head) {
                  final y = tester
                      .getCenter(
                        find.byElementPredicate((each) => each == element),
                      )
                      .dy;
                  return y >= head.top && y <= head.bottom;
                }),
            ],
            [0, 1, 2],
          );
        },
      );

      testWidgets('when you open Providers, '
          "then no row of Grok's has a plan chip.", (tester) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, claudeMark);

        expect(planChip, findsNothing);
      });

      testWidgets(
        "when you open Providers from Grok's figure, rest on Main's month and click its eye, "
        "then the status bar reads Claude's week and Codex's no reading alone, Grok's month off it, as Main is the subscription new chats start on, whose windows the bar shows.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, grokFigure);

          await clickEye(tester, windowName('Month', first: true));

          // Its CPU, RAM and Disk stand last on it. Providers, open, floats over
          // the window, no part of the bar (A606).
          final words = barWords(tester);
          expect(words.sublist(0, words.length - 3), ['53%', '2d 20h', '–']);
        },
      );

      testWidgets("when you open Providers from Grok's figure, "
          "then Second's month has no eye, as the status bar shows Main's.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, grokFigure);

        expect(eyeOn(tester, windowName('Month', last: true)), findsNothing);
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot on the phone, "
        "then the sheet reads Grok's 2 subscriptions, Main with its month's 60% left, then Second with its own 80% left.",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          final words = providersWords(tester);
          expect(words.sublist(words.indexOf('Grok')), [
            'Grok',
            '2 subscriptions · read 1 min ago',
            'Main',
            'no chats',
            'Month',
            '60% left',
            'Nov 18',
            'Second',
            'no chats',
            'Month',
            '80% left',
            'Nov 18',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Grok signed out of Main, its account's read failing now, and Main's month 40% used and Second's 20% used both read 11 min ago, Second's under its own login, "
    "when you open Providers from Grok's figure, "
    "then Second still shows its own month's 80% left, and Main's month no figure.",
    (tester) async {
      final machine = grokMainAndSecond(
        mainUsed: 40,
        secondUsed: 20,
        readAt: MachinePage.readAt.subtract(const Duration(minutes: 11)),
      );
      final backend = FakeBackend(
        described: FakeAgents.withGrok,
        machine: machine.copyWith(
          providers: [
            machine.providers.first,
            ProviderReading(
              vendor: grok,
              state: ProviderReadState.failed,
              failure: 'Grok is signed out of Main',
              failedAt: MachinePage.readAt,
            ),
          ],
        ),
      );
      await showDesktop(tester, backend);

      await openProvidersPanel(tester, grokFigure);

      expect(
        [
          inProvidersPanel(find.text('80% left')).evaluate().length,
          inProvidersPanel(find.text('60% left')).evaluate().length,
        ],
        [1, 0],
      );
    },
  );

  group(
    "Given Grok's Main out of its month, and Second, read under its own login, taking new chats with its month 80% left, read 11 min ago, and Main's account's read failing since,",
    () {
      late FakeBackend backend;

      setUp(() {
        final readAt = MachinePage.readAt.subtract(const Duration(minutes: 11));
        final resetsAt = MachinePage.readAt.add(const Duration(days: 12));
        final secondMonth = grokMonth(20, resetsAt: resetsAt, readAt: readAt);
        final machine = withGrok(
          grokReadAt: readAt,
          // The status bar's, Second's, as the server tells them (S411).
          grokWindows: [
            grokMonth(20, resetsAt: resetsAt, readAt: readAt, subscription: 4),
          ],
          grokSubscriptions: [
            Subscription(
              vendor: grok,
              name: 'Main',
              login: true,
              windows: [grokMonth(100, resetsAt: resetsAt, readAt: readAt)],
              readAt: readAt,
              outUntil: resetsAt,
              weekOutUntil: resetsAt,
            ),
            Subscription(
              vendor: grok,
              name: 'Second',
              id: 4,
              readApart: true,
              windows: [secondMonth],
              readAt: readAt,
              startsNew: true,
            ),
          ],
        );
        backend = FakeBackend(
          described: FakeAgents.withGrok,
          machine: machine.copyWith(
            providers: [
              machine.providers.first,
              ProviderReading(
                vendor: grok,
                state: ProviderReadState.failed,
                failure: 'The stored login could not be read',
                failedAt: MachinePage.readAt,
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when the desktop shows, '
        "then the status bar reads Claude's week, Codex's no reading, then Grok's month as Second's, 80% left, resetting Nov 18.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 5), [
            '53%',
            '2d 20h',
            '–',
            '80%',
            'Nov 18',
          ]);
        },
      );

      testWidgets(
        'when the phone shows, '
        "then Home's foot reads Claude's week, Codex's no reading, then Grok's month as Second's, 80% left.",
        (tester) async {
          await showPhone(tester, backend);

          expect(footWords(tester).sublist(0, 3), ['53%', '–', '80%']);
        },
      );
    },
  );

  testWidgets(
    "Given a server from before S383, its Claude taking subscriptions alone, with Main and Second, "
    'when you open Providers, '
    "then Add a subscription stands on Claude's head, and its windows show combined, Main unnamed.",
    (tester) async {
      final backend = FakeBackend(
        described: agentsOf([
          wire.AgentDescriptor(
            kind: wire.AgentKind.claude,
            name: 'Claude',
            program: FakeAgents.claude.program,
            compactsWhenIdle: true,
            mark: FakeAgents.claude.mark,
            can: [wire.AgentCan.subscriptions],
          ),
        ]),
        machine: ProvidersDrawn.machine.copyWith(
          subscriptions: [
            SubscriptionsDrawn.main,
            SubscriptionsDrawn.secondWith(),
          ],
        ),
      );
      await showDesktop(tester, backend);

      await openProvidersPanel(tester, claudeMark);

      expect(
        [
          addSubscriptionButton.evaluate().length,
          inProvidersPanel(find.text('Main')).evaluate().length,
        ],
        [1, 0],
      );
    },
  );

  group(
    "Given a Grok chat running on Second, Grok's Main and Second with room, and Claude's Main and Spare, on the desktop,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [grokChatOn('Second'), ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          described: FakeAgents.withGrok,
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              LimitsPin.main,
              const Subscription(
                vendor: AgentKind.claude,
                name: 'Spare',
                id: 2,
              ),
              const Subscription(vendor: grok, name: 'Main', login: true),
              const Subscription(vendor: grok, name: 'Second', id: 4),
            ],
          ),
        );
      });

      testWidgets(
        'when its card opens, '
        "then its Subscription row lists Grok's Main and Second, Second marked.",
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(
            [subscriptionTabs(tester).values, subscriptionTabs(tester).chosen],
            [
              ['Main', 'Second'],
              'Second',
            ],
          );
        },
      );

      testWidgets(
        'when Main is clicked on its card, '
        'then a move to Main is asked, and its foot says it moves there at its next rest.',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);
          await openCard(tester);

          await clickInCard(tester, subscriptionTab('Main'));

          expect(backend.subscriptionPicks, [
            (PickerPage.designPages.id, 'Main'),
          ]);
          expect(
            footOf(tester),
            'It moves to Main at its next rest, and its first turn there rereads its context once.',
          );
        },
      );
    },
  );

  group(
    "Given a Grok chat running on Second, Grok's Main and Second with room, on the phone,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          chats: [grokChatOn('Second'), ...PickerPage.others],
          threads: {PickerPage.designPages.id: PickerPage.thread},
          described: FakeAgents.withGrok,
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              const Subscription(vendor: grok, name: 'Main', login: true),
              const Subscription(
                vendor: grok,
                name: 'Second',
                id: 4,
                readApart: true,
              ),
            ],
          ),
        );
      });

      testWidgets(
        "when the app bar's avatar is tapped, "
        "then its sheet's Subscription row lists Grok's Main and Second, Second marked.",
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: LimitsPin.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          expect(
            [subscriptionTabs(tester).values, subscriptionTabs(tester).chosen],
            [
              ['Main', 'Second'],
              'Second',
            ],
          );
        },
      );

      testWidgets(
        'when Main is tapped on its sheet, '
        'then a move to Main is asked, and its sheet says it moves there at its next rest.',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: LimitsPin.now,
            row: 'Design pages · kestrel',
          );
          await openSheet(tester);

          await clickInCard(tester, subscriptionTab('Main'));

          expect(
            [backend.subscriptionPicks, footOf(tester)],
            [
              [(PickerPage.designPages.id, 'Main')],
              'It moves to Main at its next rest, and its first turn there rereads its context once.',
            ],
          );
        },
      );
    },
  );

  group(
    "Given a Grok chat running on Main, and Grok's Second with no month left until Mon 11:00,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = grokSecondOut(
          window: RoomWindow.month,
          until: LimitsPin.mainBack,
        ),
      );

      testWidgets(
        'when its card opens on the desktop, '
        'then its foot says it runs on Main, and Second has no month left until Mon 11:00 (S421).',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(
            footOf(tester),
            'It runs on Main. Second has no month left until Mon 11:00.',
          );
        },
      );

      testWidgets(
        'when its card opens on the desktop, '
        "then Second's tab alone says it has no month left, and resets Mon 11:00 (S421).",
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(
            [
              tabsWithTip(tester, 'Main', 'No month left · resets Mon 11:00'),
              tabsWithTip(tester, 'Second', 'No month left · resets Mon 11:00'),
            ],
            [0, 1],
          );
        },
      );

      testWidgets(
        'when its sheet opens on the phone, '
        'then its foot says it runs on Main, and Second has no month left until Mon 11:00 (S421).',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: LimitsPin.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          expect(
            footOf(tester),
            'It runs on Main. Second has no month left until Mon 11:00.',
          );
        },
      );
    },
  );

  group(
    "Given a Grok chat running on Main, and Grok's Second with no week left until Mon 11:00,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = grokSecondOut(
          window: RoomWindow.week,
          until: LimitsPin.mainBack,
        ),
      );

      testWidgets(
        'when its card opens on the desktop, '
        'then its foot says it runs on Main, and Second has no week left until Mon 11:00 (S421).',
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(
            footOf(tester),
            'It runs on Main. Second has no week left until Mon 11:00.',
          );
        },
      );

      testWidgets(
        'when its card opens on the desktop, '
        "then Second's tab alone says it has no week left, and resets Mon 11:00 (S421).",
        (tester) async {
          await openOn(tester, backend, PickerPage.designPages.id);

          await openCard(tester);

          expect(
            [
              tabsWithTip(tester, 'Main', 'No week left · resets Mon 11:00'),
              tabsWithTip(tester, 'Second', 'No week left · resets Mon 11:00'),
            ],
            [0, 1],
          );
        },
      );

      testWidgets(
        'when its sheet opens on the phone, '
        'then its foot says it runs on Main, and Second has no week left until Mon 11:00 (S421).',
        (tester) async {
          await openOnPhone(
            tester,
            backend,
            now: LimitsPin.now,
            row: 'Design pages · kestrel',
          );

          await openSheet(tester);

          expect(
            footOf(tester),
            'It runs on Main. Second has no week left until Mon 11:00.',
          );
        },
      );
    },
  );
}
