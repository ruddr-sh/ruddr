import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart';

import '../support/app.dart' show deliver;
import '../support/buttons.dart';
import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/templates.dart' show buttonSaying;
import '../support/threads.dart' show restOn;

// Claude's subscriptions in Providers (design page 32, `#p-all`, `#p-two`
// and `#p-add`; subscriptions.md, *Providers*, p2 A; A157): one row for
// Claude, combined, opened per subscription on a click, and Add a
// subscription.

/// Claude's combined row's head in Providers.
final claudeHead = inProvidersPanel(find.text('Claude'));

/// What [finder] finds in Add a subscription.
Finder inAdding(Finder finder) =>
    find.descendant(of: find.byType(AddSubscription), matching: finder);

void main() {
  group(
    "Given Claude's two subscriptions as design page 32 draws them, Main out of its week until Mon 09:00 and Second with 81% of its week left, 8 chats on it and new chats starting on it,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: SubscriptionsDrawn.machine);
      });

      // The bar reads Claude's week in all, as Providers folds it, with no
      // subscription's name, where it read the subscription new chats start
      // on (the providers page's `#bar`).
      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads the week's 40% in all with Main's 2d 18h, the next week's reset, and no name, then Fable's 32% in all after a dot.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 5), [
            '40%',
            '2d 18h',
            '·',
            '32%',
            'Fable · week',
          ]);
        },
      );

      testWidgets(
        'when Home opens on the phone, '
        "then its foot's Claude reads the week's 40% in all with no name, then Codex's 68%.",
        (tester) async {
          await showPhone(tester, backend);

          expect(footWords(tester).sublist(0, 2), ['40%', '68%']);
        },
      );

      testWidgets(
        "when you rest the pointer on the status bar's Claude, "
        "then its tip says Claude's 2 subscriptions have 40% of the week left in all, and when each one's week resets, Main's first.",
        (tester) async {
          await showDesktop(tester, backend);

          await restOn(tester, barFigure(claudeMark));

          expect(
            tipSays(
              barFigure(claudeMark),
              "Claude, 2 subscriptions: 40% of the week left in all · Main's resets Mon 09:00, Second's Thu 14:00",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Claude, '
        "then Claude's one row reads 2 subscriptions, its week 40% left and Fable's 32%, each resetting in 2d 18h as Main comes back, and Second with 8 chats, Main with none until Mon 09:00.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Week',
            '40% left',
            'resets in 2d 18h',
            'Fable · week',
            '32% left',
            'resets in 2d 18h',
            'Second · 8 chats',
            'Main · none until Mon 09:00',
          ]);
        },
      );

      testWidgets(
        'when you click Claude, '
        "then the week's bar fills 40% of its length from the left, its empty part at the right.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final (:fill, :track) = fillOf(tester, barBeside(tester, '40% left'));
          expect(fill.left, track.left);
          expect(
            fill.width / track.width,
            moreOrLessEquals(.405, epsilon: .005),
          );
        },
      );

      testWidgets(
        'when you click Claude, '
        "then the week's pace mark is Second's, in its part: at Second's 5d 23h left of 7 days, over half the bar (L225).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final bar = tester.getRect(barBeside(tester, '40% left'));
          final mark = tester.getCenter(
            paceMarkOn(tester, barBeside(tester, '40% left')),
          );
          final secondLeft =
              SubscriptionsDrawn.secondResets
                  .difference(SubscriptionsDrawn.now)
                  .inMinutes /
              ProvidersDrawn.week;
          expect(
            mark.dx,
            moreOrLessEquals(
              bar.left + bar.width * secondLeft / 2,
              epsilon: .5,
            ),
          );
        },
      );

      testWidgets(
        'when you click Claude and then its head, '
        "then it opens per subscription, each head its name and its chats or when it's back (p3 A): Main with none until Mon 09:00, its week 0% left and Fable 72%; Second with 8 chats, its week 81% left and Fable 64%; neither saying its token's end a year away or its reading under 10 minutes old.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Main',
            'none until Mon 09:00',
            'Week',
            '0% left',
            'resets in 2d 18h',
            'Fable · week',
            '72% left',
            'resets in 2d 18h',
            'Second',
            '8 chats',
            'Week',
            '81% left',
            'resets in 5d 23h',
            'Fable · week',
            '64% left',
            'resets in 5d 23h',
          ]);
        },
      );

      testWidgets('when you click Claude, then its head, and its head again, '
          'then Claude reads combined again.', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, claudeHead);

        await tapInProviders(tester, claudeHead);

        expect(wordsOfVendor(tester, 'Claude').sublist(2, 5), [
          'Week',
          '40% left',
          'resets in 2d 18h',
        ]);
      });
    },
  );

  group(
    "Given Main with 34% of its week left 4d 16h before it resets, read now, and new chats starting on it, and Second with all its week left and Fable's own 64%,",
    () {
      late FakeBackend backend;

      setUp(() {
        final now = SubscriptionsDrawn.now;
        backend = FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              Subscription(
                vendor: AgentKind.claude,
                name: 'Main',
                login: true,
                windows: [
                  UsageWindow(
                    vendor: AgentKind.claude,
                    kind: UsageWindowKind.week,
                    usedPercent: 66,
                    resetsAt: now.add(const Duration(days: 4, hours: 16)),
                    minutes: ProvidersDrawn.week,
                    readAt: now,
                  ),
                ],
                readAt: now,
                startsNew: true,
              ),
              Subscription(
                vendor: AgentKind.claude,
                name: 'Second',
                windows: [
                  UsageWindow(
                    vendor: AgentKind.claude,
                    kind: UsageWindowKind.week,
                    usedPercent: 0,
                    resetsAt: SubscriptionsDrawn.secondResets,
                    minutes: ProvidersDrawn.week,
                    readAt: now,
                  ),
                  UsageWindow(
                    vendor: AgentKind.claude,
                    kind: UsageWindowKind.model,
                    name: 'Fable',
                    usedPercent: 36,
                    resetsAt: SubscriptionsDrawn.secondResets,
                    minutes: ProvidersDrawn.week,
                    readAt: now,
                  ),
                ],
                readAt: now,
                tokenEnds: SubscriptionsDrawn.tokenEnds,
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then the week's pace mark is Main's, in its part: at Main's 4d 16h left of 7 days, over half the bar (L225).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final bar = tester.getRect(barBeside(tester, '67% left'));
          final mark = tester.getCenter(
            paceMarkOn(tester, barBeside(tester, '67% left')),
          );
          final mainLeft =
              const Duration(days: 4, hours: 16).inMinutes /
              ProvidersDrawn.week;
          expect(
            mark.dx,
            moreOrLessEquals(bar.left + bar.width * mainLeft / 2, epsilon: .5),
          );
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on the week's pace mark, "
        'then its tip says At this pace Main runs out Sat 19:21, 3 days before it resets (L225).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mark = paceMarkOn(tester, barBeside(tester, '67% left'));

          await restOn(tester, mark);

          expect(
            tipSays(
              mark,
              'At this pace Main runs out Sat 19:21, 3 days before it resets',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you click Claude, '
          "then Fable's bar, which Main never read, has no pace mark (L225).", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, claudeMark);

        expect(paceMarkOn(tester, barBeside(tester, '64% left')), findsNothing);
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot and then the week's row, "
        "then its tip says when Main runs out at this pace (L225), then each one's reset.",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);
          final row = inProvidersPanel(find.text('67% left'));

          await tapInProviders(tester, row);

          expect(
            tipSays(
              row,
              'At this pace Main runs out Sat 19:21, 3 days before it resets\n'
              "Main's week resets Wed 06:31 · Second's Thu 14:00",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group("Given Second's token ending in 6 days,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        machine: SubscriptionsDrawn.machineWith(
          second: SubscriptionsDrawn.secondWith(
            tokenEnds: SubscriptionsDrawn.now.add(const Duration(days: 6)),
          ),
        ),
      );
    });

    testWidgets('when you click Claude and then its head, '
        'then Second says its token ends Thu 14:31.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, claudeHead);

      expect(providersWords(tester), contains('ends Thu 14:31'));
    });
  });

  group("Given Second's token ending in 31 days,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        machine: SubscriptionsDrawn.machineWith(
          second: SubscriptionsDrawn.secondWith(
            tokenEnds: SubscriptionsDrawn.now.add(const Duration(days: 31)),
          ),
        ),
      );
    });

    testWidgets('when you click Claude and then its head, '
        "then Second's head says nothing of its token's end.", (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, claudeHead);

      expect(
        providersWords(tester).where((words) => words.contains('ends')),
        isEmpty,
      );
    });
  });

  group("Given Second's token ending in 8 days,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(
        machine: SubscriptionsDrawn.machineWith(
          second: SubscriptionsDrawn.secondWith(
            tokenEnds: SubscriptionsDrawn.now.add(const Duration(days: 8)),
          ),
        ),
      );
    });

    testWidgets(
      'when you click Claude and then its head, '
      'then Second says its token ends Nov 14 14:31, within its last 30 days.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(providersWords(tester), contains('ends Nov 14 14:31'));
      },
    );

    testWidgets(
      'when you click Claude and its head, and a day passes, '
      'then Second says its token ends Nov 14 14:31, and that it was read 1 d ago.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, claudeHead);

        await tester.pump(const Duration(days: 1, minutes: 1));

        expect(
          providersWords(tester),
          contains('ends Nov 14 14:31 · read 1 d ago'),
        );
      },
    );
  });

  group(
    "Given Main as Claude's one subscription, new chats starting on it, with design page 24's windows,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              Subscription(
                vendor: AgentKind.claude,
                name: 'Main',
                login: true,
                windows: [
                  ProvidersDrawn.claudeFiveHours,
                  ProvidersDrawn.claudeWeek,
                  ProvidersDrawn.fable,
                ],
                readAt: ProvidersDrawn.claudeReadAt,
                startsNew: true,
              ),
            ],
          ),
        );
      });

      // The 5 hours follow the week while Providers shows their row, one
      // subscription or several (the providers page's `#bar`, n4).
      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads as with no subscription, 53% with 2d 20h, its 5 hours' 82% and Fable's 100% each after a dot, with no name.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 9), [
            '53%',
            '2d 20h',
            '·',
            '82%',
            '5 h',
            '·',
            '100%',
            'Fable · week',
            '68%',
          ]);
        },
      );

      testWidgets(
        'when Home opens on the phone, '
        "then its foot's Claude reads as with no subscription, 53%, with no name, then Codex's 68%.",
        (tester) async {
          await showPhone(tester, backend);

          expect(footWords(tester).sublist(0, 2), ['53%', '68%']);
        },
      );
    },
  );

  group("Given Claude with Main alone, as design page 24 draws it,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine);
    });

    testWidgets('when you click Claude and then Add a subscription, '
        'then Add a Claude subscription reads its three steps, its name and its token, its plan, Pro, Max or Ultra, and why it asks it, then Cancel and Add.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, addSubscriptionButton);

      expect(providersWords(tester), [
        'Add a Claude subscription',
        '1',
        'In a terminal of yours, run claude setup-token.',
        '2',
        'Sign in as the other account in the browser it opens.',
        '3',
        'Paste the token it prints here. It lasts a year.',
        'Its name',
        'Second',
        'Its token',
        'sk-ant-oat01-…',
        'Ruddr keeps it in its store and gives it only to the agents it starts on this subscription. Your setup stays one: settings, skills and sessions are the same on both.',
        'Its plan',
        'Pro',
        'Max',
        'Ultra',
        'The plan information is used to calculate the combined weekly limits. It does not alter the functioning of the app and can be updated on its row at any time.',
        'Cancel',
        'Add',
      ]);
    });

    testWidgets('when you click Claude and then Add a subscription, '
        'then its Add stands on the ink with round ends, as Send.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, addSubscriptionButton);

      final add = inAdding(buttonSaying('Add'));
      expect(faceOf(tester, add), inkFace(paletteOf(tester, add)));
    });

    testWidgets('when you add Second on Max with its token, '
        'then the server is given Second, its token and Max.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, addSubscriptionButton);
      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-probe',
      );
      await tapInProviders(tester, inAdding(find.text('Max')));

      await tapInProviders(tester, inAdding(buttonSaying('Add')));

      expect(backend.addedSubscriptions, [
        (
          name: 'Second',
          token: 'sk-ant-oat01-probe',
          plan: SubscriptionPlan.max,
        ),
      ]);
    });

    testWidgets(
      'when you add Second on Max with its token, '
      'then Providers comes back with Claude combined of its 2 subscriptions.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, addSubscriptionButton);
        await typeSubscription(
          tester,
          name: 'Second',
          token: 'sk-ant-oat01-probe',
        );
        await tapInProviders(tester, inAdding(find.text('Max')));

        await tapInProviders(tester, inAdding(buttonSaying('Add')));
        await deliver(tester);

        expect(providersWords(tester).sublist(0, 3), [
          'Providers',
          'Claude',
          '2 subscriptions · read 2 min ago',
        ]);
      },
    );
  });

  group('Given a server that refuses the token Claude refuses,', () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine)
        ..subscriptionRefusal = const Refused(
          'Claude refused the token: 401 OAuth access token is invalid',
        );
    });

    testWidgets('when you add Second on Max with its token, '
        "then Add a Claude subscription stays, saying under the token Couldn't add it and why.", (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, claudeMark);
      await tapInProviders(tester, addSubscriptionButton);
      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-wrong',
      );
      await tapInProviders(tester, inAdding(find.text('Max')));

      await tapInProviders(tester, inAdding(buttonSaying('Add')));

      final words = providersWords(tester);
      expect(words.first, 'Add a Claude subscription');
      expect(
        words.sublist(
          words.indexOf('sk-ant-oat01-…') + 1,
          words.indexOf(
            'Ruddr keeps it in its store and gives it only to the agents it starts on this subscription. Your setup stays one: settings, skills and sessions are the same on both.',
          ),
        ),
        [
          "Couldn't add it · Claude refused the token: 401 OAuth access token is invalid",
        ],
      );
    });
  });
}
