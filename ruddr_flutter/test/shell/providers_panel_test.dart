import 'dart:async';

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/providers_panel.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';

import '../support/keys.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/semantics.dart';
import '../support/system.dart';
import '../support/threads.dart' show restOn;
import '../support/buttons.dart';
import '../support/templates.dart' show buttonSaying;
import 'icon_button_tips_test.dart' show notTippedOnce;

// Providers on the desktop (design page 24, `#d-prov` and `#d-pace`;
// machine.md, *Providers*; A125): each vendor's windows with their pace,
// and Codex's resets with Reset now.

/// The words Codex's Resets row reads.
List<String> resetsRow(WidgetTester tester) {
  final words = providersWords(tester);
  return words.sublist(words.indexOf('Resets'));
}

/// How far Codex's name stands under Providers' head.
double codexUnderHead(WidgetTester tester) =>
    tester.getRect(inProvidersPanel(find.text('Codex'))).top -
    tester.getRect(inProvidersPanel(find.text('Providers'))).bottom;

/// Reset now in Providers' Resets row.
final resetNow = inProvidersPanel(
  find.ancestor(of: find.text('Reset now'), matching: find.byType(Button)),
);

/// Reset now's confirm, over the window.
final resetSheet = find.byType(ResetSheet);

/// What [finder] finds in Reset now's confirm.
Finder inResetSheet(Finder finder) =>
    find.descendant(of: resetSheet, matching: finder);

/// The words Reset now's confirm reads.
List<String> confirmWords(WidgetTester tester) => [
  for (final text in tester.widgetList<RichText>(
    inResetSheet(find.byType(RichText)),
  ))
    if (text.text.toPlainText() case final words when words.isNotEmpty) words,
];

void main() {
  readsSemantics();

  group("Given design page 24's providers, Codex's account holding 2 resets,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine);
    });

    testWidgets(
      'when you Shift+click Claude, '
      "then Providers reads Claude read 2 min ago with its 5 h, its week and Fable's, then Codex read 1 min ago with its week and its 2 resets, each window's share left and when it resets.",
      (tester) async {
        await showDesktop(tester, backend);

        await shiftClickProviders(tester, claudeMark);

        expect(providersWords(tester), [
          'Providers',
          'Claude',
          'read 2 min ago',
          '5 h',
          '82% left',
          'resets in 3h 12m',
          'Week',
          '53% left',
          'resets in 2d 20h',
          'Fable · week',
          '100% left',
          'resets in 2d 20h',
          'Codex',
          'read 1 min ago',
          'Week',
          '68% left',
          'resets in 6d 7h',
          'Resets',
          '2 available',
          'Reset now',
        ]);
      },
    );

    testWidgets('when you click Claude, '
        "then the server is asked once to read each vendor's account.", (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await openProvidersPanel(tester, claudeMark);

      expect(backend.providerReads, 1);
    });

    testWidgets('when you Shift+click Claude and a minute passes, '
        'then Claude reads read 3 min ago, and Codex read 2 min ago.', (
      tester,
    ) async {
      await showDesktop(tester, backend);
      await shiftClickProviders(tester, claudeMark);

      await tester.pump(const Duration(minutes: 1));

      expect(
        (
          claude: wordsOfVendor(tester, 'Claude')[1],
          codex: wordsOfVendor(tester, 'Codex')[1],
        ),
        (claude: 'read 3 min ago', codex: 'read 2 min ago'),
      );
    });

    testWidgets(
      'when you click Codex, '
      "then Codex's week's pace mark stands at the share of its week still to run, 6d 7h of 7 days.",
      (tester) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, codexMark);

        final bar = tester.getRect(barBeside(tester, '68% left'));
        final mark = tester.getCenter(
          paceMarkOn(tester, barBeside(tester, '68% left')),
        );
        expect(
          mark.dx,
          moreOrLessEquals(bar.left + bar.width * 151 / 168, epsilon: .5),
        );
      },
    );

    testWidgets(
      'when you click Claude, '
      "then Claude's five hours' pace mark stands at the share of them still to run, 3h 12m of 5 h.",
      (tester) async {
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, claudeMark);

        final bar = tester.getRect(barBeside(tester, '82% left'));
        final mark = tester.getCenter(
          paceMarkOn(tester, barBeside(tester, '82% left')),
        );
        expect(
          mark.dx,
          moreOrLessEquals(bar.left + bar.width * 192 / 300, epsilon: .5),
        );
      },
    );

    testWidgets(
      "when you click Codex and rest the pointer on Codex's week's pace mark, "
      'then its tip says At this pace it runs out Sun 02:35, 5 days before it resets.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);
        final mark = paceMarkOn(tester, barBeside(tester, '68% left'));

        await restOn(tester, mark);

        expect(
          tipSays(
            mark,
            'At this pace it runs out Sun 02:35, 5 days before it resets',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      "when you click Claude and rest the pointer on Claude's week's pace mark, "
      'then its tip says At this pace it lasts past its reset, with room for 1.7× this pace.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);
        final mark = paceMarkOn(tester, barBeside(tester, '53% left'));

        await restOn(tester, mark);

        expect(
          tipSays(
            mark,
            'At this pace it lasts past its reset, with room for 1.7× this pace',
          ),
          findsOneWidget,
        );
      },
    );

    testWidgets(
      'when you click Codex and then Reset now, '
      "then its confirm's Reset now stands on the ink with round ends, as Send.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);

        await tapInProviders(tester, resetNow);

        final confirm = inResetSheet(buttonSaying('Reset now'));
        expect(faceOf(tester, confirm), inkFace(paletteOf(tester, confirm)));
      },
    );

    testWidgets(
      'when you click Codex and then Reset now, '
      "then its confirm asks Reset Codex's limits?, that it uses one of the 2 resets your account holds and Codex's limits start again from now, with none used yet.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);

        await tapInProviders(tester, resetNow);

        expect(confirmWords(tester), [
          "Reset Codex's limits?",
          "This uses one of the 2 resets your account holds. Codex's limits start again from now.",
          'Cancel',
          'Reset now',
        ]);
        expect(backend.codexResets, 0);
        expect(resetsRow(tester), ['Resets', '2 available', 'Reset now']);
      },
    );

    testWidgets(
      'when you click Codex, Reset now, and Reset now in its confirm, '
      "then the confirm closes and Codex's resets read 1 available, its week started over with all of it left.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);
        await tapInProviders(tester, resetNow);

        await tapInProviders(tester, inResetSheet(find.text('Reset now')));

        expect(
          (confirm: tester.any(resetSheet), used: backend.codexResets),
          (confirm: false, used: 1),
        );
        expect(wordsOfVendor(tester, 'Codex'), [
          'Codex',
          'read 1 min ago',
          'Week',
          '100% left',
          'Resets',
          '1 available',
          'Reset now',
        ]);
      },
    );

    testWidgets(
      "when you click Claude and the next reading has Claude's 5 h at 22% left, "
      "then in the reading's own frame its bar's fill covers 22% of it, as its words read.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, claudeMark);

        await tellMachine(
          tester,
          backend,
          ProvidersDrawn.machine.copyWith(
            remaining: [
              UsageWindow(
                vendor: AgentKind.claude,
                kind: UsageWindowKind.fiveHours,
                usedPercent: 78,
                resetsAt: ProvidersDrawn.claudeFiveHours.resetsAt,
                minutes: ProvidersDrawn.claudeFiveHours.minutes,
                readAt: ProvidersDrawn.claudeReadAt,
              ),
              ProvidersDrawn.claudeWeek,
              ProvidersDrawn.fable,
              ProvidersDrawn.codexWeek,
            ],
          ),
        );

        expect(filledOf(tester, barBeside(tester, '22% left')), 22);
      },
    );

    testWidgets(
      "when you click Codex, Reset now and Reset now in its confirm, and the reading of Codex's week started over is midway through its motion, "
      "then the week's bar has filled part of the way from its 68% to the whole.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);
        await tapInProviders(tester, resetNow);

        await tester.tap(inResetSheet(find.text('Reset now')));
        await tester.pump();
        await tester.pump();
        await tester.pump(midMotion);

        // Codex's week, its last window.
        final filled = filledOf(
          tester,
          inProvidersPanel(find.byType(MachineBar)).last,
        );
        expect(filled > 68 && filled < 100, isTrue);
      },
    );

    testWidgets(
      'when you click Codex, Reset now, and Cancel in its confirm, '
      "then the confirm closes with none used, Codex's resets still reading 2 available.",
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);
        await tapInProviders(tester, resetNow);

        await tapInProviders(tester, inResetSheet(find.text('Cancel')));

        expect(
          (confirm: tester.any(resetSheet), used: backend.codexResets),
          (confirm: false, used: 0),
        );
        expect(resetsRow(tester), ['Resets', '2 available', 'Reset now']);
      },
    );

    testWidgets(
      'when you click Codex, Reset now, and then the window outside its confirm, '
      'then the confirm closes and Providers stays open.',
      (tester) async {
        await showDesktop(tester, backend);
        await openProvidersPanel(tester, codexMark);
        await tapInProviders(tester, resetNow);

        await tester.tapAt(
          tester.getRect(resetSheet).bottomRight + const Offset(0, 40),
        );
        await tester.pump();
        await tester.pump(motionLimit);

        expect(
          (
            confirm: tester.any(resetSheet),
            providers: tester.any(providersPanel),
          ),
          (confirm: false, providers: true),
        );
      },
    );

    testWidgets('when you click Codex, Reset now, and press Escape, '
        'then the confirm closes and Providers stays open.', (tester) async {
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, codexMark);
      await tapInProviders(tester, resetNow);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(motionLimit);

      expect(
        (
          confirm: tester.any(resetSheet),
          providers: tester.any(providersPanel),
        ),
        (confirm: false, providers: true),
      );
    });
  });

  group(
    "Given design page 24's providers, Codex's reset held as by a slow server,",
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(machine: ProvidersDrawn.machine)
          ..resetHeld = Completer<void>().future;
      });

      testWidgets(
        'when you click Codex, Reset now, Reset now in its confirm twice before the next frame, and the server answers, '
        "then Codex uses one reset alone, its resets reading 1 available.",
        (tester) async {
          // Made in the test's own zone, where its frames run.
          final answer = Completer<void>();
          backend.resetHeld = answer.future;
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexMark);
          await tapInProviders(tester, resetNow);
          final confirmed = inResetSheet(find.text('Reset now'));

          await tester.tap(confirmed);
          await tester.tap(confirmed);
          answer.complete();
          await tester.pump();
          await tester.pump(motionLimit);
          await tester.pump();

          expect(backend.codexResets, 1);
          expect(resetsRow(tester), ['Resets', '1 available', 'Reset now']);
        },
      );

      testWidgets(
        'when you click Codex, Reset now, and Reset now in its confirm, '
        "then Codex's resets read Resetting…, its Reset now off.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexMark);
          await tapInProviders(tester, resetNow);

          await tapInProviders(tester, inResetSheet(find.text('Reset now')));

          expect(resetsRow(tester), ['Resets', 'Resetting…', 'Reset now']);
          expect(tester.widget<Button>(resetNow).onPressed, isNull);
        },
      );

      testWidgets(
        'when you click Codex, Reset now, Reset now in its confirm, and Codex twice, closing Providers and opening it again, '
        "then Codex's resets still read Resetting…, its Reset now off.",
        (tester) async {
          await showDesktop(tester, backend);
          await openProvidersPanel(tester, codexMark);
          await tapInProviders(tester, resetNow);
          await tapInProviders(tester, inResetSheet(find.text('Reset now')));

          await openProvidersPanel(tester, codexMark);
          await openProvidersPanel(tester, codexMark);

          expect(resetsRow(tester), ['Resets', 'Resetting…', 'Reset now']);
          expect(tester.widget<Button>(resetNow).onPressed, isNull);
        },
      );
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's app server failing to reset, "
    'when you click Codex, Reset now, and Reset now in its confirm, '
    "then Codex's resets say it couldn't and why, Reset now there to try again.",
    (tester) async {
      final backend = FakeBackend(machine: ProvidersDrawn.machine)
        ..resetFailure = const Refused(
          "Codex's app server didn't answer",
          passes: true,
        );
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, codexMark);
      await tapInProviders(tester, resetNow);

      await tapInProviders(tester, inResetSheet(find.text('Reset now')));

      expect(resetsRow(tester), [
        'Resets',
        "Couldn't reset · Codex's app server didn't answer",
        'Reset now',
      ]);
      expect(tester.widget<Button>(resetNow).onPressed, isNotNull);
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's account holding 1 reset as this window read it, its last one used since on another device, the server refusing Reset now, "
    'when you click Codex, Reset now, Reset now in its confirm, and the next reading holds none, '
    "then Codex's resets read 0 available, with no Reset now.",
    (tester) async {
      final backend =
          FakeBackend(machine: ProvidersDrawn.machineWith(resets: 1))
            ..resetFailure = const Refused(
              "Codex's account holds no reset",
              passes: true,
            );
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, codexMark);
      await tapInProviders(tester, resetNow);

      await tapInProviders(tester, inResetSheet(find.text('Reset now')));
      await tellMachine(tester, backend, ProvidersDrawn.machineWith(resets: 0));

      expect(resetsRow(tester), ['Resets', '0 available']);
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's account holding 1 reset, "
    'when you click Codex and then Reset now, '
    'then its confirm says it uses the last reset your account holds.',
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(machine: ProvidersDrawn.machineWith(resets: 1)),
      );
      await openProvidersPanel(tester, codexMark);

      await tapInProviders(tester, resetNow);

      expect(
        confirmWords(tester)[1],
        "This uses the last reset your account holds. Codex's limits start again from now.",
      );
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's account holding 2 resets, the first expiring Thu 18:00, "
    'when you click Codex, '
    "then Codex's resets read 2 available · first expires Thu 18:00, with Reset now.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(
          machine: codexResetsExpiring(
            ProvidersDrawn.machine,
            DateTime(2026, 11, 12, 18),
          ),
        ),
      );

      await openProvidersPanel(tester, codexMark);

      expect(resetsRow(tester), [
        'Resets',
        '2 available · first expires Thu 18:00',
        'Reset now',
      ]);
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's account holding 2 resets, the first expiring Thu 18:00, "
    "when you click Codex, and Codex's account is read again holding 2 resets, none of them expiring, "
    "then Codex's resets read 2 available.",
    (tester) async {
      final backend = FakeBackend(
        machine: codexResetsExpiring(
          ProvidersDrawn.machine,
          DateTime(2026, 11, 12, 18),
        ),
      );
      await showDesktop(tester, backend);
      await openProvidersPanel(tester, codexMark);

      await tellMachine(tester, backend, ProvidersDrawn.machine);

      expect(resetsRow(tester), ['Resets', '2 available', 'Reset now']);
    },
  );

  testWidgets(
    "Given design page 24's providers, Codex's account holding no reset, "
    'when you click Codex, '
    "then Codex's resets read 0 available, with no Reset now.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(machine: ProvidersDrawn.machineWith(resets: 0)),
      );

      await openProvidersPanel(tester, codexMark);

      expect(resetsRow(tester), ['Resets', '0 available']);
    },
  );

  testWidgets(
    "Given Claude's windows as design page 24 draws them, and Codex not read yet, "
    'when you click Codex, '
    "then Codex says it has no reading yet, with no window's row, as the server sent none, and no resets.",
    (tester) async {
      await showDesktop(
        tester,
        FakeBackend(machine: ProvidersDrawn.codexUnread),
      );

      await openProvidersPanel(tester, codexMark);

      expect(wordsOfVendor(tester, 'Codex'), ['Codex', 'no reading yet']);
    },
  );

  testWidgets(
    "Given Providers open from Shift+click on Claude, with Claude's week and Fable's, and Codex's week, "
    "when the next reading has Claude's five hours too, "
    "then Claude's 5 h row starts opening in place as Codex's glides down.",
    (tester) async {
      final backend = FakeBackend(
        machine: Machine(
          remaining: [
            MachinePage.claudeWeek,
            MachinePage.fable,
            MachinePage.codexWeek,
          ],
        ),
      );
      await showDesktop(tester, backend);
      await shiftClickProviders(tester, claudeMark);
      final stood = codexUnderHead(tester);

      await tellMachine(
        tester,
        backend,
        Machine(
          remaining: [
            MachinePage.claudeFiveHours,
            MachinePage.claudeWeek,
            MachinePage.fable,
            MachinePage.codexWeek,
          ],
        ),
      );
      await tester.pump(midMotion);
      final gliding = codexUnderHead(tester);
      await tester.pump(motionLimit);
      final glided = codexUnderHead(tester);

      expect(gliding, inExclusiveRange(stood, glided));
    },
  );

  testWidgets(
    "Given reduced motion, and Providers open from Shift+click on Claude, with Claude's week and Fable's, and Codex's week, "
    "when the next reading has Claude's five hours too, "
    "then the reading's own frame sets Codex where it ends, under Claude's 5 h row.",
    (tester) async {
      setReducedMotion(tester);
      final backend = FakeBackend(
        machine: Machine(
          remaining: [
            MachinePage.claudeWeek,
            MachinePage.fable,
            MachinePage.codexWeek,
          ],
        ),
      );
      await showDesktop(tester, backend);
      await shiftClickProviders(tester, claudeMark);
      final stood = codexUnderHead(tester);

      await tellMachine(
        tester,
        backend,
        Machine(
          remaining: [
            MachinePage.claudeFiveHours,
            MachinePage.claudeWeek,
            MachinePage.fable,
            MachinePage.codexWeek,
          ],
        ),
      );
      final first = codexUnderHead(tester);
      await tester.pump(motionLimit);
      final ended = codexUnderHead(tester);

      expect((moved: first > stood, first: first), (moved: true, first: ended));
    },
  );

  group("Given design page 24's providers, Fable's figure among Claude's,", () {
    late FakeBackend backend;

    setUp(() {
      backend = FakeBackend(machine: ProvidersDrawn.machine);
    });

    testWidgets("when Claude's Providers opens on the desktop, "
        'then every icon button in it stands under one tip alone.', (
      tester,
    ) async {
      await showDesktop(tester, backend);

      await openProvidersPanel(tester, claudeMark);

      expect(notTippedOnce(tester, onPhone: false), isEmpty);
    });

    testWidgets(
      "when Claude's Providers opens with a screen reader on, "
      "then its add button and Fable · week's eye each say their name once, with no tip repeating it.",
      (tester) async {
        final semantics = tester.ensureSemantics();
        await showDesktop(tester, backend);

        await openProvidersPanel(tester, claudeMark);

        final add = tester
            .getSemantics(
              inProvidersPanel(find.bySemanticsLabel('Add a subscription')),
            )
            .getSemanticsData();
        final eye = tester
            .getSemantics(
              find.descendant(
                of: eyeOn(tester, windowName('Fable · week')),
                matching: find.bySemanticsLabel('Hide from the status bar'),
              ),
            )
            .getSemanticsData();
        semantics.dispose();

        expect(
          (add.label, add.tooltip, eye.label, eye.tooltip),
          ('Add a subscription', '', 'Hide from the status bar', ''),
        );
      },
    );
  });
}
