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

/// What Providers' heads say of a reading or of a look of Ruddr's, Second's
/// alone where Main's reading is minutes old, as the page draws it.
List<String> secondSays(WidgetTester tester) => [
  for (final words in providersWords(tester))
    if (words.startsWith('read') || words.startsWith('no new')) words,
];

/// Claude's subscription [name] on [plan], its week alone, [used] percent
/// used and resetting at [resetsAt], read at [readAt]; new chats starting
/// on it while [startsNew].
Subscription weekOnly(
  String name, {
  required SubscriptionPlan plan,
  required double used,
  required DateTime resetsAt,
  required DateTime readAt,
  bool startsNew = false,
}) => Subscription(
  vendor: AgentKind.claude,
  name: name,
  plan: plan,
  windows: [
    UsageWindow(
      vendor: AgentKind.claude,
      kind: UsageWindowKind.week,
      usedPercent: used,
      resetsAt: resetsAt,
      minutes: ProvidersDrawn.week,
      readAt: readAt,
    ),
  ],
  readAt: readAt,
  startsNew: startsNew,
);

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
              "Claude, 2 subscriptions: 40% of the week left in all · Main's resets Mon 09:00, Second's Thu 14:00 · Shift+click: all providers",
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
        "then the week's one pace mark stands within Second's half of the bar, the half not out, at the share of Second's week left by Main's return Mon 09:00, the soonest reset (L385).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final bar = tester.getRect(barBeside(tester, '40% left'));
          final mark = tester.getCenter(
            paceMarkOn(tester, barBeside(tester, '40% left')),
          );
          final secondGone = SubscriptionsDrawn.secondReadAt.difference(
            SubscriptionsDrawn.secondResets.subtract(
              const Duration(minutes: ProvidersDrawn.week),
            ),
          );
          final toMainBack = SubscriptionsDrawn.mainBack.difference(
            SubscriptionsDrawn.now,
          );
          // Second's half, its 19% used over its time gone.
          final pace =
              .5 *
              toMainBack.inMinutes /
              (secondGone.inMinutes + toMainBack.inMinutes);
          expect(
            mark.dx,
            moreOrLessEquals(bar.left + bar.width * pace, epsilon: .5),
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
    'Given Main on Ultra with 52% of its week used over its first three days, '
    'and Second on Max with 60% of its own used over the same three days, both read now,',
    () {
      late FakeBackend backend;

      setUp(() {
        final now = SubscriptionsDrawn.now;
        final resets = now.add(const Duration(days: 4));
        backend = FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              weekOnly(
                'Main',
                plan: SubscriptionPlan.ultra,
                used: 52,
                resetsAt: resets,
                readAt: now,
                startsNew: true,
              ),
              weekOnly(
                'Second',
                plan: SubscriptionPlan.max,
                used: 60,
                resetsAt: resets,
                readAt: now,
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then the week's one pace mark stands at the 4 days of 7 left, where each subscription's own stands, their 3 days gone at this pace, past its 45% fill (L385).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final bar = tester.getRect(barBeside(tester, '45% left'));
          final mark = tester.getCenter(
            paceMarkOn(tester, barBeside(tester, '45% left')),
          );
          const pace = 4 / 7;
          expect(
            mark.dx,
            moreOrLessEquals(bar.left + bar.width * pace, epsilon: .5),
          );
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on the week's pace mark, "
        'then its tip says At this pace it runs out Mon 02:13, 2 days before it resets, their rooms together used at their pace together, naming no subscription (L385).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mark = paceMarkOn(tester, barBeside(tester, '45% left'));

          await restOn(tester, mark);

          expect(
            tipSays(
              mark,
              'At this pace it runs out Mon 02:13, 2 days before it resets',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Claude and then its head, '
        "then Main's week and Second's each keep a pace mark of their own, at the 4 days of 7 left in each (L385).",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          double markAt(String left) {
            final bar = tester.getRect(barBeside(tester, left));
            final mark = tester.getCenter(
              paceMarkOn(tester, barBeside(tester, left)),
            );
            return (mark.dx - bar.left) / bar.width;
          }

          expect(
            [markAt('48% left'), markAt('40% left')],
            [
              moreOrLessEquals(4 / 7, epsilon: .005),
              moreOrLessEquals(4 / 7, epsilon: .005),
            ],
          );
        },
      );
    },
  );

  group(
    'Given Main on Ultra with 52% of its week used over its first three days, resetting in 4 days, '
    'and Second on Max with none of its own used, a day into its week, both read now,',
    () {
      late FakeBackend backend;

      setUp(() {
        final now = SubscriptionsDrawn.now;
        backend = FakeBackend(
          machine: ProvidersDrawn.machine.copyWith(
            subscriptions: [
              weekOnly(
                'Main',
                plan: SubscriptionPlan.ultra,
                used: 52,
                resetsAt: now.add(const Duration(days: 4)),
                readAt: now,
                startsNew: true,
              ),
              weekOnly(
                'Second',
                plan: SubscriptionPlan.max,
                used: 0,
                resetsAt: now.add(const Duration(days: 6)),
                readAt: now,
              ),
            ],
          ),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then the week's one pace mark stands at the 4 days of 7 left of Main's week, the soonest reset, its 3 days gone at this pace, the bar's 65% fill past it (L385).",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final bar = barBeside(tester, '65% left');
          final (:fill, :track) = fillOf(tester, bar);
          final mark = tester.getCenter(paceMarkOn(tester, bar)).dx;
          expect(
            (mark - track.left) / track.width,
            moreOrLessEquals(4 / 7, epsilon: .005),
          );
          expect(fill.right, greaterThan(mark));
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on the week's pace mark, "
        'then its tip says it lasts past its reset at this pace, the soonest 4 days on, with room for 1.4 times it, naming no subscription (L385).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final mark = paceMarkOn(tester, barBeside(tester, '65% left'));

          await restOn(tester, mark);

          expect(
            tipSays(
              mark,
              'At this pace it lasts past its reset, with room for 1.4× this pace',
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
    "Given Second read 6 h ago, at 08:31, and Ruddr's look at it under way since 14:30,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(const Duration(hours: 6)),
              lookingSince: SubscriptionsDrawn.now.subtract(
                const Duration(minutes: 1),
              ),
            ),
          ),
        );
      });

      testWidgets('when you click Claude and then its head, '
          'then Second says reading… in place of when it was read (S663).', (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(
          providersWords(tester).where((words) => words.startsWith('read')),
          ['reading…'],
        );
      });
    },
  );

  group(
    "Given Second read 6 h ago, at 08:31, and Ruddr's last look at it, which brought no figures, ended at 14:29,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(const Duration(hours: 6)),
              lookedAt: SubscriptionsDrawn.now.subtract(
                const Duration(minutes: 2),
              ),
            ),
          ),
        );
      });

      testWidgets('when you click Claude and then its head, '
          'then Second still says it was read 6 h ago (S663).', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(
          providersWords(tester).where((words) => words.startsWith('read')),
          ['read 6 h ago'],
        );
      });

      testWidgets(
        'when you click Claude and its head, and rest the pointer on Second\'s "read 6 h ago", '
        'then its tip says Ruddr checked at 14:29 and Claude reported no usage (S663).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final read = inProvidersPanel(
            find.text('read 6 h ago', findRichText: true),
          );

          await restOn(tester, read);

          expect(
            tipSays(read, 'Checked at 14:29. Claude reported no usage.'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Ruddr's look at Second, which brought the figures it had, ended at 14:30:30, 30 seconds ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        final ended = SubscriptionsDrawn.now.subtract(
          const Duration(seconds: 30),
        );
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: ended,
              broughtAt: ended,
            ),
          ),
        );
      });

      testWidgets('when you click Claude and then its head, '
          'then Second says it was read just now (L660).', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(secondSays(tester), ['read just now']);
      });

      testWidgets(
        'when you click Claude and its head, and the look is a minute old, '
        'then Second says no more of when it was read (L660).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final before = secondSays(tester);

          await tester.pump(const Duration(seconds: 31));

          expect(
            (before.join(), secondSays(tester).join()),
            ('read just now', ''),
          );
        },
      );
    },
  );

  group(
    "Given Second read 2 minutes ago, and Ruddr's last look at it, which brought no figures, ended at 14:30:30, 30 seconds ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(
                const Duration(minutes: 2),
              ),
              lookedAt: SubscriptionsDrawn.now.subtract(
                const Duration(seconds: 30),
              ),
            ),
          ),
        );
      });

      testWidgets('when you click Claude and then its head, '
          'then Second says the look brought nothing new (L660).', (
        tester,
      ) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(tester, claudeHead);

        expect(secondSays(tester), ['no new figures']);
      });

      testWidgets(
        'when you click Claude and its head, and rest the pointer on Second\'s "no new figures", '
        'then its tip says Ruddr checked at 14:30 and Claude reported no usage (L660).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final says = inProvidersPanel(
            find.text('no new figures', findRichText: true),
          );

          await restOn(tester, says);

          expect(
            tipSays(says, 'Checked at 14:30. Claude reported no usage.'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Claude and its head, and the look is a minute old, '
        'then Second says no more of the look (L660).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final before = secondSays(tester);

          await tester.pump(const Duration(seconds: 31));

          expect(
            (before.join(), secondSays(tester).join()),
            ('no new figures', ''),
          );
        },
      );
    },
  );

  group(
    "Given Second read 2 h ago, and Ruddr's last look at it, which brought no figures, ended at 14:30:30, 30 seconds ago,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(const Duration(hours: 2)),
              lookedAt: SubscriptionsDrawn.now.subtract(
                const Duration(seconds: 30),
              ),
            ),
          ),
        );
      });

      testWidgets(
        'when you click Claude and then its head, '
        'then Second says the look brought nothing new, and still that it was read 2 h ago (L660).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await tapInProviders(tester, claudeHead);

          expect(secondSays(tester), ['no new figures · read 2 h ago']);
        },
      );

      testWidgets(
        'when you click Claude and its head, and the look is a minute old, '
        'then Second says only that it was read 2 h ago (L660).',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          await tapInProviders(tester, claudeHead);
          final before = secondSays(tester);

          await tester.pump(const Duration(seconds: 31));

          expect(
            (before.join(), secondSays(tester).join()),
            ('no new figures · read 2 h ago', 'read 2 h ago'),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Second's figures come from its chat 30 seconds ago, with no look of Ruddr's, "
    'when you click Claude and then its head, '
    'then Second says nothing of when it was read (L660).',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: SubscriptionsDrawn.machineWith(
            second: SubscriptionsDrawn.secondWith(
              readAt: SubscriptionsDrawn.now.subtract(
                const Duration(seconds: 30),
              ),
            ),
          ),
        ),
      );
      await openProvidersPanel(tester, claudeMark);

      await tapInProviders(tester, claudeHead);

      expect(secondSays(tester), isEmpty);
    },
  );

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
        'Sign in with the other account in the browser it opens.',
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
          "Claude didn't accept the token: 401 OAuth access token is invalid",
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
          "Couldn't add it · Claude didn't accept the token: 401 OAuth access token is invalid",
        ],
      );
    });
  });
}
