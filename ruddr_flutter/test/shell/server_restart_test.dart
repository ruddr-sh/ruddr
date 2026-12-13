import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart' show ProviderContainer;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart' show backendProvider;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/reach.dart' show Reach;
import 'package:ruddr_flutter/src/backend/server_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';

import '../support/app.dart' show deliver, pumpApp;
import '../support/fake_api.dart';
import '../support/focus.dart' show chatRowOf;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/wire_fixtures.dart' show retryFixRow;
import '../support/wsl.dart' show footSays;
import 'startup_test.dart' show loseServer, reachServer;

// A server restart the server says it makes is invisible unless it fails
// (S301, A212; startup.md, *A server restart is invisible unless it
// fails*): the window keeps everything it shows, its foot saying nothing,
// until the server is back, and the machine's figures a reading hasn't read
// yet keep the last ones; past 60 s away, the foot says it can't reach the
// server, as for a stop it wasn't told of.

void main() {
  group(
    "Given the window on the desktop, the page's machine read, its server and hc's core answering,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          machine: MachinePage.drawn.copyWith(coreAnswers: true),
        ),
      );

      testWidgets(
        "when the server says it's restarting, goes away, and comes back 10 s later, its first reading having none of Windows' figures or the vendors' yet, "
        "then the foot says nothing throughout, and the status bar keeps every figure it read.",
        (tester) async {
          await showDesktop(tester, backend);
          final read = barWords(tester).join(' ');

          backend.announceRestart();
          await loseServer(tester, backend);
          await tester.pump(const Duration(seconds: 10));
          final away = (
            foot: footSays(tester),
            words: barWords(tester).join(' '),
          );
          await reachServer(tester, backend);
          await tellMachine(tester, backend, const Machine(coreAnswers: true));

          expect(
            (away, (foot: footSays(tester), words: barWords(tester).join(' '))),
            ((foot: null, words: read), (foot: null, words: read)),
          );
        },
      );

      testWidgets(
        "when the server says it's restarting, goes away, comes back 10 s later, and reads the machine anew with its CPU at 30%, "
        "then the status bar reads CPU's 30%.",
        (tester) async {
          await showDesktop(tester, backend);

          backend.announceRestart();
          await loseServer(tester, backend);
          await tester.pump(const Duration(seconds: 10));
          await reachServer(tester, backend);
          await tellMachine(
            tester,
            backend,
            MachinePage.drawnWith(cpu: 30).copyWith(coreAnswers: true),
          );

          expect(barWords(tester), contains('30%'));
        },
      );

      testWidgets("when the server says it's restarting, and stays away 60 s, "
          "then the foot says it can't reach the server.", (tester) async {
        await showDesktop(tester, backend);

        backend.announceRestart();
        await loseServer(tester, backend);
        await tester.pump(Reach.restartWithin);
        await tester.pump();

        expect(footSays(tester), startsWith("Can't reach the server"));
      });
    },
  );

  group(
    "Given the window on its server, listing Retry fix, its line 'The push needs your OK, since it goes to a PR branch.',",
    () {
      const line = 'The push needs your OK, since it goes to a PR branch.';
      late FakeApi api;

      setUp(() => api = FakeApi());

      /// Starts the window on [api], which lists [rows].
      Future<void> showListing(
        WidgetTester tester,
        List<wire.ChatListRow> rows,
      ) async {
        await pumpApp(tester, backend: ServerBackend(api));
        api.lists.last.add(
          wire.ChatListEvent(kind: wire.ChatListEventKind.snapshot, rows: rows),
        );
        await deliver(tester);
      }

      /// The server says it's restarting, and its rows' stream drops.
      Future<void> restart(WidgetTester tester) async {
        api.machines.last.add(
          wire.MachineEvent(kind: wire.MachineEventKind.restarting),
        );
        unawaited(api.lists.last.close());
        await deliver(tester);
      }

      /// The server, back, lists [rows] again.
      Future<void> listAgain(
        WidgetTester tester,
        List<wire.ChatListRow> rows,
      ) async {
        api.lists.last.add(
          wire.ChatListEvent(kind: wire.ChatListEventKind.snapshot, rows: rows),
        );
        await deliver(tester);
      }

      /// How many times Retry fix's row reads [words].
      int rowReads(String words) => find
          .descendant(of: chatRowOf('Retry fix'), matching: find.text(words))
          .evaluate()
          .length;

      testWidgets(
        "when the server says it's restarting, its rows' stream drops, and it's back 10 s later with the same rows, "
        'then Retry fix\'s row reads its line while the server is away, and once it\'s back.',
        (tester) async {
          final rows = [retryFixRow().copyWith(latestMessage: line)];
          await showListing(tester, rows);

          await restart(tester);
          await tester.pump(const Duration(seconds: 10));
          final away = rowReads(line);
          await listAgain(tester, rows);

          expect((away: away, back: rowReads(line)), (away: 1, back: 1));
        },
      );

      testWidgets(
        "when the server says it's restarting, its rows' stream drops, and it's back 10 s later with Retry fix's line 'Pushed to the PR branch.', "
        "then Retry fix's row reads 'Pushed to the PR branch.'.",
        (tester) async {
          await showListing(tester, [
            retryFixRow().copyWith(latestMessage: line),
          ]);

          await restart(tester);
          await tester.pump(const Duration(seconds: 10));
          await listAgain(tester, [
            retryFixRow().copyWith(latestMessage: 'Pushed to the PR branch.'),
          ]);

          expect(rowReads('Pushed to the PR branch.'), 1);
        },
      );
    },
  );

  test(
    "Given Claude's reading at 09:00, its subscriptions Main and Backup each at 42% of their week then, "
    'when the server, back from a restart, reads the machine with both listed, none of their windows read yet, '
    "then each keeps its 42% and when it was read, and so does Claude's reading.",
    () async {
      final at = DateTime.utc(2026, 12, 2, 9);
      const week = UsageWindow(
        vendor: AgentKind.claude,
        kind: UsageWindowKind.week,
        usedPercent: 42,
      );
      final backend = FakeBackend(
        machine: Machine(
          coreAnswers: true,
          remaining: const [week],
          providers: [ProviderReading(vendor: AgentKind.claude, readAt: at)],
          subscriptions: [
            Subscription(
              vendor: AgentKind.claude,
              name: 'Main',
              login: true,
              windows: const [week],
              readAt: at,
            ),
            Subscription(
              vendor: AgentKind.claude,
              name: 'Backup',
              id: 7,
              windows: const [week],
              readAt: at,
            ),
          ],
        ),
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final machines = container.listen(machineProvider, (_, _) {});
      await pumpEventQueue();

      backend.machine = const Machine(
        coreAnswers: true,
        providers: [ProviderReading(vendor: AgentKind.claude)],
        subscriptions: [
          Subscription(vendor: AgentKind.claude, name: 'Main', login: true),
          Subscription(vendor: AgentKind.claude, name: 'Backup', id: 7),
        ],
      );
      await pumpEventQueue();

      final machine = machines.read().requireValue;
      expect(
        [
          'Claude read at ${providerOf(machine, AgentKind.claude)?.readAt}',
          for (final row in machine.subscriptions)
            '${row.name} at ${row.windows.firstOrNull?.usedPercent.round()}%, read at ${row.readAt}',
        ],
        [
          'Claude read at $at',
          'Main at 42%, read at $at',
          'Backup at 42%, read at $at',
        ],
      );
    },
  );

  test(
    "Given Claude's Main at 42% of its week and Grok's Main at 70% of its month, each read at 09:00, "
    'when the server, back from a restart, reads the machine with both listed, none of their windows read yet, '
    "then each Main keeps its own reading: Claude's its week's 42%, Grok's its month's 70% (S383).",
    () async {
      final at = DateTime.utc(2026, 12, 8, 9);
      const grok = AgentKind('grok');
      const week = UsageWindow(
        vendor: AgentKind.claude,
        kind: UsageWindowKind.week,
        usedPercent: 42,
      );
      const month = UsageWindow(
        vendor: grok,
        kind: UsageWindowKind.other,
        usedPercent: 70,
        minutes: 30 * 24 * 60,
      );
      final backend = FakeBackend(
        machine: Machine(
          coreAnswers: true,
          remaining: const [week, month],
          providers: [
            ProviderReading(vendor: AgentKind.claude, readAt: at),
            ProviderReading(vendor: grok, readAt: at),
          ],
          subscriptions: [
            Subscription(
              vendor: AgentKind.claude,
              name: 'Main',
              login: true,
              windows: const [week],
              readAt: at,
            ),
            Subscription(
              vendor: grok,
              name: 'Main',
              login: true,
              windows: const [month],
              readAt: at,
            ),
          ],
        ),
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final machines = container.listen(machineProvider, (_, _) {});
      await pumpEventQueue();

      backend.machine = const Machine(
        coreAnswers: true,
        providers: [
          ProviderReading(vendor: AgentKind.claude),
          ProviderReading(vendor: grok),
        ],
        subscriptions: [
          Subscription(vendor: AgentKind.claude, name: 'Main', login: true),
          Subscription(vendor: grok, name: 'Main', login: true),
        ],
      );
      await pumpEventQueue();

      final machine = machines.read().requireValue;
      expect(
        [
          for (final row in machine.subscriptions)
            '${row.vendor.name}\'s ${row.name} at ${row.windows.firstOrNull?.usedPercent.round()}%, read at ${row.readAt}',
        ],
        [
          "claude's Main at 42%, read at $at",
          "grok's Main at 70%, read at $at",
        ],
      );
    },
  );

  group(
    'Given Main on Ultra with 46% of its week left, and Second on Max out of its week until Sun 02:31 with no reading of it,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(
          machine: PlansDrawn.machineWith([
            PlansDrawn.mainWith(weekUsed: 54),
            PlansDrawn.secondReading(
              plan: SubscriptionPlan.max,
              back: PlansDrawn.secondResets,
              windows: const [],
            ),
          ]),
        );
      });

      testWidgets(
        "when Second's week comes back before its usage is read, the server's next reading holding no limit of it and none of its windows, "
        "then the status bar's Claude reads Main's 46% with Main's reset in 2d 22h.",
        (tester) async {
          await showDesktop(tester, backend);

          await tellMachine(
            tester,
            backend,
            PlansDrawn.machineWith([
              PlansDrawn.mainWith(weekUsed: 54),
              PlansDrawn.secondReading(
                plan: SubscriptionPlan.max,
                back: null,
                windows: const [],
              ),
            ]),
          );

          expect(barWords(tester).sublist(0, 2), ['46%', '2d 22h']);
        },
      );

      testWidgets(
        "when Second's week comes back before its usage is read, the server's next reading holding no limit of it and none of its windows, and you click Claude, "
        "then the week reads Main's 46% left in all, resetting in 2d 22h with Main's, Second standing out of it.",
        (tester) async {
          await showDesktop(tester, backend);

          await tellMachine(
            tester,
            backend,
            PlansDrawn.machineWith([
              PlansDrawn.mainWith(weekUsed: 54),
              PlansDrawn.secondReading(
                plan: SubscriptionPlan.max,
                back: null,
                windows: const [],
              ),
            ]),
          );
          await openProvidersPanel(tester, claudeMark);

          expect(
            wordsOfVendor(tester, 'Claude'),
            containsAllInOrder(['Week', '46% left', 'resets in 2d 22h']),
          );
        },
      );
    },
  );

  test(
    "Given Backup's week read at 42% at 09:00, with room, "
    "when the server, back from a restart, reads the machine with Backup's windows unread, but out until Friday 09:00 as its records keep, "
    'then Backup reads out until Friday 09:00, its week too, with its 42% kept.',
    () async {
      final at = DateTime.utc(2026, 12, 2, 9);
      final friday = DateTime.utc(2026, 12, 4, 9);
      const week = UsageWindow(
        vendor: AgentKind.claude,
        kind: UsageWindowKind.week,
        usedPercent: 42,
      );
      final backend = FakeBackend(
        machine: Machine(
          coreAnswers: true,
          subscriptions: [
            Subscription(
              vendor: AgentKind.claude,
              name: 'Backup',
              id: 7,
              windows: const [week],
              readAt: at,
            ),
          ],
        ),
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final machines = container.listen(machineProvider, (_, _) {});
      await pumpEventQueue();

      backend.machine = Machine(
        coreAnswers: true,
        subscriptions: [
          Subscription(
            vendor: AgentKind.claude,
            name: 'Backup',
            id: 7,
            outUntil: friday,
            weekOutUntil: friday,
          ),
        ],
      );
      await pumpEventQueue();

      final backup = machines.read().requireValue.subscriptions.single;
      expect(
        'out until ${backup.outUntil}, its week until ${backup.weekOutUntil}, '
            'at ${backup.windows.firstOrNull?.usedPercent.round()}%',
        'out until $friday, its week until $friday, at 42%',
      );
    },
  );

  test(
    "Given Codex's week read at 42% at 08:00, and its account's last read failed at 09:00, as it didn't answer, "
    "when the server, back from a restart, reads the machine with Codex listed, its usage not read yet, "
    "then Codex still reads failed since 09:00, as its account didn't answer, its 08:00 week out of the figures.",
    () async {
      final eight = DateTime.utc(2026, 12, 2, 8);
      final nine = DateTime.utc(2026, 12, 2, 9);
      final backend = FakeBackend(
        machine: Machine(
          coreAnswers: true,
          remaining: [
            UsageWindow(
              vendor: AgentKind.codex,
              kind: UsageWindowKind.week,
              usedPercent: 42,
              readAt: eight,
            ),
          ],
          providers: [
            ProviderReading(
              vendor: AgentKind.codex,
              readAt: eight,
              state: ProviderReadState.failed,
              failure: "Codex's account didn't answer",
              failedAt: nine,
            ),
          ],
        ),
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final machines = container.listen(machineProvider, (_, _) {});
      await pumpEventQueue();

      backend.machine = const Machine(
        coreAnswers: true,
        providers: [ProviderReading(vendor: AgentKind.codex)],
      );
      await pumpEventQueue();

      final machine = machines.read().requireValue;
      final codex = providerOf(machine, AgentKind.codex);
      expect(
        (
          state: codex?.state,
          failure: codex?.failure,
          failedAt: codex?.failedAt,
          weeks: machine.remaining.length,
        ),
        (
          state: ProviderReadState.failed,
          failure: "Codex's account didn't answer",
          failedAt: nine,
          weeks: 0,
        ),
      );
    },
  );

  test(
    "Given Codex's account read with 2 resets, the first expiring Thu 18:00, "
    'when the server, back from a restart, reads the machine with Codex listed, its account not read yet, '
    'then Codex keeps its 2 resets, the first expiring Thu 18:00.',
    () async {
      final thursday = DateTime(2026, 11, 12, 18);
      final backend = FakeBackend(
        machine: Machine(
          coreAnswers: true,
          providers: [
            ProviderReading(
              vendor: AgentKind.codex,
              resetsLeft: 2,
              firstResetExpires: thursday,
            ),
          ],
        ),
      );
      final container = ProviderContainer.test(
        overrides: [backendProvider.overrideWithValue(backend)],
      );
      final machines = container.listen(machineProvider, (_, _) {});
      await pumpEventQueue();

      backend.machine = const Machine(
        coreAnswers: true,
        providers: [ProviderReading(vendor: AgentKind.codex)],
      );
      await pumpEventQueue();

      final codex = providerOf(machines.read().requireValue, AgentKind.codex);
      expect(
        (left: codex?.resetsLeft, firstExpires: codex?.firstResetExpires),
        (left: 2, firstExpires: thursday),
      );
    },
  );
}
