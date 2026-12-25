import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/goals.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/widgets/first_click.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/goals.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'attention_lifecycle_test.dart' show threadText;
import 'copy_test.dart' show aMouse;
import 'goal_strip_test.dart' show openSearchWith;
import 'live_line_test.dart' show chatsWith, lineStop;
import 'staged_test.dart'
    show efforts, gantt, listIcon, rowOf, searchStaging, stack;
import 'staged_test.dart' as staged;
import 'thread_view_test.dart' show messages;
import 'to_the_latest_test.dart' show toTheLatest;

// A double click's second click goes to nothing that your first brought under
// the pointer (L639): what stops, deletes or sends something at once takes a
// click only as its first.

/// Design pages' agent at work under a long thread, open and read further up.
Future<FakeBackend> readingUp(WidgetTester tester) async {
  final backend = FakeBackend(
    chats: chatsWith(ChatState.designPages),
    threads: {ChatState.designPages.id: messages(40)},
  );
  await pumpApp(tester, backend: backend);
  openChat(tester, ChatState.designPages.id);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.drag(find.byType(ThreadView), const Offset(0, 900));
  await tester.pump();
  await tester.pump(motionLimit);
  // What the drag pressed is no click of the scenario's.
  await tester.pump(Clicks.within);
  return backend;
}

/// Opens Retry fix on [backend], its Allow? to push waiting.
Future<void> openAsking(WidgetTester tester, FakeBackend backend) async {
  await pumpApp(tester, backend: backend);
  openChat(tester, ChatState.retryFix.id);
  await tester.pump();
  await tester.pump(motionLimit);
}

/// Retry fix asks to push again, its card coming within a double click's
/// time.
Future<void> askNext(WidgetTester tester, FakeBackend backend) async {
  backend.chats = [
    FailedState.asking.copyWith(
      approvals: [
        Approval(
          id: 'next',
          summary: FailedState.push,
          requestedAt: FailedState.askedAt,
          tool: 'Bash',
        ),
      ],
    ),
  ];
  await deliver(tester);
  await tester.pump(motionLimit);
}

/// The Allow that takes a click now, the answered card's folding away.
Finder get nextAllow => threadText('Allow').hitTestable();

/// Clicks at [at] with the mouse, and lets what it does come, within a double
/// click's time.
Future<void> clickAt(WidgetTester tester, Offset at) async {
  await tester.tapAt(at, kind: PointerDeviceKind.mouse);
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  group(
    'Given an agent at work, its Stop at the foot of a long thread, just where To the latest stands as you read further up,',
    () {
      testWidgets('when you double click To the latest, '
          'then the agent works on.', (tester) async {
        setDesktopDrawingSize(tester);
        final backend = await readingUp(tester);
        final at = tester.getCenter(toTheLatest);

        await clickAt(tester, at);
        final under = tester.getRect(lineStop).contains(at);
        await clickAt(tester, at);

        expect(
          (stopUnder: under, stopped: backend.interrupted.length),
          (stopUnder: true, stopped: 0),
        );
      });

      testWidgets(
        'when you click To the latest and, half a second later, there again, '
        'then the agent is stopped.',
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = await readingUp(tester);
          final at = tester.getCenter(toTheLatest);

          await clickAt(tester, at);
          await tester.pump(Clicks.within);
          await clickAt(tester, at);

          expect(backend.interrupted, [ChatState.designPages.id]);
        },
      );

      testWidgets(
        'when you click To the latest at its edge and move onto Stop to click it at once, '
        'then the agent is stopped.',
        (tester) async {
          setDesktopDrawingSize(tester);
          final backend = await readingUp(tester);
          final edge = tester.getCenter(toTheLatest) + const Offset(-10, 10);

          await clickAt(tester, edge);
          await clickAt(
            tester,
            tester.getRect(lineStop).topRight + const Offset(-5, 5),
          );

          expect(backend.interrupted, [ChatState.designPages.id]);
        },
      );
    },
  );

  group(
    "Given Retry fix's Allow? to push, and another it asks once you answer,",
    () {
      late FakeBackend backend;

      setUp(() => backend = FakeBackend(chats: [FailedState.asking]));

      testWidgets('when you double click Allow, '
          'then only the push is allowed.', (tester) async {
        setDesktopDrawingSize(tester);
        await openAsking(tester, backend);
        final at = tester.getCenter(threadText('Allow'));

        await tester.tapAt(at, kind: PointerDeviceKind.mouse);
        await askNext(tester, backend);
        final off = (tester.getCenter(nextAllow) - at).distance;
        await clickAt(tester, at);

        expect(
          (nextUnder: off < 8, answered: backend.answered.join()),
          (nextUnder: true, answered: [('push', true)].join()),
        );
      });

      testWidgets(
        'when you tap Allow twice on the phone, each tap in the room around its words, '
        'then only the push is allowed.',
        (tester) async {
          setPhoneDrawingSize(tester);
          await openAsking(tester, backend);
          final at = tester.getCenter(threadText('Allow'));
          const beside = Offset(0, -21);

          await tester.tapAt(at + beside);
          await askNext(tester, backend);
          final off = (tester.getCenter(nextAllow) - at).distance;
          // A finger's second tap lands a little beside its first.
          await tester.tapAt(at + beside + const Offset(6, 2));
          await tester.pump();

          expect(
            (nextUnder: off < 8, answered: backend.answered.join()),
            (nextUnder: true, answered: [('push', true)].join()),
          );
        },
      );
    },
  );

  testWidgets("Given Search's goal under way, "
      "when you double click its strip's Pause, Resume coming in its place, "
      'then only the pause is sent.', (tester) async {
    const goal = ChatGoal(
      objective: 'Capture B',
      state: GoalState.working,
      actions: [GoalAction.pause],
    );
    final backend = await openSearchWith(tester, goal: goal);
    final at = tester.getCenter(stripAction('Pause'));

    await tester.tapAt(at, kind: PointerDeviceKind.mouse);
    backend.setGoal(
      ChatState.search.id,
      goal: const ChatGoal(
        objective: 'Capture B',
        state: GoalState.paused,
        pausedBy: GoalActor.you,
        actions: [GoalAction.resume],
      ),
    );
    await deliver(tester);
    await tester.pump(motionLimit);
    final off = (tester.getCenter(stripAction('Resume')) - at).distance;
    await clickAt(tester, at);

    expect(
      (resumeUnder: off < 8, sent: backend.sent.join()),
      (resumeUnder: true, sent: [(ChatState.search.id, '/goal pause')].join()),
    );
  });

  testWidgets('Given two messages staged in Search, their list open, '
      "when you double click the last one's Discard it, the other's coming in its place, "
      'then the other stays staged.', (tester) async {
    final backend = searchStaging([efforts, gantt]);
    await staged.openSearch(tester, backend);
    final mouse = await aMouse(tester);
    await mouse.moveTo(tester.getCenter(stack));
    await tester.pump(Motion.hoverDelay);
    await settle(tester);
    await mouse.moveTo(tester.getCenter(rowOf(gantt)));
    await settle(tester);
    final at = tester.getCenter(listIcon('Discard it'));
    await mouse.moveTo(at);

    await mouse.down(at);
    await mouse.up();
    await tester.pump();
    await tester.pump(motionLimit);
    // The row that came under the still mouse shows its icons.
    await tester.pump();
    final under = tester.getRect(listIcon('Discard it')).contains(at);
    await mouse.down(at);
    await mouse.up();
    await tester.pump();

    expect(
      (otherUnder: under, staged: staged.serverStages(backend).join()),
      (otherUnder: true, staged: efforts),
    );
  });
}
