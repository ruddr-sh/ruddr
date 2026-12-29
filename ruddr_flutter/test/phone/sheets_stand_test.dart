import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../shell/limit_wait_test.dart' show at, heldBy, withChat;
import '../support/app.dart' show deliver;
import '../support/ask_once.dart';
import '../support/fixtures.dart' show ChatState, Projects;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/standing_sheets.dart';
import '../support/unreached_head.dart' show serverComesBack, serverGoes;
import 'pause_steps_test.dart' show pullOnPhone, tapPauseAll;
import 'providers_sheet_test.dart' show resetNow;
import 'state_today_test.dart' show pressBack;

// The phone's sheets as the PC goes out of reach (A570; loading.md, *Out of
// reach*, "Every view keeps what it shows"): each that Home's foot opened, and
// each question over it, stands until you close it, though the foot gives way
// to the words that say so. It keeps what it last showed and says since when,
// and what needs the PC says so when you press it.

/// How long the next try waits, long enough for none to come in a test.
const later = Duration(hours: 1);

/// The machine at 14:31, its CPU busier than as drawn.
final busier = MachineDrawn.pcWith(cpu: 93).copyWith(name: 'Studio-PC');

void main() {
  group("Given Studio-PC's Machine open from Home's foot at 14:31,", () {
    late FakeBackend backend;

    setUp(() {
      backend = pairedWithStudio(MachineDrawn.pc);
    });

    Future<void> open(WidgetTester tester) async {
      await showPhone(tester, backend);
      await openMachineSheet(tester);
    }

    testWidgets(
      'when Studio-PC goes out of reach, '
      'then the sheet stands where it stood with the figures it had, the foot under it saying so.',
      (tester) async {
        await open(tester);
        final stood = tester.getRect(machinePanel);
        final read = machineWordsFrom(tester, 'CPU');

        await serverGoes(tester, backend, after: later);

        expect(
          {
            'stands': tester.getRect(machinePanel),
            'figures': machineWordsFrom(tester, 'CPU'),
            'foot': footUnreached(),
          },
          {
            'stands': stood,
            // Every word but the one that says they're live.
            'figures': [
              for (final word in read)
                if (word != 'live') word,
            ],
            'foot': true,
          },
        );
      },
    );

    testWidgets(
      'when Studio-PC goes out of reach, '
      "then a line under its name says since when, and Unpair… hasn't moved.",
      (tester) async {
        await open(tester);
        final unpair = tester.getRect(inMachinePanel(find.text('Unpair…')));

        await serverGoes(tester, backend, after: later);

        final name = tester.getRect(
          inMachinePanel(find.textContaining('Studio-PC')),
        );
        final line = tester.getRect(inMachinePanel(find.byType(UnreachedLine)));
        expect(
          {
            'says': unreachedOn(tester, machinePanel),
            'under': line.top >= name.bottom - 1,
            'level': (line.left - name.left).abs() < 1,
            'unpair': tester.getRect(inMachinePanel(find.text('Unpair…'))),
          },
          {
            'says': "Can't reach your server · since 14:31",
            'under': true,
            'level': true,
            'unpair': unpair,
          },
        );
      },
    );

    testWidgets(
      'when Studio-PC goes out of reach, '
      'then the line under its name folds open, a part of its height at some frame.',
      (tester) async {
        await open(tester);

        backend.loseServer(after: later);
        await deliver(tester);
        final heights = await eachFrame(
          tester,
          motionLimit,
          () => tester.getSize(find.byType(SheetUnreached)).height,
        );

        expect(
          heights.any((height) => height > 0 && height < heights.last),
          isTrue,
        );
      },
    );

    testWidgets(
      'when Studio-PC goes out of reach, '
      'then live fades out over its figures, partly drawn at some frame, and is gone.',
      (tester) async {
        await open(tester);
        final before = opacityOf(tester, inMachinePanel(find.text('live')));

        backend.loseServer(after: later);
        await deliver(tester);
        final drawn = await eachFrame(
          tester,
          motionLimit,
          () => opacityOf(tester, inMachinePanel(find.text('live'))),
        );

        expect(
          (
            before: before,
            partly: drawn.any((opacity) => opacity > 0 && opacity < 1),
            after: drawn.last,
          ),
          (before: 1.0, partly: true, after: 0.0),
        );
      },
    );

    testWidgets('when Studio-PC goes out of reach and comes back, '
        'then live shows over its figures again.', (tester) async {
      await open(tester);

      await serverGoes(tester, backend, after: later);
      await serverComesBack(tester, backend);

      expect(opacityOf(tester, inMachinePanel(find.text('live'))), 1.0);
    });

    testWidgets('when Studio-PC is out of reach for a minute, '
        'then the sheet still stands, and says since when it went.', (
      tester,
    ) async {
      await open(tester);

      await serverGoes(tester, backend, after: later);
      await tester.pump(const Duration(minutes: 1));

      expect(
        unreachedOn(tester, machinePanel),
        "Can't reach your server · since 14:31",
      );
    });

    testWidgets(
      'when Studio-PC goes out of reach and comes back with its CPU at 93%, '
      'then the same sheet reads 93%, and says nothing of its reach.',
      (tester) async {
        await open(tester);
        final sheet = tester.element(machinePanel);

        await serverGoes(tester, backend, after: later);
        backend.machine = busier;
        await serverComesBack(tester, backend);

        expect(
          {
            'same': identical(tester.element(machinePanel), sheet),
            'cpu': machineWordsFrom(tester, 'CPU')[1],
            'says': unreachedOn(tester, machinePanel),
          },
          {'same': true, 'cpu': '93%', 'says': ''},
        );
      },
    );

    testWidgets(
      "when Studio-PC goes out of reach and you press Android's Back, "
      'then the sheet goes and leaves Home, its foot saying so.',
      (tester) async {
        await open(tester);
        await serverGoes(tester, backend, after: later);

        await pressBack(tester);

        expect(
          (
            sheet: machinePanel.evaluate().length,
            home: homeAlone(),
            foot: footUnreached(),
          ),
          (sheet: 0, home: true, foot: true),
        );
      },
    );

    testWidgets(
      'when Studio-PC goes out of reach and you tap the line that says so, '
      'then it is tried again at once.',
      (tester) async {
        await open(tester);
        await serverGoes(tester, backend, after: later);

        await tapInMachine(tester, find.byType(UnreachedLine));

        expect(backend.tryNows, 1);
      },
    );

    testWidgets(
      'when Studio-PC goes out of reach and Pause all is held, '
      "then the toast says Studio-PC can't be reached in front of the sheet, which stands, and nothing is asked of it.",
      (tester) async {
        await open(tester);
        await serverGoes(tester, backend, after: later);

        await pullHold(
          tester,
          inMachinePanel(holdButton('Hold to pause all')),
          kind: PointerDeviceKind.touch,
        );

        expect(
          {
            'says': toastWords(tester),
            'in front': toastInFront(),
            'sheet': machinePanel.evaluate().length,
            'asked': backend.pauseAlls,
          },
          {
            'says': ["Studio-PC can't be reached"],
            'in front': true,
            'sheet': 1,
            'asked': <bool>[],
          },
        );
      },
    );

    testWidgets(
      'when Studio-PC goes out of reach and the disk is measured now in Disk, '
      "then the toast says Studio-PC can't be reached, and nothing is asked of it.",
      (tester) async {
        await open(tester);
        await tapInMachine(tester, find.text('Disk'));
        await serverGoes(tester, backend, after: later);
        final asked = backend.diskMeasures;

        await tapInMachine(
          tester,
          find.byWidgetPredicate(
            (widget) =>
                widget is IconButtonGhost && widget.label == 'Measure now',
          ),
        );

        expect(
          {'says': toastWords(tester), 'asked': backend.diskMeasures - asked},
          {
            'says': ["Studio-PC can't be reached"],
            'asked': 0,
          },
        );
      },
    );
  });

  group(
    "Given Studio-PC's Providers open from Home's foot at 14:31, Codex's account holding 2 resets,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = pairedWithStudio(ProvidersDrawn.machine);
      });

      Future<void> open(WidgetTester tester) async {
        await showPhone(tester, backend);
        await openProvidersSheet(tester);
      }

      testWidgets(
        'when Studio-PC goes out of reach, '
        'then the sheet stands where it stood with the figures it had, and says since when.',
        (tester) async {
          await open(tester);
          final stood = tester.getRect(providersPanel);
          final codex = wordsOfVendor(tester, 'Codex');

          await serverGoes(tester, backend, after: later);

          expect(
            {
              'stands': tester.getRect(providersPanel),
              'codex': wordsOfVendor(tester, 'Codex'),
              'says': unreachedOn(tester, providersPanel),
              'foot': footUnreached(),
            },
            {
              'stands': stood,
              'codex': codex,
              'says': "Can't reach your server · since 14:31",
              'foot': true,
            },
          );
        },
      );

      testWidgets('when Studio-PC is out of reach for a minute, '
          'then the sheet still stands, and says since when it went.', (
        tester,
      ) async {
        await open(tester);

        await serverGoes(tester, backend, after: later);
        await tester.pump(const Duration(minutes: 1));

        expect(
          unreachedOn(tester, providersPanel),
          "Can't reach your server · since 14:31",
        );
      });

      testWidgets(
        "when Studio-PC goes out of reach and comes back with 1 reset left on Codex's account, "
        'then the same sheet says 1 is available, and nothing of its reach.',
        (tester) async {
          await open(tester);
          final sheet = tester.element(providersPanel);

          await serverGoes(tester, backend, after: later);
          backend.machine = ProvidersDrawn.machineWith(
            resets: 1,
          ).copyWith(name: 'Studio-PC');
          await serverComesBack(tester, backend);

          expect(
            {
              'same': identical(tester.element(providersPanel), sheet),
              'resets': inProvidersPanel(
                find.textContaining('1 available'),
              ).evaluate().length,
              'says': unreachedOn(tester, providersPanel),
            },
            {'same': true, 'resets': 1, 'says': ''},
          );
        },
      );

      testWidgets(
        "when Studio-PC goes out of reach and you press Android's Back, "
        'then the sheet goes and leaves Home, its foot saying so.',
        (tester) async {
          await open(tester);
          await serverGoes(tester, backend, after: later);

          await pressBack(tester);

          expect(
            (
              sheet: providersPanel.evaluate().length,
              home: homeAlone(),
              foot: footUnreached(),
            ),
            (sheet: 0, home: true, foot: true),
          );
        },
      );

      testWidgets(
        'when Reset now is tapped, Studio-PC goes out of reach, and Reset now is tapped in its question, '
        "then the question stays over the sheet and says Studio-PC can't be reached, no reset used.",
        (tester) async {
          await open(tester);
          await tapInProviders(tester, resetNow);
          await serverGoes(tester, backend, after: later);

          await tapInProviders(tester, inQuestion(find.text('Reset now')));

          expect(
            {
              'words': questionWords(tester),
              'sheet': providersPanel.evaluate().length,
              'used': backend.codexResets,
            },
            {
              'words': [
                "Reset Codex's limits?",
                "This uses one of the 2 resets your account holds. Codex's limits start again from now.",
                "Studio-PC can't be reached",
                'Cancel',
                'Reset now',
              ],
              'sheet': 1,
              'used': 0,
            },
          );
        },
      );

      testWidgets(
        "when Reset now is tapped, Studio-PC goes out of reach, and you press Android's Back, "
        'then the question goes and leaves the sheet.',
        (tester) async {
          await open(tester);
          await tapInProviders(tester, resetNow);
          await serverGoes(tester, backend, after: later);

          await pressBack(tester);

          expect(
            (
              asks: question.evaluate().length,
              sheet: providersPanel.evaluate().length,
            ),
            (asks: 0, sheet: 1),
          );
        },
      );
    },
  );

  group("Given Studio-PC's Providers open on the phone, Second a token on Max,", () {
    late FakeBackend backend;

    setUp(() {
      backend = pairedWithStudio(PlansDrawn.machineWith());
    });

    /// Opens Providers' sheet and Claude's subscriptions in it.
    Future<void> open(WidgetTester tester) async {
      await showPhone(tester, backend);
      await openProvidersSheet(tester);
      await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
    }

    testWidgets(
      'when Second is held, Studio-PC goes out of reach, and Remove is tapped in the question, '
      "then the question stays and says Studio-PC can't be reached, Second still there.",
      (tester) async {
        await open(tester);
        await tester.longPress(inProvidersPanel(find.text('Second')));
        await settle(tester);
        await serverGoes(tester, backend, after: later);

        await tapInProviders(tester, inQuestion(find.text('Remove')));

        expect(
          {
            'says': questionWords(tester)[2],
            'removed': backend.removedSubscriptions,
          },
          {'says': "Studio-PC can't be reached", 'removed': <int>[]},
        );
      },
    );

    testWidgets(
      'when Second is held and another device removes it, and Cancel is tapped in the question, '
      'then the question had stood until then, over the sheet.',
      (tester) async {
        await open(tester);
        await tester.longPress(inProvidersPanel(find.text('Second')));
        await settle(tester);
        backend.machine = PlansDrawn.machineWith([
          PlansDrawn.mainWith(weekUsed: 54),
        ]).copyWith(name: 'Studio-PC');
        await deliver(tester);
        await tester.pump(motionLimit);
        final stood = questionWords(tester).first;

        await tapInProviders(tester, inQuestion(find.text('Cancel')));

        expect(
          (
            stood: stood,
            asks: question.evaluate().length,
            sheet: providersPanel.evaluate().length,
          ),
          (stood: 'Remove Second?', asks: 0, sheet: 1),
        );
      },
    );

    testWidgets(
      "when Second's plan is tapped, Studio-PC goes out of reach, and Ultra is picked, "
      "then the toast says Studio-PC can't be reached, the plans still up, and Second's isn't set.",
      (tester) async {
        await open(tester);
        await tapInProviders(tester, inProvidersPanel(find.text('Max')));
        await serverGoes(tester, backend, after: later);

        await tapInProviders(tester, inPlanMenu(find.text('Ultra')));

        expect(
          {
            'says': toastWords(tester),
            'plans': find.byType(MenuPanel).evaluate().length,
            'set': backend.plansSet,
          },
          {
            'says': ["Studio-PC can't be reached"],
            'plans': 1,
            'set': <(int, SubscriptionPlan)>[],
          },
        );
      },
    );
  });

  group(
    "Given Pause all's question open from Machine's foot at 18:42, five of sixteen agents at work,",
    () {
      testWidgets('when the PC goes out of reach, '
          'then the question stands and says since when.', (tester) async {
        final backend = await tapPauseAll(
          tester,
          PauseStepsPage.running,
          size: phoneDrawing,
        );

        await serverGoes(tester, backend, after: later);

        expect(
          (
            asks: sheetButton('Pause all').evaluate().length,
            says: unreachedOn(tester, pausingSheet),
          ),
          (asks: 1, says: "Can't reach your server · since 18:42"),
        );
      });

      testWidgets(
        'when the PC goes out of reach and Pause all is tapped in it, '
        "then it still asks, and says Desk can't be reached under its words, with no toast and nothing pulled.",
        (tester) async {
          final backend = await tapPauseAll(
            tester,
            PauseStepsPage.running,
            size: phoneDrawing,
          );
          await serverGoes(tester, backend, after: later);

          await tester.tap(sheetButton('Pause all'));
          await settle(tester);

          expect(
            {
              'says': sheetWords(tester).skip(2).take(3),
              'toast': toastWords(tester),
              'asks': sheetButton('Pause all').evaluate().length,
              'pulled': backend.pauseAlls,
            },
            {
              'says': [
                "Can't reach your server · since 18:42",
                '5 are at work. Each finishes its current step, within a '
                    'minute.',
                "Desk can't be reached",
              ],
              'toast': <String>[],
              'asks': 1,
              'pulled': <bool>[],
            },
          );
        },
      );
    },
  );

  group(
    "Given Pause all waiting for you on the phone at 18:42, Retry fix's push asking Allow?,",
    () {
      Future<FakeBackend> open(WidgetTester tester) => tapPauseAll(tester, [
        for (final chat in PauseStepsPage.running)
          chat.id == ChatState.retryFix.id
              ? chat.copyWith(approvals: ChatState.retryFix.approvals)
              : chat,
      ], size: phoneDrawing);

      testWidgets('when the PC goes out of reach, '
          'then the sheet stands, a line under its title saying since when.', (
        tester,
      ) async {
        final backend = await open(tester);

        await serverGoes(tester, backend, after: later);

        expect(
          (
            sheet: pauseWaits.evaluate().length,
            says: unreachedOn(tester, pauseWaits),
          ),
          (sheet: 1, says: "Can't reach your server · since 18:42"),
        );
      });

      testWidgets(
        'when the PC goes out of reach and you tap the line that says so, '
        'then it is tried again at once.',
        (tester) async {
          final backend = await open(tester);
          await serverGoes(tester, backend, after: later);

          await tester.tap(
            find.descendant(
              of: pauseWaits,
              matching: find.byType(UnreachedLine),
            ),
          );
          await settle(tester);

          expect(backend.tryNows, 1);
        },
      );
    },
  );

  testWidgets(
    "Given Pause all's sheet open at Search, which Claude's usage limit holds until 16:00, on the phone, "
    'when the PC goes out of reach and its Resume now is tapped, '
    "then the toast says Studio-PC can't be reached, and nothing is asked of it.",
    (tester) async {
      final backend = FakeBackend(
        chats: withChat(
          ChatState.atRest,
          heldBy(
            ChatState.search,
            Interruption(
              cause: InterruptionCause.usageLimit,
              since: at(14, 20),
              nextTryAt: at(16, 5),
              window: UsageWindowKind.fiveHours,
              waitsFor: LimitWait.itsReset,
              waitsOn: 'Second',
              waitsUntil: at(16, 0),
            ),
            word: 'error',
          ),
        ),
        projects: Projects.all,
        machine: MachineDrawn.pc.copyWith(name: 'Studio-PC'),
      );
      await showPhone(tester, backend);
      // What the foot says opens in as its line comes, its next try's time
      // among it.
      await tester.pump(motionLimit);
      await tester.tap(onFoot(find.textContaining('1 interrupted')));
      await opens(tester);
      await serverGoes(tester, backend, after: later);

      await tester.tap(
        find.descendant(
          of: pausingSheet,
          matching: find.byWidgetPredicate(
            (widget) =>
                widget is IconButtonGhost &&
                widget.label == 'Resume now: it tries at once',
          ),
        ),
      );
      await settle(tester);

      expect(
        {'says': toastWords(tester), 'asked': backend.resumedInterrupted},
        {
          'says': ["Studio-PC can't be reached"],
          'asked': <ChatId>[],
        },
      );
    },
  );

  testWidgets(
    'Given Pausing all open on the phone, its agents to resume after a restart, '
    'when the PC goes out of reach and that switch is tapped, '
    "then the toast says Desk can't be reached, and it stays on, nothing asked.",
    (tester) async {
      final backend = await pullOnPhone(
        tester,
        PauseStepsPage.running,
        size: phoneDrawing,
        backend: PauseStepsPage.backend,
      );
      await serverGoes(tester, backend, after: later);

      await tester.tap(resumesSwitch);
      await settle(tester);

      expect(
        {
          'says': toastWords(tester),
          'on': resumesReadsOn(tester),
          'asked': backend.resumesAfterRestartAsks,
        },
        {
          'says': ["Desk can't be reached"],
          'on': true,
          'asked': <bool>[],
        },
      );
    },
  );

  testWidgets(
    'Given Pausing all open on the phone with eleven of sixteen agents stopped, '
    'when the PC goes out of reach for a minute, '
    'then the sheet still stands at eleven of sixteen, saying since when.',
    (tester) async {
      final backend = await pullOnPhone(
        tester,
        PauseStepsPage.running,
        size: phoneDrawing,
        backend: PauseStepsPage.backend,
      );

      await serverGoes(tester, backend, after: later);
      await tester.pump(const Duration(minutes: 1));

      expect(
        (count: countOnSheet(tester), says: unreachedOn(tester, pausingSheet)),
        (
          count: '11 of 16 stopped',
          says: "Can't reach your server · since 18:42",
        ),
      );
    },
  );
}
