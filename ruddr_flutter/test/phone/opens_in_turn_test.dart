import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart' show conversationNamed;
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/shell/chat_doors.dart' show ChatDoor;

import '../shell/opens_in_turn_test.dart' show reply, searchFinished;
import '../shell/opens_where_left_test.dart'
    show releaseNotes, repliesOf, scrollUpTo, topOf;
import '../shell/warm_chat_test.dart' show fieldOf, rowOf;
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
// in the tap's own frame, then its rows from the newest up, or from those you
// left it at, and its doors; and it slides in once all that shows of it is
// there.

/// Starts the phone on Home, a chat opening a part a frame.
Future<void> startInTurn(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend, inTurn: true);
  await deliver(tester);
}

/// A frame of Release notes' opening: how far to the right its screen
/// stands, and the words and the doors built in it.
typedef Opened = ({double right, Set<String> words, int doors});

Opened openedOf(WidgetTester tester) {
  final screen = find.byType(ChatScreen);
  final at = tester.getRect(screen);
  return (
    right: at.left,
    words: wordsInRoom(screen, at),
    doors: find
        .descendant(of: screen, matching: find.byType(ChatDoor))
        .evaluate()
        .length,
  );
}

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

          final (right: _, :words, :doors) = openedOf(tester);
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
        'then every frame that shows any of it has all of it: its replies to the top of its view and its door to Decisions.',
        (tester) async {
          await startInTurn(tester, backend);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => openedOf(tester),
          );

          final whole = frames.last;
          final inParts = frames.where(
            (frame) =>
                frame.right < phoneDrawing.width &&
                !(setEquals(frame.words, whole.words) &&
                    frame.doors == whole.doors),
          );
          expect(
            (
              right: whole.right,
              has: whole.words.containsAll([reply(30), reply(22)]),
              doors: whole.doors,
              inParts: inParts.length,
            ),
            (right: 0.0, has: true, doors: 1, inParts: 0),
          );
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

          final (:right, :words, :doors) = openedOf(tester);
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
              releaseNotes: tester.getRect(_screenOf(releaseNotes.id)).left,
              toasts: toasts(),
              reads: place.reads.join(', '),
              shown: place.shown.join(', '),
            ),
            (
              releaseNotes: phoneDrawing.width,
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
    'Given the system asking for no motion, Release notes, thirty replies long, with decisions waiting, and the phone on Home, '
    'when its row is tapped, '
    'then Home stands until all of it is there: its replies to the top of its view and its door to Decisions.',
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
        () => (
          screen: openedOf(tester),
          home: rowOf(ChatState.search.id).evaluate().length,
        ),
      );

      final before = frames
          .takeWhile((frame) => frame.screen.right >= phoneDrawing.width)
          .map((frame) => frame.home);
      final after = frames
          .skip(before.length)
          .map((frame) => (frame.screen.right, frame.screen.doors));
      expect(before.toSet().single, 1);
      expect(after.toSet().single, (0.0, 1));
      expect(
        frames[before.length].screen.words,
        containsAll([reply(30), reply(22)]),
      );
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
