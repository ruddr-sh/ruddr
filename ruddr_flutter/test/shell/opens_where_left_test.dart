import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart' show historyFaceShows;
import '../support/motion.dart';
import 'warm_chat_test.dart' show rowOf, threadInSight;

// L191: a kept chat opens where you left it: at its foot with what came
// while it was closed in place, nothing gliding to it, or up its thread
// where you were; and never with "Reading the history" (chat.md, *An active
// chat opens at once*, *It opens where you left it*).

/// Release notes, whose agent's turn ended a minute before the window
/// opened: active, its newest page kept.
final releaseNotes = Chat(
  id: const ChatId(301),
  name: 'Release notes',
  project: 'ruddr',
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 1)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 1)),
);

/// Release notes at work on your last message, running its calls.
final releaseNotesAtWork = Chat(
  id: const ChatId(301),
  name: 'Release notes',
  project: 'ruddr',
  state: AgentState.working,
  latestAt: ChatState.drawnAt.subtract(const Duration(minutes: 1)),
  turnEndedAt: ChatState.drawnAt.subtract(const Duration(minutes: 20)),
);

/// When the threads below begin.
final _from = ChatState.drawnAt.subtract(const Duration(minutes: 40));

/// [count] replies of Release notes' agent, "Reply 1: …" the oldest.
List<ThreadItem> repliesOf(int count) => [
  for (var n = 1; n <= count; n++)
    AgentMessage(
      id: 'reply-$n',
      at: _from.add(Duration(minutes: n)),
      text: 'Reply $n: the rail and the review, mostly, and a line more.',
    ),
];

/// [count] turns: your "Question 1: …" and its agent's "Reply 1: …" the
/// oldest, or "Question [from]: …" and its reply.
List<ThreadItem> turnsOf(int count, {int from = 1}) => [
  for (var n = from; n < from + count; n++) ...[
    YourMessage(
      id: 'question-$n',
      at: _from.add(Duration(minutes: n)),
      text: 'Question $n: what changed?',
    ),
    AgentMessage(
      id: 'reply-$n',
      at: _from.add(Duration(minutes: n, seconds: 30)),
      text: 'Reply $n: the rail and the review, mostly.',
    ),
  ],
];

/// Twenty replies, then "Go on with the rail." and the four calls its
/// agent has run on it so far.
List<ThreadItem> atWorkThread() => [
  ...repliesOf(20),
  YourMessage(
    id: 'go-on',
    at: _from.add(const Duration(minutes: 30)),
    text: 'Go on with the rail.',
  ),
  for (var n = 1; n <= 4; n++) callOf(n),
];

/// The agent's [n]th call on "Go on with the rail.".
ToolCall callOf(int n) => ToolCall(
  id: 'call-$n',
  at: _from.add(Duration(minutes: 30, seconds: n)),
  name: 'Bash',
  summary: 'flutter test test/shell/rail_$n.dart',
);

/// Its agent's reply once its calls are done.
final notesAreIn = AgentMessage(
  id: 'notes-in',
  at: _from.add(const Duration(minutes: 32)),
  text: 'The notes are in.',
);

/// [text] in [chat]'s thread in sight.
Finder inThreadOf(Chat chat, String text) => find.descendant(
  of: threadInSight(chat.id),
  matching: find.textContaining(text),
);

/// How far down the window [text] in [chat]'s thread starts.
double topOf(WidgetTester tester, Chat chat, String text) =>
    tester.getTopLeft(inThreadOf(chat, text)).dy;

/// Starts the window on Search, its chats' models in.
Future<void> startOnSearch(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend);
  await showChat(tester, ChatState.search.id);
  await deliver(tester);
}

/// Opens [chat] from its row, and lets it settle.
Future<void> openFromRow(WidgetTester tester, Chat chat) async {
  await tester.tap(rowOf(chat.id));
  await settle(tester);
}

/// Scrolls [chat]'s thread up until [text] shows, and lets it rest.
Future<void> scrollUpTo(WidgetTester tester, Chat chat, String text) async {
  await tester.dragUntilVisible(
    inThreadOf(chat, text),
    threadInSight(chat.id),
    const Offset(0, 200),
  );
  await settle(tester);
}

/// The fake server, whose reads of a thread's pages, each one, wait for
/// [reads] while it's set.
class HeldReads extends FakeBackend {
  HeldReads({super.chats, super.threads, super.pageSize});

  Future<void>? reads;

  @override
  Future<ThreadPage> page(ChatId chat, {String? before}) async {
    if (reads case final held?) await held;
    return super.page(chat, before: before);
  }
}

/// Holds the server's next read of [chat]'s thread until [held] completes,
/// or the test ends.
Completer<void> holdNextRead(FakeBackend backend, Chat chat) {
  final held = Completer<void>();
  addTearDown(() {
    if (!held.isCompleted) held.complete();
  });
  backend.threadReadsWait[chat.id] = held.future;
  return held;
}

/// Leaves the chat open for Search, Retry fix, Design pages, Observações,
/// Contagens, Triage and Cadernos, one more chat than the window keeps the
/// places of, and lets it settle.
Future<void> leaveForSevenChats(WidgetTester tester) async {
  await showChat(tester, ChatState.search.id);
  await showChat(tester, ChatState.retryFix.id);
  await showChat(tester, ChatState.designPages.id);
  await showChat(tester, ChatState.observacoes.id);
  await showChat(tester, ChatState.contagens.id);
  await showChat(tester, ChatState.triage.id);
  await showChat(tester, ChatState.cadernos.id);
  await settle(tester);
}

/// Clicks [chat]'s row while the server holds its read, lets the read
/// come in a frame later, and gives back where [text] starts in the
/// frame it comes in and in each frame of the second after it.
Future<List<double>> reopenAndWatch(
  WidgetTester tester,
  FakeBackend backend,
  Chat chat,
  String text,
) async {
  final read = holdNextRead(backend, chat);
  await tester.tap(rowOf(chat.id));
  await tester.pump();
  read.complete();
  await deliver(tester);
  return [
    topOf(tester, chat, text),
    ...await eachFrame(
      tester,
      const Duration(seconds: 1),
      () => topOf(tester, chat, text),
    ),
  ];
}

void main() {
  group(
    'Given Release notes at work on "Go on with the rail.", left at its foot, '
    'whose agent ran four calls more and replied "The notes are in." while it was closed,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotesAtWork],
          threads: {releaseNotesAtWork.id: atWorkThread()},
        ),
      );

      /// Opens it, leaves it for Search, and lets its agent go on.
      Future<void> leaveWhileItWorks(WidgetTester tester) async {
        await startOnSearch(tester, backend);
        await openFromRow(tester, releaseNotesAtWork);
        await showChat(tester, ChatState.search.id);
        await settle(tester);
        backend.write(releaseNotesAtWork.id, [
          for (var n = 5; n <= 8; n++) callOf(n),
          notesAreIn,
        ]);
        await deliver(tester);
      }

      testWidgets(
        'when its row is clicked and the server answers its read a frame later, '
        'then "Go on with the rail." stays where that frame put it for the next second.',
        (tester) async {
          await leaveWhileItWorks(tester);

          final tops = await reopenAndWatch(
            tester,
            backend,
            releaseNotesAtWork,
            'Go on with the rail.',
          );

          expect(tops.toSet().length, 1);
        },
      );

      testWidgets(
        'when its row is clicked and the server answers its read a frame later, '
        'then "The notes are in." shows below "Go on with the rail.".',
        (tester) async {
          await leaveWhileItWorks(tester);

          await reopenAndWatch(
            tester,
            backend,
            releaseNotesAtWork,
            'Go on with the rail.',
          );

          expect(
            topOf(tester, releaseNotesAtWork, 'The notes are in.') >
                topOf(tester, releaseNotesAtWork, 'Go on with the rail.'),
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given Release notes, thirty replies read ten to a page, left scrolled up to "Reply 8:", above its newest page,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: repliesOf(30)},
          pageSize: 10,
        ),
      );

      testWidgets(
        'when its row is clicked again while the server takes its time with its thread, '
        'then "Reply 8:" stands where it stood in the first frame.',
        (tester) async {
          await startOnSearch(tester, backend);
          await openFromRow(tester, releaseNotes);
          await scrollUpTo(tester, releaseNotes, 'Reply 8:');
          final stood = topOf(tester, releaseNotes, 'Reply 8:');
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          holdNextRead(backend, releaseNotes);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          expect(
            (topOf(tester, releaseNotes, 'Reply 8:') - stood).abs() < 1,
            isTrue,
          );
        },
      );

      testWidgets(
        'when its agent replies "Reply 31: one more." while it\'s closed, and its row is then clicked, '
        'then "Reply 8:" stays where it stood once the server answers.',
        (tester) async {
          await startOnSearch(tester, backend);
          await openFromRow(tester, releaseNotes);
          await scrollUpTo(tester, releaseNotes, 'Reply 8:');
          final stood = topOf(tester, releaseNotes, 'Reply 8:');
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          backend.write(releaseNotes.id, [
            AgentMessage(
              id: 'reply-31',
              at: ChatState.drawnAt.add(const Duration(seconds: 30)),
              text: 'Reply 31: one more.',
            ),
          ]);
          await deliver(tester);

          await openFromRow(tester, releaseNotes);

          expect(
            (topOf(tester, releaseNotes, 'Reply 8:') - stood).abs() < 1,
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given Release notes, twenty of your questions and their replies read ten items to a page, left scrolled up to "Question 3:" for seven other chats, '
    'and six questions more answered meanwhile, its turn moving on past all it held,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.search,
            releaseNotes,
            ChatState.retryFix,
            ChatState.designPages,
            ChatState.observacoes,
            ChatState.contagens,
            ChatState.triage,
            ChatState.cadernos,
          ],
          threads: {releaseNotes.id: turnsOf(20)},
          pageSize: 10,
        ),
      );

      /// Opens it, scrolls up to "Question 3:", leaves it for seven other
      /// chats, and has its agent answer six questions more meanwhile, its
      /// turn moving on: gives back where "Question 3:" stood.
      Future<double> leaveAtQuestion3(WidgetTester tester) async {
        await startOnSearch(tester, backend);
        await openFromRow(tester, releaseNotes);
        await scrollUpTo(tester, releaseNotes, 'Question 3:');
        final stood = topOf(tester, releaseNotes, 'Question 3:');
        await leaveForSevenChats(tester);
        backend.write(releaseNotes.id, turnsOf(6, from: 21));
        backend.turnMoves(releaseNotes.id);
        await deliver(tester);
        return stood;
      }

      testWidgets('when its row is clicked again, '
          'then "Question 3:" stands where it stood.', (tester) async {
        final stood = await leaveAtQuestion3(tester);

        await openFromRow(tester, releaseNotes);

        expect(
          (topOf(tester, releaseNotes, 'Question 3:') - stood).abs() < 1,
          isTrue,
        );
      });

      testWidgets(
        'when its row is clicked again, its thread dragged up a few turns and left again for seven other chats, '
        'and its row is then clicked once more, '
        'then "Question 5:" stands where it stood.',
        (tester) async {
          await leaveAtQuestion3(tester);

          await openFromRow(tester, releaseNotes);
          await tester.drag(
            threadInSight(releaseNotes.id),
            const Offset(0, -240),
          );
          await settle(tester);
          final stood = topOf(tester, releaseNotes, 'Question 5:');
          await leaveForSevenChats(tester);
          await openFromRow(tester, releaseNotes);

          expect(
            (topOf(tester, releaseNotes, 'Question 5:') - stood).abs() < 1,
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given Release notes, twenty of your questions and their replies read ten items to a page, '
    'and left scrolled up to "Question 3:" for Search, its view kept,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: turnsOf(20)},
          pageSize: 10,
        ),
      );

      testWidgets(
        'when the connection drops, six questions more are answered before its model comes back, '
        'and its row is clicked again, '
        'then "Question 3:" stands where it stood.',
        (tester) async {
          await startOnSearch(tester, backend);
          await openFromRow(tester, releaseNotes);
          await scrollUpTo(tester, releaseNotes, 'Question 3:');
          final stood = topOf(tester, releaseNotes, 'Question 3:');
          await openFromRow(tester, ChatState.search);

          backend.modelsHeldBack.add(releaseNotes.id);
          await backend.dropModels();
          await deliver(tester);
          backend.write(releaseNotes.id, turnsOf(6, from: 21));
          backend.tailFollows(releaseNotes.id);
          await deliver(tester);
          await openFromRow(tester, releaseNotes);

          expect(
            (topOf(tester, releaseNotes, 'Question 3:') - stood).abs() < 1,
            isTrue,
          );
        },
      );
    },
  );

  group(
    'Given Release notes, twenty of your questions and their replies read ten items to a page, left at its foot for seven other chats, '
    'and six questions more answered meanwhile, its turn moving on past all it held,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            ChatState.search,
            releaseNotes,
            ChatState.retryFix,
            ChatState.designPages,
            ChatState.observacoes,
            ChatState.contagens,
            ChatState.triage,
            ChatState.cadernos,
          ],
          threads: {releaseNotes.id: turnsOf(20)},
          pageSize: 10,
        ),
      );

      testWidgets(
        'when its row is clicked again while the server takes its time with its thread, '
        'then "Question 26:" shows in the first frame.',
        (tester) async {
          await startOnSearch(tester, backend);
          await openFromRow(tester, releaseNotes);
          await leaveForSevenChats(tester);
          backend.write(releaseNotes.id, turnsOf(6, from: 21));
          backend.turnMoves(releaseNotes.id);
          await deliver(tester);
          holdNextRead(backend, releaseNotes);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          expect(inThreadOf(releaseNotes, 'Question 26:'), findsOneWidget);
        },
      );
    },
  );

  group(
    'Given Release notes, fifteen of your questions and their replies read three items to a page, left at its foot,',
    () {
      late HeldReads backend;

      setUp(
        () => backend = HeldReads(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: turnsOf(15)},
          pageSize: 3,
        ),
      );

      testWidgets(
        'when its row is clicked again while the server holds every read, '
        'then no face where its history will stand shows in the next two seconds.',
        (tester) async {
          await startOnSearch(tester, backend);
          await openFromRow(tester, releaseNotes);
          await showChat(tester, ChatState.search.id);
          await settle(tester);
          final held = Completer<void>();
          addTearDown(held.complete);
          backend.reads = held.future;

          await tester.tap(rowOf(releaseNotes.id));
          final shown = await eachFrame(
            tester,
            const Duration(seconds: 2),
            historyFaceShows,
          );

          expect(shown.every((shows) => !shows), isTrue);
        },
      );
    },
  );
}
