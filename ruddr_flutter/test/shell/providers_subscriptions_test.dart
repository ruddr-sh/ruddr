import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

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

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads Second's 81% with 5d 23h and its name, then Fable's 64% after a dot.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 6), [
            '81%',
            '5d 23h',
            'Second',
            '·',
            '64%',
            'Fable',
          ]);
        },
      );

      testWidgets(
        'when Home opens on the phone, '
        "then its foot's Claude reads Second's 81% and its name, then Codex's 68%.",
        (tester) async {
          await showPhone(tester, backend);

          expect(footWords(tester).sublist(0, 3), ['81%', 'Second', '68%']);
        },
      );

      testWidgets(
        "when you rest the pointer on the status bar's Claude, "
        "then its tip says Claude, on Second, has 81% of the week left, and Fable's own limit 64%.",
        (tester) async {
          await showDesktop(tester, backend);

          await restOn(tester, barFigure(Glyphs.claude));

          expect(
            tipSays(
              barFigure(Glyphs.claude),
              "Claude, on Second: 81% of the week left, resets in 5 days 23 hours; Fable's own limit has 64% left",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Claude, '
        "then Claude's one row reads 2 subscriptions, its week 40% left with Main back Mon 09:00, Fable's 32% left in all, and Second with 8 chats, Main with none until Mon 09:00.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, Glyphs.claude);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Week',
            '40% left',
            'Main back Mon 09:00',
            'Fable',
            '32% left',
            'in all',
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

          await openProvidersPanel(tester, Glyphs.claude);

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

          await openProvidersPanel(tester, Glyphs.claude);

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
        'then it opens per subscription: Main, your login, with no chat until Mon 09:00, its week 0% left and Fable 72%; Second, a token until Nov 2027 read from its chats 3 min ago, with 8 chats on it, its week 81% left and Fable 64%; then Add a subscription.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, Glyphs.claude);

          await tapInProviders(tester, claudeHead);

          expect(wordsOfVendor(tester, 'Claude'), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            'Main',
            'your login',
            'no chat until Mon 09:00',
            'Week',
            '0% left',
            'resets in 2d 18h',
            'Fable',
            '72% left',
            'resets in 2d 18h',
            'Second',
            'a token · until Nov 2027 · from its chats, 3 min ago',
            '8 chats on it',
            'Week',
            '81% left',
            'resets in 5d 23h',
            'Fable',
            '64% left',
            'resets in 5d 23h',
            'Add a subscription',
          ]);
        },
      );

      testWidgets('when you click Claude, then its head, and its head again, '
          'then Claude reads combined again.', (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, Glyphs.claude);
        await tapInProviders(tester, claudeHead);

        await tapInProviders(tester, claudeHead);

        expect(wordsOfVendor(tester, 'Claude').sublist(2, 5), [
          'Week',
          '40% left',
          'Main back Mon 09:00',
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

          await openProvidersPanel(tester, Glyphs.claude);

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
          await openProvidersPanel(tester, Glyphs.claude);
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

        await openProvidersPanel(tester, Glyphs.claude);

        expect(paceMarkOn(tester, barBeside(tester, '64% left')), findsNothing);
      });

      testWidgets(
        "when you tap the vendors' half of Home's foot, "
        "then the sheet's week says under its bar, in all, when Main runs out at this pace (L225).",
        (tester) async {
          await showPhone(tester, backend);

          await openProvidersSheet(tester);

          expect(
            providersWords(tester),
            contains('in all · at this pace, Main out Sat 19:21'),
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
      await openProvidersPanel(tester, Glyphs.claude);

      await tapInProviders(tester, claudeHead);

      expect(
        providersWords(tester),
        contains('a token · ends Thu 14:31 · from its chats, 3 min ago'),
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
      'then Second says its token lasts until Nov 2026, with no end said yet.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, Glyphs.claude);

        await tapInProviders(tester, claudeHead);

        expect(
          providersWords(tester),
          contains('a token · until Nov 2026 · from its chats, 3 min ago'),
        );
      },
    );

    testWidgets('when you click Claude, then its head, and a day passes, '
        'then Second says its token ends Nov 14 14:31, within the week.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, Glyphs.claude);
      await tapInProviders(tester, claudeHead);

      await tester.pump(const Duration(days: 1, minutes: 1));

      expect(
        providersWords(tester),
        contains('a token · ends Nov 14 14:31 · from its chats, 1 d ago'),
      );
    });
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

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads as with no subscription, 53% with 2d 20h and Fable's 100% after a dot, with no name.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 6), [
            '53%',
            '2d 20h',
            '·',
            '100%',
            'Fable',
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

    testWidgets(
      'when you click Claude and then Add a subscription, '
      'then Add a Claude subscription reads its three steps, its name and its token, then Cancel and Add.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, Glyphs.claude);

        await tapInProviders(tester, buttonSaying('Add a subscription'));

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
          'Cancel',
          'Add',
        ]);
      },
    );

    testWidgets('when you click Claude and then Add a subscription, '
        'then its Add stands on the ink with round ends, as Send.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, Glyphs.claude);

      await tapInProviders(tester, buttonSaying('Add a subscription'));

      final add = inAdding(buttonSaying('Add'));
      expect(faceOf(tester, add), inkFace(paletteOf(tester, add)));
    });

    testWidgets('when you add Second with its token, '
        'then the server is given Second and its token.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, Glyphs.claude);
      await tapInProviders(tester, buttonSaying('Add a subscription'));
      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-probe',
      );

      await tapInProviders(tester, inAdding(buttonSaying('Add')));

      expect(backend.addedSubscriptions, [
        (name: 'Second', token: 'sk-ant-oat01-probe'),
      ]);
    });

    testWidgets(
      'when you add Second with its token, '
      'then Providers comes back with Claude combined of its 2 subscriptions.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, Glyphs.claude);
        await tapInProviders(tester, buttonSaying('Add a subscription'));
        await typeSubscription(
          tester,
          name: 'Second',
          token: 'sk-ant-oat01-probe',
        );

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

    testWidgets('when you add Second with its token, '
        "then Add a Claude subscription stays, saying under the token Couldn't add it and why.", (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, Glyphs.claude);
      await tapInProviders(tester, buttonSaying('Add a subscription'));
      await typeSubscription(
        tester,
        name: 'Second',
        token: 'sk-ant-oat01-wrong',
      );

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
