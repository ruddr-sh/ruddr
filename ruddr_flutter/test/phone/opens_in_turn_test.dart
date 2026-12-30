import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart' show conversationNamed;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;

import '../shell/opens_in_turn_test.dart' show reply, searchFinished;
import '../shell/opens_where_left_test.dart'
    show releaseNotes, repliesOf, scrollUpTo, topOf;
import '../shell/opens_from_memory_test.dart' show drawnOpacity;
import '../shell/warm_chat_test.dart' show fieldOf, rowOf, threadInSight;
import '../support/app.dart';
import '../support/calls.dart' show deliverCall;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/opens_in_turn.dart';
import '../support/phone.dart';
import '../support/system.dart' show setReducedMotion;
import 'opens_where_left_test.dart' show backHome;
import 'push_in_front_test.dart' show toasts;

// A chat opens a part a frame on the phone too (A687): its app bar and its box
// in the tap's own frame, which slide in at once (A692), then its rows from the
// newest up, or from those you left it at, and its doors, which fade in once
// all of them are there.

/// A tablet's screen, held on its side, whose chat has its doors on its name's
/// line.
const tablet = Size(1280, 800);

/// Starts the phone, or a device as large as [screen], on Home, a chat opening
/// a part a frame.
Future<void> startInTurn(
  WidgetTester tester,
  FakeBackend backend, {
  Size screen = phoneDrawing,
}) async {
  setWindowSize(tester, screen);
  await pumpApp(tester, backend: backend, inTurn: true, onPhone: true);
  await deliver(tester);
}

/// A frame of Release notes' opening: how far to the right its screen
/// stands, how opaque its thread and its doors are drawn, 0 while they aren't
/// there, and the words and the doors built in it.
typedef Opened = ({
  double right,
  double thread,
  double doorsSeen,
  Set<String> words,
  int doors,
});

Opened openedOf(WidgetTester tester) {
  final screen = find.byType(ChatScreen);
  final at = tester.getRect(screen);
  final doors = find.descendant(of: screen, matching: find.byType(ChatDoor));
  return (
    right: at.left,
    thread: _seen(tester, threadInSight(releaseNotes.id)),
    doorsSeen: _seen(tester, doors),
    words: wordsInRoom(screen, at),
    doors: doors.evaluate().length,
  );
}

/// How opaque the first of [parts] is drawn; 0 while there's none.
double _seen(WidgetTester tester, Finder parts) =>
    parts.evaluate().isEmpty ? 0 : drawnOpacity(tester, parts.first);

/// [chat]'s screen, in sight or on its way in.
Finder _screenOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatScreen && widget.chat == chat,
);

void main() {
  group(
    'Given Release notes on the phone, thirty replies long, with decisions waiting, and the phone on Home,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
          decisions: questionsOf(releaseNotes.id, 3),
        ),
      );

      testWidgets(
        'when its row is tapped, '
        'then the first frame has its name and its message box, and none of its replies nor its doors.',
        (tester) async {
          await startInTurn(tester, backend);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          final (right: _, thread: _, doorsSeen: _, :words, :doors) = openedOf(
            tester,
          );
          expect(
            (
              name: words.contains(releaseNotes.name),
              box: fieldOf(releaseNotes.id).evaluate().length,
              replies: words.where((each) => each.startsWith('Reply')).length,
              doors: doors,
            ),
            (name: true, box: 1, replies: 0, doors: 0),
          );
        },
      );

      testWidgets(
        'when its row is tapped, '
        'then it slides in from the frame after the tap, its name and its message box there.',
        (tester) async {
          await startInTurn(tester, backend);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          final first = openedOf(tester).right;
          await tester.pump(const Duration(milliseconds: 16));

          final second = openedOf(tester);
          expect(first, phoneDrawing.width);
          expect(second.right, lessThan(first));
          expect(second.words, contains(releaseNotes.name));
          expect(fieldOf(releaseNotes.id), findsOneWidget);
        },
      );

      testWidgets(
        'when its row is tapped, '
        'then every frame that shows its thread or its doors has all of them: its replies to the top of its view and its door to Decisions.',
        (tester) async {
          await startInTurn(tester, backend);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => openedOf(tester),
          );

          final whole = frames.last;
          final inParts = [
            for (final frame in frames)
              if ((frame.thread > 0 || frame.doorsSeen > 0) &&
                  !(setEquals(frame.words, whole.words) &&
                      frame.doors == whole.doors))
                whole.words.difference(frame.words),
          ];
          expect((whole.thread, whole.doorsSeen, whole.doors), (1.0, 1.0, 1));
          expect(whole.words, containsAll([reply(30), reply(22)]));
          expect(inParts, isEmpty);
        },
      );

      testWidgets(
        'when its row is tapped, and Back pressed before all of it is there, '
        "then the server isn't told that you saw it.",
        (tester) async {
          await startInTurn(tester, backend);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          await tester.pump();
          await backHome(tester);
          await settle(tester);

          expect(backend.seenChats, isEmpty);
        },
      );

      testWidgets(
        'when its row is tapped, Back pressed before all of it is there, and its row tapped again, '
        'then it opens whole.',
        (tester) async {
          await startInTurn(tester, backend);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          await tester.pump();
          await backHome(tester);
          await tester.tap(rowOf(releaseNotes.id));
          await settle(tester);

          final (:right, :thread, doorsSeen: _, :words, :doors) = openedOf(
            tester,
          );
          expect(
            (right, words.containsAll([reply(30), reply(22)]), doors),
            (0.0, true, 1),
          );
        },
      );
    },
  );

  group(
    'Given Release notes, thirty replies long, and the phone in front on Search,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          projects: Projects.all,
          threads: {
            ChatState.search.id: ChatState.searchThread,
            releaseNotes.id: repliesOf(30),
          },
        ),
      );

      Future<void> startOnSearch(WidgetTester tester) async {
        await startInTurn(tester, backend);
        openChat(tester, ChatState.search.id);
        await settle(tester);
      }

      testWidgets(
        "when Release notes opens over it, and Search's turn finishes before all of it is there, "
        'then no toast shows, and the server hears that you read Search still, and have it (A741).',
        (tester) async {
          await startOnSearch(tester);

          openChat(tester, releaseNotes.id);
          await tester.pump();
          await deliverCall(tester, backend, searchFinished);

          final place = backend.places.last;
          expect(
            (
              opens: _screenOf(releaseNotes.id).evaluate().length,
              seen: _seen(tester, threadInSight(releaseNotes.id)),
              toasts: toasts(),
              reads: place.reads.join(', '),
              shown: place.shown.join(', '),
            ),
            (
              opens: 1,
              seen: 0.0,
              toasts: 0,
              reads: conversationNamed(ChatState.search.id.value),
              shown: '${searchFinished.id}',
            ),
          );
        },
      );

      testWidgets(
        "when Release notes opens over it, and Search's turn finishes once it shows, "
        "then Search's toast shows (A741).",
        (tester) async {
          await startOnSearch(tester);

          openChat(tester, releaseNotes.id);
          await settle(tester);
          await deliverCall(tester, backend, searchFinished);

          expect(toasts(), 1);
        },
      );
    },
  );

  testWidgets(
    'Given Release notes on a tablet, thirty replies long, with decisions waiting, and the tablet on Home, '
    'when its row is tapped, '
    "then its door on its name's line fades in with its thread, as much of both seen in every frame (A692).",
    (tester) async {
      await startInTurn(
        tester,
        FakeBackend(
          chats: [ChatState.search, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
          decisions: questionsOf(releaseNotes.id, 3),
        ),
        screen: tablet,
      );

      final frames = await framesFrom(
        tester,
        () => tester.tap(rowOf(releaseNotes.id)),
        () => openedOf(tester),
      );

      final unseen = frames.where((frame) => frame.doors > 0).first;
      final apart = frames.where(
        (frame) => (frame.thread - frame.doorsSeen).abs() > .001,
      );
      expect((unseen.thread, unseen.doorsSeen), (0.0, 0.0));
      expect((frames.last.thread, frames.last.doorsSeen), (1.0, 1.0));
      expect(apart, isEmpty);
    },
  );

  testWidgets(
    'Given the system asking for no motion, Release notes, thirty replies long, and the phone on Home, '
    'when its row is tapped, '
    'then its replies take no touch in a frame that has them unseen (A692).',
    (tester) async {
      setReducedMotion(tester);
      await startInTurn(
        tester,
        FakeBackend(
          chats: [ChatState.search, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
        ),
      );
      final latest = find.descendant(
        of: threadInSight(releaseNotes.id),
        matching: find.textContaining('Reply 30:'),
      );

      final frames = await framesFrom(
        tester,
        () => tester.tap(rowOf(releaseNotes.id)),
        () => (
          there: latest.evaluate().isNotEmpty,
          seen: openedOf(tester).thread,
          touched: latest.hitTestable().evaluate().isNotEmpty,
        ),
      );

      final unseen = frames.where((each) => each.there && each.seen == 0);
      expect(unseen, isNotEmpty);
      expect(unseen.where((each) => each.touched), isEmpty);
      expect(frames.last, (there: true, seen: 1.0, touched: true));
    },
  );

  testWidgets(
    'Given the system asking for no motion, Release notes, thirty replies long, with decisions waiting, and the phone on Home, '
    'when its row is tapped, '
    'then its screen stands in its place at once, its thread and its doors unseen until all of them are there.',
    (tester) async {
      setReducedMotion(tester);
      await startInTurn(
        tester,
        FakeBackend(
          chats: [ChatState.search, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
          decisions: questionsOf(releaseNotes.id, 3),
        ),
      );

      final frames = await framesFrom(
        tester,
        () => tester.tap(rowOf(releaseNotes.id)),
        () => openedOf(tester),
      );

      final shown = frames.skipWhile((frame) => frame.thread == 0).toList();
      expect({for (final frame in frames) frame.right}.single, 0.0);
      expect(shown.length, inExclusiveRange(0, frames.length));
      expect({for (final frame in shown) (frame.thread, frame.doors)}.single, (
        1.0,
        1,
      ));
      expect(shown.first.words, containsAll([reply(30), reply(22)]));
    },
  );

  testWidgets(
    'Given Release notes on the phone, thirty replies long, left scrolled up to its eighth, and four chats opened since, '
    'when it opens again, '
    'then its eighth reply stands where you left it in every frame that shows it.',
    (tester) async {
      final backend = FakeBackend(
        chats: [...ChatState.chats, releaseNotes],
        threads: {releaseNotes.id: repliesOf(30)},
      );
      await startInTurn(tester, backend);
      await showChat(tester, releaseNotes.id);
      await settle(tester);
      await scrollUpTo(tester, releaseNotes, reply(8));
      final stood = topOf(tester, releaseNotes, reply(8));
      await openFourChats(tester);

      final frames = await framesFrom(
        tester,
        () async => openChat(tester, releaseNotes.id),
        () => topOf(tester, releaseNotes, reply(8)),
      );

      expect(frames.last, moreOrLessEquals(stood, epsilon: 1));
      expect(frames.toSet(), hasLength(1));
    },
  );
}
