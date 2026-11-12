import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/news.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import 'chat_avatar_test.dart' show avatarOf;

// When you see a chat, for the list's dot, in round 2 of design page 2
// (round2.html, rlist 4 and 5; A67b's review): a chat shows only while its
// thread is on screen, in a window that has the focus or a phone in front,
// and the server hears it as it shows and as it stops showing, however it
// stops. News that comes while it doesn't show marks it.

/// A wide window, for a decision docked beside the chat.
const wideWindow = Size(1600, 900);

/// Opens [chat]'s agent's screen, its terminal, over it.
void openScreen(WidgetTester tester, ChatId chat) => ProviderScope.containerOf(
  tester.element(find.byType(RuddrApp)),
).read(openScreenProvider.notifier).open(chat);

/// [chats] with Brief answering a message of yours at [at].
List<Chat> briefAnswered(List<Chat> chats, DateTime at) => [
  for (final chat in chats)
    chat.id == DecisionsPage.brief.id ? chat.copyWith(answeredAt: at) : chat,
];

void main() {
  group('Given Brief open in the desktop window, which has the focus,', () {
    late FakeBackend backend;
    late FakeFrame frame;

    setUp(() {
      backend = DecisionsPage.backend(decisions: const []);
      frame = FakeFrame();
    });

    Future<void> showBrief(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: frame);
      await showChat(tester, DecisionsPage.brief.id);
    }

    testWidgets('when the window loses the focus, '
        'then the server hears you saw Brief as it stopped showing.', (
      tester,
    ) async {
      await showBrief(tester);

      frame.focused.value = false;
      await deliver(tester);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
      ]);
    });

    testWidgets('when the window loses the focus and gets it back, '
        'then the server hears you see Brief again.', (tester) async {
      await showBrief(tester);

      frame.focused.value = false;
      await deliver(tester);
      frame.focused.value = true;
      await deliver(tester);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
      ]);
    });
  });

  testWidgets('Given Brief open in the desktop window, seen at 14:00, '
      'when the window loses the focus and Brief answers a message of yours at 14:01, '
      "then Brief's avatar carries the dot of what needs you.", (tester) async {
    var now = DateTime(2026, 11, 6, 14);
    final backend = DecisionsPage.backend(
      decisions: const [],
      clock: Clock(() => now),
    );
    final frame = FakeFrame();
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: backend, frame: frame);
    await showChat(tester, DecisionsPage.brief.id);

    frame.focused.value = false;
    await deliver(tester);
    now = DateTime(2026, 11, 6, 14, 1);
    backend.chats = briefAnswered(backend.chats, now);
    await deliver(tester);
    await settle(tester);

    expect(avatarOf(tester, 'Brief · herdr').mark, AvatarMark.need);
  });

  group('Given Brief open on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend(decisions: [DecisionsPage.p3]));

    Future<void> showBrief(WidgetTester tester) async {
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.brief.id);
    }

    testWidgets('when the app goes to the background, '
        'then the server hears you saw Brief as it stopped showing.', (
      tester,
    ) async {
      await showBrief(tester);
      addTearDown(
        () => tester.binding.handleAppLifecycleStateChanged(
          AppLifecycleState.resumed,
        ),
      );

      tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.paused);
      await deliver(tester);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
      ]);
    });

    testWidgets('when P3 opens on its own screen over Brief, '
        'then the server hears you saw Brief as it stopped showing.', (
      tester,
    ) async {
      await showBrief(tester);

      await openPhoneDecision(tester, DecisionsPage.p3.id);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
      ]);
    });

    testWidgets("when Brief's agent's screen opens over it, "
        'then the server hears you saw Brief as it stopped showing.', (
      tester,
    ) async {
      await showBrief(tester);

      openScreen(tester, DecisionsPage.brief.id);
      await deliver(tester);
      await settle(tester);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
      ]);
    });
  });

  testWidgets(
    "Given Brief covered by its agent's screen on the phone, seen at 14:00, "
    'when Brief answers a message of yours at 14:01 and then Design pages opens, '
    'then Brief keeps the news that dots it in the list.',
    (tester) async {
      var now = DateTime(2026, 11, 6, 14);
      final backend = DecisionsPage.backend(
        decisions: const [],
        clock: Clock(() => now),
      );
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await showChat(tester, DecisionsPage.brief.id);
      openScreen(tester, DecisionsPage.brief.id);
      await deliver(tester);
      await settle(tester);

      now = DateTime(2026, 11, 6, 14, 1);
      backend.chats = briefAnswered(backend.chats, now);
      await deliver(tester);
      await showChat(tester, DecisionsPage.designPages.id);
      await settle(tester);

      expect(
        ProviderScope.containerOf(
          tester.element(find.byType(RuddrApp)),
        ).read(chatNewsProvider(DecisionsPage.brief.id)),
        isTrue,
      );
    },
  );

  group('Given Brief open in a wide desktop window, P3 waiting there,', () {
    late FakeBackend backend;

    setUp(() => backend = DecisionsPage.backend(decisions: [DecisionsPage.p3]));

    Future<void> showBrief(WidgetTester tester) async {
      setWindowSize(tester, wideWindow);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.brief.id);
    }

    testWidgets('when P3 opens docked beside Brief, '
        'then the server hears nothing more than that you see Brief.', (
      tester,
    ) async {
      await showBrief(tester);

      openDecision(tester, DecisionsPage.p3.id);
      await tester.pump();
      await settle(tester);

      expect(backend.seenChats, [DecisionsPage.brief.id]);
    });

    testWidgets('when P3 opens docked beside Brief and then Expand is clicked, '
        'then the server hears you saw Brief as it stopped showing.', (
      tester,
    ) async {
      await showBrief(tester);

      openDecision(tester, DecisionsPage.p3.id);
      await tester.pump();
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Expand'));
      await settle(tester);

      expect(backend.seenChats, [
        DecisionsPage.brief.id,
        DecisionsPage.brief.id,
      ]);
    });
  });

  testWidgets(
    'Given Brief covered by P3, expanded from docked, in a wide desktop window, seen at 14:00, '
    'when Brief answers a message of yours at 14:01 and then Design pages opens, '
    "then Brief's avatar carries the dot of what needs you.",
    (tester) async {
      var now = DateTime(2026, 11, 6, 14);
      final backend = DecisionsPage.backend(
        decisions: [DecisionsPage.p3],
        clock: Clock(() => now),
      );
      setWindowSize(tester, wideWindow);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await readDecisions(tester);
      await showChat(tester, DecisionsPage.brief.id);
      openDecision(tester, DecisionsPage.p3.id);
      await tester.pump();
      await settle(tester);
      await tester.tap(find.bySemanticsLabel('Expand'));
      await settle(tester);

      now = DateTime(2026, 11, 6, 14, 1);
      backend.chats = briefAnswered(backend.chats, now);
      await deliver(tester);
      await showChat(tester, DecisionsPage.designPages.id);
      await settle(tester);

      expect(avatarOf(tester, 'Brief · herdr').mark, AvatarMark.need);
    },
  );
}
