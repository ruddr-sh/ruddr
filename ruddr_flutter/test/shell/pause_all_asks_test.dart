import 'dart:async';

import 'package:clock/clock.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/backend.dart' show Refused;
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/pause_steps.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/share_bar.dart';

import '../support/app.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// A click on Pause all asks first (A494; handbrake/p2 C; shell.md, *A
// handbrake, not a button*; design page 119, `#desk-ask` and
// `#desk-compact`): whom it takes, how many work, whether they resume after
// a restart, and whether large contexts compact before they stop. A hold
// asks nothing and compacts nobody.

/// A server that takes Pause now, telling that each stops within a minute,
/// and has stopped none yet.
class LatePauseNow extends FakeBackend {
  LatePauseNow(List<Chat> chats, this._time)
    : super(
        chats: chats,
        projects: Projects.all,
        clock: _time,
        pauseAllTold: PauseStepsPage.toldCompacts,
      );

  final Clock _time;

  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) async {
    if (!now) return super.pauseAll(compactFirst: compactFirst);
    pauseAlls.add(now);
    pauseAllTold = pauseAllTold!.pausing(
      stopsBy: _time.now().add(const Duration(minutes: 1)),
      compactFirst: true,
    );
  }
}

/// A server no Pause all reaches.
class OutOfReach extends FakeBackend {
  OutOfReach(List<Chat> chats, Clock clock)
    : super(
        chats: chats,
        projects: Projects.all,
        clock: clock,
        pauseAllTold: PauseStepsPage.toldCompacts,
      );

  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) async {
    pauseAlls.add(now);
    throw Exception('no answer');
  }
}

/// A server that hasn't answered Pause all yet.
class Unanswered extends FakeBackend {
  Unanswered(List<Chat> chats, Clock clock)
    : super(
        chats: chats,
        projects: Projects.all,
        clock: clock,
        pauseAllTold: PauseStepsPage.toldCompacts,
      );

  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) {
    pauseAlls.add(now);
    return Completer<void>().future;
  }
}

/// A server that brings agents back, as [LateReturn], and has answered Pause
/// all before it tells anything of it.
class AnswersFirst extends LateReturn {
  AnswersFirst(super.chats, super.clock);

  @override
  Future<void> pauseAll({bool now = false, bool compactFirst = false}) async {}

  /// Tells that Pause all holds every agent, each stopped already.
  Future<void> tellsAllStopped() => super.pauseAll();
}

/// Starts the app on the desktop on [chats], on [backend].
Future<T> showOnDesktop<T extends FakeBackend>(
  WidgetTester tester,
  List<Chat> chats, {
  required T Function(List<Chat> chats, Clock clock) backend,
}) {
  setDesktopDrawingSize(tester);
  return showSteps(tester, chats, backend: backend);
}

/// Clicks the bar's Pause all, and lets what it opens come.
Future<void> clickPauseAll(WidgetTester tester) async {
  await tester.tap(holdButton('Pause all'));
  await opens(tester);
}

/// Clicks [on], on the sheet, and lets what that moves end.
Future<void> click(WidgetTester tester, Finder on) async {
  await tester.tap(on);
  await opens(tester);
}

void main() {
  readsSemantics();

  group(
    "Given sixteen agents, Home's exited with its terminal listed still and the others at rest,",
    () {
      final chats = [
        for (final chat in PauseStepsPage.atRest)
          chat.id == ChatState.home.id ? exited(chat) : chat,
      ];

      testWidgets(
        'when Pause all is clicked, '
        "then its sheet asks about the fifteen it will stop, Home's face not among them.",
        (tester) async {
          await showOnDesktop(tester, chats, backend: PauseStepsPage.backend);

          await clickPauseAll(tester);

          expect(onSheet('15 agents in 7 chats'), findsOneWidget);
          expect(faceNames(tester), isNot(contains('Home')));
        },
      );

      testWidgets("when Pause all is clicked and then the sheet's own, "
          'then the sheet counts the same fifteen, all stopped.', (
        tester,
      ) async {
        await showOnDesktop(tester, chats, backend: PauseStepsPage.backend);

        await clickPauseAll(tester);
        await click(tester, sheetButton('Pause all'));

        expect(countOnSheet(tester), '15 of 15 stopped');
      });
    },
  );

  testWidgets(
    'Given every agent at rest, Pause all clicked and its sheet asking about sixteen, '
    "when Home's agent exits, "
    'then the sheet asks about fifteen.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.atRest,
        backend: PauseStepsPage.backend,
      );
      await clickPauseAll(tester);

      await tellRow(tester, backend, ChatState.home.id, exited);
      await settle(tester);

      expect(onSheet('15 agents in 7 chats'), findsOneWidget);
    },
  );

  testWidgets(
    'Given every agent at rest and Pause all pulled from the sheet that asks, '
    'when the server says it holds all sixteen, and the first row alone says so yet, '
    'then the sheet counts all sixteen.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.atRest,
        backend: Unanswered.new,
      );
      await clickPauseAll(tester);
      await click(tester, sheetButton('Pause all'));

      backend.pauseAllTold = PauseStepsPage.toldCompacts.naming(
        holds: [for (final chat in PauseStepsPage.atRest) chat.id],
        takes: const [],
      );
      await tellRow(
        tester,
        backend,
        ChatState.home.id,
        (chat) => chat.copyWith(pausing: true, inPauseAll: true),
      );
      await settle(tester);

      expect(countOnSheet(tester), '0 of 16 stopped');
    },
  );

  testWidgets(
    'Given sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, '
    'when Pause all is clicked, '
    'then its sheet asks about all sixteen.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.paused,
        backend: LateReturn.new,
      );
      await backend.resumeAll();
      backend.joins(PauseStepsPage.paused);
      await settle(tester);

      await clickPauseAll(tester);

      expect(onSheet('16 agents in 8 chats'), findsOneWidget);
    },
  );

  group(
    'Given sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, Pause all clicked and its sheet asking,',
    () {
      final paused = PauseStepsPage.paused;
      final all = {for (final chat in paused) chat.id};

      /// Resumes all of [paused], the terminals of [joined] joined since, and
      /// clicks Pause all.
      Future<T> showAsking<T extends LateReturn>(
        WidgetTester tester, {
        required List<Chat> paused,
        required Set<ChatId> joined,
        required T Function(List<Chat> chats, Clock clock) backend,
      }) async {
        final server = await showOnDesktop(tester, paused, backend: backend);
        await server.resumeAll();
        server.chats = returnedOf(paused, back: joined);
        await settle(tester);
        await clickPauseAll(tester);
        return server;
      }

      testWidgets('when the last of them reports, '
          'then the sheet still asks about all sixteen.', (tester) async {
        final backend = await showAsking(
          tester,
          paused: paused,
          joined: all,
          backend: LateReturn.new,
        );

        backend.pauseAllTold = PauseStepsPage.told.bringing(const []);
        await deliver(tester);
        await settle(tester);

        expect(sheetButton('Pause all'), findsOneWidget);
        expect(onSheet('16 agents in 8 chats'), findsOneWidget);
      });

      testWidgets(
        "when Home's agent starts coming back once more, the server naming it still, "
        'then the sheet still asks about all sixteen.',
        (tester) async {
          final backend = await showAsking(
            tester,
            paused: paused,
            joined: all,
            backend: LateReturn.new,
          );

          backend
            ..pauseAllTold = PauseStepsPage.told
                .bringing([...all])
                .naming(holds: const [], takes: [...all])
            ..chats = returnedOf(
              paused,
              back: all.difference({ChatState.home.id}),
            );
          await deliver(tester);
          await settle(tester);

          expect(sheetButton('Pause all'), findsOneWidget);
          expect(onSheet('16 agents in 8 chats'), findsOneWidget);
        },
      );

      testWidgets(
        'when the last of them reports, the server naming all but Home, '
        'then the sheet asks about fifteen.',
        (tester) async {
          final backend = await showAsking(
            tester,
            paused: paused,
            joined: all,
            backend: LateReturn.new,
          );

          backend.pauseAllTold = PauseStepsPage.told
              .bringing(const [])
              .naming(
                holds: const [],
                takes: [
                  ...all.difference({ChatState.home.id}),
                ],
              );
          await deliver(tester);
          await settle(tester);

          expect(sheetButton('Pause all'), findsOneWidget);
          expect(onSheet('15 agents in 7 chats'), findsOneWidget);
        },
      );

      testWidgets(
        'when the last of them reports and Cancel is clicked, '
        'then the sheet goes, the server asked to pause nobody, nor to resume anyone again.',
        (tester) async {
          final backend = await showAsking(
            tester,
            paused: paused,
            joined: all,
            backend: LateReturn.new,
          );

          backend.pauseAllTold = PauseStepsPage.told.bringing(const []);
          await deliver(tester);
          await settle(tester);
          await click(tester, sheetButton('Cancel'));

          expect(
            {
              'sheets': pausingSheet.evaluate().length,
              'pulls': backend.pauseAlls,
              'resumes': backend.resumeAlls,
            },
            {'sheets': 0, 'pulls': <bool>[], 'resumes': 1},
          );
        },
      );

      testWidgets(
        'when the sheet is pulled and every agent has stopped in the same update, '
        'then it stands at All paused, sixteen of sixteen stopped.',
        (tester) async {
          await showAsking(
            tester,
            paused: paused,
            joined: all,
            backend: LateReturn.new,
          );

          await click(tester, sheetButton('Pause all'));

          expect(onSheet('All paused'), findsOneWidget);
          expect(countOnSheet(tester), '16 of 16 stopped');
        },
      );

      testWidgets(
        'when the sheet is pulled and the last of them reports before the server tells of the pull, '
        'then it stands at Pausing all, none of sixteen stopped yet.',
        (tester) async {
          final backend = await showAsking(
            tester,
            paused: paused,
            joined: all,
            backend: AnswersFirst.new,
          );

          await click(tester, sheetButton('Pause all'));
          backend.pauseAllTold = PauseStepsPage.told.bringing(const []);
          await deliver(tester);
          await settle(tester);

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '0 of 16 stopped');
        },
      );

      testWidgets(
        'when the sheet is pulled, every agent stops and Resume all brings them back, '
        'then the sheet goes once all are.',
        (tester) async {
          final backend = await showAsking(
            tester,
            paused: paused,
            joined: all,
            backend: LateReturn.new,
          );

          await click(tester, sheetButton('Pause all'));
          await backend.resumeAll();
          backend.comeBack(paused, back: const {});
          await deliver(tester);
          await settle(tester);
          final coming = countOnSheet(tester);
          backend.comeBack(paused, back: all);
          await deliver(tester);
          await settle(tester);

          expect(coming, '0 of 16 back');
          expect(pausingSheet, findsNothing);
        },
      );
    },
  );

  testWidgets(
    'Given sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, and Pause all held, its sheet open, '
    'when the server tells that every agent has stopped, '
    'then the sheet stands at All paused, sixteen of sixteen stopped.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.paused,
        backend: AnswersFirst.new,
      );
      await backend.resumeAll();
      backend.joins(PauseStepsPage.paused);
      await settle(tester);
      await holdUntilShows(tester, holdButton('Pause all'), pausingSheet);

      await backend.tellsAllStopped();
      await deliver(tester);
      await settle(tester);

      expect(onSheet('All paused'), findsOneWidget);
      expect(countOnSheet(tester), '16 of 16 stopped');
    },
  );

  testWidgets(
    'Given sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, and Pause all held, its sheet open, '
    "when Home's agent starts coming back once more, that return ends, and only then the server tells that every agent has stopped, "
    'then the sheet stood at Pausing all meanwhile, and stands at All paused, sixteen of sixteen stopped.',
    (tester) async {
      final paused = PauseStepsPage.paused;
      final all = {for (final chat in paused) chat.id};
      final backend = await showOnDesktop(
        tester,
        paused,
        backend: AnswersFirst.new,
      );
      await backend.resumeAll();
      backend.joins(paused);
      await settle(tester);
      await holdUntilShows(tester, holdButton('Pause all'), pausingSheet);

      backend.comeBack(paused, back: all.difference({ChatState.home.id}));
      await deliver(tester);
      await settle(tester);
      final meanwhile = countOnSheet(tester);
      backend.comeBack(paused, back: all);
      await deliver(tester);
      await settle(tester);
      await backend.tellsAllStopped();
      await deliver(tester);
      await settle(tester);

      expect(meanwhile, '0 of 15 stopped');
      expect(onSheet('All paused'), findsOneWidget);
      expect(countOnSheet(tester), '16 of 16 stopped');
    },
  );

  testWidgets(
    'Given Pause all pulled to compact first, the server holding all sixteen, no row saying so yet, and Pause now clicked, '
    "when Home's row says that its agent works, and not yet that it's held, "
    'then Pause now is off still.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.atRest,
        backend: Unanswered.new,
      );
      await clickPauseAll(tester);
      await tester.tap(compactsSwitch);
      await click(tester, sheetButton('Pause all'));
      backend.pauseAllTold = PauseStepsPage.toldCompacts
          .pausing(stopsBy: null, compactFirst: true)
          .naming(
            holds: [for (final chat in PauseStepsPage.atRest) chat.id],
            takes: const [],
          );
      await settle(tester);
      await click(tester, sheetButton('Pause now'));

      await tellRow(
        tester,
        backend,
        ChatState.home.id,
        (chat) => chat.copyWith(state: AgentState.working),
      );
      await settle(tester);

      expect(tester.widget<Button>(sheetButton('Pause now')).onPressed, isNull);
    },
  );

  testWidgets(
    "Given Home's agent exited with its terminal listed still, on a server that names nobody it would take, "
    'when Pause all is clicked, '
    'then its sheet asks about each row that names a terminal, as before.',
    (tester) async {
      await showOnDesktop(
        tester,
        [
          for (final chat in PauseStepsPage.atRest)
            chat.id == ChatState.home.id ? exited(chat) : chat,
        ],
        backend: (chats, clock) =>
            PauseStepsPage.backend(chats, clock)..namesWhom = false,
      );

      await clickPauseAll(tester);

      expect(onSheet('16 agents in 8 chats'), findsOneWidget);
    },
  );

  group(
    'Given five of sixteen agents at work, two of the sixteen over 150k, on a server that can compact first,',
    () {
      final chats = PauseStepsPage.twoLarge(PauseStepsPage.running);

      testWidgets(
        'when Pause all is clicked, '
        'then its sheet asks, saying it takes 16 agents in 8 chats, 5 at work, with its two switches, Cancel and Pause all, and nothing has paused (handbrake/p2 C).',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);

          expect(sheetWords(tester), [
            'Pause all',
            '16 agents in 8 chats',
            '5 are at work. Each finishes its current step, within a minute.',
            'Resume automatically after a restart',
            'When off, they wait for Resume all.',
            'Compact large contexts first',
            'For a pause of over an hour. Adds up to 2 minutes.',
            'Cancel',
            'Pause all',
          ]);
          expect(backend.pauseAlls, isEmpty);
        },
      );

      testWidgets(
        'when Pause all is clicked, '
        'then the switch to resume after a restart reads on, and the one to compact first off.',
        (tester) async {
          await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);

          expect(
            (
              resumes: resumesReadsOn(tester),
              compacts: compactsReadsOn(tester),
            ),
            (resumes: true, compacts: false),
          );
        },
      );

      testWidgets(
        'when Pause all is clicked, '
        'then all sixteen faces stand lit, as none has stopped, with no row and no bar yet.',
        (tester) async {
          await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);

          expect(litFaces(tester), hasLength(16));
          expect(find.byType(AtWorkRow), findsNothing);
          expect(
            find.descendant(of: pausingSheet, matching: find.byType(ShareBar)),
            findsNothing,
          );
        },
      );

      testWidgets(
        "when Pause all is clicked and then the sheet's own, "
        'then the server is asked once, to compact nobody, and the sheet goes on to Pausing all, eleven of sixteen stopped.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await click(tester, sheetButton('Pause all'));

          expect(backend.pauseAlls, [false]);
          expect(backend.pauseAllsCompactFirst, [false]);
          expect(sheetWords(tester).take(3), [
            'Pausing all',
            '11 of 16 stopped',
            'Each finishes its current step, by 18:43 at the latest.',
          ]);
          expect(onSheet('Pause now'), findsNothing);
        },
      );

      testWidgets(
        'when Pause all is clicked, compacting first turned on and the sheet pulled, '
        'then the server is asked once, to compact first, and the sheet says no time, only that those over 150k compact, then stop (handbrake/p2 C).',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await click(tester, compactsSwitch);
          await click(tester, sheetButton('Pause all'));

          expect(backend.pauseAlls, [false]);
          expect(backend.pauseAllsCompactFirst, [true]);
          expect(sheetWords(tester).take(3), [
            'Pausing all',
            '10 of 16 stopped',
            'Each finishes its current step. Those over 150k compact, then '
                'stop.',
          ]);
        },
      );

      testWidgets(
        "when Pause all is pulled to compact first and Search's coordinator, over 150k at rest, compacts, "
        'then its row says Compacting, and Pause now stands past Cancel.',
        (tester) async {
          await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await click(tester, compactsSwitch);
          await click(tester, sheetButton('Pause all'));

          expect(
            atWorkRows(tester).first,
            startsWith('Search | Compacting | '),
          );
          expect(
            tester.getCenter(sheetButton('Pause now')).dx,
            greaterThan(tester.getCenter(sheetButton('Cancel')).dx),
          );
        },
      );

      testWidgets(
        'when Pause all is pulled to compact first and Pause now is clicked, '
        'then the server is asked to pause now, and the sheet stands at All paused.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await click(tester, compactsSwitch);
          await click(tester, sheetButton('Pause all'));
          await click(tester, sheetButton('Pause now'));

          expect(backend.pauseAlls, [false, true]);
          expect(onSheet('All paused'), findsOneWidget);
          expect(countOnSheet(tester), '16 of 16 stopped');
        },
      );

      testWidgets(
        'when Pause all is pulled to compact first and Pause now is clicked on a server that has stopped none yet, '
        'then the sheet says by when each stops, still counting those that had, and Pause now is off.',
        (tester) async {
          await showOnDesktop(tester, chats, backend: LatePauseNow.new);

          await clickPauseAll(tester);
          await click(tester, compactsSwitch);
          await click(tester, sheetButton('Pause all'));
          await click(tester, sheetButton('Pause now'));

          expect(onSheet('Each stops by 18:43 at the latest.'), findsOneWidget);
          expect(countOnSheet(tester), '10 of 16 stopped');
          expect(
            tester.widget<Button>(sheetButton('Pause now')).onPressed,
            isNull,
          );
        },
      );

      testWidgets(
        'when Pause all is pulled to compact first and your phone presses Pause now, '
        'then the sheet says by when each stops, and its own Pause now is off.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: LatePauseNow.new,
          );

          await clickPauseAll(tester);
          await click(tester, compactsSwitch);
          await click(tester, sheetButton('Pause all'));
          await backend.pauseAll(now: true);
          await settle(tester);

          expect(onSheet('Each stops by 18:43 at the latest.'), findsOneWidget);
          expect(
            tester.widget<Button>(sheetButton('Pause now')).onPressed,
            isNull,
          );
        },
      );

      testWidgets(
        'when Pause all is held its whole second, '
        'then the server is asked at once, to compact nobody, with nothing asked first (handbrake/p2 C).',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await pullHold(tester, holdButton('Pause all'));

          expect(backend.pauseAlls, [false]);
          expect(backend.pauseAllsCompactFirst, [false]);
          expect(onSheet('Pausing all'), findsOneWidget);
          expect(compactsSwitch, findsNothing);
        },
      );

      testWidgets('when Pause all is clicked, '
          'then its button goes on saying Pause all, with no Hold to pause.', (
        tester,
      ) async {
        await showOnDesktop(tester, chats, backend: PauseStepsPage.compacting);
        final button = holdButton('Pause all');

        await tester.tap(button);
        await tester.pump();

        expect(holdSays(tester, button), 'Pause all');
      });

      testWidgets('when Pause all is clicked and then Cancel, '
          'then the sheet goes, and the server was asked for nothing.', (
        tester,
      ) async {
        final backend = await showOnDesktop(
          tester,
          chats,
          backend: PauseStepsPage.compacting,
        );

        await clickPauseAll(tester);
        await click(tester, sheetButton('Cancel'));

        expect(pausingSheet, findsNothing);
        expect(backend.pauseAlls, isEmpty);
        expect(backend.resumeAlls, 0);
      });

      testWidgets('when Pause all is clicked and Escape pressed, '
          'then the sheet goes, and the server was asked for nothing.', (
        tester,
      ) async {
        final backend = await showOnDesktop(
          tester,
          chats,
          backend: PauseStepsPage.compacting,
        );

        await clickPauseAll(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.escape);
        await opens(tester);

        expect(pausingSheet, findsNothing);
        expect(backend.pauseAlls, isEmpty);
        expect(backend.resumeAlls, 0);
      });

      testWidgets(
        'when Pause all is asked, both switches turned, the sheet cancelled and Pause all clicked again, '
        'then compacting first is off again, and resuming after a restart as it was left (handbrake/p2 C, p3 A).',
        (tester) async {
          await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await click(tester, compactsSwitch);
          await click(tester, resumesSwitch);
          final turned = (
            resumes: resumesReadsOn(tester),
            compacts: compactsReadsOn(tester),
          );
          await click(tester, sheetButton('Cancel'));
          await clickPauseAll(tester);

          expect(turned, (resumes: false, compacts: true));
          expect(
            (
              resumes: resumesReadsOn(tester),
              compacts: compactsReadsOn(tester),
            ),
            (resumes: false, compacts: false),
          );
        },
      );

      testWidgets(
        "when Pause all is clicked and Retry fix's tester ends its turn as it asks, "
        'then the sheet says 4 are at work, still of 16 agents.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await tellRow(
            tester,
            backend,
            const ChatId(31),
            (chat) => chat.copyWith(state: AgentState.idle, word: 'idle'),
          );
          await opens(tester);

          expect(onSheet('16 agents in 8 chats'), findsOneWidget);
          expect(
            onSheet(
              '4 are at work. Each finishes its current step, within a '
              'minute.',
            ),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Pause all is clicked and Retry fix's tester is paused by itself as it asks, "
        'then the sheet says it takes 15 agents, its face gone.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await tellRow(
            tester,
            backend,
            const ChatId(31),
            (chat) => chat.copyWith(
              state: AgentState.idle,
              agentId: null,
              pausedAt: PauseStepsPage.drawnAt,
            ),
          );
          await opens(tester);

          expect(onSheet('15 agents in 8 chats'), findsOneWidget);
          expect(faceNamed('tester · Retry fix'), findsNothing);
        },
      );

      testWidgets(
        'when Pause all is clicked and pulled on another device as it asks, '
        'then the sheet goes on to Pausing all, eleven of sixteen stopped, asking no more.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await backend.pauseAll();
          await opens(tester);

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '11 of 16 stopped');
          expect(compactsSwitch, findsNothing);
        },
      );

      testWidgets(
        "when Pause all is clicked, Retry fix's push waits for your Allow? as it asks and the sheet is pulled, "
        'then the sheet goes, what waits on you shows, and nothing has paused.',
        (tester) async {
          final backend = await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );

          await clickPauseAll(tester);
          await tellRow(
            tester,
            backend,
            ChatState.retryFix.id,
            (chat) => chat.copyWith(approvals: ChatState.retryFix.approvals),
          );
          await click(tester, sheetButton('Pause all'));

          expect(pausingSheet, findsNothing);
          expect(pauseWaits, findsOneWidget);
          expect(backend.pauseAlls, isEmpty);
        },
      );

      testWidgets('when a screen reader taps Pause all, '
          'then its sheet asks, and nothing has paused.', (tester) async {
        final backend = await showOnDesktop(
          tester,
          chats,
          backend: PauseStepsPage.compacting,
        );

        tester.semantics.tap(find.semantics.byLabel('Pause all'));
        await opens(tester);

        expect(onSheet('16 agents in 8 chats'), findsOneWidget);
        expect(backend.pauseAlls, isEmpty);
      });

      testWidgets(
        'when the sheet is pulled and half a short motion passes, '
        'then the switch to compact first is folding away, as the count and its bar come.',
        (tester) async {
          await showOnDesktop(
            tester,
            chats,
            backend: PauseStepsPage.compacting,
          );
          await clickPauseAll(tester);
          final whole = opacityOf(tester, compactsSwitch);

          await tester.tap(sheetButton('Pause all'));
          await tester.pump();
          await tester.pump(midMotion);

          final folding = opacityOf(tester, compactsSwitch);
          final coming = opacityOf(
            tester,
            find.descendant(of: pausingSheet, matching: find.byType(ShareBar)),
          );
          expect(whole, 1);
          expect(folding, allOf(greaterThan(0), lessThan(1)));
          expect(coming, allOf(greaterThan(0), lessThan(1)));
        },
      );
    },
  );

  testWidgets(
    'Given reduced motion and five of sixteen agents at work, Pause all clicked, '
    'when the sheet is pulled and two frames pass, '
    'then the switch to compact first is gone at once.',
    (tester) async {
      setReducedMotion(tester);
      await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: PauseStepsPage.compacting,
      );
      await clickPauseAll(tester);

      await tester.tap(sheetButton('Pause all'));
      await tester.pump();
      await tester.pump();

      expect(compactsSwitch, findsNothing);
    },
  );

  testWidgets('Given every agent at rest, on a server that can compact first, '
      'when Pause all is clicked, '
      'then the sheet says none is at work now.', (tester) async {
    await showOnDesktop(
      tester,
      PauseStepsPage.atRest,
      backend: PauseStepsPage.compacting,
    );

    await clickPauseAll(tester);

    expect(onSheet('None is at work now.'), findsOneWidget);
  });

  testWidgets(
    "Given Retry fix's tester alone at work, on a server that can compact first, "
    'when Pause all is clicked, '
    'then the sheet says that one is, and finishes its current step.',
    (tester) async {
      await showOnDesktop(tester, [
        for (final chat in PauseStepsPage.running)
          chat.id == const ChatId(31)
              ? chat
              : chat.copyWith(state: AgentState.idle, word: 'idle'),
      ], backend: PauseStepsPage.compacting);

      await clickPauseAll(tester);

      expect(
        onSheet('1 is at work. It finishes its current step, within a minute.'),
        findsOneWidget,
      );
    },
  );

  testWidgets(
    "Given Retry fix's push waiting for your Allow?, on a server that can compact first, "
    'when Pause all is clicked, '
    'then what waits on you shows, as for the hold, and nothing is asked.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseAllPage.blocked,
        backend: PauseStepsPage.compacting,
      );

      await clickPauseAll(tester);

      expect(pauseWaits, findsOneWidget);
      expect(pausingSheet, findsNothing);
      expect(backend.pauseAlls, isEmpty);
    },
  );

  testWidgets(
    'Given five of sixteen agents at work, on a server that stops each at its step and can\'t compact first, '
    'when Pause all is clicked, '
    'then its sheet asks with the switch to resume after a restart alone.',
    (tester) async {
      await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: PauseStepsPage.backend,
      );

      await clickPauseAll(tester);

      expect(onSheet('16 agents in 8 chats'), findsOneWidget);
      expect(resumesSwitch, findsOneWidget);
      expect(compactsSwitch, findsNothing);
    },
  );

  testWidgets(
    'Given five of sixteen agents at work, on a server that waits for each turn\'s end, '
    'when Pause all is clicked, '
    'then it says Hold to pause, and no sheet opens.',
    (tester) async {
      await showOnDesktop(
        tester,
        PauseAllPage.running,
        backend: PauseAllPage.backend,
      );
      final button = holdButton('Pause all');

      await tester.tap(button);
      await tester.pump();

      expect(holdSays(tester, button), 'Hold to pause');
      expect(pausingSheet, findsNothing);
    },
  );

  testWidgets(
    "Given five of sixteen agents at work, on a server that hasn't answered Pause all yet, "
    'when Pause all is held its whole second and let go, '
    'then the server is asked once, and no sheet asks.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: Unanswered.new,
      );

      await pullHold(tester, holdButton('Pause all'));

      expect(backend.pauseAlls, [false]);
      expect(pausingSheet, findsNothing);
    },
  );

  testWidgets(
    'Given Design pages interrupted at capacity, on a server that can compact first, '
    'when Pause all is clicked, '
    'then its sheet asks, with no list of the interrupted.',
    (tester) async {
      await showOnDesktop(tester, [
        for (final chat in PauseStepsPage.running)
          chat.id == ChatState.designPages.id
              ? chat.copyWith(
                  interruption: Interruption(
                    cause: InterruptionCause.capacity,
                    since: PauseStepsPage.reads(60),
                    nextTryAt: PauseStepsPage.drawnAt.add(
                      const Duration(minutes: 9),
                    ),
                  ),
                )
              : chat,
      ], backend: PauseStepsPage.compacting);

      await clickPauseAll(tester);

      expect(onSheet('16 agents in 8 chats'), findsOneWidget);
      expect(onSheet('Interrupted'), findsNothing);
    },
  );

  testWidgets(
    'Given Design pages the only agent, Pause all clicked, on a server that can compact first, '
    'when it is paused by itself as the sheet asks, '
    'then the sheet goes, with nothing asked of the server.',
    (tester) async {
      final backend = await showOnDesktop(tester, [
        for (final chat in PauseStepsPage.running)
          if (chat.id == ChatState.designPages.id) chat,
      ], backend: PauseStepsPage.compacting);
      await clickPauseAll(tester);

      await tellRow(
        tester,
        backend,
        ChatState.designPages.id,
        (chat) => chat.copyWith(
          state: AgentState.idle,
          agentId: null,
          pausedAt: PauseStepsPage.drawnAt,
        ),
      );
      await opens(tester);

      expect(pausingSheet, findsNothing);
      expect(backend.pauseAlls, isEmpty);
    },
  );

  testWidgets(
    'Given Design pages the only agent that runs and Home paused by itself, Pause all clicked, on a server that can compact first, '
    'when a return brings Home back as the sheet asks, '
    'then the sheet still asks, about Design pages alone.',
    (tester) async {
      final backend = await showOnDesktop(tester, [
        for (final chat in PauseStepsPage.running)
          if (chat.id == ChatState.designPages.id)
            chat
          else if (chat.id == ChatState.home.id)
            chat.copyWith(
              state: AgentState.idle,
              agentId: null,
              pausedAt: PauseStepsPage.drawnAt,
            ),
      ], backend: PauseStepsPage.compacting);
      await clickPauseAll(tester);

      backend.pauseAllTold = PauseStepsPage.toldCompacts.bringing([
        ChatState.home.id,
      ]);
      await tellRow(
        tester,
        backend,
        ChatState.home.id,
        (chat) => chat.copyWith(resuming: true),
      );
      await settle(tester);

      expect(sheetButton('Pause all'), findsOneWidget);
      expect(onSheet('1 agent in 1 chat'), findsOneWidget);
    },
  );

  testWidgets(
    'Given sixteen agents paused by a Pause all this app saw, on a server that can compact first, '
    'when the server tells another pull, which compacts first, five of them at work again, '
    "then the bar counts eleven of sixteen stopped, not the last pull's sixteen.",
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.paused,
        backend: PauseStepsPage.compacting,
      );

      backend.pauseAllTold = PauseStepsPage.toldCompacts.pausing(
        stopsBy: null,
        compactFirst: true,
      );
      backend.chats = [
        for (final chat in PauseStepsPage.running)
          chat.state == AgentState.working
              ? chat.copyWith(pausing: true, inPauseAll: true)
              : PauseStepsPage.paused.firstWhere(
                  (paused) => paused.id == chat.id,
                ),
      ];
      await deliver(tester);

      expect(barSays('Pausing · 11 of 16 stopped'), findsOneWidget);
    },
  );

  testWidgets(
    'Given five of sixteen agents at work and a server no Pause all reaches, Pause all clicked, '
    'when the sheet is pulled, '
    'then it asks again, and the failure is reported.',
    (tester) async {
      final backend = await showOnDesktop(
        tester,
        PauseStepsPage.running,
        backend: OutOfReach.new,
      );
      await clickPauseAll(tester);

      await click(tester, sheetButton('Pause all'));

      final reported = tester.takeException();
      expect(reported, isA<Exception>());
      expect(reported, isNot(isA<Refused>()));
      expect(backend.pauseAlls, [false]);
      expect(onSheet('16 agents in 8 chats'), findsOneWidget);
      expect(
        tester.widget<Button>(sheetButton('Pause all')).onPressed,
        isNotNull,
      );
    },
  );
}
