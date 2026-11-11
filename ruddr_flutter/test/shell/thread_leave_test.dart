import 'dart:async';

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/shell/window_frame.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'queue_bound_test.dart' as bound;
import 'queue_test.dart' as queue;
import 'thread_view_test.dart' show runFold;

/// What you asked Search's agent.
final ask = YourMessage(
  id: 'ask',
  at: DateTime(2026, 11, 6, 14, 10),
  text: 'Next: the empty state for Search.',
);

/// A call Search's agent made, which the live tail takes away.
final call = ToolCall(
  id: 'call',
  at: DateTime(2026, 11, 6, 14, 11),
  name: 'Bash',
  summary: 'cmdr agent ls',
);

/// The agent's reply.
final reply = AgentMessage(
  id: 'reply',
  at: DateTime(2026, 11, 6, 14, 29),
  messageId: 'reply',
  text: 'Two layouts are ready, captured at both widths.',
);

/// A call Search's agent makes after its reply.
final later = ToolCall(
  id: 'later',
  at: DateTime(2026, 11, 6, 14, 30),
  name: 'Bash',
  summary: 'cmdr agent send reviewer',
);

/// Search's thread with [call] under forty of your messages and over four.
final callAmidMessages = [
  for (var n = 1; n <= 40; n++)
    YourMessage(
      id: 'm$n',
      at: DateTime(2026, 11, 6, 14, 10),
      text: 'Message $n',
    ),
  call,
  for (var n = 41; n <= 44; n++)
    YourMessage(
      id: 'm$n',
      at: DateTime(2026, 11, 6, 14, 12),
      text: 'Message $n',
    ),
];

/// A backend whose chat streams the test drives, as the server's are after
/// a dropped connection, while its pages hold what was written.
class Restarting extends FakeBackend {
  Restarting({super.chats, super.threads, super.pageSize});

  final _streams = <ChatId, StreamController<ThreadChange>>{};

  @override
  Stream<ThreadChange> watchThread(ChatId chat) =>
      (_streams[chat] = StreamController<ThreadChange>()).stream;

  /// Sends [change] on [chat]'s stream.
  void tell(ChatId chat, ThreadChange change) => _streams[chat]!.add(change);
}

/// Opens Search on [backend], with its thread in, in a desktop window when
/// it has a [frame].
Future<void> openSearch(
  WidgetTester tester,
  FakeBackend backend, {
  WindowFrame? frame,
}) async {
  await pumpApp(tester, backend: backend, frame: frame);
  await queue.showChat(tester, ChatState.search.id);
}

/// Search's agents at rest, with [thread] in Search.
FakeBackend searchWith(List<ThreadItem> thread) => FakeBackend(
  chats: ChatState.atRest,
  threads: {ChatState.search.id: thread},
);

/// How tall the piece of the thread that holds [text] shows, as it opens or
/// folds: its own fold, the outermost in the thread.
double pieceShown(WidgetTester tester, String text) => tester
    .getSize(
      find
          .ancestor(
            of: queue.inThread(text),
            matching: find.descendant(
              of: find.byType(ThreadView),
              matching: find.bySubtype<SizeTransition>(),
            ),
          )
          .last,
    )
    .height;

/// Pumps a frame at a time, at 60 Hz, until the piece that holds [text]
/// shows half of its [full] height or less, so that a capture catches it
/// midway through its fold. It stops at motion.md's limit.
Future<void> foldHalfway(WidgetTester tester, String text, double full) async {
  const frame = Duration(milliseconds: 16);
  var folding = Duration.zero;
  while (pieceShown(tester, text) > full / 2 && folding < motionLimit) {
    await tester.pump(frame);
    folding += frame;
  }
}

/// Where the open chat's thread is scrolled to.
ScrollPosition threadScroll(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(
        of: find.byType(ThreadView),
        matching: find.byType(Scrollable),
      ),
    )
    .position;

/// Where the piece that holds [text] starts, from the window's top.
double topOf(WidgetTester tester, String text) =>
    tester.getTopLeft(queue.inThread(text)).dy;

void main() {
  group(
    'Given Search open with a call between your message and the agent\'s reply,',
    () {
      testWidgets('when the live tail takes the call away, '
          'then it starts folding away.', (tester) async {
        final backend = searchWith([ask, call, reply]);
        await openSearch(tester, backend);
        final full = pieceShown(tester, call.summary!);

        backend.write(ChatState.search.id, const [], gone: [call.id]);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(pieceShown(tester, call.summary!), inExclusiveRange(0, full));
      });

      testWidgets('when the live tail takes the call away, '
          'then it folds away where it was.', (tester) async {
        final backend = searchWith([ask, call, reply]);
        await openSearch(tester, backend);
        final before = topOf(tester, call.summary!);

        backend.write(ChatState.search.id, const [], gone: [call.id]);
        await deliver(tester);
        await tester.pump(midMotion);

        expect(topOf(tester, call.summary!), moreOrLessEquals(before));
      });

      testWidgets('when the live tail takes the call away, '
          'then your message glides down into its place.', (tester) async {
        final backend = searchWith([ask, call, reply]);
        await openSearch(tester, backend);
        final before = topOf(tester, ask.text);

        backend.write(ChatState.search.id, const [], gone: [call.id]);
        await deliver(tester);
        await tester.pump(midMotion);
        final midway = topOf(tester, ask.text);
        await tester.pump(motionLimit);
        await tester.pump();
        final after = topOf(tester, ask.text);

        expect(after, greaterThan(before));
        expect(midway, inExclusiveRange(before, after));
      });

      testWidgets('when the live tail takes the call away, '
          'then within motion.md\'s limit it is gone.', (tester) async {
        final backend = searchWith([ask, call, reply]);
        await openSearch(tester, backend);

        backend.write(ChatState.search.id, const [], gone: [call.id]);
        await deliver(tester);
        await tester.pump(motionLimit);
        await tester.pump();

        expect(bound.drawnWith(call.summary!), findsNothing);
      });
    },
  );

  testWidgets(
    'Given Search open at its end as a call of its agent\'s opens in under its reply, '
    'when the live tail takes the call away before it has opened, '
    'then it folds away where it is.',
    (tester) async {
      final backend = searchWith([ask, reply]);
      await openSearch(tester, backend);
      backend.write(ChatState.search.id, [later]);
      await deliver(tester);
      await tester.pump(midMotion);
      final opening = topOf(tester, later.summary!);
      final openingHeight = pieceShown(tester, later.summary!);

      backend.write(ChatState.search.id, const [], gone: [later.id]);
      await deliver(tester);
      // Observe it before the fold has finished.
      await tester.pump(midMotion ~/ 2);
      final folding = topOf(tester, later.summary!);
      final foldingHeight = pieceShown(tester, later.summary!);
      await tester.pump(motionLimit);
      await tester.pump();

      expect(folding, moreOrLessEquals(opening));
      expect(foldingHeight, inExclusiveRange(0, openingHeight));
      expect(bound.drawnWith(later.summary!), findsNothing);
    },
  );

  testWidgets(
    'Given reduced motion and Search open with a call between your message and the agent\'s reply, '
    'when the live tail takes the call away, '
    'then the next frame shows it no more.',
    (tester) async {
      setReducedMotion(tester);
      final backend = searchWith([ask, call, reply]);
      await openSearch(tester, backend);

      backend.write(ChatState.search.id, const [], gone: [call.id]);
      await deliver(tester);
      await tester.pump();

      expect(bound.drawnWith(call.summary!), findsNothing);
    },
  );

  testWidgets(
    'Given Search open with the agent\'s reply between two of its calls, '
    'when the live tail takes the reply away, '
    'then the later call is drawn once as the two calls join.',
    (tester) async {
      final backend = searchWith([ask, call, reply, later]);
      await openSearch(tester, backend);

      backend.write(ChatState.search.id, const [], gone: [reply.id]);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(bound.drawnWith(later.summary!), findsOneWidget);
    },
  );

  testWidgets(
    'Given Search open with the agent\'s reply between two of its calls, '
    'when the live tail takes the reply away, '
    'then the later call keeps its place as the reply folds away.',
    (tester) async {
      final backend = searchWith([ask, call, reply, later]);
      await openSearch(tester, backend);
      final before = topOf(tester, later.summary!);

      backend.write(ChatState.search.id, const [], gone: [reply.id]);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(topOf(tester, later.summary!), moreOrLessEquals(before));
    },
  );

  testWidgets(
    'Given Search open with a call between your message and the agent\'s reply, '
    'when its stream starts over onto a newest page that doesn\'t reach them, '
    'then the call starts folding away.',
    (tester) async {
      final backend = Restarting(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [ask, call, reply],
        },
        pageSize: 3,
      );
      await openSearch(tester, backend);
      final full = pieceShown(tester, call.summary!);
      backend.write(ChatState.search.id, [
        for (var n = 1; n <= 3; n++)
          YourMessage(
            id: 'later-$n',
            at: DateTime(2026, 11, 6, 14, 40 + n),
            text: 'Later message $n',
          ),
      ]);

      backend.tell(
        ChatState.search.id,
        const ThreadChange(resync: true, reread: true),
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(pieceShown(tester, call.summary!), inExclusiveRange(0, full));
    },
  );

  testWidgets(
    'Given a call removed while it is scrolled off below the first of forty messages, '
    'when you come back down to where it was, '
    'then it isn\'t there.',
    (tester) async {
      final backend = searchWith(callAmidMessages);
      await openSearch(tester, backend);
      final position = threadScroll(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();
      backend.write(ChatState.search.id, const [], gone: [call.id]);
      await deliver(tester);

      position.jumpTo(100);
      await tester.pump();

      expect(queue.inThread(call.summary!), findsNothing);
    },
  );

  testWidgets(
    'Given a call that started folding before you scrolled to the first of forty messages, '
    'when you come back down to it, '
    'then within motion.md\'s limit it is gone.',
    (tester) async {
      final backend = searchWith(callAmidMessages);
      await openSearch(tester, backend);
      final position = threadScroll(tester);
      backend.write(ChatState.search.id, const [], gone: [call.id]);
      await deliver(tester);
      position.jumpTo(position.maxScrollExtent);
      await tester.pump();

      position.jumpTo(100);
      await tester.pump();
      await tester.pump();
      await tester.pump(motionLimit);
      await tester.pump();

      expect(bound.drawnWith(call.summary!), findsNothing);
    },
  );

  testWidgets(
    'Given Design pages at work, with its reply under a run of its calls, '
    'when the live tail takes the reply away, '
    'then the run starts folding into the line of what the agent does now as the reply folds away.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            queue.asked('Draw the Projects view.'),
            for (var n = 1; n <= 3; n++)
              ToolCall(
                id: 'step-$n',
                at: DateTime(2026, 11, 6, 14, 10 + n),
                name: 'Bash',
                summary: 'Step $n of the drawing',
              ),
            reply,
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await queue.showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, const [], gone: [reply.id]);
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        tester
            .widget<SizeTransition>(runFold('Step 3 of the drawing'))
            .sizeFactor
            .status,
        AnimationStatus.reverse,
      );
    },
  );

  testWidgets(
    'Given Search open with a call between your message and the agent\'s reply, in the light theme, '
    'when the live tail takes the call away and the window is captured with the call half folded, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      final backend = searchWith([ask, call, reply]);
      await openSearch(tester, backend, frame: FakeFrame());
      final full = pieceShown(tester, call.summary!);

      backend.write(ChatState.search.id, const [], gone: [call.id]);
      await deliver(tester);
      await foldHalfway(tester, call.summary!, full);
      final size = await captureWindow(tester, 'fold-midway.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Search open with a call between your message and the agent\'s reply, in the dark theme, '
    'when the live tail takes the call away and the window is captured with the call half folded, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      final backend = searchWith([ask, call, reply]);
      await openSearch(tester, backend, frame: FakeFrame());
      final full = pieceShown(tester, call.summary!);

      backend.write(ChatState.search.id, const [], gone: [call.id]);
      await deliver(tester);
      await foldHalfway(tester, call.summary!, full);
      final size = await captureWindow(tester, 'fold-midway.dark');

      expect(size, desktopDrawing);
    },
  );
}
