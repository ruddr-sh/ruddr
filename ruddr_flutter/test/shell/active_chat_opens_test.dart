import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/newest_pages.dart' show fetchAfter;

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'warm_chat_test.dart' show rowOf, threadInSight;

// L186: the window keeps the newest page of each chat that's working,
// waits on you, or ran in the last hour, so that opening one draws its
// thread at once and only then checks with the server (chat.md, *An active
// chat opens at once*).

/// Release notes, whose agent's turn ended a minute before the window
/// opened: active.
final releaseNotes = Chat(
  id: const ChatId(301),
  name: 'Release notes',
  project: 'ruddr',
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 1)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 1)),
);

/// Old sketches, whose agent last ran three hours before the window
/// opened: quiet.
final oldSketches = Chat(
  id: const ChatId(302),
  name: 'Old sketches',
  project: 'ruddr',
  latestAt: ChatState.drawnAt.subtract(const Duration(hours: 3)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(hours: 3)),
);

/// [chat]'s thread: your question and its agent's two replies, the last
/// reading [last].
List<ThreadItem> threadOf(Chat chat, String last) {
  final at = chat.turnEndedAt!.subtract(const Duration(minutes: 3));
  return [
    YourMessage(id: '${chat.id}-1', at: at, text: 'What changed this week?'),
    AgentMessage(
      id: '${chat.id}-2',
      at: at.add(const Duration(minutes: 1)),
      text: 'The rail and the review, mostly.',
    ),
    AgentMessage(
      id: '${chat.id}-3',
      at: at.add(const Duration(minutes: 2)),
      text: last,
    ),
  ];
}

/// [text] in [chat]'s thread in sight.
Finder inThreadOf(Chat chat, String text) =>
    find.descendant(of: threadInSight(chat.id), matching: find.text(text));

/// Holds the server's next read of [chat]'s thread until the test ends.
void holdNextRead(FakeBackend backend, Chat chat) {
  final held = Completer<void>();
  addTearDown(held.complete);
  backend.threadReadsWait[chat.id] = held.future;
}

void main() {
  group(
    'Given Release notes, its turn ended a minute ago, its last reply "Both are in the changelog.", and the window opened on another chat,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {
            releaseNotes.id: threadOf(
              releaseNotes,
              'Both are in the changelog.',
            ),
          },
        ),
      );

      /// Starts the window on Search, and lets it fetch the active chats'
      /// pages.
      Future<void> start(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await tester.pump(fetchAfter);
        await deliver(tester);
      }

      testWidgets(
        "when its row is clicked while the server takes its time with its thread, "
        'then its last reply shows in the first frame.',
        (tester) async {
          await start(tester);
          holdNextRead(backend, releaseNotes);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          expect(
            inThreadOf(releaseNotes, 'Both are in the changelog.'),
            findsOneWidget,
          );
        },
      );

      testWidgets(
        'when its agent replies "And in the release\'s notes." while it\'s closed, and its row is then clicked, '
        'then that reply shows once, below the one before it.',
        (tester) async {
          await start(tester);
          backend.write(releaseNotes.id, [
            AgentMessage(
              id: '${releaseNotes.id}-4',
              at: releaseNotes.turnEndedAt!.add(const Duration(seconds: 30)),
              text: "And in the release's notes.",
            ),
          ]);
          await deliver(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await settle(tester);

          expect(
            (
              once: inThreadOf(
                releaseNotes,
                "And in the release's notes.",
              ).evaluate().length,
              below:
                  tester
                      .getTopLeft(
                        inThreadOf(releaseNotes, "And in the release's notes."),
                      )
                      .dy >
                  tester
                      .getTopLeft(
                        inThreadOf(releaseNotes, 'Both are in the changelog.'),
                      )
                      .dy,
            ),
            (once: 1, below: true),
          );
        },
      );

      testWidgets(
        'when it is archived and then opened while the server takes its time with its thread, '
        'then none of its thread shows in the first frame.',
        (tester) async {
          await start(tester);
          await backend.archive(releaseNotes.id);
          await deliver(tester);
          holdNextRead(backend, releaseNotes);

          openChat(tester, releaseNotes.id);
          await tester.pump();

          expect(
            inThreadOf(releaseNotes, 'Both are in the changelog.'),
            findsNothing,
          );
        },
      );
    },
  );

  group(
    'Given Old sketches, its agent last run three hours ago, its last reply "The grid stays.", and the window opened on another chat,',
    () {
      late FakeBackend backend;
      late Completer<void> read;

      setUp(() {
        backend = FakeBackend(
          chats: [ChatState.search, oldSketches],
          threads: {oldSketches.id: threadOf(oldSketches, 'The grid stays.')},
        );
      });

      Future<void> clickWhileRead(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        read = Completer<void>();
        addTearDown(() {
          if (!read.isCompleted) read.complete();
        });
        backend.threadReadsWait[oldSketches.id] = read.future;
        await tester.tap(rowOf(oldSketches.id));
        await tester.pump();
      }

      testWidgets(
        'when its row is clicked while the server takes its time with its thread, '
        'then none of its thread shows in the first frame.',
        (tester) async {
          await clickWhileRead(tester);

          expect(inThreadOf(oldSketches, 'The grid stays.'), findsNothing);
        },
      );

      testWidgets(
        'when its row is clicked while the server takes its time with its thread, and the server then answers, '
        'then its last reply shows.',
        (tester) async {
          await clickWhileRead(tester);

          read.complete();
          await settle(tester);

          expect(inThreadOf(oldSketches, 'The grid stays.'), findsOneWidget);
        },
      );
    },
  );
}
