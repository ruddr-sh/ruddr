import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/background_run.dart';
import 'package:ruddr_flutter/src/model/call.dart' show CallShow;
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/in_background.dart'
    show BackgroundLines;
import 'package:ruddr_flutter/src/shell/page_web.dart' show pageWebProvider;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/theme/motion.dart' show Motion;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/held_fixtures.dart' show HeldPage;
import '../support/in_background.dart' show clickLine, startOnHeld;
import '../support/motion.dart';
import '../support/opened_runs.dart'
    show OpenedRuns, clickRun, commandOpened, commandRow;
import '../support/opens_in_turn.dart';
import '../support/page_fixtures.dart' show PagesPage;
import '../support/pages.dart'
    show FakePageWeb, goThrough, openPageIn, pagesTime;
import '../support/routines.dart' show textsIn;
import '../support/system.dart' show setReducedMotion;
import 'opens_from_memory_test.dart' show drawnOpacity;
import 'opens_in_turn_test.dart'
    show panelSeen, reply, searchFinished, seenOf, startInTurn;
import 'opens_where_left_test.dart'
    show inThreadOf, releaseNotes, repliesOf, scrollUpTo, topOf;
import 'to_the_latest_test.dart' show dotShown;
import 'warm_chat_test.dart' show fieldOf, rowOf;

// The chats you left last stay whole out of sight, each with what stands beside it,
// and are brought up to date there while the window has nothing to do (A811;
// motion.md, *Opening a chat*). So going back to one shows it in the press's own
// frame, and nothing in it moves after.

/// Release notes, thirty replies long, with ten decisions of its waiting, among the
/// chats of the shell's page.
FakeBackend _backend() => FakeBackend(
  chats: [...ChatState.chats, releaseNotes],
  projects: Projects.all,
  threads: {releaseNotes.id: repliesOf(30)},
  decisions: questionsOf(releaseNotes.id, 10),
);

/// Opens [chat], and waits until all of it is there.
Future<void> _goTo(WidgetTester tester, ChatId chat) async {
  await showChat(tester, chat);
  await settle(tester);
}

/// Opens Release notes with its decisions beside it, and leaves it for Search.
Future<void> _leave(WidgetTester tester, FakeBackend backend) async {
  await startInTurn(tester, backend);
  await _goTo(tester, releaseNotes.id);
  await goThrough(tester, PanelKind.decisions);
  await _goTo(tester, ChatState.search.id);
}

/// Release notes' agent writes [text], and [passes] goes by.
Future<void> _writes(
  WidgetTester tester,
  FakeBackend backend,
  String text, {
  required Duration passes,
}) async {
  backend.write(releaseNotes.id, [
    AgentMessage(id: text, at: ChatState.drawnAt, text: text),
  ]);
  await deliver(tester);
  await eachFrame(tester, passes, () {});
}

/// [chat]'s thread, in sight or kept out of it.
Finder _threadOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ThreadView && widget.chat == chat,
  skipOffstage: false,
);

/// The side panels the window has, in sight or kept out of it.
Finder get _panels => find.byType(SidePanelView, skipOffstage: false);

/// [chat]'s side panel, in sight.
Finder _panelOf(Object? chat) => find.byWidgetPredicate(
  (widget) => widget is SidePanelView && widget.owner == chat,
);

/// Goes from the one of [chats] in sight to the other and back, twice, both their
/// agents writing before each, and tells how opaque the one it goes to and what
/// [beside] finds beside it are in the press's own frame.
Future<List<({double chat, double beside})>> _backAndForth(
  WidgetTester tester,
  FakeBackend backend,
  List<ChatId> chats, {
  Finder Function(ChatId chat)? beside,
}) async {
  final frames = <({double chat, double beside})>[];
  for (var time = 0; time < 4; time++) {
    for (final chat in chats) {
      backend.write(chat, [
        AgentMessage(
          id: 'words-$time',
          at: ChatState.drawnAt,
          text: 'Words $time.',
        ),
      ]);
    }
    await deliver(tester);
    await eachFrame(tester, const Duration(milliseconds: 300), () {});
    final to = chats[time.isEven ? 0 : 1];
    openChat(tester, to);
    await tester.pump();
    final seen = seenOf(tester, to);
    frames.add((
      chat: seen,
      beside: beside == null ? seen : drawnOpacity(tester, beside(to)),
    ));
    await settle(tester);
  }
  return frames;
}

/// Matches frames that each draw a chat, and what's beside it as far into its fade.
final _drawBoth = everyElement(
  isA<({double chat, double beside})>()
      .having((frame) => frame.chat, 'the chat', greaterThan(0))
      .having(
        (frame) => frame.beside - frame.chat,
        "what's beside it, to the chat",
        0,
      ),
);

/// Whether what has the keys stands out of sight.
bool _keysOutOfSight() {
  var hidden = false;
  FocusManager.instance.primaryFocus?.context?.visitAncestorElements((above) {
    if (above.widget case Offstage(offstage: true)) hidden = true;
    return !hidden;
  });
  return hidden;
}

void main() {
  group('Given Release notes, its decisions beside it, left for Search,', () {
    late FakeBackend backend;

    setUp(() => backend = _backend());

    testWidgets(
      'when its row is clicked, '
      'then the first frame draws it with its decisions, each as far into its fade.',
      (tester) async {
        await _leave(tester, backend);

        await tester.tap(rowOf(releaseNotes.id));
        await tester.pump();

        final seen = seenOf(tester, releaseNotes.id);
        expect(seen, greaterThan(0));
        expect(panelSeen(tester, 'Question 1?'), seen);
      },
    );

    testWidgets(
      'when its row is clicked, '
      "then its fade, and its decisions', runs the whole of its length from the first frame on.",
      (tester) async {
        await _leave(tester, backend);

        await tester.tap(rowOf(releaseNotes.id));
        await tester.pump();
        const frame = Duration(milliseconds: 16);
        ({double chat, double beside}) drawn() => (
          chat: seenOf(tester, releaseNotes.id),
          beside: panelSeen(tester, 'Question 1?'),
        );
        await tester.pump(Motion.full.medium - frame);
        final before = drawn();
        await tester.pump(frame * 2);
        final after = drawn();

        expect(before.chat, lessThan(1));
        expect(before.beside, before.chat);
        expect(after, (chat: 1.0, beside: 1.0));
      },
    );

    testWidgets(
      'when its row is clicked, '
      'then nothing in its thread or its panel is built in the frames it fades in over after the first.',
      (tester) async {
        await _leave(tester, backend);
        await tester.tap(rowOf(releaseNotes.id));
        await tester.pump();
        final built = <Element>[];
        final told = debugOnRebuildDirtyWidget;
        debugOnRebuildDirtyWidget = (element, _) => built.add(element);

        while (seenOf(tester, releaseNotes.id) < 1) {
          await tester.pump(const Duration(milliseconds: 16));
        }
        debugOnRebuildDirtyWidget = told;

        bool stands(Element element) =>
            element.findAncestorWidgetOfExactType<ThreadView>() != null ||
            element.findAncestorWidgetOfExactType<SidePanelView>() != null;
        expect([
          for (final each in built)
            if (each.mounted && stands(each)) '${each.widget}',
        ], isEmpty);
      },
    );

    testWidgets('when its row is clicked under reduced motion, '
        'then the first frame shows it whole, and Search no more.', (
      tester,
    ) async {
      setReducedMotion(tester);
      await _leave(tester, backend);

      await tester.tap(rowOf(releaseNotes.id));
      await tester.pump();

      expect(
        (
          notes: seenOf(tester, releaseNotes.id),
          decisions: panelSeen(tester, 'Question 1?'),
          search: seenOf(tester, ChatState.search.id),
        ),
        (notes: 1.0, decisions: 1.0, search: 0.0),
      );
    });

    testWidgets('when its agent writes and two seconds pass, '
        'then its new words are laid out, out of sight.', (tester) async {
      await _leave(tester, backend);

      await _writes(
        tester,
        backend,
        'The notes are up.',
        passes: const Duration(seconds: 2),
      );

      final words = find.descendant(
        of: _threadOf(releaseNotes.id),
        matching: find.text('The notes are up.', skipOffstage: false),
        skipOffstage: false,
      );
      expect(words, findsOneWidget);
      expect(inThreadOf(releaseNotes, 'The notes are up.'), findsNothing);
    });

    testWidgets(
      'when its agent writes, two seconds pass and its row is clicked, '
      'then its new words stand at its foot from the first frame on.',
      (tester) async {
        await _leave(tester, backend);
        await _writes(
          tester,
          backend,
          'The notes are up.',
          passes: const Duration(seconds: 2),
        );

        final frames = await framesFrom(
          tester,
          () => tester.tap(rowOf(releaseNotes.id)),
          () => (
            words: topOf(tester, releaseNotes, 'The notes are up.'),
            last: topOf(tester, releaseNotes, reply(30)),
          ),
        );

        expect(frames.toSet(), hasLength(1));
        expect(frames.first.words, greaterThan(frames.first.last));
        expect(
          inThreadOf(releaseNotes, 'The notes are up.').hitTestable(),
          findsOneWidget,
        );
      },
    );

    testWidgets('when its agent writes and its row is clicked at once, '
        'then its new words stand at its foot from the first frame on.', (
      tester,
    ) async {
      await _leave(tester, backend);
      await _writes(
        tester,
        backend,
        'The notes are up.',
        passes: Duration.zero,
      );

      final frames = await framesFrom(
        tester,
        () => tester.tap(rowOf(releaseNotes.id)),
        () => topOf(tester, releaseNotes, 'The notes are up.'),
      );

      expect(frames.toSet(), hasLength(1));
    });

    testWidgets('when its agent writes and two seconds pass, '
        'then the server hears no more than that you see Search.', (
      tester,
    ) async {
      await _leave(tester, backend);
      backend.seenChats.clear();

      await _writes(
        tester,
        backend,
        'The notes are up.',
        passes: const Duration(seconds: 2),
      );

      expect(backend.seenChats, isNot(contains(releaseNotes.id)));
    });

    testWidgets('when you type, '
        "then the letters go to Search's box.", (tester) async {
      await _leave(tester, backend);

      tester.testTextInput.enterText('Go on');
      await tester.pump();

      String wordsIn(ChatId chat) =>
          tester.widget<EditableText>(fieldOf(chat)).controller.text;
      expect(wordsIn(ChatState.search.id), 'Go on');
    });

    testWidgets('when Tab goes round the window, '
        'then the keys never go to what stands out of sight.', (tester) async {
      await _leave(tester, backend);

      final hidden = <bool>[];
      for (var press = 0; press < 80; press++) {
        await tester.sendKeyEvent(LogicalKeyboardKey.tab);
        await tester.pump();
        hidden.add(_keysOutOfSight());
      }

      expect(hidden, everyElement(isFalse));
    });

    testWidgets('when a screen reader reads the window, '
        'then it meets none of its replies.', (tester) async {
      final semantics = tester.ensureSemantics();
      await _leave(tester, backend);

      final replies = find.semantics.byLabel(RegExp('Reply 30:'));

      expect(replies, findsNothing);
      semantics.dispose();
    });

    testWidgets('when it is deleted, '
        'then the window keeps nothing of it.', (tester) async {
      await _leave(tester, backend);

      await backend.deleteChat(releaseNotes.id);
      await deliver(tester);
      await settle(tester);

      expect(_threadOf(releaseNotes.id), findsNothing);
      expect(_panels, findsNothing);
    });

    testWidgets('when it is archived, '
        'then the window keeps nothing of it.', (tester) async {
      await _leave(tester, backend);

      await backend.archive(releaseNotes.id);
      await deliver(tester);
      await settle(tester);

      expect(_threadOf(releaseNotes.id), findsNothing);
      expect(_panels, findsNothing);
    });

    testWidgets('when it is archived, opened again and left for Search, '
        'then the window keeps it, its decisions beside it.', (tester) async {
      await _leave(tester, backend);
      await backend.archive(releaseNotes.id);
      await deliver(tester);
      await settle(tester);

      final kept = _threadOf(releaseNotes.id).evaluate().length;
      await _goTo(tester, releaseNotes.id);
      await _goTo(tester, ChatState.search.id);

      expect(kept, 0);
      expect(_threadOf(releaseNotes.id), findsOneWidget);
      expect(_panels, findsOneWidget);
    });

    testWidgets('when the window goes to another computer, '
        'then the window keeps nothing of it.', (tester) async {
      await _leave(tester, backend);

      await startInTurn(tester, FakeBackend(chats: ChatState.chats));
      await settle(tester);

      expect(_threadOf(releaseNotes.id), findsNothing);
      expect(_panels, findsNothing);
    });

    testWidgets('when seven more chats open in turn, '
        'then the window keeps nothing of it.', (tester) async {
      await _leave(tester, backend);

      await openSevenChats(tester);

      expect(_threadOf(releaseNotes.id), findsNothing);
      expect(_panels, findsNothing);
    });
  });

  group('Given Release notes and Search, both been in, their agents at work,', () {
    late FakeBackend backend;

    setUp(() => backend = _backend());

    testWidgets(
      'when you go from one to the other and back, twice, with nothing beside either, '
      "then each is drawn in the press's own frame.",
      (tester) async {
        await startInTurn(tester, backend);
        await _goTo(tester, releaseNotes.id);
        await _goTo(tester, ChatState.search.id);

        final frames = await _backAndForth(tester, backend, [
          releaseNotes.id,
          ChatState.search.id,
        ]);

        expect(frames, _drawBoth);
      },
    );

    testWidgets(
      'when you go from one to the other and back, twice, with the decisions of each beside it, '
      "then each is drawn in the press's own frame, its decisions with it.",
      (tester) async {
        backend.decisions = [
          ...questionsOf(releaseNotes.id, 10),
          ...questionsOf(ChatState.search.id, 10, from: 800),
        ];
        await startInTurn(tester, backend);
        await goThrough(tester, PanelKind.decisions);
        await _goTo(tester, releaseNotes.id);
        await goThrough(tester, PanelKind.decisions);
        await _goTo(tester, ChatState.search.id);

        final frames = await _backAndForth(tester, backend, [
          releaseNotes.id,
          ChatState.search.id,
        ], beside: _panelOf);

        expect(frames, _drawBoth);
      },
    );
  });

  testWidgets(
    'Given Design pages and Search, both been in, a page beside each, '
    'when you go from one to the other and back, twice, their agents writing, '
    "then each is drawn in the press's own frame, its page with it.",
    (tester) async {
      setDesktopDrawingSize(tester);
      final backend = PagesPage.backend();
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        clock: drawingClock(pagesTime),
        inTurn: true,
        overrides: [pageWebProvider.overrideWithValue(FakePageWeb())],
      );
      await readDecisions(tester);
      for (final chat in [PagesPage.chat.id, ChatState.search.id]) {
        await _goTo(tester, chat);
        await openPageIn(tester);
      }

      final frames = await _backAndForth(tester, backend, [
        PagesPage.chat.id,
        ChatState.search.id,
      ], beside: _panelOf);

      expect(frames, _drawBoth);
    },
  );

  testWidgets(
    'Given Release notes with "Go on with it" in its box, the caret before "with", left for Search, '
    'when its row is clicked, '
    'then the first frame has its words and its caret there.',
    (tester) async {
      await startInTurn(tester, _backend());
      await _goTo(tester, releaseNotes.id);
      const words = TextEditingValue(
        text: 'Go on with it',
        selection: TextSelection.collapsed(offset: 6),
      );
      await tester.showKeyboard(fieldOf(releaseNotes.id));
      tester.testTextInput.updateEditingValue(words);
      await tester.pump();
      await showChat(tester, ChatState.search.id);

      await tester.tap(rowOf(releaseNotes.id));
      await tester.pump();

      final box = tester.widget<EditableText>(fieldOf(releaseNotes.id));
      expect(
        (text: box.controller.text, caret: box.controller.selection),
        (text: words.text, caret: words.selection),
      );
    },
  );

  testWidgets(
    'Given a note begun on a decision beside Release notes, left for Search, '
    "when Release notes' row is clicked, "
    'then the first frame has the note as far as you wrote it.',
    (tester) async {
      final question = questionsOf(releaseNotes.id, 1).single;
      final backend = FakeBackend(
        chats: [...ChatState.chats, releaseNotes],
        projects: Projects.all,
        threads: {releaseNotes.id: repliesOf(30)},
        decisions: [question],
        decisionViews: {
          question.id: const DecisionView(
            version: 1,
            blocks: [DecisionBlock(id: 'q', text: 'Question 1?')],
          ),
        },
      );
      await startInTurn(tester, backend);
      await _goTo(tester, releaseNotes.id);
      openDecision(tester, question.id);
      await settle(tester);
      final box = find.descendant(
        of: find.byType(SidePanelView),
        matching: find.byType(EditableText),
      );
      await tester.enterText(box, 'Either of the two');
      await showChat(tester, ChatState.search.id);

      await tester.tap(rowOf(releaseNotes.id));
      await tester.pump();

      expect(
        tester.widget<EditableText>(box).controller.text,
        'Either of the two',
      );
    },
  );

  testWidgets(
    'Given Release notes left for Search with its eighth reply at the top, '
    'when its agent writes, two seconds pass and its row is clicked, '
    'then the reply stands where you left it from the first frame on, and the button to the latest has its dot.',
    (tester) async {
      final backend = _backend();
      await startInTurn(tester, backend);
      await showChat(tester, releaseNotes.id);
      await settle(tester);
      await scrollUpTo(tester, releaseNotes, reply(8));
      final stood = topOf(tester, releaseNotes, reply(8));
      await showChat(tester, ChatState.search.id);

      await _writes(
        tester,
        backend,
        'The notes are up.',
        passes: const Duration(seconds: 2),
      );
      final frames = await framesFrom(
        tester,
        () => tester.tap(rowOf(releaseNotes.id)),
        () => topOf(tester, releaseNotes, reply(8)),
      );

      expect(frames.toSet(), {stood});
      expect(dotShown(tester), 1);
    },
  );

  testWidgets(
    'Given Release notes left for Search, the list of the one command its agent runs in the background beside it, folded, '
    'when that ends, three seconds pass and its row is clicked, '
    'then it stands alone from the first frame on.',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          ...ChatState.chats,
          releaseNotes.copyWith(
            background: BackgroundRuns([HeldPage.driveWatch]),
          ),
        ],
        projects: Projects.all,
        threads: {releaseNotes.id: repliesOf(30)},
      );
      await startInTurn(tester, backend);
      await _goTo(tester, releaseNotes.id);
      await tester.tap(find.byType(BackgroundLines));
      await settle(tester);
      await clickRun(tester, commandRow(HeldPage.driveWatch.id));
      final listed = _panelOf(releaseNotes.id).evaluate().length;
      await _goTo(tester, ChatState.search.id);

      await changeChat(
        tester,
        backend,
        releaseNotes.id,
        (chat) => chat.copyWith(background: BackgroundRuns.none),
      );
      await eachFrame(tester, const Duration(seconds: 3), () {});
      openChat(tester, releaseNotes.id);
      final panels = <int>[];
      await eachFrame(
        tester,
        const Duration(milliseconds: 500),
        () => panels.add(_panelOf(releaseNotes.id).evaluate().length),
      );

      expect(listed, 1);
      expect(seenOf(tester, releaseNotes.id), 1);
      expect(panels, everyElement(0));
    },
  );

  testWidgets(
    'Given Release desk left for Search, the list of the eight commands its agent runs beside it, the oldest of them unfolded, '
    'when that prints "28 11:31 taken." and its row is clicked, '
    'then the line shows from the first frame on.',
    (tester) async {
      final backend = OpenedRuns.withCommand(OpenedRuns.machines());
      await startOnHeld(tester, backend, chat: OpenedRuns.desk);
      await clickLine(tester, '8 commands running');
      await clickRun(tester, commandRow('machines'));
      final unfolded = commandOpened.evaluate().length;
      await _goTo(tester, ChatState.search.id);

      backend.tellCommandRun(
        OpenedRuns.desk,
        OpenedRuns.machines(printed: '${OpenedRuns.refused}\n28 11:31 taken.'),
      );
      await deliver(tester);
      openChat(tester, OpenedRuns.desk);
      final frames = await eachFrame(
        tester,
        const Duration(milliseconds: 500),
        () => textsIn(
          tester,
          commandOpened,
        ).where((text) => text.contains('28 11:31 taken.')).length,
      );

      expect(unfolded, 1);
      expect(frames.toSet(), {1});
    },
  );

  testWidgets('Given Search left for Release notes in a window in front, '
      'when its agent writes, two seconds pass and its turn finishes, '
      "then Windows' notification tells you so.", (tester) async {
    final backend = _backend();
    final notifications = FakeNotifications();
    await startInTurn(tester, backend, notifications: notifications);
    await _goTo(tester, releaseNotes.id);
    backend.write(ChatState.search.id, [
      AgentMessage(
        id: 'filters',
        at: ChatState.drawnAt,
        text: 'The filters are in.',
      ),
    ]);
    await deliver(tester);
    await eachFrame(tester, const Duration(seconds: 2), () {});

    await deliverCall(
      tester,
      backend,
      shownAs(searchFinished, CallShow.notification),
    );

    expect(
      [for (final call in notifications.shown) call.id],
      [searchFinished.id],
    );
  });
}
