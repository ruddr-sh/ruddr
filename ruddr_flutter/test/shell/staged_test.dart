import 'dart:async';

import 'package:flutter/gestures.dart' show kSecondaryButton;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/call_connections.dart' show CallCut;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/model/shortcuts.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart' show draftPause;
import 'package:ruddr_flutter/src/shell/sent_once.dart' show sendsAgainProvider;
import 'package:ruddr_flutter/src/widgets/jump_button.dart';
import 'package:ruddr_flutter/src/shell/staged_tab.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/state_strip.dart' show restMouseReading;
import '../support/system.dart';
import 'composer_test.dart' show written;
import 'copy_test.dart' show aMouse, click;
import 'notes_test.dart' show reportedWhile;
import 'thread_view_test.dart' show messages;
import 'to_the_latest_test.dart' show scrollUp, toTheLatest;
import '../support/keys.dart';

// Staged messages (chat.md, *Stage a message, send another, bring it back*;
// design page 22; A104): a right-click on Send, or Ctrl+S, sets aside what
// the box holds, its images too, on the chat's staged list, and the box
// empties, keeping its focus. What's staged waits in a tab on the box's top
// edge at its right, with how many from two; a click on it, or Ctrl+S in
// an empty box, brings the newest back, as you left it, the caret at its
// end, what the box held staged in its place. Resting on the tab lists
// them, newest first, a row's icons bringing it back or discarding it.
// Scrolled up, the jump buttons stand above the tab. The words slide down
// out of the box as the tab rises, and back up into it as it sinks.

const efforts = "On the picker's card, keep the efforts on one row.";
const codex = "Check that a Codex chat's card shows terra's efforts.";
const gantt = "Not now: the picker's notes first, the Gantt after.";

/// The staged tab's stack.
final stack = findGlyph(Glyphs.stack);

/// The staged tab, as it's drawn on the box's top edge.
Finder get tab =>
    find.ancestor(of: stack, matching: find.byType(CustomPaint)).first;

/// The count the staged tab shows, [count].
Finder tabCount(int count) =>
    find.descendant(of: find.byType(StagedTab), matching: find.text('$count'));

/// The open chat's message box.
Finder get box => find.descendant(
  of: find.byType(Composer),
  matching: find.byType(MessageBox),
);

/// The open chat's composer's field.
Finder get boxField =>
    find.descendant(of: box, matching: find.byType(EditableText));

/// What the window's zoom draws a point of the box as.
double zoomOf(WidgetTester tester) =>
    tester.getRect(box).height / tester.getSize(box).height;

/// Where the tab's foot stands when it stands on the box's top edge: on it,
/// its ground reaching a pixel or so under it.
Matcher onTheBoxEdge(WidgetTester tester) =>
    inInclusiveRange(tester.getRect(box).top, tester.getRect(box).top + 2);

/// Where the tab's top stands while it rises or sinks: between where it
/// stands on the box's edge and the edge itself.
Matcher partWay(WidgetTester tester) => inExclusiveRange(
  tester.getRect(box).top -
      StagedTab.heightOf(tester.element(box)) * zoomOf(tester) +
      1,
  tester.getRect(box).top,
);

/// Words drawn in the box other than in its field, as its staged words are
/// while they leave.
Finder leaving(String words) => find.descendant(
  of: box,
  matching: find.byWidgetPredicate(
    (widget) => widget is Text && widget.data == words,
  ),
);

/// How opaque [finder]'s nearest fade draws it.
double fadeOf(WidgetTester tester, Finder finder) => tester
    .widget<Opacity>(
      find.ancestor(of: finder, matching: find.byType(Opacity)).first,
    )
    .opacity;

/// The words of each staged message the list shows, top to bottom, as
/// they read.
List<String> listed(WidgetTester tester) => [
  for (final text in tester.widgetList<Text>(
    find.descendant(
      of: find.byType(StagedList),
      matching: find.byWidgetPredicate(
        (widget) => widget is Text && widget.maxLines == 2,
      ),
    ),
  ))
    text.data ?? text.textSpan!.toPlainText(),
];

/// The times the staged list shows, as a message's are said.
Finder get listTimes => find.descendant(
  of: find.byType(StagedList),
  matching: find.byWidgetPredicate(
    (widget) =>
        widget is Text && RegExp(r'^\d\d:\d\d$').hasMatch(widget.data ?? ''),
  ),
);

/// The icon labelled [label] in the staged list.
Finder listIcon(String label) => find.descendant(
  of: find.byType(StagedList),
  matching: find.byWidgetPredicate(
    (widget) => widget is IconButtonGhost && widget.label == label,
  ),
);

/// The list's row of [words].
Finder rowOf(String words) =>
    find.descendant(of: find.byType(StagedList), matching: find.text(words));

/// What the captures' box holds next, as page 22's does.
const nextWords = "Not now: the picker's notes first, the Gantt";

/// Search's thread as page 22 draws it: round 2 of the picker asked for and
/// drawn, and what the agent asks while you read it.
final roundTwo = [
  YourMessage(
    id: 'r1',
    at: DateTime(2026, 11, 6, 14, 2),
    text: 'Draw round 2 of the picker: the model lives with the agent.',
  ),
  AgentMessage(
    id: 'r2',
    at: DateTime(2026, 11, 6, 14, 5),
    text:
        "Round 2 is drawn: the agent's avatar opens its card, and a new chat's chip opens the same card.",
  ),
  AgentMessage(
    id: 'r3',
    at: DateTime(2026, 11, 6, 14, 9),
    text:
        "While you read it: the Gantt now ends a parked review's bar at its park. Shall I hatch the wait on you next?",
  ),
];

/// A backend whose Search holds [roundTwo] and stages [staged], the newest
/// first, as [searchStaging] does.
FakeBackend onRoundTwo([List<String> staged = const []]) => _staging(
  FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: roundTwo},
    clock: drawingClock(),
  ),
  staged,
);

/// A backend whose Search holds forty messages and stages [staged], the
/// newest first.
FakeBackend onALongThread([List<String> staged = const []]) => _staging(
  FakeBackend(
    chats: ChatState.atRest,
    threads: {ChatState.search.id: messages(40)},
    clock: drawingClock(),
  ),
  staged,
);

FakeBackend _staging(FakeBackend backend, List<String> staged) {
  for (final words in staged.reversed) {
    backend.stageElsewhere(ChatState.search.id, words);
  }
  return backend;
}

/// Rests a mouse on Send until its tip shows.
Future<void> restOnSend(WidgetTester tester) async {
  final mouse = await aMouse(tester);
  await mouse.moveTo(tester.getCenter(find.byType(SendButton)));
  await tester.pump(const Duration(seconds: 1));
  await settle(tester);
}

/// Rests a mouse on the staged tab until its list shows.
Future<void> restOnTheTab(WidgetTester tester) async {
  final mouse = await aMouse(tester);
  await mouse.moveTo(tester.getCenter(stack));
  await tester.pump(Motion.hoverDelay);
  await settle(tester);
}

/// A backend whose Search stages [staged], the newest first, as another
/// device staged them, at the drawings' time.
FakeBackend searchStaging([List<String> staged = const []]) => _staging(
  FakeBackend(chats: ChatState.atRest, clock: drawingClock()),
  staged,
);

/// Opens Search in a desktop window on [backend], its box taking the keys,
/// holding [words].
Future<void> openSearch(
  WidgetTester tester,
  FakeBackend backend, {
  String words = '',
  List<Override> overrides = const [],
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: overrides,
  );
  await showChat(tester, ChatState.search.id);
  await tester.tap(boxField);
  await tester.pump();
  if (words.isNotEmpty) await writeInComposer(tester, words);
  await settle(tester);
}

/// Presses Ctrl+S in the box that has the keys.
Future<void> pressCtrlS(WidgetTester tester) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(LogicalKeyboardKey.keyS);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

/// The connection goes, and is back, which ends each call still on it (A638):
/// what the app reported of it.
Future<Object?> dropConnection(WidgetTester tester, FakeBackend backend) async {
  backend
    ..loseServer(after: const Duration(seconds: 4))
    ..reachServer();
  await backend.dropModels();
  await deliver(tester);
  return tester.takeException();
}

/// The id the server gave Search's staged message [words].
int stagedId(FakeBackend backend, String words) => backend
    .draftOf(ChatState.search.id)!
    .staged
    .firstWhere((staged) => staged.text == words)
    .id;

/// The words Search's server stages, the newest first.
List<String> serverStages(FakeBackend backend) => [
  for (final staged
      in backend.draftOf(ChatState.search.id)?.staged ??
          const <StagedMessage>[])
    staged.text,
];

/// Rests a mouse on the first row of the staged list it opens, and gives
/// the mouse.
Future<TestGesture> restOnTheFirstRow(WidgetTester tester) async {
  final mouse = await aMouse(tester);
  await mouse.moveTo(tester.getCenter(stack));
  await tester.pump(Motion.hoverDelay);
  await settle(tester);
  await mouse.moveTo(tester.getCenter(rowOf(efforts)));
  await settle(tester);
  return mouse;
}

/// A backend that fails every draft written, as a server out of reach
/// does.
class FailsDrafts extends FakeBackend {
  FailsDrafts() : super(chats: ChatState.atRest);

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async => throw const Refused('the server is out of reach');
}

/// A backend that holds each stage, bring back and discard until [letGo],
/// as a slow server does: before it takes it, or, where it [answersLater],
/// after, its answer alone on its way. Where it [holdsSends], it holds each
/// send for good, as one that never answers.
class HoldsChanges extends FakeBackend {
  HoldsChanges({this.answersLater = false, this.holdsSends = false})
    : super(chats: ChatState.atRest);

  final bool answersLater;
  final bool holdsSends;

  final _held = Completer<void>();

  /// Lets every change held go, and those after it.
  void letGo() => _held.complete();

  Future<ChatDraft> _hold(Future<ChatDraft> Function() change) =>
      connections.apart(
        () => answersLater
            ? change().then((stored) => _held.future.then((_) => stored))
            : _held.future.then((_) => change()),
      );

  @override
  Future<ChatDraft> stage(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? sendId,
  }) => _hold(
    () => super.stage(
      chat,
      text,
      images: images,
      chips: chips,
      extra: extra,
      sendId: sendId,
    ),
  );

  @override
  Future<ChatDraft> bringBack(ChatId chat, int staged) =>
      _hold(() => super.bringBack(chat, staged));

  @override
  Future<ChatDraft> discardStaged(ChatId chat, int staged) =>
      _hold(() => super.discardStaged(chat, staged));

  @override
  Future<void> send(
    ChatId chat,
    String text, {
    List<YourImage> images = const [],
    bool keepsDraft = false,
    List<MessageChip> chips = const [],
    String? sendId,
    bool stopsLoop = false,
  }) async {
    if (holdsSends) await Completer<void>().future;
    return super.send(
      chat,
      text,
      images: images,
      keepsDraft: keepsDraft,
      chips: chips,
      sendId: sendId,
      stopsLoop: stopsLoop,
    );
  }
}

/// A backend that holds each draft written until [letGo], then fails it,
/// as a server that drops out does.
class HoldsDraftsThenFails extends FakeBackend {
  HoldsDraftsThenFails() : super(chats: ChatState.atRest);

  final _held = Completer<void>();

  void letGo() => _held.complete();

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    await _held.future;
    throw const Refused('the server is out of reach');
  }
}

/// A backend that refuses every stage, as a server out of reach does.
class RefusesStage extends FakeBackend {
  RefusesStage() : super(chats: ChatState.atRest);

  @override
  Future<ChatDraft> stage(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    String? sendId,
  }) async => throw const Refused('the server is out of reach');
}

/// A backend that holds each discard until [letGo], then refuses it, as a
/// server that drops out does.
class HoldsDiscardsThenRefuses extends FakeBackend {
  HoldsDiscardsThenRefuses() : super(chats: ChatState.atRest);

  final _held = Completer<void>();

  void letGo() => _held.complete();

  @override
  Future<ChatDraft> discardStaged(ChatId chat, int staged) async {
    await _held.future;
    throw const Refused('the server is out of reach');
  }
}

/// A backend that holds the first draft written until [letGo], then fails
/// it, and takes every draft after it, as a server that drops out and
/// comes back does.
class FailsTheFirstDraft extends FakeBackend {
  FailsTheFirstDraft() : super(chats: ChatState.atRest);

  final _held = Completer<void>();
  var _first = true;

  void letGo() => _held.complete();

  @override
  Future<ChatDraft> setDraft(
    ChatId chat,
    String text, {
    List<DraftImage> images = const [],
    List<MessageChip> chips = const [],
    String? extra,
    DraftTyped? typed,
  }) async {
    if (!_first) {
      return super.setDraft(
        chat,
        text,
        images: images,
        chips: chips,
        extra: extra,
        typed: typed,
      );
    }
    _first = false;
    await _held.future;
    throw const Refused('the server is out of reach');
  }
}

void main() {
  group(
    "Given Search open on the desktop, its box holding On the picker's card, keep the efforts on one row.,",
    () {
      testWidgets(
        'when you press Ctrl+S, '
        "then its words go onto Search's staged list, and the box empties, keeping its focus.",
        (tester) async {
          final backend = searchStaging();
          await openSearch(tester, backend, words: efforts);

          await pressCtrlS(tester);
          await deliver(tester);

          expect(serverStages(backend), [efforts]);
          expect(written(tester), '');
          expect(
            tester.widget<EditableText>(boxField).focusNode.hasFocus,
            isTrue,
          );
        },
      );

      testWidgets('when you right-click Send, '
          "then its words go onto Search's staged list, and the box empties.", (
        tester,
      ) async {
        final backend = searchStaging();
        await openSearch(tester, backend, words: efforts);

        await tester.tap(find.byType(SendButton), buttons: kSecondaryButton);
        await deliver(tester);

        expect(serverStages(backend), [efforts]);
        expect(written(tester), '');
      });

      testWidgets('when you rest the pointer on Send, '
          'then its tip says a right-click stages, and names Ctrl+S.', (
        tester,
      ) async {
        await openSearch(tester, searchStaging(), words: efforts);

        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(find.byType(SendButton)));
        await tester.pump(const Duration(seconds: 1));
        await settle(tester);

        expect(
          find.textContaining(
            'Send · a right-click stages it',
            findRichText: true,
          ),
          findsOneWidget,
        );
        expect(
          find.textContaining('Ctrl+S', findRichText: true),
          findsOneWidget,
        );
      });

      testWidgets(
        'when you press Ctrl+S, '
        "then the tab stands on the box's top edge, its inset in from its end, its stack alone.",
        (tester) async {
          await openSearch(tester, searchStaging(), words: efforts);

          await pressCtrlS(tester);
          await settle(tester);

          expect(tester.getRect(tab).bottom, onTheBoxEdge(tester));
          expect(
            tester.getRect(tab).right,
            moreOrLessEquals(
              tester.getRect(box).right -
                  StagedTab.fromEndOf(tester.element(tab)) * zoomOf(tester),
              epsilon: 1,
            ),
          );
          expect(tabCount(1), findsNothing);
        },
      );

      testWidgets(
        'when you press Ctrl+S, '
        'then midway its words slide down out of the box, fading, as the tab rises from its edge.',
        (tester) async {
          await openSearch(tester, searchStaging(), words: efforts);

          await pressCtrlS(tester);
          await tester.pump(midMotion);

          expect(fadeOf(tester, leaving(efforts)), inExclusiveRange(0, 1));
          expect(tester.getRect(tab).top, partWay(tester));
        },
      );

      testWidgets(
        'when you press Ctrl+S, '
        "then by motion.md's limit the tab stands on the box's edge, and its words are gone.",
        (tester) async {
          await openSearch(tester, searchStaging(), words: efforts);

          await pressCtrlS(tester);
          final moved = await settle(tester);

          expect(tester.getRect(tab).bottom, onTheBoxEdge(tester));
          expect(leaving(efforts), findsNothing);
          expect(moved, lessThanOrEqualTo(motionLimit));
        },
      );
    },
  );

  testWidgets(
    "Given Search open on the desktop, its box holding On the picker's card, keep the efforts on one row., the system asking for no animations, "
    'when you press Ctrl+S, '
    "then one frame after, the tab stands on the box's edge, and nothing moves.",
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, searchStaging(), words: efforts);

      await pressCtrlS(tester);
      await tester.pump();

      expect(tester.getRect(tab).bottom, onTheBoxEdge(tester));
      expect(moving(tester), isFalse);
    },
  );

  group(
    "Given Search open on the desktop, On the picker's card, keep the efforts on one row. staged, its box empty,",
    () {
      testWidgets('when you click the tab, '
          'then its words come back into the box, the caret at their end.', (
        tester,
      ) async {
        final backend = searchStaging([efforts]);
        await openSearch(tester, backend);

        await tester.tap(stack);
        await tester.pump();

        expect(written(tester), efforts);
        expect(
          tester.widget<EditableText>(boxField).controller.selection,
          const TextSelection.collapsed(offset: efforts.length),
        );
      });

      testWidgets(
        'when you click the tab, '
        "then the server brings it back, and the tab sinks away by motion.md's limit.",
        (tester) async {
          final backend = searchStaging([efforts]);
          await openSearch(tester, backend);
          final id = stagedId(backend, efforts);

          await tester.tap(stack);
          await tester.pump();
          final moved = await settle(tester);

          expect(backend.staging, [('bringBack', id)]);
          expect(stack, findsNothing);
          expect(moved, lessThanOrEqualTo(motionLimit));
        },
      );

      testWidgets(
        'when you click the tab, '
        'then midway its words rise into the box, fading in, as the tab sinks behind its edge.',
        (tester) async {
          await openSearch(tester, searchStaging([efforts]));

          await tester.tap(stack);
          await tester.pump();
          await tester.pump(midMotion);
          final wordsMidway = tester.getRect(boxField).top;
          final fade = fadeOf(tester, boxField);
          expect(tester.getRect(tab).top, partWay(tester));
          await settle(tester);

          expect(wordsMidway, greaterThan(tester.getRect(boxField).top));
          expect(fade, inExclusiveRange(0, 1));
        },
      );

      testWidgets('when you press Ctrl+S, '
          'then its words come back into the box.', (tester) async {
        await openSearch(tester, searchStaging([efforts]));

        await pressCtrlS(tester);

        expect(written(tester), efforts);
      });

      testWidgets(
        'when you write Not now in the box and click the tab, '
        'then its words come back into the box, and what you wrote is staged in their place.',
        (tester) async {
          final backend = searchStaging([efforts]);
          await openSearch(tester, backend);
          await writeInComposer(tester, gantt);

          await tester.tap(stack);
          await deliver(tester);
          await settle(tester);

          expect(written(tester), efforts);
          expect(serverStages(backend), [gantt]);
          expect(stack, findsOneWidget);
        },
      );
    },
  );

  testWidgets(
    "Given Search open on the desktop, On the picker's card, keep the efforts on one row. staged, its box empty, the system asking for no animations, "
    'when you click the tab, '
    'then one frame after, its words are in the box, the tab is gone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, searchStaging([efforts]));

      await tester.tap(stack);
      await tester.pump();

      expect(written(tester), efforts);
      expect(stack, findsNothing);
      expect(moving(tester), isFalse);
    },
  );

  group(
    "Given Search open on the desktop, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., its box empty,",
    () {
      testWidgets('when it opens, '
          'then the tab shows 2.', (tester) async {
        await openSearch(tester, searchStaging([efforts, codex]));

        expect(tabCount(2), findsOneWidget);
      });

      testWidgets('when you rest the pointer on the tab, '
          'then it lists both, the newest first.', (tester) async {
        await openSearch(tester, searchStaging([efforts, codex]));

        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stack));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        expect(listed(tester), [efforts, codex]);
      });

      testWidgets('when you rest the pointer on the tab, '
          "then it lists them only once a hover's wait has passed.", (
        tester,
      ) async {
        await openSearch(tester, searchStaging([efforts, codex]));

        final listing = await restMouseReading(
          tester,
          stack,
          () => listed(tester).join(' · '),
        );

        expect(listing, (halfway: '', rested: '$efforts · $codex'));
      });

      testWidgets('when you rest the pointer on the second row, '
          'then by motion.md\'s limit its icons show in place of its time.', (
        tester,
      ) async {
        await openSearch(tester, searchStaging([efforts, codex]));
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stack));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        await mouse.moveTo(tester.getCenter(rowOf(codex)));
        await tester.pump();
        await tester.pump(motionLimit);

        expect(listIcon('Bring it back'), findsOneWidget);
        expect(fadeOf(tester, listIcon('Discard it')), 1);
        expect(listTimes, findsOneWidget);
      });

      testWidgets(
        "when you rest the pointer on the newest row and move it onto its Bring it back, "
        'then its tip says Bring it back, naming Ctrl+S.',
        (tester) async {
          await openSearch(tester, searchStaging([efforts, codex]));
          final mouse = await aMouse(tester);
          await mouse.moveTo(tester.getCenter(stack));
          await tester.pump(Motion.hoverDelay);
          await settle(tester);
          await mouse.moveTo(tester.getCenter(rowOf(efforts)));
          await tester.pump();
          await tester.pump(motionLimit);

          await mouse.moveTo(tester.getCenter(listIcon('Bring it back')));
          await settle(tester);

          expect(
            tipSays(listIcon('Bring it back'), 'Bring it back', keys: 'Ctrl+S'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        "when you rest the pointer on the second row and move it onto its Bring it back, "
        'then its tip says Bring it back, naming no key.',
        (tester) async {
          await openSearch(tester, searchStaging([efforts, codex]));
          final mouse = await aMouse(tester);
          await mouse.moveTo(tester.getCenter(stack));
          await tester.pump(Motion.hoverDelay);
          await settle(tester);
          await mouse.moveTo(tester.getCenter(rowOf(codex)));
          await tester.pump();
          await tester.pump(motionLimit);

          await mouse.moveTo(tester.getCenter(listIcon('Bring it back')));
          await settle(tester);

          expect(
            tipSays(listIcon('Bring it back'), 'Bring it back'),
            findsOneWidget,
          );
        },
      );

      testWidgets('when you rest the pointer on the second row, '
          'then midway its icons are fading in as its time fades out.', (
        tester,
      ) async {
        await openSearch(tester, searchStaging([efforts, codex]));
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stack));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        await mouse.moveTo(tester.getCenter(rowOf(codex)));
        await tester.pump();
        await tester.pump(midMotion);

        expect(fadeOf(tester, listIcon('Discard it')), inExclusiveRange(0, 1));
        expect(fadeOf(tester, listTimes.last), inExclusiveRange(0, 1));
      });

      testWidgets('when you click the second row, '
          'then its words come back into the box, and the list closes.', (
        tester,
      ) async {
        final backend = searchStaging([efforts, codex]);
        await openSearch(tester, backend);
        final id = stagedId(backend, codex);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stack));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);

        await click(tester, mouse, rowOf(codex));
        await deliver(tester);
        await settle(tester);

        expect(written(tester), codex);
        expect(backend.staging, [('bringBack', id)]);
        expect(find.byType(StagedList), findsNothing);
      });

      testWidgets("when you click the second row's discard icon, "
          'then it leaves the list and the server, and the box stays empty.', (
        tester,
      ) async {
        final backend = searchStaging([efforts, codex]);
        await openSearch(tester, backend);
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stack));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);
        await mouse.moveTo(tester.getCenter(rowOf(codex)));
        await tester.pump();

        await click(tester, mouse, listIcon('Discard it'));
        await deliver(tester);
        await settle(tester);

        expect(listed(tester), [efforts]);
        expect(serverStages(backend), [efforts]);
        expect(written(tester), '');
      });

      testWidgets("when you click the first row's bring-back icon, "
          'then its words come back into the box.', (tester) async {
        await openSearch(tester, searchStaging([efforts, codex]));
        final mouse = await aMouse(tester);
        await mouse.moveTo(tester.getCenter(stack));
        await tester.pump(Motion.hoverDelay);
        await settle(tester);
        await mouse.moveTo(tester.getCenter(rowOf(efforts)));
        await tester.pump();

        await click(tester, mouse, listIcon('Bring it back'));
        await tester.pump();

        expect(written(tester), efforts);
      });
    },
  );

  group(
    "Given Search's list open on the desktop, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., the pointer on the first row,",
    () {
      testWidgets("when you click the first row's discard icon, "
          'then midway it folds in place as the list shortens.', (
        tester,
      ) async {
        await openSearch(tester, searchStaging([efforts, codex]));
        final mouse = await restOnTheFirstRow(tester);
        double tall() => tester.getSize(find.byType(StagedList)).height;
        final before = tall();

        await click(tester, mouse, listIcon('Discard it'));
        await tester.pump();
        await tester.pump(midMotion);
        final rows = rowOf(efforts).evaluate().length;
        final midway = tall();
        await tester.pump(motionLimit);

        expect(rows, 1);
        expect(midway, inExclusiveRange(tall(), before));
      });

      testWidgets(
        "when you click the first row's discard icon, "
        "then by motion.md's limit it has gone, and the second row stands where it stood.",
        (tester) async {
          await openSearch(tester, searchStaging([efforts, codex]));
          final mouse = await restOnTheFirstRow(tester);
          final second = tester.getRect(rowOf(codex));

          await click(tester, mouse, listIcon('Discard it'));
          await tester.pump();
          await tester.pump(motionLimit);

          expect(rowOf(efforts), findsNothing);
          expect(moving(tester), isFalse);
          expect(
            tester.getRect(rowOf(codex)).topLeft,
            offsetMoreOrLessEquals(second.topLeft, epsilon: .01),
          );
        },
      );
    },
  );

  testWidgets(
    "Given Search's list open on the desktop, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., the pointer on the first row, the system asking for no animations, "
    "when you click the first row's discard icon, "
    'then one frame after, it has gone, and nothing moves.',
    (tester) async {
      setReducedMotion(tester);
      await openSearch(tester, searchStaging([efforts, codex]));
      final mouse = await restOnTheFirstRow(tester);

      await click(tester, mouse, listIcon('Discard it'));
      await tester.pump();

      expect(rowOf(efforts), findsNothing);
      expect(moving(tester), isFalse);
    },
  );

  testWidgets(
    "Given Search open on the desktop, Ask **Search** and @Search (chat 2) to look. staged, "
    'when you rest the pointer on the tab, '
    'then its row reads its words as its bubble does, with no marks and no address.',
    (tester) async {
      await openSearch(
        tester,
        searchStaging(['Ask **Search** and @Search (chat 2) to look.']),
      );

      await restOnTheTab(tester);

      expect(listed(tester), ['Ask Search and @Search to look.']);
    },
  );

  testWidgets(
    'Given Search open on the desktop, its draft Erase these words written, Bring this back staged, '
    'when you erase the words and click the tab before the pause writes it, '
    'then Bring this back comes into the box, and the server stages nothing.',
    (tester) async {
      final backend = searchStaging(['Bring this back']);
      await openSearch(tester, backend, words: 'Erase these words');
      await tester.pump(draftPause);
      await deliver(tester);

      await writeInComposer(tester, '');
      await tester.tap(stack);
      await deliver(tester);
      await settle(tester);

      expect(written(tester), 'Bring this back');
      expect(serverStages(backend), isEmpty);
    },
  );

  group(
    'Given Search open on the desktop, Bring this back staged, its box holding Do not lose these words, which the server fails to write,',
    () {
      testWidgets('when you click the tab, '
          'then the box holds Do not lose these words again.', (tester) async {
        final backend = FailsDrafts()
          ..stageElsewhere(ChatState.search.id, 'Bring this back');
        await openSearch(tester, backend, words: 'Do not lose these words');

        final reported = await reportedWhile(() async {
          await tester.tap(stack);
          await deliver(tester);
          await settle(tester);
        });

        expect(written(tester), 'Do not lose these words');
        expect(
          reported.map((error) => '$error'),
          contains('Refused: the server is out of reach'),
        );
      });

      testWidgets('when you click the tab, '
          'then Bring this back stays staged, on the server and in the tab.', (
        tester,
      ) async {
        final backend = FailsDrafts()
          ..stageElsewhere(ChatState.search.id, 'Bring this back');
        await openSearch(tester, backend, words: 'Do not lose these words');

        final reported = await reportedWhile(() async {
          await tester.tap(stack);
          await deliver(tester);
          await settle(tester);
        });

        expect(serverStages(backend), ['Bring this back']);
        expect(tester.getRect(tab).bottom, onTheBoxEdge(tester));
        expect(
          reported.map((error) => '$error'),
          contains('Refused: the server is out of reach'),
        );
      });
    },
  );

  testWidgets(
    'Given Search open on the desktop, Bring this back staged, its box holding Do not lose these words, whose draft write is on its way, '
    'when you click the tab, then that write fails, '
    'then the box holds Do not lose these words again, as the server refused.',
    (tester) async {
      final backend = HoldsDraftsThenFails()
        ..stageElsewhere(ChatState.search.id, 'Bring this back');
      await openSearch(tester, backend, words: 'Do not lose these words');
      await tester.pump(draftPause);
      await deliver(tester);

      final reported = await reportedWhile(() async {
        await tester.tap(stack);
        await tester.pump();
        backend.letGo();
        await deliver(tester);
        await settle(tester);
      });

      expect(written(tester), 'Do not lose these words');
      expect(
        reported.map((error) => '$error'),
        contains('Refused: the server is out of reach'),
      );
    },
  );

  testWidgets(
    'Given Search open on the desktop, Send this once staged, its bring back on its way, '
    'when you send its words, then the bring back answers, '
    'then the box stays empty while the send is on its way.',
    (tester) async {
      final backend = HoldsChanges(holdsSends: true)
        ..stageElsewhere(ChatState.search.id, 'Send this once');
      await openSearch(tester, backend);
      await tester.tap(stack);
      await tester.pump();

      await sendFromComposer(tester, 'Send this once');
      backend.letGo();
      await deliver(tester);
      await settle(tester);

      expect(written(tester), isEmpty);
    },
  );

  testWidgets(
    'Given Search open on the desktop, its box empty, Discard this staged, its discard taken and its answer on its way, '
    'when another device writes Newer from the phone, then the answer comes, '
    'then the box holds Newer from the phone.',
    (tester) async {
      final backend = HoldsChanges(answersLater: true)
        ..stageElsewhere(ChatState.search.id, 'Discard this');
      await openSearch(tester, backend);
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(stack));
      await tester.pump(Motion.hoverDelay);
      await settle(tester);
      await mouse.moveTo(tester.getCenter(rowOf('Discard this')));
      await tester.pump();
      await click(tester, mouse, listIcon('Discard it'));
      await deliver(tester);

      backend.writeDraftElsewhere(ChatState.search.id, 'Newer from the phone');
      await deliver(tester);
      backend.letGo();
      await deliver(tester);
      await settle(tester);

      expect(written(tester), 'Newer from the phone');
    },
  );

  testWidgets(
    'Given Search open on the desktop, its box empty, Discard this staged, its discard on its way, '
    'when another device writes Written on the phone, then the discard answers, '
    'then the box holds Written on the phone.',
    (tester) async {
      final backend = HoldsChanges()
        ..stageElsewhere(ChatState.search.id, 'Discard this');
      await openSearch(tester, backend);
      final mouse = await aMouse(tester);
      await mouse.moveTo(tester.getCenter(stack));
      await tester.pump(Motion.hoverDelay);
      await settle(tester);
      await mouse.moveTo(tester.getCenter(rowOf('Discard this')));
      await tester.pump();
      await click(tester, mouse, listIcon('Discard it'));

      backend.writeDraftElsewhere(ChatState.search.id, 'Written on the phone');
      await deliver(tester);
      backend.letGo();
      await deliver(tester);
      await settle(tester);

      expect(written(tester), 'Written on the phone');
    },
  );

  group(
    'Given Search open on the desktop, its box empty, Keep this staged staged, its discard on its way,',
    () {
      testWidgets(
        'when another device writes Newer from the phone, then the server refuses the discard, '
        'then the box holds Newer from the phone, as the server does.',
        (tester) async {
          final backend = HoldsDiscardsThenRefuses()
            ..stageElsewhere(ChatState.search.id, 'Keep this staged');
          await openSearch(tester, backend);
          final mouse = await aMouse(tester);
          await mouse.moveTo(tester.getCenter(stack));
          await tester.pump(Motion.hoverDelay);
          await settle(tester);
          await mouse.moveTo(tester.getCenter(rowOf('Keep this staged')));
          await tester.pump();
          await click(tester, mouse, listIcon('Discard it'));
          await deliver(tester);

          await reportedWhile(() async {
            backend.writeDraftElsewhere(
              ChatState.search.id,
              'Newer from the phone',
            );
            await deliver(tester);
            backend.letGo();
            await deliver(tester);
            await settle(tester);
          });

          expect(
            [written(tester), backend.draftOf(ChatState.search.id)!.text],
            ['Newer from the phone', 'Newer from the phone'],
          );
        },
      );

      testWidgets(
        'when another device writes Newer from the phone, then the server refuses the discard, '
        'then Keep this staged stays staged, and the refusal is reported.',
        (tester) async {
          final backend = HoldsDiscardsThenRefuses()
            ..stageElsewhere(ChatState.search.id, 'Keep this staged');
          await openSearch(tester, backend);
          final mouse = await aMouse(tester);
          await mouse.moveTo(tester.getCenter(stack));
          await tester.pump(Motion.hoverDelay);
          await settle(tester);
          await mouse.moveTo(tester.getCenter(rowOf('Keep this staged')));
          await tester.pump();
          await click(tester, mouse, listIcon('Discard it'));
          await deliver(tester);

          final reported = await reportedWhile(() async {
            backend.writeDraftElsewhere(
              ChatState.search.id,
              'Newer from the phone',
            );
            await deliver(tester);
            backend.letGo();
            await deliver(tester);
            await settle(tester);
          });

          expect(serverStages(backend), ['Keep this staged']);
          expect(reported.map((error) => '$error'), [
            'Refused: the server is out of reach',
          ]);
        },
      );
    },
  );

  group(
    'Given Search open on the desktop, Bring this back staged, its box holding Words to stage, whose draft write is on its way,',
    () {
      testWidgets(
        'when you click the tab, then that write fails and the bring back goes through, '
        'then the box holds Bring this back, and Words to stage is staged.',
        (tester) async {
          final backend = FailsTheFirstDraft()
            ..stageElsewhere(ChatState.search.id, 'Bring this back');
          await openSearch(tester, backend, words: 'Words to stage');
          await tester.pump(draftPause);
          await deliver(tester);

          await reportedWhile(() async {
            await tester.tap(stack);
            await tester.pump();
            backend.letGo();
            await deliver(tester);
            await settle(tester);
          });

          expect(
            [written(tester), serverStages(backend)],
            [
              'Bring this back',
              ['Words to stage'],
            ],
          );
        },
      );

      testWidgets(
        'when you click the tab, then that write fails and the bring back goes through, '
        'and another device then writes Newer from the phone, '
        'then the box holds Newer from the phone, as the server does.',
        (tester) async {
          final backend = FailsTheFirstDraft()
            ..stageElsewhere(ChatState.search.id, 'Bring this back');
          await openSearch(tester, backend, words: 'Words to stage');
          await tester.pump(draftPause);
          await deliver(tester);
          await reportedWhile(() async {
            await tester.tap(stack);
            await tester.pump();
            backend.letGo();
            await deliver(tester);
            await settle(tester);
          });

          backend.writeDraftElsewhere(
            ChatState.search.id,
            'Newer from the phone',
          );
          await deliver(tester);
          await settle(tester);

          expect(
            [written(tester), backend.draftOf(ChatState.search.id)!.text],
            ['Newer from the phone', 'Newer from the phone'],
          );
        },
      );
    },
  );

  group(
    'Given Search open on the desktop, Stage this staged with Ctrl+S, its stage on its way,',
    () {
      testWidgets('when you click the tab, then the stage answers, '
          'then Stage this is in the box once.', (tester) async {
        final backend = HoldsChanges();
        await openSearch(tester, backend, words: 'Stage this');
        await pressCtrlS(tester);
        await settle(tester);

        await tester.tap(stack);
        await tester.pump();
        backend.letGo();
        await deliver(tester);
        await settle(tester);

        expect(written(tester), 'Stage this');
      });

      testWidgets('when you click the tab, then the stage answers, '
          'then the server stages nothing, and nothing is reported.', (
        tester,
      ) async {
        final backend = HoldsChanges();
        await openSearch(tester, backend, words: 'Stage this');
        await pressCtrlS(tester);
        await settle(tester);

        final errors = await reportedWhile(() async {
          await tester.tap(stack);
          await tester.pump();
          backend.letGo();
          await deliver(tester);
          await settle(tester);
        });

        expect(serverStages(backend), isEmpty);
        expect(errors, isEmpty);
      });
    },
  );

  testWidgets(
    'Given Search open on the desktop, Originally staged staged, its box holding Written words, '
    'when you click the tab, then click it again before the server answers, '
    'then the box holds Written words, and Originally staged is staged again.',
    (tester) async {
      final backend = HoldsChanges()
        ..stageElsewhere(ChatState.search.id, 'Originally staged');
      await openSearch(tester, backend, words: 'Written words');

      await tester.tap(stack);
      await tester.pump();
      await tester.tap(stack);
      await tester.pump();
      backend.letGo();
      await deliver(tester);
      await settle(tester);

      expect(written(tester), 'Written words');
      expect(serverStages(backend), ['Originally staged']);
    },
  );

  testWidgets('Given Search open on the desktop, its box empty, '
      "when another device stages Not now: the picker's notes first, the Gantt after., "
      "then the tab rises on the box's edge.", (tester) async {
    final backend = searchStaging();
    await openSearch(tester, backend);

    backend.stageElsewhere(ChatState.search.id, gantt);
    await deliver(tester);
    await settle(tester);

    expect(tester.getRect(tab).bottom, onTheBoxEdge(tester));
  });

  testWidgets(
    'Given Search open on the desktop on a long thread scrolled up from its end, nothing staged, '
    "when another device stages On the picker's card, keep the efforts on one row., "
    'then the button to the latest stands as far above the tab as it stood above the box.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {ChatState.search.id: messages(40)},
      );
      await openSearch(tester, backend);
      await scrollUp(tester, 300);
      final latest = find.ancestor(
        of: toTheLatest,
        matching: find.byType(JumpButton),
      );
      final over = tester.getRect(box).top - tester.getRect(latest).bottom;

      backend.stageElsewhere(ChatState.search.id, efforts);
      await deliver(tester);
      await settle(tester);

      expect(
        tester.getRect(latest).bottom,
        moreOrLessEquals(tester.getRect(tab).top - over, epsilon: 1),
      );
    },
  );

  testWidgets(
    "Given Search open on the desktop, its box holding Compare this and Search's screen as an image, "
    'when you press Ctrl+S and click the tab, '
    'then its words come back with the image waiting after them, and the server staged its words alone.',
    (tester) async {
      final backend = searchStaging();
      await openSearch(tester, backend, words: 'Compare this ');
      waitInComposer(
        tester,
        ChatState.search.id,
        YourImage(name: 'search.png', bytes: searchScreen()),
      );
      await tester.pump();

      await pressCtrlS(tester);
      await deliver(tester);
      await settle(tester);
      await tester.tap(stack);
      await deliver(tester);

      expect(drawnInComposer(tester), 'Compare this <1> ');
      expect(chipOf('search.png'), findsOneWidget);
      expect(backend.staging.first, ('stage', 'Compare this '));
    },
  );

  testWidgets(
    "Given Search open on the desktop on a server that can't stage, its box holding On the picker's card, keep the efforts on one row., "
    'when you press Ctrl+S, '
    'then its words come back into the box, and the refusal is reported.',
    (tester) async {
      await openSearch(tester, RefusesStage(), words: efforts);

      final reported = await reportedWhile(() async {
        await pressCtrlS(tester);
        await deliver(tester);
      });
      await settle(tester);

      expect(written(tester), efforts);
      expect(reported, [isA<Refused>()]);
      expect(stack, findsNothing);
    },
  );

  group(
    "Given Search open on the desktop, its thread on the picker's round 2, its box holding On the picker's card, keep the efforts on one row., the pointer resting on Send,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, onRoundTwo(), words: efforts);
        await restOnSend(tester);

        expect(await captureWindow(tester, 'a104/write.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, onRoundTwo(), words: efforts);
        await restOnSend(tester);

        expect(await captureWindow(tester, 'a104/write.dark'), desktopDrawing);
      });
    },
  );

  group(
    "Given Search open on the desktop, its thread on the picker's round 2, On the picker's card, keep the efforts on one row. staged, Not now: the picker's notes first, the Gantt written in its box,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, onRoundTwo([efforts]), words: nextWords);

        expect(
          await captureWindow(tester, 'a104/staged.light'),
          desktopDrawing,
        );
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, onRoundTwo([efforts]), words: nextWords);

        expect(await captureWindow(tester, 'a104/staged.dark'), desktopDrawing);
      });
    },
  );

  group(
    "Given Search open on the desktop, its thread on the picker's round 2, Check that a Codex chat's card shows terra's efforts. staged, then On the picker's card, keep the efforts on one row., Not now: the picker's notes first, the Gantt written in its box, the pointer resting on the tab,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(
          tester,
          onRoundTwo([efforts, codex]),
          words: nextWords,
        );
        await restOnTheTab(tester);

        expect(await captureWindow(tester, 'a104/two.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(
          tester,
          onRoundTwo([efforts, codex]),
          words: nextWords,
        );
        await restOnTheTab(tester);

        expect(await captureWindow(tester, 'a104/two.dark'), desktopDrawing);
      });
    },
  );

  group(
    "Given Search open on the desktop, its thread on the picker's round 2, On the picker's card, keep the efforts on one row. staged and clicked back into its box,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, onRoundTwo([efforts]));
        await tester.tap(stack);
        await deliver(tester);
        await settle(tester);

        expect(await captureWindow(tester, 'a104/back.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, onRoundTwo([efforts]));
        await tester.tap(stack);
        await deliver(tester);
        await settle(tester);

        expect(await captureWindow(tester, 'a104/back.dark'), desktopDrawing);
      });
    },
  );

  group(
    "Given Search open on the desktop on a long thread, On the picker's card, keep the efforts on one row. staged, Not now: the picker's notes first, the Gantt written in its box, scrolled up from its end,",
    () {
      testWidgets('when it is captured in the light theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.light);
        await openSearch(tester, onALongThread([efforts]), words: nextWords);
        await scrollUp(tester, 300);

        expect(await captureWindow(tester, 'a104/up.light'), desktopDrawing);
      });

      testWidgets('when it is captured in the dark theme, '
          'then the capture is the size of a desktop drawing.', (tester) async {
        setSystemBrightness(tester, Brightness.dark);
        await openSearch(tester, onALongThread([efforts]), words: nextWords);
        await scrollUp(tester, 300);

        expect(await captureWindow(tester, 'a104/up.dark'), desktopDrawing);
      });
    },
  );

  testWidgets(
    'Given Stage this staged in Search with Ctrl+S, on its way to a server that may take one send twice, '
    'when the connection goes and comes back, '
    'then Stage this is back in the box, and its call, cut, is reported (A638).',
    (tester) async {
      final backend = HoldsChanges();
      await openSearch(
        tester,
        backend,
        words: 'Stage this',
        overrides: [sendsAgainProvider.overrideWithValue(false)],
      );
      await pressCtrlS(tester);

      final reported = await dropConnection(tester, backend);
      await settle(tester);

      expect(
        (box: written(tester), cut: reported is CallCut),
        (box: 'Stage this', cut: true),
      );
    },
  );

  group(
    'Given a message staged in Search, to a server that may take one send twice, its call cut as the connection went and came back, and "Next." written in the box in its place and kept,',
    () {
      Future<HoldsChanges> stageThenWrite(WidgetTester tester) async {
        final backend = HoldsChanges();
        await openSearch(
          tester,
          backend,
          words: 'Stage this',
          overrides: [sendsAgainProvider.overrideWithValue(false)],
        );
        await pressCtrlS(tester);
        await dropConnection(tester, backend);
        await writeInComposer(tester, 'Next.');
        await tester.pump(draftPause);
        await deliver(tester);
        return backend;
      }

      testWidgets('when the call never gets there, '
          'then the server keeps Next. as its draft (A568).', (tester) async {
        final backend = await stageThenWrite(tester);

        expect(backend.draftOf(ChatState.search.id)?.text, 'Next.');
      });

      testWidgets(
        'when the stage reaches the server after it, '
        'then the message is staged, and the composer and the server hold Next.',
        (tester) async {
          final backend = await stageThenWrite(tester);

          backend.letGo();
          await deliver(tester);
          await settle(tester);

          final draft = backend.draftOf(ChatState.search.id)!;
          expect(
            (
              box: written(tester),
              server: draft.text,
              staged: draft.staged.map((each) => each.text).join(' | '),
            ),
            (box: 'Next.', server: 'Next.', staged: 'Stage this'),
          );
        },
      );
    },
  );
}
