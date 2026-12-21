import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/keys.dart' show tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/threads.dart' show restOn;

// A model's own week shows the room its chats can start in (A378;
// subscriptions.md, *A model's own week counts for that model's chats*):
// a subscription none of whose readings reports that model's own week, as
// a token's, whose chats' status lines carry none, takes its part of that
// model's bar from its own week's room, as a new chat of that model starts
// on it, and none once a limit on that model holds it out, as the server's
// room reads it, until that limit's reset. One that reports it takes its
// part as it did.

/// The words of the row named [name] in Providers, from its name to when
/// it resets.
List<String> rowWords(WidgetTester tester, String name) {
  final words = wordsOfVendor(tester, 'Claude');
  final at = words.indexOf(name);
  return words.sublist(at, at + 3);
}

/// The figure the status bar shows before the window named [name].
String barFigureOf(WidgetTester tester, String name) {
  final words = barWords(tester);
  return words[words.indexOf(name) - 1];
}

void main() {
  /// When Main's Opus week resets: Tue 12:31, a day after its week.
  final opusResets = PlansDrawn.mainResets.add(const Duration(days: 1));

  /// When the Fable chat's limit on Second named its Fable week back: Sat
  /// 18:31, in 1d 4h.
  final fableBack = PlansDrawn.now.add(const Duration(days: 1, hours: 4));

  group(
    "Given Main on Ultra, out of its week until Mon 12:31, its Fable week read 1% used until then and its Opus week 60% used until Tue 12:31, "
    'and Second on Max, its five hours 19% used and its week 26% used until Sun 02:31, with no Fable week nor Opus week of its own, new chats starting on it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            Subscription(
              vendor: AgentKind.claude,
              name: 'Main',
              login: true,
              plan: SubscriptionPlan.ultra,
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  100,
                  PlansDrawn.mainResets,
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  1,
                  PlansDrawn.mainResets,
                  name: 'Fable',
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  60,
                  opusResets,
                  name: 'Opus',
                ),
              ],
              readAt: PlansDrawn.readAt,
              outUntil: PlansDrawn.mainResets,
              weekOutUntil: PlansDrawn.mainResets,
            ),
            Subscription(
              vendor: AgentKind.claude,
              name: 'Second',
              id: 1,
              plan: SubscriptionPlan.max,
              windows: [
                PlansDrawn.fiveHours(19),
                PlansDrawn.window(
                  UsageWindowKind.week,
                  26,
                  PlansDrawn.secondResets,
                ),
              ],
              readAt: PlansDrawn.readAt,
              chats: 1,
              startsNew: true,
            ),
          ]),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Fable's row reads 24% left, Second's week's 74% as Max's part beside Main's none as Ultra, resetting in 2d 22h, with Main's Fable week.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(rowWords(tester, 'Fable · week'), [
            'Fable · week',
            '24% left',
            'resets in 2d 22h',
          ]);
        },
      );

      testWidgets(
        'when you click Claude, '
        "then Fable's bar fills Second's part, its week's 74% of Max's 5 weeks of the 15 both plans hold.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          final (:fill, :track) = fillOf(
            tester,
            barBeside(tester, 'Fable · week'),
          );
          expect(
            fill.width / track.width,
            moreOrLessEquals(.74 * 5 / 15, epsilon: .005),
          );
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on Fable's words, "
        "then their tip names Main's Fable week resetting Mon 12:31, then Second as not reported, its week's room.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final words = inProvidersPanel(find.text('resets in 2d 22h'));

          await restOn(tester, words);

          expect(
            tipSays(
              words,
              "Main's Fable week resets Mon 12:31 · Second: not reported, its week's room",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads Fable's 24%, as Providers' Fable row does.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barFigureOf(tester, 'Fable · week'), '24%');
        },
      );
    },
  );

  group(
    "Given Main on Ultra, out of its week until Mon 12:31, its Fable week read 1% used until then and its Opus week 60% used until Tue 12:31, "
    'and Second on Max, its five hours 19% used and its week 26% used until Sun 02:31, with no Fable week nor Opus week of its own, new chats starting on it, '
    'and a Fable chat\'s limit on Second holding its Fable week out until Sat 18:31,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            Subscription(
              vendor: AgentKind.claude,
              name: 'Main',
              login: true,
              plan: SubscriptionPlan.ultra,
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  100,
                  PlansDrawn.mainResets,
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  1,
                  PlansDrawn.mainResets,
                  name: 'Fable',
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  60,
                  opusResets,
                  name: 'Opus',
                ),
              ],
              readAt: PlansDrawn.readAt,
              outUntil: PlansDrawn.mainResets,
              weekOutUntil: PlansDrawn.mainResets,
            ),
            Subscription(
              vendor: AgentKind.claude,
              name: 'Second',
              id: 1,
              plan: SubscriptionPlan.max,
              windows: [
                PlansDrawn.fiveHours(19),
                PlansDrawn.window(
                  UsageWindowKind.week,
                  26,
                  PlansDrawn.secondResets,
                ),
              ],
              readAt: PlansDrawn.readAt,
              chats: 1,
              modelsOutUntil: {'Fable': fableBack},
              startsNew: true,
            ),
          ]),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Fable's row reads 0% left, resetting in 1d 4h, as Second's Fable limit named.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(rowWords(tester, 'Fable · week'), [
            'Fable · week',
            '0% left',
            'resets in 1d 4h',
          ]);
        },
      );

      testWidgets(
        'when you click Claude, '
        "then Opus's row keeps Second's part, its week's 74% as Max's, 24% left, resetting in 3d 22h, with Main's Opus week.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(rowWords(tester, 'Opus · week'), [
            'Opus · week',
            '24% left',
            'resets in 3d 22h',
          ]);
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on Fable's words, "
        "then their tip names Second's Fable week back Sat 18:31, then Main's Mon 12:31, and no part as not reported.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final words = inProvidersPanel(find.text('resets in 1d 4h'));

          await restOn(tester, words);

          expect(
            tipSays(
              words,
              "Second's Fable week resets Sat 18:31 · Main's Mon 12:31",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads Fable's 0% and Opus's 24%, as Providers' rows do.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            (
              barFigureOf(tester, 'Fable · week'),
              barFigureOf(tester, 'Opus · week'),
            ),
            ('0%', '24%'),
          );
        },
      );
    },
  );

  group(
    "Given Main on Ultra, its week 40% used until Mon 12:31 and its Fable week 10% used until then, "
    'and Second on Max, its week 26% used and its Fable week 50% used, both until Sun 02:31, new chats starting on it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            Subscription(
              vendor: AgentKind.claude,
              name: 'Main',
              login: true,
              plan: SubscriptionPlan.ultra,
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  40,
                  PlansDrawn.mainResets,
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  10,
                  PlansDrawn.mainResets,
                  name: 'Fable',
                ),
              ],
              readAt: PlansDrawn.readAt,
            ),
            Subscription(
              vendor: AgentKind.claude,
              name: 'Second',
              id: 1,
              plan: SubscriptionPlan.max,
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  26,
                  PlansDrawn.secondResets,
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  50,
                  PlansDrawn.secondResets,
                  name: 'Fable',
                ),
              ],
              readAt: PlansDrawn.readAt,
              chats: 1,
              startsNew: true,
            ),
          ]),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Fable's row reads 76% left, each one's own Fable week weighed by its plan, Main's 90% as Ultra's and Second's 50% as Max's, resetting in 1d 12h, Second's.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(rowWords(tester, 'Fable · week'), [
            'Fable · week',
            '76% left',
            'resets in 1d 12h',
          ]);
        },
      );
    },
  );

  group(
    "Given Main on Ultra, out of its week until Mon 12:31, its Fable week read 1% used until then, "
    'and Second on Max, out of its week until Sun 02:31, its week all used, with no Fable week of its own,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            Subscription(
              vendor: AgentKind.claude,
              name: 'Main',
              login: true,
              plan: SubscriptionPlan.ultra,
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  100,
                  PlansDrawn.mainResets,
                ),
                PlansDrawn.window(
                  UsageWindowKind.model,
                  1,
                  PlansDrawn.mainResets,
                  name: 'Fable',
                ),
              ],
              readAt: PlansDrawn.readAt,
              outUntil: PlansDrawn.mainResets,
              weekOutUntil: PlansDrawn.mainResets,
              startsNew: true,
            ),
            Subscription(
              vendor: AgentKind.claude,
              name: 'Second',
              id: 1,
              plan: SubscriptionPlan.max,
              windows: [
                PlansDrawn.window(
                  UsageWindowKind.week,
                  100,
                  PlansDrawn.secondResets,
                ),
              ],
              readAt: PlansDrawn.readAt,
              outUntil: PlansDrawn.secondResets,
              weekOutUntil: PlansDrawn.secondResets,
            ),
          ]),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Fable's row reads 0% left, resetting in 1d 12h, as Second's week comes back with its part, before Main's Fable week resets.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(rowWords(tester, 'Fable · week'), [
            'Fable · week',
            '0% left',
            'resets in 1d 12h',
          ]);
        },
      );

      testWidgets(
        "when you click Claude and rest the pointer on Fable's words, "
        "then their tip names Second's return Sun 02:31, then Main's Mon 12:31, then Second as not reported, its week's room.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);
          final words = textOnRow(
            tester,
            windowName('Fable · week'),
            'resets in 1d 12h',
          );

          await restOn(tester, words);

          expect(
            tipSays(
              words,
              "Second's Fable week resets Sun 02:31 · Main's Mon 12:31 · Second: not reported, its week's room",
            ),
            findsOneWidget,
          );
        },
      );
    },
  );
}
