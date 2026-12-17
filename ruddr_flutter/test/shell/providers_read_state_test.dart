import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';

import '../support/keys.dart' show findTip, tipSays;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show motionLimit;
import '../support/templates.dart' show iconButtonSaying;
import '../support/threads.dart' show restOn;
import 'providers_any_agent_test.dart' show wordsFrom;

// How each agent's usage stands in Providers and on the status bar (S285,
// S286; other-agents.md, *Usage, read alike*; A198): read; its read failed,
// which hides nothing read since and says "not reported" when nothing was,
// why in its tip; or not on this machine, which shows nowhere.

/// Design page 28's machine ([UsageDrawn.machine]) with [agent]'s windows
/// [windows] in place of its own, and its reading [reading].
Machine agentAs(
  AgentKind agent,
  ProviderReading reading, {
  required List<UsageWindow> windows,
}) => UsageDrawn.machine.copyWith(
  remaining: [
    for (final window in UsageDrawn.machine.remaining)
      if (window.vendor != agent) window,
    ...windows,
  ],
  providers: [
    for (final each in UsageDrawn.machine.providers)
      each.vendor == agent ? reading : each,
  ],
);

/// Design page 28's machine with Antigravity's last read failed at [at], [why]
/// in its reader's words, and its [pools] as last read, each at its own
/// time, the reading's the newest of theirs, as the server gives it.
Machine antigravityFailed({
  required String why,
  required DateTime at,
  required List<UsageWindow> pools,
}) => agentAs(
  UsageDrawn.antigravity,
  ProviderReading(
    vendor: UsageDrawn.antigravity,
    readAt: [
      for (final pool in pools) ?pool.readAt,
    ].reduce((a, b) => a.isAfter(b) ? a : b),
    state: ProviderReadState.failed,
    failure: why,
    failedAt: at,
  ),
  windows: pools,
);

/// Design page 24's Claude and Codex ([ProvidersDrawn.machine]) with
/// Claude's subscriptions [subscriptions], its [windows] those of Main,
/// and its reading [reading].
Machine claudeAs(
  ProviderReading reading, {
  required List<Subscription> subscriptions,
  required List<UsageWindow> windows,
}) => ProvidersDrawn.machine.copyWith(
  remaining: [
    ...windows,
    for (final window in ProvidersDrawn.machine.remaining)
      if (window.vendor != AgentKind.claude) window,
  ],
  providers: [
    for (final each in ProvidersDrawn.machine.providers)
      each.vendor == AgentKind.claude ? reading : each,
  ],
  subscriptions: subscriptions,
);

/// [window] as read at [at].
UsageWindow readAt(UsageWindow window, DateTime at) => UsageWindow(
  vendor: window.vendor,
  kind: window.kind,
  usedPercent: window.usedPercent,
  name: window.name,
  resetsAt: window.resetsAt,
  minutes: window.minutes,
  readAt: at,
);

/// One of Claude's windows of [kind], with its own [name] for a model's,
/// [used] percent used, read at [readAt]: a week's or five hours' length,
/// by its kind, with no reset said.
UsageWindow claudeWindow(
  UsageWindowKind kind, {
  String? name,
  required double used,
  required DateTime readAt,
}) => UsageWindow(
  vendor: AgentKind.claude,
  kind: kind,
  name: name,
  usedPercent: used,
  minutes: kind == UsageWindowKind.fiveHours
      ? WindowLength.fiveHours
      : WindowLength.week,
  readAt: readAt,
);

/// Providers' words from Claude's name to Codex's, where Providers shows
/// Codex after it, or to its end: Claude's alone.
List<String> claudesWords(WidgetTester tester) {
  final words = wordsFrom(tester, 'Claude');
  final codex = words.indexOf('Codex');
  return codex < 0 ? words : words.sublist(0, codex);
}

void main() {
  group(
    "Given Antigravity's last read failed 2 minutes before, its endpoint answering in a form Ruddr doesn't read, its Auto and API pools read 4 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        final poolsReadAt = UsageDrawn.now.subtract(const Duration(minutes: 4));
        backend = FakeBackend(
          machine: antigravityFailed(
            why: "Antigravity's usage answered in a form Ruddr doesn't read",
            at: UsageDrawn.now.subtract(const Duration(minutes: 2)),
            pools: [
              readAt(UsageDrawn.antigravityAuto, poolsReadAt),
              readAt(UsageDrawn.antigravityApi, poolsReadAt),
            ],
          ),
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets('when you Shift+click Claude, '
          'then Providers reads Antigravity last, not reported, with no row.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        expect(wordsFrom(tester, 'Antigravity'), [
          'Antigravity',
          'not reported',
        ]);
      });

      testWidgets(
        'when you click Antigravity and rest on Antigravity\'s "not reported", '
        "then its tip says why: Antigravity's usage answered in a form Ruddr doesn't read.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, antigravityMark);

          await restOn(tester, inProvidersPanel(find.text('not reported')));

          expect(
            tipSays(
              inProvidersPanel(find.text('not reported')),
              "Antigravity's usage answered in a form Ruddr doesn't read",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets('when the window opens, '
          "then the status bar's Antigravity reads – after Codex's figures.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        expect(barWords(tester).sublist(8, 14), [
          '68%',
          '6d 7h',
          '·',
          '64%',
          '5 h',
          '–',
        ]);
      });

      testWidgets(
        'when the window opens, '
        "then the status bar's Antigravity has the tip \"Antigravity: not reported · Antigravity's usage answered in a form Ruddr doesn't read · Shift+click: all providers\".",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            onBar(
              findTip(
                "Antigravity: not reported · Antigravity's usage answered in a form Ruddr doesn't read · Shift+click: all providers",
              ),
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when you click Antigravity and Antigravity\'s next read works, its pools read again a minute before, '
        'then Providers reads Antigravity read 1 min ago, with its Auto · month and API · month.',
        (tester) async {
          final again = UsageDrawn.now.subtract(const Duration(minutes: 1));
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, antigravityMark);

          await tellMachine(
            tester,
            backend,
            agentAs(
              UsageDrawn.antigravity,
              ProviderReading(
                vendor: UsageDrawn.antigravity,
                readAt: again,
                state: ProviderReadState.read,
              ),
              windows: [
                readAt(UsageDrawn.antigravityAuto, again),
                readAt(UsageDrawn.antigravityApi, again),
              ],
            ),
          );
          await tester.pump(motionLimit);

          expect(wordsFrom(tester, 'Antigravity'), [
            'Antigravity',
            'read 1 min ago',
            'Auto · month',
            '38% left',
            'resets Dec 1',
            'API · month',
            '90% left',
            'resets Dec 1',
          ]);
        },
      );
    },
  );

  group(
    "Given Antigravity with design page 28's Auto and API pools, read 4 minutes before,",
    () {
      final poolsReadAt = UsageDrawn.now.subtract(const Duration(minutes: 4));
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: agentAs(
            UsageDrawn.antigravity,
            ProviderReading(
              vendor: UsageDrawn.antigravity,
              readAt: poolsReadAt,
              state: ProviderReadState.read,
            ),
            windows: [
              readAt(UsageDrawn.antigravityAuto, poolsReadAt),
              readAt(UsageDrawn.antigravityApi, poolsReadAt),
            ],
          ),
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        "when you click Antigravity and Antigravity's next read fails a minute before, its pools and their time as they were, "
        'then Providers reads Antigravity not reported, with no row.',
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, antigravityMark);

          await tellMachine(
            tester,
            backend,
            antigravityFailed(
              why: "Antigravity's usage answered in a form Ruddr doesn't read",
              at: UsageDrawn.now.subtract(const Duration(minutes: 1)),
              pools: [
                readAt(UsageDrawn.antigravityAuto, poolsReadAt),
                readAt(UsageDrawn.antigravityApi, poolsReadAt),
              ],
            ),
          );
          await tester.pump(motionLimit);

          expect(wordsFrom(tester, 'Antigravity'), [
            'Antigravity',
            'not reported',
          ]);
        },
      );

      testWidgets(
        "when Antigravity's next read fails a minute before, its pools and their time as they were, "
        "then the status bar's Antigravity reads – after Codex's figures.",
        (tester) async {
          await showDesktop(tester, backend);

          await tellMachine(
            tester,
            backend,
            antigravityFailed(
              why: "Antigravity's usage answered in a form Ruddr doesn't read",
              at: UsageDrawn.now.subtract(const Duration(minutes: 1)),
              pools: [
                readAt(UsageDrawn.antigravityAuto, poolsReadAt),
                readAt(UsageDrawn.antigravityApi, poolsReadAt),
              ],
            ),
          );
          await tester.pump(motionLimit);

          expect(barWords(tester).sublist(8, 14), [
            '68%',
            '6d 7h',
            '·',
            '64%',
            '5 h',
            '–',
          ]);
        },
      );
    },
  );

  group(
    "Given Claude's account read failed 3 minutes before, not answering within 30 s, its 5 h and week read since from a status line 2 minutes before, and Fable's week read before it, 5 minutes before,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: agentAs(
            AgentKind.claude,
            ProviderReading(
              vendor: AgentKind.claude,
              readAt: ProvidersDrawn.claudeReadAt,
              state: ProviderReadState.failed,
              failure: "Claude's usage didn't answer within 30 s",
              failedAt: UsageDrawn.now.subtract(const Duration(minutes: 3)),
            ),
            windows: [
              ProvidersDrawn.claudeFiveHours,
              ProvidersDrawn.claudeWeek,
              readAt(
                ProvidersDrawn.fable,
                UsageDrawn.now.subtract(const Duration(minutes: 5)),
              ),
            ],
          ),
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        'when you click Claude, '
        'then Providers reads Claude read 2 min ago, with its 5 h and its Week, and no Fable · week.',
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(claudesWords(tester), [
            'Claude',
            'read 2 min ago',
            '5 h',
            '82% left',
            'resets in 3h 12m',
            'Week',
            '53% left',
            'resets in 2d 20h',
          ]);
        },
      );

      testWidgets(
        'when you click Claude and rest on Claude\'s "read 2 min ago", '
        "then its tip says why: Claude's usage didn't answer within 30 s.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, claudeMark);

          await restOn(tester, inProvidersPanel(find.text('read 2 min ago')));

          expect(
            tipSays(
              inProvidersPanel(find.text('read 2 min ago')),
              "Claude's usage didn't answer within 30 s",
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads its week, then its 5 h, with no Fable · week.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 6), [
            '53%',
            '2d 20h',
            '·',
            '82%',
            '5 h',
            '68%',
          ]);
        },
      );
    },
  );

  group(
    "Given Codex's last read failed 30 seconds before, its 5 h and week read a minute before, its account holding 2 resets as read then,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: agentAs(
            AgentKind.codex,
            ProviderReading(
              vendor: AgentKind.codex,
              readAt: ProvidersDrawn.codexReadAt,
              resetsLeft: 2,
              state: ProviderReadState.failed,
              failure: "Codex's account didn't answer",
              failedAt: UsageDrawn.now.subtract(const Duration(seconds: 30)),
            ),
            windows: [UsageDrawn.codexFiveHours, ProvidersDrawn.codexWeek],
          ),
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets(
        'when you Shift+click Claude, '
        'then Providers reads Codex not reported, with no row and no resets.',
        (tester) async {
          await showDesktop(tester, backend);

          await shiftClickProviders(tester, claudeMark);

          expect(wordsFrom(tester, 'Codex').sublist(0, 3), [
            'Codex',
            'not reported',
            'Antigravity',
          ]);
        },
      );
    },
  );

  group(
    "Given Claude's Main and Second, its account read failed 30 seconds before, after Main's week and Fable's were read a minute before, and Second not read yet,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = PlansDrawn.mainWith(weekUsed: 60);
        backend = FakeBackend(
          machine: claudeAs(
            ProviderReading(
              vendor: AgentKind.claude,
              readAt: PlansDrawn.readAt,
              state: ProviderReadState.failed,
              failure: "Main's usage didn't answer within 30 s",
              failedAt: PlansDrawn.now.subtract(const Duration(seconds: 30)),
            ),
            subscriptions: [
              main,
              const Subscription(
                vendor: AgentKind.claude,
                name: 'Second',
                id: 1,
              ),
            ],
            windows: main.windows,
          ),
        );
      });

      testWidgets('when you click Claude, '
          'then Providers reads Claude not reported, with no row.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, claudeMark);

        expect(claudesWords(tester), [
          'Claude',
          '2 subscriptions · not reported',
          'Main · 8 chats',
          'Second · no chats',
        ]);
      });

      testWidgets('when you click Claude and open it per subscription, '
          "then Main's block reads none of its windows.", (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tapInProviders(
          tester,
          inProvidersPanel(iconButtonSaying('Each subscription')),
        );

        expect(claudesWords(tester), [
          'Claude',
          '2 subscriptions · not reported',
          'Main',
          'Ultra',
          '8 chats',
          'Second',
          'No plan yet',
          'no chats',
        ]);
      });

      testWidgets('when the window opens, '
          "then the status bar's Claude reads – before Codex's figures.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        expect(barWords(tester).sublist(0, 2), ['–', '68%']);
      });

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude has the tip \"Claude: not reported · Main's usage didn't answer within 30 s · Shift+click: all providers\".",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            onBar(
              findTip(
                "Claude: not reported · Main's usage didn't answer within 30 s · Shift+click: all providers",
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Claude's Main and Second, its account read failed 30 seconds before, after Main's week and Fable's were read a minute before, and Second out of its week until Sun 02:31 with no reading of it,",
    () {
      late FakeBackend backend;

      setUp(() {
        final main = PlansDrawn.mainWith(weekUsed: 54);
        backend = FakeBackend(
          machine: claudeAs(
            ProviderReading(
              vendor: AgentKind.claude,
              readAt: PlansDrawn.readAt,
              state: ProviderReadState.failed,
              failure: "Main's usage didn't answer within 30 s",
              failedAt: PlansDrawn.now.subtract(const Duration(seconds: 30)),
            ),
            subscriptions: [
              main,
              PlansDrawn.secondReading(
                plan: SubscriptionPlan.max,
                windows: const [],
                back: PlansDrawn.secondResets,
              ),
            ],
            windows: main.windows,
          ),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Providers reads Claude not reported, with no row, Second's week among them.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(claudesWords(tester), [
            'Claude',
            '2 subscriptions · not reported',
            'Main · 8 chats',
            'Second · none until Sun 02:31',
          ]);
        },
      );

      testWidgets('when the window opens, '
          "then the status bar's Claude reads – before Codex's figures.", (
        tester,
      ) async {
        await showDesktop(tester, backend);

        expect(barWords(tester).sublist(0, 2), ['–', '68%']);
      });

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude has the tip \"Claude: not reported · Main's usage didn't answer within 30 s · Shift+click: all providers\".",
        (tester) async {
          await showDesktop(tester, backend);

          expect(
            onBar(
              findTip(
                "Claude: not reported · Main's usage didn't answer within 30 s · Shift+click: all providers",
              ),
            ),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Claude's Main and Second, each with its 5 h and week and room, Main's and its Fable's read 17 minutes before, its account read failed 8 minutes before, and Second's read since, 2 minutes before, with 77% of its 5 h left and 81% of its week,",
    () {
      late FakeBackend backend;

      setUp(() {
        final now = ProvidersDrawn.now;
        final mainAt = now.subtract(const Duration(minutes: 17));
        final secondAt = now.subtract(const Duration(minutes: 2));
        final mainWindows = [
          claudeWindow(UsageWindowKind.fiveHours, used: 24, readAt: mainAt),
          claudeWindow(UsageWindowKind.week, used: 60, readAt: mainAt),
          claudeWindow(
            UsageWindowKind.model,
            name: 'Fable',
            used: 0,
            readAt: mainAt,
          ),
        ];
        backend = FakeBackend(
          machine: claudeAs(
            // Main takes new chats, so Claude's reading is Main's.
            ProviderReading(
              vendor: AgentKind.claude,
              readAt: mainAt,
              state: ProviderReadState.failed,
              failure: "Main's usage didn't answer within 30 s",
              failedAt: now.subtract(const Duration(minutes: 8)),
            ),
            subscriptions: [
              Subscription(
                vendor: AgentKind.claude,
                name: 'Main',
                login: true,
                readAt: mainAt,
                windows: mainWindows,
                chats: 8,
                startsNew: true,
              ),
              Subscription(
                vendor: AgentKind.claude,
                name: 'Second',
                id: 1,
                readAt: secondAt,
                windows: [
                  claudeWindow(
                    UsageWindowKind.fiveHours,
                    used: 23,
                    readAt: secondAt,
                  ),
                  claudeWindow(
                    UsageWindowKind.week,
                    used: 19,
                    readAt: secondAt,
                  ),
                ],
              ),
            ],
            windows: mainWindows,
          ),
        );
      });

      testWidgets(
        'when you click Claude, '
        "then Providers reads Claude read 2 min ago, with its combined 5 h at 77% and Week at 81% in all, Second's alone, no reset said as none was read, and no Fable · week.",
        (tester) async {
          await showDesktop(tester, backend);

          await openProvidersPanel(tester, claudeMark);

          expect(claudesWords(tester), [
            'Claude',
            '2 subscriptions · read 2 min ago',
            '5 h',
            '77% left',
            'Week',
            '81% left',
            'Main · 8 chats',
            'Second · no chats',
          ]);
        },
      );

      testWidgets(
        'when the window opens, '
        "then the status bar's Claude reads its week's 81%, then its 5 h's 77%.",
        (tester) async {
          await showDesktop(tester, backend);

          expect(barWords(tester).sublist(0, 5), [
            '81%',
            '·',
            '77%',
            '5 h',
            '68%',
          ]);
        },
      );
    },
  );

  group(
    "Given Claude's account read failed a minute before, after its windows were read 2 minutes before, on the phone,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: claudeAs(
            ProviderReading(
              vendor: AgentKind.claude,
              readAt: ProvidersDrawn.claudeReadAt,
              state: ProviderReadState.failed,
              failure: "Claude's usage didn't answer within 30 s",
              failedAt: ProvidersDrawn.now.subtract(const Duration(minutes: 1)),
            ),
            subscriptions: const [],
            windows: [
              ProvidersDrawn.claudeFiveHours,
              ProvidersDrawn.claudeWeek,
              ProvidersDrawn.fable,
            ],
          ),
        );
      });

      testWidgets(
        "when you open Providers from Home's foot and long-press Claude's \"not reported\", "
        "then its why shows: Claude's usage didn't answer within 30 s.",
        (tester) async {
          await showPhone(tester, backend);
          await openProvidersSheet(tester);

          await tester.longPress(inProvidersPanel(find.text('not reported')));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(
            find.text("Claude's usage didn't answer within 30 s"),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    "Given Antigravity not on this machine, beside design page 28's Claude and Codex,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: agentAs(
            UsageDrawn.antigravity,
            const ProviderReading(
              vendor: UsageDrawn.antigravity,
              state: ProviderReadState.notHere,
            ),
            windows: const [],
          ),
          described: FakeAgents.withAntigravity,
        );
      });

      testWidgets('when you Shift+click Claude, '
          'then Providers reads Claude and Codex, with no Antigravity.', (
        tester,
      ) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        expect(
          [
            for (final word in providersWords(tester))
              if (const {'Claude', 'Codex', 'Antigravity'}.contains(word)) word,
          ],
          ['Claude', 'Codex'],
        );
      });

      testWidgets('when the window opens, '
          "then the status bar has no Antigravity's mark.", (tester) async {
        await showDesktop(tester, backend);

        expect(barFigure(antigravityMark), findsNothing);
      });
    },
  );
}
