import 'package:flutter/foundation.dart' show setEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/decision.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart' show ChatArea;
import 'package:ruddr_flutter/src/shell/chat_list.dart' show ChatRow;
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/kept_views.dart' show ChatVisit;
import 'package:ruddr_flutter/src/shell/side_panel.dart' show SidePanelView;
import 'package:ruddr_flutter/src/shell/system_notifications.dart'
    show systemNotificationsProvider;
import 'package:ruddr_flutter/src/shell/thread_view.dart' show ThreadView;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart' show AvatarMark;

import '../phone/push_in_front_test.dart' show toasts;
import '../support/app.dart';
import '../support/calls.dart' show FakeNotifications, deliverCall, shownAs;
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/keys_place.dart' show typeWord;
import '../support/motion.dart';
import '../support/opens_in_turn.dart';
import '../support/pages.dart' show goThrough;
import '../support/system.dart' show setReducedMotion;
import 'chat_avatar_test.dart' show avatarOf;
import 'opens_from_memory_test.dart' show drawnOpacity;
import 'opens_where_left_test.dart'
    show releaseNotes, repliesOf, scrollUpTo, topOf;
import 'warm_chat_test.dart' show fieldOf, rowOf, threadInSight;

// A chat opens a part a frame (A687): its box in the press's own, which takes
// what you type, then its rows from the newest up, or from those you left it
// at, its head, and its panel from its top down. None of it is seen before
// all that shows is there: until then the chat you leave stands as it stood,
// the new one's name over its head from the press's own frame.

/// Release notes' first reply, or the [n]th, as its thread draws it.
String reply(int n) =>
    'Reply $n: the rail and the review, mostly, and a line more.';

/// Search's turn, which finished in its conversation.
final searchFinished = Call(
  id: 62,
  item: CallItem(CallType.finished, ChatState.search.id),
  at: ChatState.drawnAt,
  showAs: CallShow.toast,
  chatName: ChatState.search.name,
  avatarSeed: 'search',
  title: 'The filters are in.',
);

/// Starts the window on Search, a chat opening a part a frame, with Windows'
/// [notifications] when given: in [frame], or in front.
Future<void> startInTurn(
  WidgetTester tester,
  FakeBackend backend, {
  FakeFrame? frame,
  FakeNotifications? notifications,
}) async {
  setDesktopDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    frame: frame ?? FakeFrame(),
    inTurn: true,
    overrides: [
      if (notifications != null)
        systemNotificationsProvider.overrideWithValue(notifications),
    ],
  );
  await showChat(tester, ChatState.search.id);
  await deliver(tester);
}

/// Release notes' Decisions left open beside it, and the window back on Search,
/// Release notes no longer among the chats it keeps.
Future<void> leaveDecisionsBeside(WidgetTester tester) async {
  await showChat(tester, releaseNotes.id);
  await settle(tester);
  await goThrough(tester, PanelKind.decisions);
  await openSevenChats(tester);
}

/// What [chat]'s view and the side panel have in sight's room, built by now.
Set<String> builtOf(WidgetTester tester, ChatId chat) {
  final room = Offset.zero & tester.view.physicalSize;
  return {
    ...wordsInRoom(
      find.ancestor(of: threadInSight(chat), matching: find.byType(ChatVisit)),
      room,
    ),
    ...wordsInRoom(find.byType(SidePanelView), room),
  };
}

/// Which of [chat]'s replies its thread has built, in sight or past it.
Set<int> repliesBuilt(ChatId chat) => {
  for (var n = 1; n <= 30; n++)
    if (find
        .descendant(
          of: threadInSight(chat),
          matching: find.textContaining('Reply $n:'),
        )
        .evaluate()
        .isNotEmpty)
      n,
};

/// A frame of [chat]'s opening: how much of it is seen, and what's built.
typedef Opened = ({double seen, Set<String> words});

Opened openedOf(WidgetTester tester, ChatId chat) =>
    (seen: seenOf(tester, chat), words: builtOf(tester, chat));

/// How opaque [chat]'s thread is drawn: 0 while it isn't there.
double seenOf(WidgetTester tester, ChatId chat) =>
    threadInSight(chat).evaluate().isEmpty
    ? 0
    : drawnOpacity(tester, threadInSight(chat));

/// How opaque the side panel draws [words]: 0 while it has none.
double panelSeen(WidgetTester tester, String words) {
  final drawn = find.descendant(
    of: find.byType(SidePanelView),
    matching: find.text(words),
  );
  return drawn.evaluate().isEmpty ? 0 : drawnOpacity(tester, drawn);
}

/// How long a frame takes on a screen of 60 a second.
const _screen = Duration(milliseconds: 16);

/// What [read] reads in the press's own frame and in each of the sixty after
/// it, [frame] apart.
Future<List<T>> seenEach<T>(
  WidgetTester tester,
  Duration frame,
  T Function() read,
) async {
  await tester.pump();
  final seen = [read()];
  while (seen.length <= 60) {
    await tester.pump(frame);
    seen.add(read());
  }
  return seen;
}

void main() {
  group(
    'Given Release notes, thirty replies long, forty decisions of its waiting beside it, and the window on Search,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [...ChatState.chats, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
          decisions: questionsOf(releaseNotes.id, 40),
        ),
      );

      testWidgets(
        'when its row is clicked, '
        "then the first frame has its row chosen, its message box, and its name over Search's head, and none of its replies nor its decisions.",
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();

          final room = Offset.zero & tester.view.physicalSize;
          final area = wordsInRoom(find.byType(ChatArea), room);
          expect(
            (
              chosen: tester.widget<ChatRow>(rowOf(releaseNotes.id)).selected,
              box: fieldOf(releaseNotes.id).evaluate().length,
              named: drawnOpacity(tester, inChatArea(releaseNotes.name)),
              replies: area.where((words) => words.startsWith('Reply')).length,
              decisions: wordsInRoom(
                find.byType(SidePanelView),
                room,
              ).contains('Question 1?'),
            ),
            (chosen: true, box: 1, named: 1.0, replies: 0, decisions: false),
          );
        },
      );

      testWidgets(
        'when its row is clicked, '
        'then its name stands in the first frame where its own head has it.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);
          final name = inChatArea(releaseNotes.name);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          final first = tester.getRect(name);
          await settle(tester);

          expect(first, tester.getRect(name));
        },
      );

      testWidgets(
        'when its row is clicked, '
        'then every frame that shows any of it has all of it: its replies to the top of its view, its head, and its decisions down to the foot of the panel.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => openedOf(tester, releaseNotes.id),
          );

          final whole = frames.last;
          final parts = [
            for (final frame in frames)
              if (frame.seen > 0 && !setEquals(frame.words, whole.words))
                whole.words.difference(frame.words),
          ];
          expect(whole.seen, 1);
          expect(
            whole.words,
            containsAll([
              reply(30),
              reply(21),
              releaseNotes.name,
              'Question 1?',
              'Question 10?',
            ]),
          );
          expect(parts, isEmpty);
        },
      );

      testWidgets(
        'when its row is clicked, '
        'then Search stands as it stood in each frame before Release notes shows.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => (
              search: seenOf(tester, ChatState.search.id),
              opens: seenOf(tester, releaseNotes.id),
            ),
          );

          final before = [
            for (final frame in frames.takeWhile((frame) => frame.opens == 0))
              frame.search,
          ];
          expect((before.isEmpty, before.toSet().single), (false, 1.0));
        },
      );

      testWidgets(
        'when its row is clicked and each frame takes 50 ms, its parts longer than a fade in all, '
        'then it fades in over no more than the least a fade takes, its decisions in step with it (A692).',
        (tester) async {
          const frame = Duration(milliseconds: 50);
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          final frames = await seenEach(
            tester,
            frame,
            () => (
              chat: seenOf(tester, releaseNotes.id),
              decisions: panelSeen(tester, 'Question 1?'),
            ),
          );

          final parts = frames.takeWhile((each) => each.chat == 0);
          final fading = frames.where((each) => each.chat > 0 && each.chat < 1);
          final apart = frames.where(
            (each) => (each.chat - each.decisions).abs() > .001,
          );
          expect(frame * parts.length, greaterThan(Motion.full.medium));
          expect(fading, isNotEmpty);
          expect(
            frame * fading.length,
            lessThanOrEqualTo(Motion.full.leastFade),
          );
          expect(frames.last, (chat: 1.0, decisions: 1.0));
          expect(apart, isEmpty);
        },
      );

      testWidgets(
        'when its row is clicked, four chats opened since it, '
        "then the chat left longest ago is let go of once Release notes has come in, and in no frame before (A692).",
        (tester) async {
          final longestAgo = find.byWidgetPredicate(
            (each) => each is ThreadView && each.chat == ChatState.retryFix.id,
            skipOffstage: false,
          );
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => (
              seen: seenOf(tester, releaseNotes.id),
              kept: longestAgo.evaluate().length,
            ),
          );

          expect(frames.first, (seen: 0.0, kept: 1));
          expect(frames.last, (seen: 1.0, kept: 0));
          expect(
            frames.where((frame) => frame.kept == 0 && frame.seen < 1),
            isEmpty,
          );
        },
      );

      testWidgets(
        'when its row is clicked and you type before all of it is there, '
        'then what you typed is in its message box.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          await typeWord(tester, 'go on');
          await settle(tester);

          final box = tester.widget<EditableText>(fieldOf(releaseNotes.id));
          expect(box.controller.text, 'go on');
        },
      );

      testWidgets(
        'when its row is clicked, its decisions left scrolled down, '
        'then they stand where you left them in every frame that shows them.',
        (tester) async {
          await startInTurn(tester, backend);
          await showChat(tester, releaseNotes.id);
          await settle(tester);
          await goThrough(tester, PanelKind.decisions);
          final twentieth = find.descendant(
            of: find.byType(SidePanelView),
            matching: find.text('Question 20?'),
          );
          await tester.dragUntilVisible(
            twentieth,
            find.byType(SidePanelView),
            const Offset(0, -120),
          );
          await settle(tester);
          final stood = tester.getTopLeft(twentieth).dy;
          await openSevenChats(tester);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => seenOf(tester, releaseNotes.id) == 0
                ? null
                : tester.getTopLeft(twentieth).dy,
          );

          final tops = frames.nonNulls.toList();
          expect(tops, isNotEmpty);
          expect(tops, everyElement(moreOrLessEquals(stood, epsilon: 1)));
        },
      );

      testWidgets(
        "when its row is clicked, and Retry fix's before all of it is there, "
        'then no frame shows Release notes, and Retry fix shows.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(ChatState.retryFix.id)),
            () => (
              first: seenOf(tester, releaseNotes.id),
              last: seenOf(tester, ChatState.retryFix.id),
            ),
          );

          expect(
            (
              {for (final frame in frames) frame.first}.single,
              frames.last.last,
            ),
            (0.0, 1.0),
          );
        },
      );

      testWidgets(
        "when its row is clicked, and Retry fix's before all of it is there, "
        'then no frame shows its decisions.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          for (var frame = 0; frame < 6; frame++) {
            await tester.pump();
          }
          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(ChatState.retryFix.id)),
            () => panelSeen(tester, 'Question 1?'),
          );

          expect(frames.toSet().single, 0.0);
        },
      );

      testWidgets(
        "when its row is clicked, and Search's again before all of it is there, "
        'then Search stands as it stood in every frame.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(ChatState.search.id)),
            () => seenOf(tester, ChatState.search.id),
          );

          expect(frames.toSet().single, 1.0);
        },
      );

      testWidgets(
        "when its row is clicked, Search's before all of it is there, and its own once more, "
        'then it opens whole: its replies to the top of its view, its head and its decisions.',
        (tester) async {
          await startInTurn(tester, backend);
          await leaveDecisionsBeside(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          await tester.tap(rowOf(ChatState.search.id));
          await tester.pump();
          await tester.tap(rowOf(releaseNotes.id));
          await settle(tester);

          final (:seen, :words) = openedOf(tester, releaseNotes.id);
          expect(seen, 1);
          expect(
            words,
            containsAll([
              reply(30),
              reply(21),
              releaseNotes.name,
              'Question 1?',
            ]),
          );
        },
      );
    },
  );

  group(
    'Given Release notes, thirty replies long, left scrolled up to its eighth, and four chats opened since,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [...ChatState.chats, releaseNotes],
          threads: {releaseNotes.id: repliesOf(30)},
        ),
      );

      testWidgets(
        'when its row is clicked, '
        'then the first of its replies to come are those at the foot of the view you left.',
        (tester) async {
          await startInTurn(tester, backend);
          await showChat(tester, releaseNotes.id);
          await settle(tester);
          await scrollUpTo(tester, releaseNotes, reply(8));
          final left = builtOf(tester, releaseNotes.id);
          final foot = [
            for (var n = 30; n > 0; n--)
              if (left.contains(reply(n))) n,
          ].first;
          await openSevenChats(tester);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => repliesBuilt(releaseNotes.id),
          );

          final first = frames.firstWhere((replies) => replies.isNotEmpty);
          expect(
            (first.contains(foot), first.contains(foot + 1), first.contains(1)),
            (true, false, false),
          );
        },
      );

      testWidgets(
        'when its row is clicked, '
        'then its eighth reply stands where you left it in every frame that shows it.',
        (tester) async {
          await startInTurn(tester, backend);
          await showChat(tester, releaseNotes.id);
          await settle(tester);
          await scrollUpTo(tester, releaseNotes, reply(8));
          final stood = topOf(tester, releaseNotes, reply(8));
          await openSevenChats(tester);

          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(releaseNotes.id)),
            () => seenOf(tester, releaseNotes.id) == 0
                ? null
                : topOf(tester, releaseNotes, reply(8)),
          );

          final tops = frames.nonNulls.toList();
          expect(tops, isNotEmpty);
          expect(tops, everyElement(moreOrLessEquals(stood, epsilon: 1)));
        },
      );
    },
  );

  group(
    'Given Search with forty decisions of its waiting open beside it, and Release notes and Retry fix with nothing beside them,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [...ChatState.chats, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
          decisions: questionsOf(ChatState.search.id, 40),
        ),
      );

      testWidgets(
        "when Release notes' row is clicked, and Retry fix's before all of it is there, "
        "then Search's decisions stand in each frame before Retry fix shows, and go.",
        (tester) async {
          await startInTurn(tester, backend);
          await settle(tester);
          await goThrough(tester, PanelKind.decisions);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(ChatState.retryFix.id)),
            () => (
              decisions: panelSeen(tester, 'Question 1?'),
              opens: seenOf(tester, ChatState.retryFix.id),
            ),
          );

          final before = [
            for (final frame in frames.takeWhile((frame) => frame.opens == 0))
              frame.decisions,
          ];
          expect(
            (before.toSet().single, frames.last),
            (1.0, (decisions: 0.0, opens: 1.0)),
          );
        },
      );

      testWidgets(
        "when Release notes' row is clicked, and Search's again before all of it is there, "
        "then Search's decisions stand in every frame.",
        (tester) async {
          await startInTurn(tester, backend);
          await settle(tester);
          await goThrough(tester, PanelKind.decisions);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          final frames = await framesFrom(
            tester,
            () => tester.tap(rowOf(ChatState.search.id)),
            () => panelSeen(tester, 'Question 1?'),
          );

          expect(frames.toSet().single, 1.0);
        },
      );
    },
  );

  testWidgets(
    "Given Release notes with an answer you haven't seen, and the window on Search, "
    "when its row is clicked, and Retry fix's before all of it is there, "
    "then the server isn't told that you saw it, and it still carries its dot.",
    (tester) async {
      final backend = FakeBackend(
        chats: [
          ...ChatState.chats,
          releaseNotes.copyWith(answeredAt: ChatState.drawnAt),
        ],
        projects: Projects.all,
        threads: {releaseNotes.id: repliesOf(30)},
      );
      await startInTurn(tester, backend);

      await tester.tap(rowOf(releaseNotes.id));
      for (var frame = 0; frame < 3; frame++) {
        await tester.pump();
      }
      await tester.tap(rowOf(ChatState.retryFix.id));
      await settle(tester);

      expect(backend.seenChats, isNot(contains(releaseNotes.id)));
      expect(avatarOf(tester, 'Release notes · ruddr').mark, AvatarMark.need);
    },
  );

  group(
    'Given Release notes, thirty replies long, and the window in front on Search,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [...ChatState.chats, releaseNotes],
          projects: Projects.all,
          threads: {
            ChatState.search.id: ChatState.searchThread,
            releaseNotes.id: repliesOf(30),
          },
        ),
      );

      testWidgets(
        "when Release notes' row is clicked, and Search's turn finishes before all of it is there, "
        'then no toast shows, and the server hears that you read Search still, and have it (A741).',
        (tester) async {
          await startInTurn(tester, backend);
          await settle(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await tester.pump();
          await deliverCall(tester, backend, searchFinished);

          final place = backend.places.last;
          expect(
            (
              releaseNotes: seenOf(tester, releaseNotes.id),
              toasts: toasts(),
              reads: place.reads.join(', '),
              shown: place.shown.join(', '),
            ),
            (
              releaseNotes: 0.0,
              toasts: 0,
              reads: conversationNamed(ChatState.search.id.value),
              shown: '${searchFinished.id}',
            ),
          );
        },
      );

      testWidgets(
        "when Release notes' row is clicked, and Search's turn finishes once it shows, "
        "then Search's toast shows (A741).",
        (tester) async {
          await startInTurn(tester, backend);
          await settle(tester);

          await tester.tap(rowOf(releaseNotes.id));
          await settle(tester);
          await deliverCall(tester, backend, searchFinished);

          expect(toasts(), 1);
        },
      );
    },
  );

  testWidgets(
    "Given Search's finished turn and Release notes' in Windows' notifications, the window behind another app on Search, "
    "when you open Release notes', and the window comes forward before all of it is there, "
    "then Search's stays, as you came for the other (A741).",
    (tester) async {
      final finished = Call(
        id: 61,
        item: CallItem(CallType.finished, releaseNotes.id),
        at: ChatState.drawnAt,
        showAs: CallShow.notification,
        chatName: releaseNotes.name,
        avatarSeed: 'release',
        title: 'The notes are up.',
      );
      final backend = FakeBackend(
        chats: [...ChatState.chats, releaseNotes],
        projects: Projects.all,
        threads: {
          ChatState.search.id: ChatState.searchThread,
          releaseNotes.id: repliesOf(30),
        },
      );
      final frame = FakeFrame(focused: false);
      final notifications = FakeNotifications();
      await startInTurn(
        tester,
        backend,
        frame: frame,
        notifications: notifications,
      );
      await deliverCall(
        tester,
        backend,
        shownAs(searchFinished, CallShow.notification),
      );
      await deliverCall(tester, backend, finished);

      notifications.open(finished);
      await tester.pump();
      final asItComes = seenOf(tester, releaseNotes.id);
      frame.focused.value = true;
      await settle(tester);

      expect(
        (
          shown: notifications.shown.map((call) => call.id).join(', '),
          asItComes: asItComes,
          removed: notifications.removed.map((call) => call.id).join(', '),
        ),
        (
          shown: '${searchFinished.id}, ${finished.id}',
          asItComes: 0.0,
          removed: '',
        ),
      );
    },
  );

  group(
    "Given Release notes' finished turn in a Windows notification, and the window in front on Search,",
    () {
      late FakeBackend backend;
      late FakeNotifications notifications;
      final finished = Call(
        id: 61,
        item: CallItem(CallType.finished, releaseNotes.id),
        at: ChatState.drawnAt,
        showAs: CallShow.notification,
        chatName: releaseNotes.name,
        avatarSeed: 'release',
        title: 'The notes are up.',
      );

      setUp(() {
        backend = FakeBackend(
          chats: [...ChatState.chats, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
        );
        notifications = FakeNotifications();
      });

      testWidgets(
        "when Release notes' row is clicked, and Retry fix's before all of it is there, "
        'then its notification stays.',
        (tester) async {
          await startInTurn(tester, backend, notifications: notifications);
          await settle(tester);
          await deliverCall(tester, backend, finished);

          await tester.tap(rowOf(releaseNotes.id));
          for (var frame = 0; frame < 3; frame++) {
            await tester.pump();
          }
          await tester.tap(rowOf(ChatState.retryFix.id));
          await settle(tester);

          expect(notifications.shown, [finished]);
          expect(notifications.removed, isEmpty);
        },
      );

      testWidgets("when Release notes' row is clicked, "
          'then its notification goes once it shows, and not before.', (
        tester,
      ) async {
        await startInTurn(tester, backend, notifications: notifications);
        await settle(tester);
        await deliverCall(tester, backend, finished);

        final frames = await framesFrom(
          tester,
          () => tester.tap(rowOf(releaseNotes.id)),
          () => (
            seen: seenOf(tester, releaseNotes.id),
            gone: notifications.removed.length,
          ),
        );

        final before = frames.takeWhile((frame) => frame.gone == 0);
        expect(before, isNotEmpty);
        expect(before.last.seen, 0);
        expect(frames.last, (seen: 1.0, gone: 1));
      });

      testWidgets(
        "when Release notes' row is clicked, and Retry fix's before all of it is there, "
        'then the server hears that you read Search, then Retry fix.',
        (tester) async {
          await startInTurn(tester, backend, notifications: notifications);
          await settle(tester);
          final told = backend.places.length - 1;

          await tester.tap(rowOf(releaseNotes.id));
          for (var frame = 0; frame < 3; frame++) {
            await tester.pump();
          }
          await tester.tap(rowOf(ChatState.retryFix.id));
          await settle(tester);

          // It hears of a chat again as its threads stand open (A674).
          final heard = [
            for (final place in backend.places.skip(told)) place.chat,
          ];
          expect(
            [
              for (final (index, chat) in heard.indexed)
                if (index == 0 || chat != heard[index - 1]) chat,
            ],
            [ChatState.search.id, ChatState.retryFix.id],
          );
        },
      );
    },
  );

  testWidgets(
    "Given Release notes with a decision's reply you haven't seen left open beside it, and the window on Search, "
    "when its row is clicked, and Retry fix's before all of it is there, "
    "then the server isn't told that you saw the reply, nor that the decision stands open (A674).",
    (tester) async {
      final question = questionsOf(releaseNotes.id, 1).single;
      final backend = FakeBackend(
        chats: [...ChatState.chats, releaseNotes],
        projects: Projects.all,
        threads: {releaseNotes.id: repliesOf(30)},
        decisions: [question],
        decisionViews: {
          question.id: DecisionView(
            version: 1,
            blocks: const [DecisionBlock(id: 'q', text: 'Question 1?')],
            thread: [
              DecisionEntry(
                id: 'n1',
                kind: DecisionEntryKind.reply,
                at: ChatState.drawnAt,
                text: 'Either will do.',
              ),
            ],
          ),
        },
      );
      await startInTurn(tester, backend);
      await showChat(tester, releaseNotes.id);
      openDecision(tester, question.id);
      await openSevenChats(tester);
      backend.decisions = [question.copyWith(replyUnseen: true)];
      await deliver(tester);
      backend.seen.clear();
      backend.places.clear();

      await tester.tap(rowOf(releaseNotes.id));
      for (var frame = 0; frame < 6; frame++) {
        await tester.pump();
      }
      await tester.tap(rowOf(ChatState.retryFix.id));
      await settle(tester);

      expect(backend.seen, isEmpty);
      expect([
        for (final place in backend.places) ...place.reads,
      ], isNot(contains(decisionNamed(question.id.value))));
    },
  );

  testWidgets(
    'Given the system asking for no motion, and the window with no chat open, '
    "when Release notes' row is clicked, "
    'then it opens whole.',
    (tester) async {
      setReducedMotion(tester);
      setDesktopDrawingSize(tester);
      final backend = FakeBackend(
        chats: [...ChatState.chats, releaseNotes],
        projects: Projects.all,
        threads: {releaseNotes.id: repliesOf(30)},
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame(), inTurn: true);
      await deliver(tester);

      final frames = await framesFrom(
        tester,
        () => tester.tap(rowOf(releaseNotes.id)),
        () => openedOf(tester, releaseNotes.id),
      );

      final shown = frames.where((frame) => frame.seen > 0).toList();
      expect(shown, isNotEmpty);
      expect(
        shown.map((frame) => frame.words),
        everyElement(containsAll([reply(30), reply(21), releaseNotes.name])),
      );
    },
  );

  testWidgets(
    'Given Release notes, thirty replies long, with nothing open beside it, and the window on Search, '
    'when its row is clicked, '
    'then its name stands in the first frame where its own head has it.',
    (tester) async {
      final backend = FakeBackend(
        chats: [...ChatState.chats, releaseNotes],
        projects: Projects.all,
        threads: {releaseNotes.id: repliesOf(30)},
      );
      await startInTurn(tester, backend);
      final name = inChatArea(releaseNotes.name);

      await tester.tap(rowOf(releaseNotes.id));
      await tester.pump();
      final first = tester.getRect(name);
      await settle(tester);

      expect(first, tester.getRect(name));
    },
  );

  group(
    'Given Release notes, thirty replies long, with nothing open beside it, and the window on Search,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [...ChatState.chats, releaseNotes],
          projects: Projects.all,
          threads: {releaseNotes.id: repliesOf(30)},
        ),
      );

      testWidgets(
        'when its row is clicked, '
        'then it stands whole as soon as a view that was there at once fades in, but for the two frames its fade begins in (A692).',
        (tester) async {
          await startInTurn(tester, backend);

          await tester.tap(rowOf(releaseNotes.id));
          final seen = await seenEach(
            tester,
            _screen,
            () => seenOf(tester, releaseNotes.id),
          );

          final before = seen.takeWhile((opacity) => opacity < 1).length;
          expect(
            _screen * before,
            lessThanOrEqualTo(Motion.full.medium + _screen * 2),
          );
        },
      );
    },
  );
}
