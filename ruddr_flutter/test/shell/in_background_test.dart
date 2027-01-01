import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart' show LiveLine;
import 'package:ruddr_flutter/src/shell/reopen.dart'
    show reopenArgs, startViewOf;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;

import '../support/app.dart';
import '../support/held_fixtures.dart';
import '../support/in_background.dart';
import '../support/key_stops.dart';
import '../support/keys.dart' show findTip;
import '../support/motion.dart';
import '../support/routines.dart' show headNamed, textsIn;
import '../support/semantics.dart';
import 'list_order_test.dart' show rowTexts;
import 'live_line_test.dart' show onLine;

// What runs under an agent, on the desktop (A765; design page 150, `#rest`,
// `#work` and `#open`): the lines at its thread's foot, its row in Chats, and
// the list a click on a line opens. The page's day is Friday 6 November 2026.

/// Release desk's row in Chats, by its first line.
const _deskRow = 'Release desk · kestrel';

/// Review drawings' row in Chats, by its first line.
const _drawingsRow = 'Review drawings · kestrel';

/// [count] of your messages, `Message 1` the oldest, a minute apart.
List<ThreadItem> _messages(int count) => [
  for (var n = 1; n <= count; n++)
    YourMessage(
      id: 'm$n',
      at: HeldPage.at(12, 0).add(Duration(minutes: n)),
      text: 'Message $n',
    ),
];

/// The subagent Review drawings' agent starts as another of its ends.
final _heads = HeldPage.subagent(
  'heads',
  'Find what each head of the pane says',
  seconds: 0,
);

/// Reads the thread a little up from its end, its foot still in view.
Future<void> _readALittleUp(WidgetTester tester) async {
  await tester.drag(find.byType(ThreadView), const Offset(0, 60));
  await tester.pump(motionLimit);
}

/// What [chat] turns into once [runs] run beside its turn.
Future<void> _runsNow(
  WidgetTester tester,
  FakeBackend backend,
  Chat chat,
  BackgroundRuns runs,
) => changeChat(
  tester,
  backend,
  chat.id,
  (chat) => chat.copyWith(background: runs),
);

/// [chat]'s agent starts a turn, on the step Reading the seventh.
Future<void> _turnStarts(WidgetTester tester, FakeBackend backend, Chat chat) =>
    changeChat(
      tester,
      backend,
      chat.id,
      (chat) => chat.copyWith(
        state: AgentState.working,
        word: 'working',
        machineAtWork: true,
        since: HeldPage.drawnAt,
        step: const StepWords('Reading the seventh'),
      ),
    );

void main() {
  readsSemantics();

  group(
    'Given Release desk open, its agent at rest with eight commands left running,',
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = HeldPage.desk(HeldPage.eight);
        backend = HeldPage.backend(desk);
      });

      testWidgets(
        'when its thread shows, '
        'then its foot says 8 commands running, with no face and no Stop, as no turn runs (held/p1 A).',
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);

          expect(footReads(tester), ['8 commands running']);
          expect(footFace, findsNothing);
          expect(footStop, findsNothing);
        },
      );

      testWidgets('when Chats shows, '
          "then its row says the foot's words (held/p1 A).", (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);

        expect(rowTexts(tester, _deskRow).last, '8 commands running');
      });

      testWidgets(
        'when seven of them report back, '
        "then the line says the last by its own words, since 12:26, and so does the chat's row (held/p1 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);

          await _runsNow(
            tester,
            backend,
            desk,
            BackgroundRuns([HeldPage.driveWatch]),
          );

          expect(footReads(tester), [
            'Tell me if drive C: falls under 30 GB',
            ' · since 12:26',
          ]);
          expect(
            rowTexts(tester, _deskRow).last,
            allOf(startsWith('Tell me if'), endsWith(' · since 12:26')),
          );
        },
      );

      testWidgets(
        'when you click its line, '
        'then In the background opens beside the chat, the commands in it, the newest first, each by its own words over since when it runs.',
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);

          await clickLine(tester, '8 commands running');

          expect(headNamed('In the background'), findsOneWidget);
          expect(textsIn(tester, heldPanel), [
            'Commands',
            'Tell me if drive C: falls under 30 GB',
            'Since 12:26',
            'Tell me if the PC runs short of memory',
            'Since 11:57',
            "Tell me once a week's limit reaches 70%",
            'Since yesterday 21:35',
            'Keep a copy of my scripts and notes out of /tmp, each hour',
            'Since yesterday 11:01',
            "Compact the team at each window's end until 10 November",
            'Since yesterday 11:01',
            'Clear our finished copies each hour, as you approved',
            'Since yesterday 11:01',
            'Keep the disk with room: clear stale test caches when under 40 GB',
            'Since yesterday 11:01',
            'Tell me once the build machines take a run again, asking once an hour',
            'Since yesterday 11:01',
          ]);
          expect(
            tester.getRect(heldPanel).left,
            greaterThanOrEqualTo(tester.getRect(find.byType(ThreadView)).right),
          );
        },
      );

      testWidgets('when you click its line, and click it again, '
          "then the list closes, as a door's does (A793).", (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);

        await clickLine(tester, '8 commands running');
        await clickLine(tester, '8 commands running');

        expect(heldPanel, findsNothing);
      });

      testWidgets(
        'when the keyboard goes from the newest message down to its line and you press Enter, '
        'then the list opens.',
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);

          await backToThread(tester);
          await pressOn(tester, LogicalKeyboardKey.arrowDown);
          await pressOn(tester, LogicalKeyboardKey.enter);

          expect(heldPanel, findsOneWidget);
        },
      );

      testWidgets('when a screen reader comes on its line, '
          'then it hears 8 commands running, which it can press.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: desk.id);

        final heard = heardAt(tester, lineOf('8 commands running'));

        expect((heard.name, heard.pressed), ('8 commands running', true));
      });

      testWidgets('when its list is open and seven of them report back, '
          'then the list holds the last alone.', (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);
        await clickLine(tester, '8 commands running');

        await _runsNow(
          tester,
          backend,
          desk,
          BackgroundRuns([HeldPage.driveWatch]),
        );
        await letHeld(tester);

        expect(textsIn(tester, heldPanel), [
          'Commands',
          'Tell me if drive C: falls under 30 GB',
          'Since 12:26',
        ]);
      });

      testWidgets('when its list is open and all of them report back, '
          'then the panel closes, and the foot says nothing.', (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);
        await clickLine(tester, '8 commands running');
        final opened = heldPanel.evaluate().length;

        await _runsNow(tester, backend, desk, BackgroundRuns.none);
        await letHeld(tester);

        expect(opened, 1);
        expect(find.byType(SidePanelView), findsNothing);
        expect(find.text('8 commands running'), findsNothing);
      });

      testWidgets('when a turn of its agent starts, '
          'then its step opens in over the line, with its face (held/p1 A).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: desk.id);

        await _turnStarts(tester, backend, desk);

        expect(footReads(tester), [
          'Reading the seventh…',
          '0 s',
          '8 commands running',
        ]);
        expect(footFace, findsOneWidget);
      });

      testWidgets(
        'when a turn of its agent starts, '
        'then the line stands where it stood, its step over it (held/p1 A).',
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);
          final stood = tester.getRect(lineOf('8 commands running'));

          await _turnStarts(tester, backend, desk);

          await letHeld(tester);

          final stands = tester.getRect(lineOf('8 commands running'));
          expect(stands, rectMoreOrLessEquals(stood, epsilon: .1));
          expect(tester.getRect(footFace).bottom, lessThan(stands.top));
        },
      );
    },
  );

  group(
    'Given Release desk open, its agent at rest with Tell me if drive C: falls under 30 GB alone left running, since 12:26,',
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = HeldPage.desk(BackgroundRuns([HeldPage.driveWatch]));
        backend = HeldPage.backend(desk);
      });

      testWidgets(
        'when its thread shows, '
        'then its foot says it by its own words, and since when (held/p1 A).',
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);

          expect(footReads(tester), [
            'Tell me if drive C: falls under 30 GB',
            ' · since 12:26',
          ]);
        },
      );

      testWidgets('when its thread shows, '
          "then its line's tip says those words whole.", (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);

        expect(
          find.ancestor(
            of: lineOf('Tell me if drive C: falls under 30 GB'),
            matching: findTip('Tell me if drive C: falls under 30 GB'),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    'Given Review drawings open, its agent at work on Listing the captures each review capture test takes for 6 minutes 16, two subagents of its own at work and three commands left running,',
    () {
      late FakeBackend backend;
      late Chat drawings;

      setUp(() {
        drawings = HeldPage.drawings(
          BackgroundRuns([HeldPage.map, HeldPage.styles, ...HeldPage.three]),
        );
        backend = HeldPage.backend(drawings, subagentsAt: HeldPage.twoAt);
      });

      testWidgets(
        "when its thread shows, "
        "then under its agent's step stand a line for each subagent, its kind, its task, its tokens and its time, and the commands' count (held/p2 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          expect(footReads(tester), [
            'Listing the captures each review capture test takes…',
            '6:16',
            'Explore',
            'Map the review pane as built',
            '36.6k · 15 s',
            'Explore',
            "Extract the viewer's styles",
            '33.5k · 14 s',
            '3 commands running',
          ]);
        },
      );

      testWidgets(
        'when its thread shows, '
        "then the subagents stand in, in line with the step's words, and the commands at the thread's start, under its face (held/p1 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          double leftOf(Finder finder) => tester.getRect(finder).left;
          final words = leftOf(lineOf('3 commands running'));
          expect(leftOf(lineOf('Explore').first), greaterThan(words));
          expect(
            leftOf(lineOf('Explore').last),
            leftOf(lineOf('Explore').first),
          );
          expect(
            words,
            moreOrLessEquals(leftOf(onLine('${HeldPage.step}…')), epsilon: 1),
          );
        },
      );

      testWidgets(
        'when Chats shows, '
        "then its row says its agent's own words, never a subagent's nor what it left running (held/p2 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          expect(
            rowTexts(tester, _drawingsRow).last,
            'Listing the captures each review capture test takes',
          );
        },
      );

      testWidgets('when two seconds pass, '
          "then each subagent's time has counted them.", (tester) async {
        await startOnHeld(tester, backend, chat: drawings.id);

        await tester.pump(const Duration(seconds: 2));
        await tester.pump();

        expect(lineOf('36.6k · 17 s'), findsOneWidget);
        expect(lineOf('33.5k · 16 s'), findsOneWidget);
      });

      testWidgets('when its server tells the first has used 41,200 tokens, '
          "then that one's line says 41.2k.", (tester) async {
        await startOnHeld(tester, backend, chat: drawings.id);

        backend.tellSubagents(drawings.id, {
          ...HeldPage.twoAt,
          'map': const (
            step: StepWords('Reading review_rows.dart'),
            tokens: 41200,
          ),
        });
        await deliver(tester);

        expect(lineOf('41.2k · 15 s'), findsOneWidget);
      });

      testWidgets(
        'when you click 3 commands running, '
        "then the list opens on both kinds, the subagents first, each over what it's at, then the commands, the newest first.",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          await clickLine(tester, '3 commands running');

          expect(textsIn(tester, heldPanel), [
            'Subagents',
            'Explore Map the review pane as built',
            '36.6k · 15 s',
            'Reading review_pane.dart',
            "Explore Extract the viewer's styles",
            '33.5k · 14 s',
            "Looking for the viewer's tokens",
            'Commands',
            "Take the review's captures at 1920",
            'Since 14:59',
            'Serve the page as I draw it',
            'Since 14:58',
            'Tell me when wake 336 comes',
            'Since 14:57',
          ]);
        },
      );

      testWidgets('when the first subagent ends, '
          'then its line folds away over the rest, within the motion limit.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: drawings.id);
        double height() => tester.getSize(find.byType(LiveLine)).height;
        final before = height();

        backend.chats = [
          for (final chat in backend.chats)
            if (chat.id == drawings.id)
              chat.copyWith(
                background: BackgroundRuns([
                  HeldPage.styles,
                  ...HeldPage.three,
                ]),
              )
            else
              chat,
        ];
        await deliver(tester);
        await tester.pump(midMotion);
        final folding = height();
        await tester.pump(motionLimit);
        await tester.pump();
        final after = height();

        expect(folding, inExclusiveRange(after, before));
        expect(linesRead(tester), [
          'Explore',
          "Extract the viewer's styles",
          '33.5k · 14 s',
          '3 commands running',
        ]);
      });

      testWidgets('when its agent starts a third, '
          'then its line opens in after the others, within the motion limit.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: drawings.id);
        double height() => tester.getSize(find.byType(LiveLine)).height;
        final before = height();

        backend.chats = [
          for (final chat in backend.chats)
            if (chat.id == drawings.id)
              chat.copyWith(
                background: BackgroundRuns([
                  HeldPage.map,
                  HeldPage.styles,
                  ...HeldPage.three,
                  HeldPage.subagent(
                    'heads',
                    'Find what each head of the pane says',
                    seconds: 0,
                  ),
                ]),
              )
            else
              chat,
        ];
        await deliver(tester);
        await tester.pump(midMotion);
        final opening = height();
        await tester.pump(motionLimit);
        await tester.pump();
        final after = height();

        expect(opening, inExclusiveRange(before, after));
        expect(linesRead(tester).sublist(6), [
          'Explore',
          'Find what each head of the pane says',
          '0 s',
          '3 commands running',
        ]);
      });

      testWidgets(
        "when its agent's turn ends with all of them going on, "
        "then their lines stand with no line of the agent's over them, and its row counts both kinds (held/p2 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          await changeChat(
            tester,
            backend,
            drawings.id,
            (chat) => chat.copyWith(
              state: AgentState.idle,
              word: 'done',
              machineAtWork: false,
              step: null,
            ),
          );
          await letHeld(tester);

          expect(footReads(tester).first, 'Explore');
          expect(footReads(tester).last, '3 commands running');
          expect(footFace, findsNothing);
          // The rest is cut short where the rail leaves it no room.
          expect(
            rowTexts(tester, _drawingsRow).last,
            startsWith('2 subagents at work · 3 '),
          );
        },
      );

      testWidgets("when its agent's step polls Serve the page as I draw it, "
          'then the line under it counts the other two commands (held/p1 A).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: drawings.id);

        await changeChat(
          tester,
          backend,
          drawings.id,
          (chat) => chat.copyWith(
            step: const StepWaits(
              'Serve the page as I draw it',
              code: false,
              run: 'serve',
            ),
          ),
        );

        expect(
          footReads(tester).first,
          startsWith('Serve the page as I draw it'),
        );
        expect(linesRead(tester).last, '2 commands running');
      });
    },
  );

  group(
    'Given Review drawings open, its agent at work on the call that started its one subagent, Map the review pane as built,',
    () {
      late FakeBackend backend;
      late Chat drawings;

      setUp(() {
        drawings = HeldPage.drawings(
          BackgroundRuns([HeldPage.map]),
        ).copyWith(step: HeldPage.starts(HeldPage.map));
        backend = HeldPage.backend(drawings, subagentsAt: HeldPage.twoAt);
      });

      testWidgets(
        'when its thread shows, '
        "then its step says 1 subagent at work, over the line that says that one's task (held/p2 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          expect(footReads(tester), [
            '1 subagent at work',
            '6:16',
            'Explore',
            'Map the review pane as built',
            '36.6k · 15 s',
          ]);
        },
      );

      testWidgets(
        'when its agent starts a second beside it, '
        'then its step says 2 subagents at work, over a line for each (held/p2 A).',
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          await changeChat(
            tester,
            backend,
            drawings.id,
            (chat) => chat.copyWith(
              step: HeldPage.starts(HeldPage.styles),
              background: BackgroundRuns([HeldPage.map, HeldPage.styles]),
            ),
          );

          expect(footReads(tester), [
            '2 subagents at work',
            '6:16',
            'Explore',
            'Map the review pane as built',
            '36.6k · 15 s',
            'Explore',
            "Extract the viewer's styles",
            '33.5k · 14 s',
          ]);
        },
      );

      testWidgets('when that one ends, its call still the step, '
          "then the step says the call's own words, with no line under it.", (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: drawings.id);

        await _runsNow(tester, backend, drawings, BackgroundRuns.none);
        // The change is just in: its line folds away from here.
        await letHeld(tester);

        expect(footReads(tester), ['Map the review pane as built', '6:16']);
      });
    },
  );

  group(
    'Given Review drawings open, its agent at work with six subagents of its own and three commands left running,',
    () {
      late FakeBackend backend;
      late Chat drawings;

      setUp(() {
        drawings = HeldPage.drawings(
          BackgroundRuns([...HeldPage.six, ...HeldPage.three]),
        );
        backend = HeldPage.backend(drawings, subagentsAt: HeldPage.sixAt);
      });

      testWidgets(
        'when its thread shows, '
        'then the oldest four have a line each, and the rest are one (held/p2 A).',
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);

          expect(linesRead(tester), [
            'Explore',
            'Map the review pane as built',
            '61.0k · 1:45',
            'Explore',
            "Extract the viewer's styles",
            '52.8k · 1:44',
            'Explore',
            'Find what each head of the pane says',
            '18.3k · 31 s',
            'Plan',
            "Order the pane's parts for one screen",
            '12.7k · 22 s',
            '2 more subagents',
            '3 commands running',
          ]);
        },
      );

      testWidgets('when the oldest ends, '
          'then the fifth takes a line, and one is left in the rest.', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: drawings.id);

        await _runsNow(
          tester,
          backend,
          drawings,
          BackgroundRuns([...HeldPage.six.skip(1), ...HeldPage.three]),
        );
        await letHeld(tester);

        expect(linesRead(tester).sublist(9), [
          'Explore',
          "Read the pane's own tests",
          '12 s',
          '1 more subagent',
          '3 commands running',
        ]);
      });

      testWidgets('when you click 2 more subagents, '
          'then the list opens on all six.', (tester) async {
        await startOnHeld(tester, backend, chat: drawings.id);

        await clickLine(tester, '2 more subagents');

        expect(
          textsIn(
            tester,
            heldPanel,
          ).where((words) => RegExp('^(Explore|Plan) ').hasMatch(words)),
          hasLength(6),
        );
      });
    },
  );

  testWidgets(
    'Given Review drawings at work with a subagent that has run for 15 s, whose agent tells no kind and no tokens, '
    'when its thread shows, '
    'then its line says its task and its time alone.',
    (tester) async {
      final drawings = HeldPage.drawings(
        BackgroundRuns([
          Subagent(id: 'count', words: 'count_txt', since: HeldPage.map.since),
        ]),
      );

      await startOnHeld(tester, HeldPage.backend(drawings), chat: drawings.id);

      expect(linesRead(tester), ['count_txt', '15 s']);
    },
  );

  testWidgets(
    'Given Release desk at rest with a subagent at work since 15:00 whose kind is told, Explore, and not its task, '
    'when its thread and Chats show, '
    'then both go by its kind (held/p2 A).',
    (tester) async {
      final desk = HeldPage.desk(
        BackgroundRuns([
          Subagent(id: 'map', type: 'Explore', since: HeldPage.map.since),
        ]),
      );

      await startOnHeld(tester, HeldPage.backend(desk), chat: desk.id);

      expect(linesRead(tester), ['Explore', '15 s']);
      expect(rowTexts(tester, _deskRow).last, 'Explore · since 15:00');
    },
  );

  group(
    'Given Release desk open, its agent at work on a poll of Tell me if drive C: falls under 30 GB, the one command it left running,',
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = HeldPage.deskAtWork(BackgroundRuns([HeldPage.driveWatch]))
            .copyWith(
              step: StepWaits(
                HeldPage.driveWatch.words!,
                code: false,
                run: HeldPage.driveWatch.id,
              ),
            );
        backend = HeldPage.backend(desk);
      });

      testWidgets('when its thread shows, '
          'then the step names it, and no line under it does (held/p1 A).', (
        tester,
      ) async {
        await startOnHeld(tester, backend, chat: desk.id);

        expect(footReads(tester), [
          'Tell me if drive C: falls under 30 GB',
          '4:12',
        ]);
      });

      testWidgets(
        'when your Stop is on its way to that turn, '
        "then the step says Stopping, and the command's line stands under it, which opens the list (held/p1 A).",
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);

          await changeChat(
            tester,
            backend,
            desk.id,
            (chat) => chat.copyWith(stopping: true),
          );
          // The change is just in: its line opens in from here.
          await letHeld(tester);
          final stopping = footReads(tester);
          await clickLine(tester, 'Tell me if drive C: falls under 30 GB');

          expect(stopping, [
            'Stopping…',
            '4:12',
            'Tell me if drive C: falls under 30 GB',
            ' · since 12:26',
          ]);
          expect(heldPanel, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    'Given Release desk at rest with a command left running that nothing names, since 14:57, '
    'when you click the line at its foot, 1 command running, '
    'then the list says A command with no name, since 14:57.',
    (tester) async {
      final desk = HeldPage.desk(
        BackgroundRuns([
          BackgroundCommand(id: 'nameless', since: HeldPage.at(14, 57)),
        ]),
      );
      await startOnHeld(tester, HeldPage.backend(desk), chat: desk.id);

      await clickLine(tester, '1 command running');

      expect(textsIn(tester, heldPanel), [
        'Commands',
        'A command with no name',
        'Since 14:57',
        // One alone comes unfolded (A810).
        "What it printed isn't kept any more",
      ]);
    },
  );

  group(
    'Given Release desk at rest on a server from before the list, which tells one command alone, dart test since 14:19,',
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = Chat(
          id: const ChatId(41),
          name: 'Release desk',
          project: 'kestrel',
          folder: '~/code/kestrel',
          word: 'done',
          machineAtWork: false,
          running: true,
          command: 'dart test',
          commandSince: HeldPage.at(14, 19),
        );
        backend = HeldPage.backend(desk);
      });

      testWidgets('when its thread shows, '
          'then its foot says dart test, since 14:19.', (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);

        expect(footReads(tester), ['dart test', ' · since 14:19']);
      });

      testWidgets('when you click its line, '
          'then no list opens, as the server tells none.', (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);

        await tester.tap(lineOf('dart test'), warnIfMissed: false);
        await letHeld(tester);

        expect(find.byType(SidePanelView), findsNothing);
      });

      testWidgets('when a screen reader comes on its line, '
          "then it can't press it.", (tester) async {
        await startOnHeld(tester, backend, chat: desk.id);

        expect(heardAt(tester, lineOf('dart test')).pressed, isFalse);
      });
    },
  );

  group(
    "Given Release desk's long thread read a little up from its end, its agent at rest with eight commands left running,",
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = HeldPage.desk(HeldPage.eight);
        backend = HeldPage.backend(desk, items: _messages(40));
      });

      testWidgets(
        'when all of them report back, '
        'then what you read stays where it is, the line empty in its place (A185).',
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));

          await _runsNow(tester, backend, desk, BackgroundRuns.none);
          await letHeld(tester);

          expect(tester.getRect(find.text('Message 40')), read);
          expect(footReads(tester), isEmpty);
        },
      );

      testWidgets(
        'when a turn of its agent starts, '
        "then what you read stays where it is, the turn's own line waiting for you at the end, as the commands still run (A185).",
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));

          await _turnStarts(tester, backend, desk);

          expect(tester.getRect(find.text('Message 40')), read);
          expect(footReads(tester), ['8 commands running']);
        },
      );

      testWidgets(
        'when all of them report back as a turn of its agent starts, '
        "then what you read stays where it is, and the turn's step stands in their line's place (A185).",
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));

          await changeChat(
            tester,
            backend,
            desk.id,
            (chat) => chat.copyWith(
              state: AgentState.working,
              word: 'working',
              machineAtWork: true,
              since: HeldPage.drawnAt,
              step: const StepWords('Reading the seventh'),
              background: BackgroundRuns.none,
            ),
          );

          expect(tester.getRect(find.text('Message 40')), read);
          expect(footReads(tester), ['Reading the seventh…', '0 s']);
          expect(footFace, findsOneWidget);
        },
      );
    },
  );

  group(
    "Given Review drawings' long thread read a little up from its end, its agent at work with two subagents and three commands left running,",
    () {
      late FakeBackend backend;
      late Chat drawings;

      setUp(() {
        drawings = HeldPage.drawings(
          BackgroundRuns([HeldPage.map, HeldPage.styles, ...HeldPage.three]),
        );
        backend = HeldPage.backend(
          drawings,
          subagentsAt: HeldPage.twoAt,
          items: _messages(40),
        );
      });

      testWidgets(
        'when the first subagent ends and another starts, '
        "then what you read stays where it is, and the new one's line stands in the place of the one that ended (A185).",
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));
          final place = tester.getRect(lineOf('Map the review pane as built'));

          await _runsNow(
            tester,
            backend,
            drawings,
            BackgroundRuns([HeldPage.styles, ...HeldPage.three, _heads]),
          );

          expect(tester.getRect(find.text('Message 40')), read);
          expect(linesRead(tester), [
            'Explore',
            'Find what each head of the pane says',
            '0 s',
            'Explore',
            "Extract the viewer's styles",
            '33.5k · 14 s',
            '3 commands running',
          ]);
          expect(
            tester
                .getRect(lineOf('Find what each head of the pane says'))
                .topLeft,
            place.topLeft,
          );
        },
      );

      testWidgets(
        'when the first subagent ends, and two more start one after the other, '
        'then what you read stays where it is, and the place of the one that ended says both (A185).',
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));

          await _runsNow(
            tester,
            backend,
            drawings,
            BackgroundRuns([HeldPage.styles, ...HeldPage.three, _heads]),
          );
          await _runsNow(
            tester,
            backend,
            drawings,
            BackgroundRuns([
              HeldPage.styles,
              ...HeldPage.three,
              _heads,
              HeldPage.six.last,
            ]),
          );

          expect(tester.getRect(find.text('Message 40')), read);
          expect(linesRead(tester).where((words) => !words.endsWith(' s')), [
            '2 subagents at work',
            'Explore',
            "Extract the viewer's styles",
            '3 commands running',
          ]);
        },
      );

      testWidgets(
        "when the first subagent ends, another starts and you're back at the end, "
        'then they stand the oldest first, each once.',
        (tester) async {
          await startOnHeld(tester, backend, chat: drawings.id);
          await _readALittleUp(tester);
          await _runsNow(
            tester,
            backend,
            drawings,
            BackgroundRuns([HeldPage.styles, ...HeldPage.three, _heads]),
          );

          await tester.drag(find.byType(ThreadView), const Offset(0, -60));
          await letHeld(tester);

          expect(linesRead(tester).where((words) => !words.endsWith(' s')), [
            'Explore',
            "Extract the viewer's styles",
            'Explore',
            'Find what each head of the pane says',
            '3 commands running',
          ]);
        },
      );
    },
  );

  testWidgets(
    "Given Review drawings' long thread read a little up from its end, its agent at work with six subagents, "
    'when the oldest ends, '
    'then what you read stays where it is, the fifth in its place, and one left in the rest (A185).',
    (tester) async {
      final drawings = HeldPage.drawings(BackgroundRuns(HeldPage.six));
      final backend = HeldPage.backend(
        drawings,
        subagentsAt: HeldPage.sixAt,
        items: _messages(40),
      );
      await startOnHeld(tester, backend, chat: drawings.id);
      await _readALittleUp(tester);
      final read = tester.getRect(find.text('Message 40'));

      await _runsNow(
        tester,
        backend,
        drawings,
        BackgroundRuns([...HeldPage.six.skip(1)]),
      );

      expect(tester.getRect(find.text('Message 40')), read);
      expect(linesRead(tester).take(2), [
        'Explore',
        "Read the pane's own tests",
      ]);
      expect(linesRead(tester).last, '1 more subagent');
    },
  );

  testWidgets(
    "Given Release desk's long thread read a little up from its end, its agent at rest with Tell me if drive C: falls under 30 GB alone left running, "
    'when that reports back, a turn starts, and that turn leaves Serve the page as I draw it running and polls it, '
    "then what you read stays where it is, and the turn's step stands on in the line's place, naming what it polls once, with its Stop and its time (A185).",
    (tester) async {
      final desk = HeldPage.desk(BackgroundRuns([HeldPage.driveWatch]));
      final backend = HeldPage.backend(desk, items: _messages(40));
      final serve = HeldPage.command(
        'serve',
        'Serve the page as I draw it',
        HeldPage.drawnAt,
      );
      await startOnHeld(tester, backend, chat: desk.id);
      await _readALittleUp(tester);
      final read = tester.getRect(find.text('Message 40'));

      await _runsNow(tester, backend, desk, BackgroundRuns.none);
      await _turnStarts(tester, backend, desk);
      await changeChat(
        tester,
        backend,
        desk.id,
        (chat) => chat.copyWith(
          step: StepWaits(serve.words!, code: false, run: serve.id),
          background: BackgroundRuns([serve]),
        ),
      );

      expect(tester.getRect(find.text('Message 40')), read);
      expect(footReads(tester), [
        'Serve the page as I draw it',
        endsWith(' s'),
      ]);
      expect(footFace, findsOneWidget);
      expect(footStop, findsOneWidget);
    },
  );

  group(
    "Given Release desk's long thread read a little up from its end, its agent at rest with five subagents left at work, four of them with a line and 1 more subagent under them,",
    () {
      late FakeBackend backend;
      late Chat desk;

      setUp(() {
        desk = HeldPage.desk(BackgroundRuns([...HeldPage.six.take(5)]));
        backend = HeldPage.backend(
          desk,
          subagentsAt: HeldPage.sixAt,
          items: _messages(40),
        );
      });

      testWidgets(
        'when a turn of its agent starts, '
        "then what you read stays where it is, and the last line still counts one more subagent, the turn's own line waiting for you at the end (A185).",
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));

          await _turnStarts(tester, backend, desk);

          expect(tester.getRect(find.text('Message 40')), read);
          expect(linesRead(tester), hasLength(13));
          expect(linesRead(tester).last, '1 more subagent');
          expect(footFace, findsNothing);
        },
      );

      testWidgets(
        'when a turn of its agent starts and the fifth subagent ends, '
        "then what you read stays where it is, and the turn's step stands in the last line's place (A185).",
        (tester) async {
          await startOnHeld(tester, backend, chat: desk.id);
          await _readALittleUp(tester);
          final read = tester.getRect(find.text('Message 40'));

          await _turnStarts(tester, backend, desk);
          await _runsNow(
            tester,
            backend,
            desk,
            BackgroundRuns([...HeldPage.six.take(4)]),
          );

          expect(tester.getRect(find.text('Message 40')), read);
          expect(linesRead(tester).skip(12), [
            'Reading the seventh…',
            endsWith(' s'),
          ]);
          expect(footFace, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given Review drawings' long thread read a little up from its end, its agent at work with nothing beside its step, "
    'when its agent starts a subagent on Map the review pane as built, '
    "then what you read stays where it is, and the step says the call's own words, as that one's line waits for you at the end (held/p2 A).",
    (tester) async {
      final drawings = HeldPage.drawings(BackgroundRuns.none);
      final backend = HeldPage.backend(
        drawings,
        subagentsAt: HeldPage.twoAt,
        items: _messages(40),
      );
      await startOnHeld(tester, backend, chat: drawings.id);
      await _readALittleUp(tester);
      final read = tester.getRect(find.text('Message 40'));

      await changeChat(
        tester,
        backend,
        drawings.id,
        (chat) => chat.copyWith(
          step: HeldPage.starts(HeldPage.map),
          background: BackgroundRuns([HeldPage.map]),
        ),
      );

      expect(tester.getRect(find.text('Message 40')), read);
      expect(footReads(tester), ['Map the review pane as built', '6:16']);
    },
  );

  testWidgets(
    "Given Review drawings' long thread read a little up from its end, its agent at work with nothing beside its step, "
    'when its turn ends with two subagents and three commands left running, '
    "then what you read stays where it is, and the step's place says all of them in one line (A185).",
    (tester) async {
      final drawings = HeldPage.drawings(BackgroundRuns.none);
      final backend = HeldPage.backend(drawings, items: _messages(40));
      await startOnHeld(tester, backend, chat: drawings.id);
      await _readALittleUp(tester);
      final read = tester.getRect(find.text('Message 40'));

      await changeChat(
        tester,
        backend,
        drawings.id,
        (chat) => chat.copyWith(
          state: AgentState.idle,
          word: 'done',
          machineAtWork: false,
          step: null,
          background: BackgroundRuns([
            HeldPage.map,
            HeldPage.styles,
            ...HeldPage.three,
          ]),
        ),
      );

      expect(tester.getRect(find.text('Message 40')), read);
      expect(footReads(tester), ['2 subagents at work · 3 commands running']);
    },
  );

  test('Given a desktop window on Release desk, its In the background open, '
      'when the window that opens anew reads what it was started with, '
      'then its chat opens on In the background again.', () {
    const desk = ChatId(41);
    const panel = SidePanel(
      kind: PanelKind.background,
      background: BackgroundHeld(desk),
    );

    final reopened = startViewOf(reopenArgs(chat: desk, panel: panel));

    expect(reopened.panels[desk as Object?]?.backgroundShown, desk);
  });
}
