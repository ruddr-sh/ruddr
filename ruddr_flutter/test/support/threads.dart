import 'dart:math' as math;

import 'package:clock/clock.dart' show Clock;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show RenderCustomPaint;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/thread.dart'
    show AgentMessage, YourMessage;
import 'package:ruddr_flutter/src/shell/chat_threads.dart';
import 'package:ruddr_flutter/src/shell/copy_button.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/list_groups.dart' show Standing;
import 'package:ruddr_flutter/src/shell/message_frame.dart';
import 'package:ruddr_flutter/src/shell/on_its_way.dart' show OnItsWayFace;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/shell/window_frame.dart' show WindowFrame;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/touch_target.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart'
    show GlideScrollView;

import 'app.dart';
import 'calls.dart' show containerOf;
import 'captures.dart';
import 'motion.dart';
import 'pages.dart';
import 'phone.dart';
import 'thread_fixtures.dart';

// Driving a chat's threads in tests (threads.md): the app on Design pages'
// threads, desktop or phone, and what a test finds and does in them.

/// The time the threads' tests tell: design page 11's, after the last
/// reply.
final threadsTime = Threaded.at(15, 46);

/// Starts the app as a desktop drawing on [backend], telling design page
/// 11's time, with Design pages open, in a window [size] big, framed by
/// [frame] where its keys are the desktop's, as Up's; on the phone's
/// platform rather than the desktop's when [onPhone], as a tablet's; with
/// any other [overrides].
Future<void> startThreaded(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = desktopDrawing,
  WindowFrame? frame,
  bool? onPhone,
  List<Override> overrides = const [],
  Clock? clock,
}) async {
  tester.view
    ..physicalSize = size
    ..devicePixelRatio = 1;
  addTearDown(tester.view.reset);
  await pumpApp(
    tester,
    backend: backend,
    clock: clock ?? drawingClock(threadsTime),
    frame: frame,
    onPhone: onPhone,
    overrides: overrides,
  );
  await readDecisions(tester);
  await showChat(tester, Threaded.chat.id);
}

/// Starts the app on the phone, at its drawing's size or [size], on
/// [backend], telling design page 11's time, with Design pages open, and
/// waits out its doors row opening as its threads come in (A95), with any
/// other [overrides].
Future<void> startThreadedPhone(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = phoneDrawing,
  List<Override> overrides = const [],
}) async {
  setWindowSize(tester, size);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(threadsTime),
    onPhone: true,
    overrides: overrides,
  );
  await readDecisions(tester);
  await showChat(tester, Threaded.chat.id);
  await settle(tester);
}

/// Starts on Design pages, on [backend], with its Threads open in the
/// panel, in a window [size] big, framed by [frame] where a drag sets its
/// sides, with any other [overrides], telling [clock]'s time where it's given,
/// and waits out what that moves.
Future<void> showThreads(
  WidgetTester tester,
  FakeBackend backend, {
  Size size = desktopDrawing,
  WindowFrame? frame,
  List<Override> overrides = const [],
  Clock? clock,
}) async {
  await startThreaded(
    tester,
    backend,
    size: size,
    frame: frame,
    overrides: overrides,
    clock: clock,
  );
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

/// [backend] with Design pages' threads told to it, each with its messages,
/// beside the decisions and the pages it holds.
T withThreads<T extends FakeBackend>(T backend) {
  for (final thread in Threaded.threads) {
    backend
      ..tellThread(thread)
      ..writeToThread(thread.id, Threaded.threadItems[thread.id] ?? const []);
  }
  return backend;
}

/// The [n]th of the threads the agent started before Done until Clear all,
/// from 1, the latest, each answered and read, which make the list of Design
/// pages' threads longer than its view ([manyThreads]).
ChatThread part(int n) => ChatThread(
  id: ChatThreadId(100 + n),
  chat: Threaded.chat.id,
  number: 100 + n,
  topic: 'Part $n',
  openedAt: Threaded.at(12, 60 - n),
  byAgent: true,
  replies: 3,
  lastAt: Threaded.at(13, 60 - n),
  lastByAgent: true,
  yoursIn: true,
  agentAt: Threaded.at(13, 60 - n),
  readAt: Threaded.at(14, 0),
);

/// Design pages with its threads and [more] ([part]), each of three messages.
FakeBackend manyThreads({int more = 12}) {
  final backend = Threaded.backend();
  for (var n = 1; n <= more; n++) {
    final thread = part(n);
    backend
      ..tellThread(thread)
      ..writeToThread(thread.id, [
        AgentMessage(
          id: 'part:$n:1',
          at: thread.openedAt,
          text: 'Part $n stands as the page draws it. Is that right?',
        ),
        YourMessage(
          id: 'part:$n:2',
          at: thread.openedAt,
          text: 'Yes, and on the phone too.',
        ),
        AgentMessage(
          id: 'part:$n:3',
          at: thread.lastAt!,
          text: 'Then part $n is done.',
        ),
      ]);
  }
  return backend;
}

/// How the list of cards in the Threads panel is scrolled.
ScrollPosition threadsScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: threadsList, matching: find.byType(Scrollable)).first,
    )
    .position;

/// Shows [manyThreads] in the panel, scrolled [to] from their top.
Future<FakeBackend> showManyThreads(
  WidgetTester tester, {
  required double to,
}) async {
  final backend = manyThreads();
  await showThreads(tester, backend);
  threadsScroll(tester).jumpTo(to);
  await tester.pump();
  return backend;
}

/// The view of the list of cards in the Threads panel, or on the phone's
/// screen.
Finder get threadsList => find
    .descendant(
      of: find.byType(ChatThreads),
      matching: find.byType(GlideScrollView),
    )
    .first;

/// [thread]'s line in the chat.
Finder lineOf(ChatThread thread) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is ChatThreadLine && widget.line.thread == thread.id,
  ),
  matching: find.textContaining(thread.topic, findRichText: true),
);

/// [thread]'s line in the chat, its pill itself.
Finder pillOf(ChatThread thread) => find
    .descendant(
      of: find.byWidgetPredicate(
        (widget) => widget is ChatThreadLine && widget.line.thread == thread.id,
      ),
      matching: find.byType(TouchTarget),
    )
    .first;

/// Reply in thread on the chat's message that says [text], beside its
/// Copy.
Finder replyInThreadOn(String text) => find.descendant(
  of: find.byWidgetPredicate(
    (widget) => widget is MessageFrame && widget.text == text,
  ),
  matching: replyInThread,
);

/// [thread]'s card in the panel or on the phone's screen, in sight there, or
/// unless [inSight] built past what shows too, as the list builds a few.
Finder cardOf(ChatThread thread, {bool inSight = true}) =>
    find.byWidgetPredicate(
      (widget) => widget is ThreadCard && widget.thread.id == thread.id,
      skipOffstage: inSight,
    );

/// [thread]'s card's head, where its title stands.
Finder headOfCard(ChatThread thread) =>
    find.descendant(of: cardOf(thread), matching: find.byType(ThreadTitle));

/// The new thread's card from a message, Reply in thread's.
Finder get replyCard => find.byType(ReplyCard);

/// The box at the Threads panel's foot.
Finder get newThreadBox => find.byType(NewThreadBox);

/// The icon button [label], as a card's head shows Resolve and Open in the
/// panel.
Finder iconNamed(String label) => find.byWidgetPredicate(
  (widget) => widget is IconButtonGhost && widget.label == label,
);

/// A message's Reply in thread, beside its Copy.
Finder get replyInThread => find.byWidgetPredicate(
  (widget) => widget is CopyButton && widget.label == 'Reply in thread',
);

/// What [thread] shows of itself in its card: its line, open or whole.
ThreadCardLook lookOf(WidgetTester tester, ChatThread thread) =>
    tester.widget<ThreadCard>(cardOf(thread)).look;

/// The group [thread]'s card stands under in the Threads list, in the
/// panel or on the phone's screen: the nearest group's head above it.
String groupOf(WidgetTester tester, ChatThread thread) {
  final top = tester.getTopLeft(cardOf(thread)).dy;
  String? group;
  var at = double.negativeInfinity;
  for (final standing in Standing.values) {
    final head = find.descendant(
      of: find.byType(ChatThreads),
      matching: find.text(standing.label.toUpperCase()),
    );
    if (head.evaluate().isEmpty) continue;
    final y = tester.getTopLeft(head.first).dy;
    if (y < top && y > at) {
      at = y;
      group = standing.label;
    }
  }
  return group ?? 'none';
}

/// The side panel's state, as the window holds it.
SidePanel panelOf(WidgetTester tester) =>
    containerOf(tester).read(sidePanelProvider);

/// How strongly the ring around the chat's message that says [text] is
/// drawn, its colour's opacity: none while it shows no new thread's card.
double ringOn(WidgetTester tester, String text) {
  final ring = find.ancestor(
    of: find.text(text, findRichText: true),
    matching: find.byType(ThreadFromRing),
  );
  final painted = tester.renderObject<RenderCustomPaint>(
    find.descendant(of: ring, matching: find.byType(CustomPaint)).first,
  );
  final canvas = TestRecordingCanvas();
  painted.painter?.paint(canvas, painted.size);
  return [
    for (final call in canvas.invocations)
      if (call.invocation.memberName == #drawRRect)
        (call.invocation.positionalArguments[1] as Paint).color.a,
  ].fold(0, math.max);
}

/// How strongly a message's ring is drawn while its new thread's card is
/// open: the theme's ink-3, whole.
double ringWhole(WidgetTester tester) =>
    Palette.of(tester.element(find.byType(ThreadFromRing).first)).ink3.a;

/// How many of a message's actions called [label] show in [of], as
/// resting on a message shows them.
int actionsShownIn(Finder of, String label) => find
    .descendant(
      of: of,
      matching: find.byWidgetPredicate(
        (widget) =>
            widget is CopyButton && widget.label == label && widget.shown,
      ),
    )
    .evaluate()
    .length;

/// The face at the top of the open chat's thread, where its older history
/// will come while it's on its way (design page 57, 3).
Finder get historyFaceAtTop => find.descendant(
  of: find.descendant(
    of: find.byType(ThreadView),
    matching: find.byType(Scrollable),
  ),
  matching: find.byType(OnItsWayFace),
);

/// Rests the mouse on [finder]'s middle, once what moves has ended, and
/// lets what that moves end, a margin's card opening once it has rested
/// there.
Future<TestGesture> restOn(WidgetTester tester, Finder finder) async {
  await settle(tester);
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  addTearDown(mouse.removePointer);
  await mouse.addPointer(location: Offset.zero);
  await mouse.moveTo(tester.getCenter(finder));
  await tester.pump();
  await tester.pump(Motion.cardRest);
  await tester.pump(motionLimit);
  return mouse;
}

/// Taps [finder], and lets what it moves end.
Future<void> tapThenSettle(WidgetTester tester, Finder finder) async {
  await tester.tap(finder);
  await settle(tester);
}

/// Writes a title and a first message in the Threads panel's box, as
/// design page 11 draws them, without sending.
Future<void> writeNewThread(WidgetTester tester) async {
  final fields = find.descendant(
    of: newThreadBox,
    matching: find.byType(EditableText),
  );
  await tester.enterText(fields.first, 'Release notes for round 4');
  await tester.enterText(
    fields.last,
    "What goes in round 4's notes, and what waits for round 5?",
  );
  await letPageSettle(tester);
}

/// Your reply in A context with no window, queued at 15:44 while Design
/// pages' agent works.
final queuedReply = YourMessage(
  id: 'thread:1:y3',
  at: Threaded.at(15, 44),
  text: 'And the sheet on the phone?',
  queued: true,
);

/// Your message in Design pages itself, queued at 15:43, before
/// [queuedReply].
final queuedInChat = YourMessage(
  id: 'live:q:1',
  at: Threaded.at(15, 43),
  text: 'Then the decisions page.',
  queued: true,
);

/// The ask you sent from a review's sheet, Look at the tests first., queued in
/// Design pages at 15:42, before [queuedInChat].
final queuedAsk = YourMessage(
  id: 'live:q:0',
  at: Threaded.at(15, 42),
  text: 'Look at the tests first.',
  queued: true,
  fromAsk: true,
);

/// The call by which a box takes back its own queue, which a server from before
/// S934 lacks.
const pullOfOneBox = 'agents.pullQueueOf';

/// The field of the thread's box in [view]: a card, the whole thread, or a
/// sheet.
Finder boxFieldIn(Finder view) => find.descendant(
  of: find.descendant(of: view, matching: find.byType(ThreadBox)),
  matching: find.byType(EditableText),
);

/// The field of A context with no window's box, at its card's foot.
Finder get contextBoxField => boxFieldIn(cardOf(Threaded.context));

/// What [field] holds.
String textIn(WidgetTester tester, Finder field) =>
    tester.widget<EditableText>(field).controller.text;

/// Opens A context with no window's card from its line in the chat.
Future<void> openContextCard(WidgetTester tester) async {
  await tester.tap(pillOf(Threaded.context));
  await settle(tester);
}

/// Presses Up in [field], and lets what the press brings reach the window.
Future<void> pressUpIn(WidgetTester tester, Finder field) async {
  await tester.showKeyboard(field);
  await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
  await deliver(tester);
}
