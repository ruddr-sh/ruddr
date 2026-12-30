import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show Chat;
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadProvider;
import 'package:ruddr_flutter/src/widgets/turning.dart';

import '../support/app.dart';
import '../support/calls.dart' as calls;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';
import 'opens_where_left_test.dart'
    show
        inThreadOf,
        openFromRow,
        releaseNotes,
        releaseNotesAtWork,
        repliesOf,
        scrollUpTo,
        topOf;

// While nobody can see the window, minimised or closed as Ruddr goes on by
// the clock, it hears none of the chats' lines and draws nothing, and has
// them all as you come back, where you were; what calls you goes on (A653).

/// Release notes' agent's reply [text], an hour after its others.
AgentMessage laterReply(String text) => AgentMessage(
  id: 'later',
  at: ChatState.drawnAt.add(const Duration(hours: 1)),
  text: text,
);

/// Minimises the window for [time].
Future<void> minimiseFor(WidgetTester tester, Duration time) async {
  addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
  await moveAppTo(tester, AppLifecycleState.hidden);
  await tester.pump(time);
}

/// Opens the window again from the taskbar, its first frame drawn.
Future<void> openAgain(WidgetTester tester) async {
  await moveAppTo(tester, AppLifecycleState.resumed);
  await tester.pump();
}

/// Whether the window holds the agent's reply [text] in [chat], drawn or not.
bool holds(WidgetTester tester, Chat chat, String text) => calls
    .containerOf(tester)
    .read(threadProvider(chat.id))
    .items
    .any((item) => item is AgentMessage && item.text == text);

/// Release notes and Search, as the server has them.
FakeBackend withReleaseNotes() => FakeBackend(
  chats: [ChatState.search, releaseNotes],
  threads: {releaseNotes.id: repliesOf(3)},
);

void main() {
  group(
    'Given Release notes open and scrolled up to "Reply 8:", '
    'and its window minimised for an hour in which its agent replied "The notes are in.",',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [ChatState.search, releaseNotes],
          threads: {releaseNotes.id: repliesOf(30)},
        ),
      );

      /// Brings about the Given, and says where "Reply 8:" stood.
      Future<double> minimisedAtReply8(WidgetTester tester) async {
        await pumpApp(tester, backend: backend);
        await openFromRow(tester, releaseNotes);
        await scrollUpTo(tester, releaseNotes, 'Reply 8:');
        final stood = topOf(tester, releaseNotes, 'Reply 8:');
        await minimiseFor(tester, const Duration(minutes: 30));
        backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
        await tester.pump(const Duration(minutes: 30));
        return stood;
      }

      testWidgets('when you open the window again, '
          'then "Reply 8:" stands where it stood in its first frame.', (
        tester,
      ) async {
        final stood = await minimisedAtReply8(tester);

        await openAgain(tester);

        expect(topOf(tester, releaseNotes, 'Reply 8:'), closeTo(stood, 1));
      });

      testWidgets('when you open the window again and what came follows, '
          'then "Reply 8:" still stands where it stood.', (tester) async {
        final stood = await minimisedAtReply8(tester);

        await openAgain(tester);
        await settle(tester);

        expect(topOf(tester, releaseNotes, 'Reply 8:'), closeTo(stood, 1));
      });
    },
  );

  testWidgets('Given Release notes open at its foot, '
      'and its window minimised for an hour in which its agent replied "The notes are in.", '
      'when you open the window again, '
      'then "The notes are in." shows.', (tester) async {
    final backend = FakeBackend(
      chats: [ChatState.search, releaseNotes],
      threads: {releaseNotes.id: repliesOf(3)},
    );
    await pumpApp(tester, backend: backend);
    await openFromRow(tester, releaseNotes);
    await minimiseFor(tester, const Duration(minutes: 30));
    backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
    await tester.pump(const Duration(minutes: 30));

    await openAgain(tester);
    await settle(tester);

    expect(inThreadOf(releaseNotes, 'The notes are in.'), findsOne);
  });

  testWidgets('Given Search open, '
      'and its window closed for an hour, Ruddr going on by the clock, in which the agent of Release notes, never opened, replied "The notes are in.", '
      'when you open the window again and click its row, '
      'then "The notes are in." shows.', (tester) async {
    final backend = FakeBackend(
      chats: [ChatState.search, releaseNotes],
      threads: {releaseNotes.id: repliesOf(3)},
    );
    final frame = FakeFrame();
    await pumpApp(tester, backend: backend, frame: frame);
    await showChat(tester, ChatState.search.id);
    frame.closed.value = true;
    await tester.pump(const Duration(minutes: 30));
    backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
    await tester.pump(const Duration(minutes: 30));

    frame.closed.value = false;
    await openFromRow(tester, releaseNotes);

    expect(inThreadOf(releaseNotes, 'The notes are in.'), findsOne);
  });

  testWidgets(
    'Given Release notes open and its window minimised for an hour, '
    'when its agent replies "The notes are in." and you open the window again, '
    'then the window holds the reply only once you are back.',
    (tester) async {
      final backend = withReleaseNotes();
      await pumpApp(tester, backend: backend);
      await openFromRow(tester, releaseNotes);
      await minimiseFor(tester, const Duration(hours: 1));

      backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
      await deliver(tester);
      final away = holds(tester, releaseNotes, 'The notes are in.');
      await openAgain(tester);
      await settle(tester);

      expect(
        (away: away, back: holds(tester, releaseNotes, 'The notes are in.')),
        (away: false, back: true),
      );
    },
  );

  testWidgets(
    'Given Release notes open, '
    'and its window closed an hour ago as Ruddr goes on by the clock, '
    'when its agent replies "The notes are in." and you open the window again, '
    'then the window holds the reply only once you are back.',
    (tester) async {
      final backend = withReleaseNotes();
      final frame = FakeFrame();
      await pumpApp(tester, backend: backend, frame: frame);
      await openFromRow(tester, releaseNotes);
      frame.closed.value = true;
      await tester.pump(const Duration(hours: 1));

      backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
      await deliver(tester);
      final away = holds(tester, releaseNotes, 'The notes are in.');
      frame.closed.value = false;
      await settle(tester);

      expect(
        (away: away, back: holds(tester, releaseNotes, 'The notes are in.')),
        (away: false, back: true),
      );
    },
  );

  testWidgets(
    'Given Release notes open and its window minimised for two minutes, '
    'when its agent replies "The notes are in.", '
    'then the window holds the reply at once.',
    (tester) async {
      final backend = withReleaseNotes();
      await pumpApp(tester, backend: backend);
      await openFromRow(tester, releaseNotes);
      await minimiseFor(tester, const Duration(minutes: 2));

      backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
      await deliver(tester);

      expect(holds(tester, releaseNotes, 'The notes are in.'), isTrue);
    },
  );

  testWidgets('Given Release notes open, '
      'and its window in sight on another screen without the focus for an hour, '
      'when its agent replies "The notes are in.", '
      'then it shows there at once.', (tester) async {
    final backend = withReleaseNotes();
    final frame = FakeFrame();
    await pumpApp(tester, backend: backend, frame: frame);
    await openFromRow(tester, releaseNotes);
    frame.focused.value = false;
    addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
    await moveAppTo(tester, AppLifecycleState.inactive);
    await tester.pump(const Duration(hours: 1));

    backend.write(releaseNotes.id, [laterReply('The notes are in.')]);
    await deliver(tester);
    await settle(tester);

    expect(inThreadOf(releaseNotes, 'The notes are in.'), findsOne);
  });

  testWidgets('Given Release notes open, its agent at work, '
      'and its window minimised for an hour, '
      'when its agent writes "The notes are in." and a second passes, '
      'then no frame is asked for.', (tester) async {
    final backend = FakeBackend(
      chats: [ChatState.search, releaseNotesAtWork],
      threads: {releaseNotesAtWork.id: repliesOf(3)},
    );
    await pumpApp(tester, backend: backend);
    await openFromRow(tester, releaseNotesAtWork);
    final before = await framesAskedOver(tester, const Duration(seconds: 1));
    await minimiseFor(tester, const Duration(hours: 1));

    backend.write(releaseNotesAtWork.id, [laterReply('The notes are in.')]);
    final away = await framesAskedOver(tester, const Duration(seconds: 1));

    expect((moves: before > 0, away: away), (moves: true, away: 0));
  });

  testWidgets('Given Search open and its window minimised for an hour, '
      'when an agent asks you to decide, '
      "then Windows' notification shows it.", (tester) async {
    final backend = calls.callsBackend();
    final notifications = calls.FakeNotifications();
    await calls.startOnSearch(
      tester,
      backend,
      frame: FakeFrame(focused: false),
      notifications: notifications,
      presence: calls.FakePresence(),
    );
    await minimiseFor(tester, const Duration(hours: 1));

    await calls.deliverCall(tester, backend, calls.CallsPage.searchDecision);

    expect(notifications.shown, [calls.CallsPage.searchDecision]);
  });

  testWidgets('Given an icon that turns while its work runs, '
      'and its window minimised for an hour, '
      'when you open the window again, '
      'then it turns on.', (tester) async {
    await tester.pumpWidget(
      const Center(
        child: TurningRing(
          size: 12,
          ring: Color(0xFFD9DADF),
          lead: Color(0xFF5C5F66),
        ),
      ),
    );
    await minimiseFor(tester, const Duration(hours: 1));

    await openAgain(tester);
    final came = tester.widget<Transform>(find.byType(Transform)).transform;
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pump(const Duration(milliseconds: 100));

    expect(
      tester.widget<Transform>(find.byType(Transform)).transform,
      isNot(came),
    );
  });
}
