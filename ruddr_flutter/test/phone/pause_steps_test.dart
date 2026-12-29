import 'package:clock/clock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/shell/pause_steps.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';

import '../shell/pause_all_asks_test.dart' show AnswersFirst;
import '../support/app.dart';
import '../support/fixtures.dart' show ChatState;
import '../support/keys.dart' show tipSays;
import '../support/machine.dart' show inMachinePanel, onFoot, openMachineSheet;
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_steps.dart';
import '../support/pause_steps_fixtures.dart';
import '../support/phone.dart';
import '../support/semantics.dart' show heardOf;

// Pause all's sheet on the phone, on a server that stops each agent at its
// step (A489; design page 119, `#phone-a` and `#phone-go`): the desktop's
// sheet, word for word, pulled at the machine's sheet's foot, each face's
// name at a tap.

/// Starts the app on a phone [size] large on [chats], on [backend], and
/// holds Pause all at the machine's sheet's foot for its whole second.
Future<T> pullOnPhone<T extends FakeBackend>(
  WidgetTester tester,
  List<Chat> chats, {
  required Size size,
  required T Function(List<Chat> chats, Clock clock) backend,
}) async {
  setWindowSize(tester, size);
  final made = await showSteps(tester, chats, backend: backend);
  await openMachineSheet(tester);
  await pullHold(
    tester,
    inMachinePanel(holdButton('Pause all')),
    kind: PointerDeviceKind.touch,
  );
  return made;
}

/// Starts the phone's app at [size] on [chats], on a server that can compact
/// first, and taps Pause all at the machine's sheet's foot.
Future<FakeBackend> tapPauseAll(
  WidgetTester tester,
  List<Chat> chats, {
  required Size size,
}) async {
  setWindowSize(tester, size);
  final backend = await showSteps(
    tester,
    chats,
    backend: PauseStepsPage.compacting,
  );
  await openMachineSheet(tester);
  await tester.tap(inMachinePanel(holdButton('Pause all')));
  await settle(tester);
  return backend;
}

/// Whether what reads [words] on the sheet stands whole on one line.
bool onOneLine(WidgetTester tester, String words) {
  final drawn = tester.renderObject<RenderParagraph>(
    find.descendant(of: onSheet(words), matching: find.byType(RichText)),
  );
  return drawn.getMaxIntrinsicWidth(double.infinity) <= drawn.size.width;
}

void main() {
  group(
    'Given the phone, five of sixteen agents at work at 18:42, on a server that stops each at its step,',
    () {
      testWidgets(
        "when Pause all is held its whole second at the machine's sheet's foot, "
        "then its sheet says the desktop's words: eleven of sixteen stopped, each by 18:43 at the latest, and a row for each at work.",
        (tester) async {
          await pullOnPhone(
            tester,
            PauseStepsPage.running,
            size: phoneDrawing,
            backend: PauseStepsPage.backend,
          );

          expect(onSheet('Pausing all'), findsOneWidget);
          expect(countOnSheet(tester), '11 of 16 stopped');
          expect(
            onSheet('Each finishes its current step, by 18:43 at the latest.'),
            findsOneWidget,
          );
          expect(atWorkRows(tester), [
            'prototyper · Search | flutter test test/search | 24 s',
            'implementer · Contagens | Thinking | 3 s',
            'reviewer · Contagens | count_page.dart | lib | 2 s',
            'triager · Triage | gh issue list --label bug | 5 s',
            'tester · Retry fix | dart test | 41 s',
          ]);
        },
      );

      testWidgets(
        "when Pause all is held and Retry fix's tester's face is tapped, "
        'then its name shows, with its chat.',
        (tester) async {
          await pullOnPhone(
            tester,
            PauseStepsPage.running,
            size: phoneDrawing,
            backend: PauseStepsPage.backend,
          );

          await tester.tap(faceNamed('tester · Retry fix'));
          await tester.pump(motionLimit);

          expect(
            tipSays(faceNamed('tester · Retry fix'), 'tester · Retry fix'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when Pause all is held and the count goes back on the wire for a moment, '
        "then the sheet and the foot still count eleven of sixteen.",
        (tester) async {
          final backend = await pullOnPhone(
            tester,
            PauseStepsPage.running,
            size: phoneDrawing,
            backend: PauseStepsPage.backend,
          );

          await tellRow(
            tester,
            backend,
            ChatState.home.id,
            (chat) => chat.copyWith(
              pausedAt: null,
              pausing: true,
              state: AgentState.working,
            ),
          );

          expect(countOnSheet(tester), '11 of 16 stopped');
          expect(
            onFoot(find.text('Pausing · 11 of 16 stopped')),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Pause all is held, every agent stops, the sheet is closed and the foot's Paused tapped, "
        'then the sheet opens again at All paused.',
        (tester) async {
          final backend = await pullOnPhone(
            tester,
            PauseStepsPage.running,
            size: phoneDrawing,
            backend: PauseStepsPage.backend,
          );
          backend.turnsEnd();
          await deliver(tester);
          await settle(tester);
          await tester.tap(onSheet('Close'));
          await settle(tester);

          await tester.tap(
            onFoot(find.text('Paused at 18:42 · 16 agents in 8 chats')),
          );
          await settle(tester);

          expect(onSheet('All paused'), findsOneWidget);
          expect(
            onSheet('Every session is kept, and nothing is running.'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when Pause all is held, every agent stops and the sheet's Resume all is held, "
        'then the sheet goes on to Coming back.',
        (tester) async {
          final backend = await pullOnPhone(
            tester,
            PauseStepsPage.running,
            size: phoneDrawing,
            backend: LateReturn.new,
          );
          backend.turnsEnd();
          await deliver(tester);
          await settle(tester);

          await pullHold(
            tester,
            find.descendant(
              of: pausingSheet,
              matching: holdButton('Resume all'),
            ),
            kind: PointerDeviceKind.touch,
          );
          await settle(tester);

          expect(onSheet('Coming back'), findsOneWidget);
          expect(countOnSheet(tester), '0 of 16 back');
        },
      );

      testWidgets('when Pause all is held and the switch turned off, '
          'then it reads off, and the server is asked so once.', (
        tester,
      ) async {
        final backend = await pullOnPhone(
          tester,
          PauseStepsPage.running,
          size: phoneDrawing,
          backend: PauseStepsPage.backend,
        );

        await tester.tap(resumesSwitch);
        await tester.pump(motionLimit);

        expect(resumesReadsOn(tester), isFalse);
        expect(backend.resumesAfterRestartAsks, [false]);
      });
    },
  );

  group(
    'Given the narrowest phone, five of sixteen agents at work, on a server that can compact first,',
    () {
      testWidgets(
        "when Pause all is tapped at the machine's sheet's foot, "
        "then that sheet goes, and its own asks in the desktop's words, nothing paused (handbrake/p2 C).",
        (tester) async {
          final backend = await tapPauseAll(
            tester,
            PauseStepsPage.running,
            size: narrowPhone,
          );

          expect(find.byType(MachinePanel), findsNothing);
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
        "when Pause all is tapped at the machine's sheet's foot, "
        "then each switch's name and its legend stand whole on one line (handbrake/p3).",
        (tester) async {
          await tapPauseAll(tester, PauseStepsPage.running, size: narrowPhone);

          expect([
            for (final words in [
              ResumesAfterRestart.label,
              ResumesAfterRestart.note,
              CompactsFirst.label,
              CompactsFirst.note,
            ])
              if (!onOneLine(tester, words)) words,
          ], isEmpty);
        },
      );

      testWidgets(
        "when Pause all is tapped, compacting first turned on and the sheet's Pause all tapped, "
        'then the server is asked once, to compact first, and the sheet has Pause now.',
        (tester) async {
          final backend = await tapPauseAll(
            tester,
            PauseStepsPage.running,
            size: narrowPhone,
          );

          await tester.tap(compactsSwitch);
          await tester.pump(motionLimit);
          await tester.tap(sheetButton('Pause all'));
          await settle(tester);

          expect(backend.pauseAllsCompactFirst, [true]);
          expect(sheetButton('Pause now'), findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given the phone, 47 agents in 16 chats, six at work, on a server that stops each at its step, '
    "when Pause all is held its whole second at the machine's sheet's foot, "
    "then every face stands inside the sheet, apart from the others, each switch's line is whole on one, and Cancel stands on the screen.",
    (tester) async {
      await pullOnPhone(
        tester,
        PauseStepsPage.many,
        size: phoneDrawing,
        backend: PauseStepsPage.backend,
      );

      final sheet = tester.getRect(pausingSheet);
      final faces = [
        for (final name in faceNames(tester)) tester.getRect(faceNamed(name)),
      ];
      expect(faces, hasLength(47));
      expect(
        faces.every(
          (face) => sheet.left < face.left && face.right < sheet.right,
        ),
        isTrue,
      );
      expect([
        for (final (at, face) in faces.indexed)
          for (final other in faces.skip(at + 1))
            if (face.overlaps(other)) (face, other),
      ], isEmpty);
      expect(countOnSheet(tester), '41 of 47 stopped');
      expect(find.byType(AtWorkRow), findsNWidgets(6));
      expect(onOneLine(tester, ResumesAfterRestart.label), isTrue);
      expect(onOneLine(tester, ResumesAfterRestart.note), isTrue);
      expect(
        (Offset.zero & phoneDrawing).contains(
          tester.getBottomRight(onSheet('Cancel')),
        ),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given the narrowest phone, 47 agents in 16 chats, six at work, on a server that stops each at its step, '
    "when Pause all is held its whole second at the machine's sheet's foot, "
    'then the switch and Cancel stand whole on the screen under the faces and their rows, which scroll.',
    (tester) async {
      await pullOnPhone(
        tester,
        PauseStepsPage.many,
        size: narrowPhone,
        backend: PauseStepsPage.backend,
      );

      final rows = find.descendant(
        of: pausingSheet,
        matching: find.byType(Scrollable),
      );
      final screen = Offset.zero & narrowPhone;
      final toggle = tester.getRect(resumesSwitch);
      expect(tester.takeException(), isNull);
      expect(tester.getRect(rows).bottom, lessThanOrEqualTo(toggle.top));
      expect(toggle.bottom, lessThan(tester.getRect(onSheet('Cancel')).top));
      expect(screen.contains(tester.getBottomRight(onSheet('Cancel'))), isTrue);
      expect(onOneLine(tester, ResumesAfterRestart.label), isTrue);
    },
  );

  testWidgets(
    "Given the phone, sixteen agents, Home's exited with its terminal listed still and the others at rest, "
    "when Pause all is tapped at the machine's sheet's foot, "
    'then its sheet asks about the fifteen it will stop.',
    (tester) async {
      await tapPauseAll(tester, [
        for (final chat in PauseStepsPage.atRest)
          chat.id == ChatState.home.id ? exited(chat) : chat,
      ], size: phoneDrawing);

      expect(onSheet('15 agents in 7 chats'), findsOneWidget);
    },
  );

  testWidgets(
    "Given the phone, sixteen agents, Home's exited with its terminal listed still and the others at rest, "
    "when the machine's sheet opens, "
    'then its Pause all says fifteen agents.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      await showSteps(tester, [
        for (final chat in PauseStepsPage.atRest)
          chat.id == ChatState.home.id ? exited(chat) : chat,
      ], backend: PauseStepsPage.backend);

      await openMachineSheet(tester);

      expect(
        tester
            .widget<HoldButton>(inMachinePanel(holdButton('Pause all')))
            .detail,
        '· 15 agents',
      );
    },
  );

  testWidgets(
    'Given the phone, sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, '
    "when the machine's sheet opens and its Pause all is tapped, "
    'then it said sixteen agents, and its sheet asks about all sixteen.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      final backend = await showSteps(
        tester,
        PauseStepsPage.paused,
        backend: LateReturn.new,
      );
      await backend.resumeAll();
      backend.joins(PauseStepsPage.paused);
      await settle(tester);

      await openMachineSheet(tester);
      final said = tester
          .widget<HoldButton>(inMachinePanel(holdButton('Pause all')))
          .detail;
      await tester.tap(inMachinePanel(holdButton('Pause all')));
      await settle(tester);

      expect(said, '· 16 agents');
      expect(onSheet('16 agents in 8 chats'), findsOneWidget);
    },
  );

  group(
    "Given the phone, sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, Pause all tapped at the machine's sheet's foot and its sheet asking,",
    () {
      final paused = PauseStepsPage.paused;
      final all = {for (final chat in paused) chat.id};

      /// Resumes all of [paused], the terminals of [joined] joined since, and
      /// taps Pause all.
      Future<LateReturn> showAsking(
        WidgetTester tester, {
        required List<Chat> paused,
        required Set<ChatId> joined,
      }) async {
        setWindowSize(tester, phoneDrawing);
        final backend = await showSteps(
          tester,
          paused,
          backend: LateReturn.new,
        );
        await backend.resumeAll();
        backend.chats = returnedOf(paused, back: joined);
        await settle(tester);
        await openMachineSheet(tester);
        await tester.tap(inMachinePanel(holdButton('Pause all')));
        await settle(tester);
        return backend;
      }

      testWidgets('when the last of them reports, '
          'then the sheet still asks about all sixteen.', (tester) async {
        final backend = await showAsking(tester, paused: paused, joined: all);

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
          final backend = await showAsking(tester, paused: paused, joined: all);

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
          final backend = await showAsking(tester, paused: paused, joined: all);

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
        'when the last of them reports and Cancel is tapped, '
        'then its sheet goes, the server asked to pause nobody, nor to resume anyone again.',
        (tester) async {
          final backend = await showAsking(tester, paused: paused, joined: all);

          backend.pauseAllTold = PauseStepsPage.told.bringing(const []);
          await deliver(tester);
          await settle(tester);
          await tester.tap(sheetButton('Cancel'));
          await settle(tester);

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
          await showAsking(tester, paused: paused, joined: all);

          await tester.tap(sheetButton('Pause all'));
          await settle(tester);

          expect(onSheet('All paused'), findsOneWidget);
          expect(countOnSheet(tester), '16 of 16 stopped');
        },
      );
    },
  );

  testWidgets(
    "Given the phone, sixteen agents that Resume all brings back, each in its new terminal, none having reported yet, and Pause all held at the machine's sheet's foot, its sheet open, "
    "when Home's agent starts coming back once more, that return ends, and only then the server tells that every agent has stopped, "
    'then the sheet stands at All paused, sixteen of sixteen stopped.',
    (tester) async {
      final paused = PauseStepsPage.paused;
      final all = {for (final chat in paused) chat.id};
      setWindowSize(tester, phoneDrawing);
      final backend = await showSteps(
        tester,
        paused,
        backend: AnswersFirst.new,
      );
      await backend.resumeAll();
      backend.joins(paused);
      await settle(tester);
      await openMachineSheet(tester);
      await pullHold(
        tester,
        inMachinePanel(holdButton('Pause all')),
        kind: PointerDeviceKind.touch,
      );
      await settle(tester);

      backend.comeBack(paused, back: all.difference({ChatState.home.id}));
      await deliver(tester);
      await settle(tester);
      backend.comeBack(paused, back: all);
      await deliver(tester);
      await settle(tester);
      await backend.tellsAllStopped();
      await deliver(tester);
      await settle(tester);

      expect(onSheet('All paused'), findsOneWidget);
      expect(countOnSheet(tester), '16 of 16 stopped');
    },
  );

  testWidgets(
    "Given the phone, every agent at rest, Pause all tapped and its sheet asking about sixteen, "
    "when Home's agent exits, "
    'then the sheet asks about fifteen.',
    (tester) async {
      final backend = await tapPauseAll(
        tester,
        PauseStepsPage.atRest,
        size: phoneDrawing,
      );

      await tellRow(tester, backend, ChatState.home.id, exited);
      await settle(tester);

      expect(onSheet('15 agents in 7 chats'), findsOneWidget);
    },
  );

  testWidgets(
    "Given every agent at rest on the phone, "
    "when the machine's sheet opens, "
    'then a screen reader hears how long to hold Pause all with Pause all, at its foot (A629).',
    (tester) async {
      final reader = tester.ensureSemantics();
      setWindowSize(tester, phoneDrawing);
      await showSteps(
        tester,
        PauseStepsPage.atRest,
        backend: PauseStepsPage.compacting,
      );

      await openMachineSheet(tester);

      expect(
        heardOf(tester, inMachinePanel(find.text('Pause all'))).tip,
        'Hold for a second to pause every agent',
      );
      reader.dispose();
    },
  );

  testWidgets(
    'Given every agent paused by Pause all on the phone, '
    "when the foot's line is tapped and Pause all's sheet opens, "
    'then a screen reader hears how long to hold Resume all with Resume all (A629).',
    (tester) async {
      final reader = tester.ensureSemantics();
      setWindowSize(tester, phoneDrawing);
      await showSteps(tester, PauseStepsPage.paused, backend: LateReturn.new);
      // The foot's line folds open first.
      await settle(tester);

      await tester.tap(
        onFoot(find.text('Paused at 18:42 · 16 agents in 8 chats')),
      );
      await settle(tester);

      expect(heardOf(tester, onSheet('Resume all')), (
        name: 'Resume all',
        tip: 'Hold for a second to resume every agent',
        off: false,
      ));
      reader.dispose();
    },
  );

  testWidgets(
    'Given the phone, every agent paused by Pause all, its sheet open, '
    'when the PC restarts at 18:51 and the server lets go of the first alone, all sixteen named already, '
    'then the sheet counts none of sixteen back.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      final backend = await showSteps(
        tester,
        PauseStepsPage.paused,
        backend: LateReturn.new,
      );
      // The foot's line folds open first.
      await settle(tester);
      await tester.tap(
        onFoot(find.text('Paused at 18:42 · 16 agents in 8 chats')),
      );
      await settle(tester);

      backend.restarts(PauseStepsPage.restartedAt);
      await tellRow(
        tester,
        backend,
        ChatState.home.id,
        (chat) => chat.copyWith(inPauseAll: false, resuming: true),
      );
      await settle(tester);

      expect(countOnSheet(tester), '0 of 16 back');
    },
  );

  testWidgets(
    "Given the phone paired with a PC called Desk, every agent paused by Pause all, "
    'when the PC restarts at 18:51, seven agents are back and the foot\'s Resuming is tapped, '
    'then the sheet stands at Coming back, seven of sixteen, saying Desk restarted at 18:51.',
    (tester) async {
      setWindowSize(tester, phoneDrawing);
      final backend = await showSteps(
        tester,
        PauseStepsPage.paused,
        backend: LateReturn.new,
      );
      backend
        ..restarts(PauseStepsPage.restartedAt)
        ..comeBack(PauseStepsPage.paused, back: PauseStepsPage.back);
      await deliver(tester);
      await settle(tester);

      await tester.tap(onFoot(find.text('Resuming · 7 of 16 back')));
      await settle(tester);

      expect(onSheet('Coming back'), findsOneWidget);
      expect(countOnSheet(tester), '7 of 16 back');
      expect(
        onSheet('Desk restarted at 18:51. Each resumes where it stopped.'),
        findsOneWidget,
      );
    },
  );
}
