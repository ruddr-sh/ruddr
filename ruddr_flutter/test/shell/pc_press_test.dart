import 'dart:io' show SocketException;

import 'package:clock/clock.dart';
import 'package:flutter/painting.dart' show Color;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/backend/server_api.dart' show NoAnswer;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/model/page.dart' show PageId;
import 'package:ruddr_flutter/src/model/project.dart' show ProjectId;
import 'package:ruddr_flutter/src/model/review.dart' show ReviewClose;
import 'package:ruddr_flutter/src/widgets/beam.dart' show AvatarPalettes;
import 'package:ruddr_flutter/src/widgets/buttons.dart' show IconButtonGhost;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart' show MenuPanel;

import '../support/app.dart' show deliver, drawingClock, showProject;
import '../support/ask_once.dart';
import '../support/chat_menu.dart' show showAgentsPage;
import '../support/fixtures.dart' show ChatState, Projects;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart' show opacityOf, settle;
import '../support/new_project_fixtures.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/pause_all.dart' show holdButton, pullHold;
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/pull_review_fixtures.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/standing_sheets.dart' show toastWords;
import '../support/stops.dart' as stops;
import '../support/templates.dart' show buttonSaying, iconButtonSaying;
import '../support/threads.dart' show restOn;
import '../support/unreached_head.dart' show serverGoes;
import 'pause_all_asks_test.dart' show click, clickPauseAll, showOnDesktop;
import 'project_colour_test.dart'
    show leaveColour, offlineColoursOf, openColour;
import 'providers_panel_test.dart' show inResetSheet, resetSheet;
import 'review_closed_test.dart' show reopenOnHead;
import 'stop_resume_test.dart' show pressResume;

// What you press on the desktop that the PC does then or not at all, while it
// can't be reached (A570; loading.md, *Out of reach*): it does nothing and says
// so, in the phone's words: in the app's one toast, or, where a question asked
// it, in red under its words.

/// A server whose connection drops as it answers, before any of the app's
/// streams has failed to open again, which is when the app says so.
class _Drops extends FakeBackend {
  _Drops({
    super.chats,
    super.projects,
    super.clock,
    super.machine,
    super.pauseAllTold,
  });

  /// Pause all's own page's server, [chats] on it.
  _Drops.onPauseAll(List<Chat> chats, Clock clock)
    : this(
        chats: chats,
        projects: Projects.all,
        clock: clock,
        machine: const Machine(vm: 'WSL'),
        pauseAllTold: PauseStepsPage.told,
      );

  static const dropped = SocketException('Connection reset by peer');

  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) =>
      Future.error(dropped);

  @override
  Future<List<ChatId>> resumeAll() => Future.error(dropped);

  @override
  Future<void> removeSubscription(int id) => Future.error(dropped);

  @override
  Future<void> unpairPhone(int phone) => Future.error(dropped);
}

/// A server that takes Pause all and Resume all and answers neither in its 20
/// s, each as the app's client gives it, while its streams are heard.
class _Quiet extends FakeBackend {
  _Quiet(List<Chat> chats, Clock clock)
    : super(
        chats: chats,
        projects: Projects.all,
        clock: clock,
        machine: const Machine(vm: 'WSL'),
        pauseAllTold: PauseStepsPage.toldCompacts,
      );

  static const late = NoAnswer(Duration(seconds: 20));

  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) =>
      Future.error(late);

  @override
  Future<List<ChatId>> resumeAll() => Future.error(late);
}

void main() {
  testWidgets(
    "Given Pause all's question open on the desktop, "
    'when the PC goes out of reach and Pause all is clicked in it, '
    "then it still asks, and says This PC can't be reached under its words, with no toast and nothing pulled.",
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: PauseStepsPage.compacting,
      );
      await clickPauseAll(tester);
      await serverGoes(tester, backend, after: const Duration(hours: 1));

      await click(tester, sheetButton('Pause all'));

      expect(
        {
          'says': sheetWords(tester).skip(2).take(2),
          'toast': toastWords(tester),
          'asks': sheetButton('Pause all').evaluate().length,
          'pulled': backend.pauseAlls,
        },
        {
          'says': [
            '5 are at work. Each finishes its current step, within a minute.',
            "This PC can't be reached",
          ],
          'toast': <String>[],
          'asks': 1,
          'pulled': <bool>[],
        },
      );
    },
  );

  group(
    'Given the desktop, the connection dropping as the server answers, before the app knows that the PC is out of reach,',
    () {
      testWidgets(
        "when Pause all is clicked and then its question's own, "
        "then it asks again, and says This PC can't be reached under its words, with no toast.",
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: _Drops.onPauseAll,
          );
          await clickPauseAll(tester);

          await click(tester, sheetButton('Pause all'));

          expect(tester.takeException(), same(_Drops.dropped));
          expect(
            {
              'knows': backend.reach.value.lost,
              'says': onSheet("This PC can't be reached").evaluate().length,
              'asks': sheetButton('Pause all').evaluate().length,
              'toast': toastWords(tester),
            },
            {'knows': false, 'says': 1, 'asks': 1, 'toast': <String>[]},
          );
        },
      );

      testWidgets('when Pause all is held in the status bar, '
          "then the toast says This PC can't be reached.", (tester) async {
        await showOnDesktop(
          tester,
          PauseStepsPage.running,
          backend: _Drops.onPauseAll,
        );

        await pullHold(tester, holdButton('Pause all'));
        await deliver(tester);

        expect(tester.takeException(), same(_Drops.dropped));
        expect(toastWords(tester), ["This PC can't be reached"]);
      });

      testWidgets(
        'when Resume all is held in the status bar, '
        "then the toast says This PC can't be reached, and the bar still offers it.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseStepsPage.paused,
            backend: _Drops.onPauseAll,
          );

          await pullHold(tester, holdButton('Resume all'));
          await deliver(tester);

          expect(tester.takeException(), same(_Drops.dropped));
          expect(
            {
              'says': toastWords(tester),
              'offers': holdButton('Resume all').evaluate().length,
            },
            {
              'says': ["This PC can't be reached"],
              'offers': 1,
            },
          );
        },
      );

      testWidgets("when Remove is clicked in Second's question, "
          "then the toast says This PC can't be reached.", (tester) async {
        await showDesktop(
          tester,
          _Drops(
            chats: ChatState.atRest,
            machine: PlansDrawn.machineWith(),
            clock: drawingClock(MachinePage.readAt),
          ),
        );
        await openProvidersPanel(tester, claudeMark);
        await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
        await restOn(tester, inProvidersPanel(find.text('Second')));
        await tapInProviders(tester, iconButtonSaying('Remove Second'));

        await tapInProviders(tester, inQuestion(find.text('Remove')));

        expect(tester.takeException(), same(_Drops.dropped));
        expect(toastWords(tester), ["This PC can't be reached"]);
      });
    },
  );

  group(
    'Given the desktop, a server that is heard and answers neither Pause all nor Resume all in 20 s,',
    () {
      testWidgets(
        'when Pause all is held in the status bar, '
        "then the toast says under Pause all that the server didn't answer in 20 s.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: _Quiet.new,
          );

          await pullHold(tester, holdButton('Pause all'));
          await deliver(tester);

          expect(tester.takeException(), same(_Quiet.late));
          expect(toastWords(tester), [
            'Pause all',
            "The server didn't answer in 20 s",
          ]);
        },
      );

      testWidgets(
        "when Pause all is clicked and then its question's own, "
        "then it asks again, and says under its words that the server didn't answer in 20 s.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseStepsPage.running,
            backend: _Quiet.new,
          );
          await clickPauseAll(tester);

          await click(tester, sheetButton('Pause all'));

          expect(tester.takeException(), same(_Quiet.late));
          expect(
            {
              'says': onSheet(
                "The server didn't answer in 20 s",
              ).evaluate().length,
              'asks': sheetButton('Pause all').evaluate().length,
              'toast': toastWords(tester),
            },
            {'says': 1, 'asks': 1, 'toast': <String>[]},
          );
        },
      );

      testWidgets(
        'when Resume all is held in the status bar, '
        "then the toast says under Resume all that the server didn't answer in 20 s.",
        (tester) async {
          await showOnDesktop(
            tester,
            PauseStepsPage.paused,
            backend: _Quiet.new,
          );

          await pullHold(tester, holdButton('Resume all'));
          await deliver(tester);

          expect(tester.takeException(), same(_Quiet.late));
          expect(toastWords(tester), [
            'Resume all',
            "The server didn't answer in 20 s",
          ]);
        },
      );
    },
  );

  group('Given the desktop with the PC out of reach since 14:31,', () {
    /// Starts on [machine] with what [opens] opens, and has the PC go.
    Future<FakeBackend> start(
      WidgetTester tester,
      Machine machine, {
      Future<void> Function()? opens,
    }) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        machine: machine,
        clock: drawingClock(MachinePage.readAt),
      );
      await showDesktop(tester, backend);
      await opens?.call();
      await serverGoes(tester, backend, after: const Duration(hours: 1));
      return backend;
    }

    testWidgets('when Pause all is held in the status bar, '
        "then the toast says This PC can't be reached, and nothing is asked.", (
      tester,
    ) async {
      final backend = await start(tester, MachineDrawn.pc);

      await pullHold(tester, holdButton('Pause all'));

      expect(
        {'says': toastWords(tester), 'asked': backend.pauseAlls},
        {
          'says': ["This PC can't be reached"],
          'asked': <bool>[],
        },
      );
    });

    testWidgets("when the disk is measured now in Machine, open on Disk, "
        "then the toast says This PC can't be reached, and nothing is asked.", (
      tester,
    ) async {
      final backend = await start(
        tester,
        MachineDrawn.pc,
        opens: () => openMachinePanel(tester, barFigure(Glyphs.disk)),
      );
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
          'says': ["This PC can't be reached"],
          'asked': 0,
        },
      );
    });

    testWidgets('when Machine is opened on CPU, '
        "then live doesn't show over its figures, which are from before.", (
      tester,
    ) async {
      await start(tester, MachineDrawn.pc);

      await openMachinePanel(tester, barFigure(Glyphs.cpu));

      expect(opacityOf(tester, inMachinePanel(find.text('live'))), 0.0);
    });

    testWidgets(
      "when Reset now is clicked in Codex's question, "
      "then the question stays and says This PC can't be reached, no reset used.",
      (tester) async {
        final backend = await start(
          tester,
          ProvidersDrawn.machine,
          opens: () async {
            await openProvidersPanel(tester, codexMark);
            await tapInProviders(
              tester,
              inProvidersPanel(buttonSaying('Reset now')),
            );
          },
        );

        await tapInProviders(tester, inResetSheet(buttonSaying('Reset now')));

        expect(
          {
            'asks': resetSheet.evaluate().length,
            'says': inResetSheet(
              find.text("This PC can't be reached"),
            ).evaluate().length,
            'used': backend.codexResets,
          },
          {'asks': 1, 'says': 1, 'used': 0},
        );
      },
    );

    testWidgets(
      "when Remove is clicked in Second's question, "
      "then the question stays and says This PC can't be reached, Second still there.",
      (tester) async {
        final backend = await start(
          tester,
          PlansDrawn.machineWith(),
          opens: () async {
            await openProvidersPanel(tester, claudeMark);
            await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
            await restOn(tester, inProvidersPanel(find.text('Second')));
            await tapInProviders(tester, iconButtonSaying('Remove Second'));
          },
        );

        await tapInProviders(tester, inQuestion(find.text('Remove')));

        expect(
          {
            'says': questionWords(tester)[2],
            'removed': backend.removedSubscriptions,
          },
          {'says': "This PC can't be reached", 'removed': <int>[]},
        );
      },
    );

    testWidgets(
      "when Ultra is picked in Second's plans, "
      "then the toast says This PC can't be reached, the plans still up, and nothing is set.",
      (tester) async {
        final backend = await start(
          tester,
          PlansDrawn.machineWith(),
          opens: () async {
            await openProvidersPanel(tester, claudeMark);
            await tapInProviders(tester, inProvidersPanel(find.text('Claude')));
            await tapInProviders(tester, inProvidersPanel(find.text('Max')));
          },
        );

        await tapInProviders(tester, inPlanMenu(find.text('Ultra')));

        expect(
          {
            'says': toastWords(tester),
            'plans': find.byType(MenuPanel).evaluate().length,
            'set': backend.plansSet,
          },
          {
            'says': ["This PC can't be reached"],
            'plans': 1,
            'set': <(int, SubscriptionPlan)>[],
          },
        );
      },
    );
  });

  testWidgets(
    "Given pebble_sync's colour open from its Overview on the desktop, cyan picked, "
    'when the PC goes out of reach and its colour is left, '
    "then the toast says This PC can't be reached, and its chats are in its purple again, nothing kept.",
    (tester) async {
      final backend = ProjectOfYourOwn.backend()
        ..machine = const Machine(vm: 'WSL');
      await showAgentsPage(tester, backend);
      await showProject(tester, Projects.pebbleSync.id);
      await openColour(tester);
      await tester.tap(swatchOf('cyan'));
      await settle(tester);
      await serverGoes(tester, backend, after: const Duration(hours: 1));

      await leaveColour(tester);

      expect(
        {
          'says': toastWords(tester),
          'purple': offlineColoursOf(tester) == AvatarPalettes.pebbleSync,
          'kept': backend.coloursPicked,
        },
        {
          'says': ["This PC can't be reached"],
          'purple': true,
          'kept': <(ProjectId, Color)>[],
        },
      );
    },
  );

  testWidgets(
    'Given the review of PR #212 closed as the PR merged, given the window on the desktop, '
    'when the PC goes out of reach and Reopen is clicked on its head, '
    "then the toast says This PC can't be reached, and nothing is reopened.",
    (tester) async {
      final backend = ReviewPage.backend(
        review: PullReview.closedReview(),
        view: ReviewPage.viewOf([
          ReviewPage.note,
          PullReview.closeAs(ReviewClose.merged),
        ]),
      )..machine = const Machine(vm: 'WSL');
      await startWithReview(tester, backend);
      await openReviewExpanded(tester);
      await serverGoes(tester, backend, after: const Duration(hours: 1));

      await tester.tap(reopenOnHead);
      await letPageSettle(tester);

      expect(
        {'says': toastWords(tester), 'asked': backend.reviewsReopened},
        {
          'says': ["This PC can't be reached"],
          'asked': <PageId>[],
        },
      );
    },
  );

  testWidgets(
    'Given Design pages open on the desktop, its agent waiting for you after 6 hours of tries at capacity, '
    "when the PC goes out of reach and its card's Resume is pressed, "
    "then the toast says This PC can't be reached, and nothing is asked.",
    (tester) async {
      final backend = stops.interruptedFor6Hours()
        ..machine = const Machine(vm: 'WSL');
      await stops.showOnDesktop(tester, backend);
      await serverGoes(tester, backend, after: const Duration(hours: 1));

      await pressResume(tester);

      expect(
        {'says': toastWords(tester), 'asked': backend.resumedInterrupted},
        {
          'says': ["This PC can't be reached"],
          'asked': <ChatId>[],
        },
      );
    },
  );
}
