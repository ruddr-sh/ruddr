import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/calls.dart';
import 'package:ruddr_flutter/src/shell/news.dart';
import 'package:ruddr_flutter/src/shell/pc_presence.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart';
import '../support/phone.dart';
import '../support/review_fixtures.dart';
import '../support/reviews.dart';
import '../support/system.dart' show moveAppTo;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'calls_unseen_test.dart' show moveMouse, readPc, rollWheel;
import 'news_test.dart' show chatsWith;
import 'seen_in_front_test.dart'
    show atThePc, contextReplies, pageReplies, pageReplySeen, searchReplies;
import 'seen_in_front_test.dart' show searchReplyRead, showSearchDecision;

// What comes in with nobody there stays unread (S838, over A450): a window in
// front counts you at the PC for 5 minutes after your last key or click, and
// a phone put down till its screen goes off, but what comes past that last
// key, click, wheel or touch is read only at the next one. A bare move of the
// mouse is none.

/// Brief, its last news for you at [forYouAt].
Chat brief(DateTime forYouAt) =>
    DecisionsPage.brief.copyWith(newsAt: forYouAt, forYouAt: forYouAt);

/// Brief's news as you last saw it, and news of it after.
final before = DateTime(2026, 11, 6, 14, 10);
final after = DateTime(2026, 11, 6, 14, 11);

/// How long you've touched nothing, in front of what shows.
const aMinute = Duration(minutes: 1);

/// What each read of [of] the server heard said it had drawn, in order.
List<Object?> readsOf(FakeBackend backend, Object? of) => [
  for (final read in backend.readsUpTo)
    if (read.$1 == of) read.$2,
];

/// Up to when the server heard you read Brief, last.
DateTime? briefReadTo(FakeBackend backend) =>
    (readsOf(backend, DecisionsPage.brief.id).last as DateTime?)?.toLocal();

/// Opens Brief on the desktop, in front, [pc] its PC, and lets a minute pass
/// with no key or click.
Future<void> leaveBriefOpen(
  WidgetTester tester,
  FakeBackend backend,
  AgingPresence pc,
) async {
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    overrides: [pcPresenceProvider.overrideWithValue(pc)],
  );
  await showChat(tester, DecisionsPage.brief.id);
  await tester.pump(aMinute);
}

void main() {
  FakeBackend briefBackend() =>
      DecisionsPage.backend(decisions: const [])
        ..chats = chatsWith(brief(before));

  testWidgets(
    'Given Brief open in the window in front, no key or click for a minute, '
    'when its agent answers, '
    'then the server hears nothing read.',
    (tester) async {
      final backend = briefBackend();
      await leaveBriefOpen(tester, backend, AgingPresence());
      backend.seenChats.clear();

      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      expect(backend.seenChats, isEmpty);
    },
  );

  testWidgets(
    'Given Brief open in the window in front, its agent having answered a minute after your last key or click, '
    'when you turn the wheel over the window, '
    'then the server hears you read it, up to that answer.',
    (tester) async {
      final backend = briefBackend();
      await leaveBriefOpen(tester, backend, AgingPresence());
      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      await rollWheel(tester);

      expect(briefReadTo(backend), after);
    },
  );

  testWidgets(
    'Given Brief open in the window in front, its agent having answered a minute after your last key or click, '
    'when the mouse only moves in the window, '
    'then the server hears nothing read.',
    (tester) async {
      final backend = briefBackend();
      final pc = AgingPresence();
      await leaveBriefOpen(tester, backend, pc);
      backend.chats = chatsWith(brief(after));
      await deliver(tester);
      backend.seenChats.clear();

      pc.use();
      final mouse = await moveMouse(tester);
      await readPc(tester);
      await readPc(tester);
      await mouse.removePointer();

      expect(backend.seenChats, isEmpty);
    },
  );

  testWidgets(
    'Given Brief open in the window in front, the mouse on another screen since the app started, its agent having answered a minute after your last key or click, '
    'when the mouse only moves there, where the PC alone tells of it, '
    'then the server hears nothing read.',
    (tester) async {
      final backend = briefBackend();
      final pc = AgingPresence();
      await leaveBriefOpen(tester, backend, pc);
      backend.chats = chatsWith(brief(after));
      await deliver(tester);
      backend.seenChats.clear();

      pc.use();
      await readPc(tester);
      await readPc(tester);

      expect(backend.seenChats, isEmpty);
    },
  );

  testWidgets(
    'Given Brief open in the window in front, the mouse resting over it, its agent having answered a minute after your last key or click, '
    'when you press a key that a page keeps to itself, which the PC alone tells of, '
    "then by the PC's next two readings the server hears you read it, up to that answer.",
    (tester) async {
      final backend = briefBackend();
      final pc = AgingPresence();
      await leaveBriefOpen(tester, backend, pc);
      final mouse = await moveMouse(tester);
      await tester.pump(const Duration(seconds: 1));
      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      pc.use();
      await readPc(tester);
      await readPc(tester);
      await mouse.removePointer();

      expect(briefReadTo(backend), after);
    },
  );

  testWidgets(
    'Given Brief open in the window in front, its agent having answered a minute after your last key or click, '
    'when you press the key that locks the PC with another, '
    'then the server hears nothing read.',
    (tester) async {
      final backend = briefBackend();
      await leaveBriefOpen(tester, backend, AgingPresence());
      backend.chats = chatsWith(brief(after));
      await deliver(tester);
      backend.seenChats.clear();

      await tester.sendKeyEvent(LogicalKeyboardKey.metaLeft);
      await deliver(tester);

      expect(backend.seenChats, isEmpty);
    },
  );

  testWidgets(
    'Given Brief open in the window in front, its agent having answered a minute after your last key or click, '
    'when the 5 minutes are up, '
    "then the server hears you saw Brief up to what stood there as you left, and the list's dot marks the answer.",
    (tester) async {
      final backend = briefBackend();
      await leaveBriefOpen(tester, backend, AgingPresence());
      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      await tester.pump(awayAfter);
      await readPc(tester);

      expect(briefReadTo(backend), before);
      expect(
        containerOf(tester).read(chatNewsProvider(DecisionsPage.brief.id)),
        isTrue,
      );
    },
  );

  testWidgets(
    'Given Brief open in the window in front, on a desktop that tells no input\'s time, no key or click for a minute, '
    'when its agent answers, '
    'then the server hears you read it, up to that answer.',
    (tester) async {
      final backend = briefBackend();
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(),
        overrides: [
          pcPresenceProvider.overrideWithValue(FakePresence(idle: null)),
        ],
      );
      await showChat(tester, DecisionsPage.brief.id);
      await tester.pump(aMinute);

      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      expect(briefReadTo(backend), after);
    },
  );

  testWidgets(
    "Given Search's decision open in the side panel, no key or click for a minute, "
    'when its agent replies, '
    'then the server hears nothing read.',
    (tester) async {
      final backend = callsBackend();
      await showSearchDecision(
        tester,
        backend,
        frame: FakeFrame(),
        presence: FakePresence(idle: aMinute),
      );
      await tester.pump(aMinute);

      await searchReplies(tester, backend);

      expect(searchReplyRead(backend), isFalse);
    },
  );

  testWidgets(
    "Given Search's decision open in the side panel, its agent having replied a minute after your last key or click, "
    'when you turn the wheel over the window, '
    'then the server hears the reply read.',
    (tester) async {
      final backend = callsBackend();
      await showSearchDecision(
        tester,
        backend,
        frame: FakeFrame(),
        presence: FakePresence(idle: aMinute),
      );
      await tester.pump(aMinute);
      await searchReplies(tester, backend);

      await rollWheel(tester);
      await tester.pump(motionLimit);

      expect(searchReplyRead(backend), isTrue);
    },
  );

  testWidgets(
    "Given Design pages' page open in the side panel, no key or click for a minute, "
    'when its agent replies on it, '
    'then the server hears nothing of the page seen.',
    (tester) async {
      final backend = PagesPage.backend();
      await startWithPage(
        tester,
        backend,
        FakePageWeb(),
        frame: FakeFrame(),
        overrides: atThePc(FakePresence(idle: aMinute)),
      );
      await openPageIn(tester);
      await tester.pump(aMinute);
      backend.pagesSeen.clear();

      await pageReplies(tester, backend);

      expect(pageReplySeen(backend), isFalse);
    },
  );

  testWidgets(
    'Given a thread of Design pages open beside its chat, no key or click for a minute, '
    'when its agent replies in it, '
    'then the server hears nothing of it read.',
    (tester) async {
      final backend = Threaded.backend();
      await startThreaded(
        tester,
        backend,
        frame: FakeFrame(),
        overrides: atThePc(FakePresence(idle: aMinute)),
      );
      await tapThenSettle(tester, lineOf(Threaded.context));
      await tester.pump(aMinute);
      backend.readsUpTo.clear();

      await contextReplies(tester, backend);

      expect(readsOf(backend, Threaded.context.id), isEmpty);
    },
  );

  testWidgets(
    'Given the review docked beside its chat, no key or click for a minute, '
    'when you turn the wheel over the window, '
    'then the server is told nothing more of your opening it.',
    (tester) async {
      final backend = ReviewPage.backend();
      await startWithReview(
        tester,
        backend,
        frame: FakeFrame(),
        overrides: atThePc(FakePresence(idle: aMinute)),
      );
      await openReviewDocked(tester);
      await tester.pump(aMinute);
      await letPageSettle(tester);

      await rollWheel(tester);
      await letPageSettle(tester);

      expect(backend.openedReviews, [ReviewPage.id]);
    },
  );

  group('Given Brief open on the phone in front, put down a minute ago,', () {
    late FakeBackend backend;

    setUp(() => backend = briefBackend());

    Future<void> putDownOnBrief(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, DecisionsPage.brief.id);
      await tester.pump(aMinute);
    }

    testWidgets('when its agent answers, '
        'then the server hears nothing read.', (tester) async {
      await putDownOnBrief(tester);
      backend.seenChats.clear();

      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      expect(backend.seenChats, isEmpty);
    });

    testWidgets('when its agent answers, and you touch the screen, '
        'then the server hears you read it, up to that answer.', (
      tester,
    ) async {
      await putDownOnBrief(tester);
      backend.chats = chatsWith(brief(after));
      await deliver(tester);

      final finger = await tester.startGesture(const Offset(200, 300));
      await tester.pump();
      await finger.up();
      await tester.pump();

      expect(briefReadTo(backend), after);
    });

    testWidgets(
      'when its agent answers, and the screen goes off by itself, '
      'then the server hears you saw Brief up to what stood there as you put it down.',
      (tester) async {
        await putDownOnBrief(tester);
        addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));
        backend.chats = chatsWith(brief(after));
        await deliver(tester);

        await moveAppTo(tester, AppLifecycleState.paused);
        await deliver(tester);

        expect(briefReadTo(backend), before);
      },
    );

    testWidgets(
      'when its agent answers, the screen goes off, and you unlock it, '
      'then the server hears you read it, up to that answer.',
      (tester) async {
        await putDownOnBrief(tester);
        backend.chats = chatsWith(brief(after));
        await deliver(tester);
        await moveAppTo(tester, AppLifecycleState.paused);
        await deliver(tester);

        await moveAppTo(tester, AppLifecycleState.resumed);
        await deliver(tester);

        expect(briefReadTo(backend), after);
      },
    );
  });
}
