import 'package:clock/clock.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/app.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/news.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../phone/threads_test.dart' show pressBack;
import '../support/decision_fixtures.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/phone_decision.dart';
import '../support/retry_fix.dart';
import '../support/thread_fixtures.dart';
import '../support/wire_fixtures.dart';
import 'chat_avatar_test.dart' show avatarOf;
import 'needs_you_test.dart' show needsShown;

// When you see a chat, for the list's dot, in round 2 of design page 2
// (round2.html, rlist 4 and 5; A67b's review): a chat shows only while its
// thread is on screen, in a window that has the focus or a phone in front,
// and the server hears it as it shows and as it stops showing, however it
// stops. News that comes while it doesn't show marks it, and a sight
// clears it, whatever still waits there, which Needs you holds (L158): an
// Allow?, a decision, a thread's reply, a member's news; a stop keeps its
// dot while its agent is stopped.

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

/// [chats] with chat [id] as [change] makes it.
List<Chat> changed(
  List<Chat> chats,
  ChatId id,
  Chat Function(Chat chat) change,
) => [for (final chat in chats) chat.id == id ? change(chat) : chat];

/// Retry fix's second Allow?, asked at 14:35.
final tagAllow = Approval(
  id: 'tag',
  summary: 'git push origin v1.2.0',
  requestedAt: DateTime(2026, 11, 6, 14, 35),
  tool: 'Bash',
);

/// The line Design pages' row says while A context with no window has
/// news.
const contextLine = 'Thread · A context with no window: coordinator replied';

/// Lets the server tell Retry fix's row changed, its agent having answered
/// a message of yours at [answeredAt], and seen at [seenAt] when given.
Future<void> tellRetryFix(
  WidgetTester tester,
  FakeApi api, {
  required DateTime answeredAt,
  DateTime? seenAt,
}) async {
  api.send(
    wire.ChatListEvent(
      kind: wire.ChatListEventKind.changed,
      row: retryFixRow().copyWith(answeredAt: answeredAt, seenAt: seenAt),
    ),
  );
  await deliver(tester);
  await settle(tester);
}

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

  group(
    'Given Retry fix in a desktop window, its agent asking an Allow? since 14:25, Retry fix never opened,',
    () {
      late DateTime now;
      late FakeBackend backend;

      setUp(() {
        now = DateTime(2026, 11, 6, 14, 30);
        backend = FakeBackend(
          chats: [ChatState.retryFix, ChatState.triage],
          clock: Clock(() => now),
        );
      });

      Future<void> start(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, frame: FakeFrame());
      }

      testWidgets('when you open Retry fix at 14:30, and then Triage, '
          "then Retry fix's avatar carries no dot.", (tester) async {
        await start(tester);

        await showChat(tester, ChatState.retryFix.id);
        await showChat(tester, ChatState.triage.id);
        await settle(tester);

        expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, isNull);
      });

      testWidgets('when you open Retry fix at 14:30, and then Triage, '
          'then Needs you still lists its Allow?.', (tester) async {
        await start(tester);

        await showChat(tester, ChatState.retryFix.id);
        await showChat(tester, ChatState.triage.id);
        await settle(tester);

        expect(needsShown(tester), [
          'git push origin fix/sync-retry | 6 min | Allow? · Retry fix',
        ]);
      });

      testWidgets(
        'when you open Retry fix at 14:30, and then Triage, and its agent asks another Allow? at 14:35, '
        "then Retry fix's avatar carries the dot of what needs you.",
        (tester) async {
          await start(tester);
          await showChat(tester, ChatState.retryFix.id);
          await showChat(tester, ChatState.triage.id);
          await settle(tester);

          now = DateTime(2026, 11, 6, 14, 35);
          backend.chats = changed(
            backend.chats,
            ChatState.retryFix.id,
            (chat) => chat.copyWith(approvals: [...chat.approvals, tagAllow]),
          );
          await deliver(tester);
          await settle(tester);

          expect(
            avatarOf(tester, 'Retry fix · pebble_sync').mark,
            AvatarMark.need,
          );
        },
      );

      testWidgets(
        'when you open Retry fix at 14:30, and then Triage, its agent asks another Allow? at 14:35, '
        'and you open Retry fix again at 14:40, and then Triage, '
        "then Retry fix's avatar carries no dot.",
        (tester) async {
          await start(tester);
          await showChat(tester, ChatState.retryFix.id);
          await showChat(tester, ChatState.triage.id);
          await settle(tester);
          now = DateTime(2026, 11, 6, 14, 35);
          backend.chats = changed(
            backend.chats,
            ChatState.retryFix.id,
            (chat) => chat.copyWith(approvals: [...chat.approvals, tagAllow]),
          );
          await deliver(tester);
          await settle(tester);

          now = DateTime(2026, 11, 6, 14, 40);
          await showChat(tester, ChatState.retryFix.id);
          await showChat(tester, ChatState.triage.id);
          await settle(tester);

          expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, isNull);
        },
      );
    },
  );

  group(
    'Given P3 waiting on you in Brief in a desktop window, Brief never opened,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = DecisionsPage.backend(decisions: [DecisionsPage.p3]),
      );

      Future<void> start(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await readDecisions(tester);
      }

      testWidgets('when you open Brief, and then Design pages, '
          "then Brief's avatar carries no dot.", (tester) async {
        await start(tester);

        await showChat(tester, DecisionsPage.brief.id);
        await showChat(tester, DecisionsPage.designPages.id);
        await settle(tester);

        expect(avatarOf(tester, 'Brief · herdr').mark, isNull);
      });

      testWidgets('when you open Brief, and then Design pages, '
          'then Needs you still lists P3.', (tester) async {
        await start(tester);

        await showChat(tester, DecisionsPage.brief.id);
        await showChat(tester, DecisionsPage.designPages.id);
        await settle(tester);

        expect(
          needsShown(tester),
          contains(
            'Brief · herdr | 4 h | Decision · ${DecisionsPage.p3Question} | 1',
          ),
        );
      });
    },
  );

  group(
    "Given Design pages in a desktop window, its agent's reply in A context with no window at 15:21, Design pages never opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            Threaded.chat.copyWith(newsThread: Threaded.context),
            ChatState.triage,
          ],
          clock: Clock(() => Threaded.at(15, 30)),
        ),
      );

      Future<void> start(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, frame: FakeFrame());
      }

      testWidgets('when you open Design pages at 15:30, and then Triage, '
          "then Design pages' avatar carries no dot.", (tester) async {
        await start(tester);

        await showChat(tester, Threaded.chat.id);
        await showChat(tester, ChatState.triage.id);
        await settle(tester);

        expect(avatarOf(tester, 'Design pages · herdr').mark, isNull);
      });

      testWidgets('when you open Design pages at 15:30, and then Triage, '
          'then its row still says A context with no window has news.', (
        tester,
      ) async {
        await start(tester);

        await showChat(tester, Threaded.chat.id);
        await showChat(tester, ChatState.triage.id);
        await settle(tester);

        expect(
          find.descendant(
            of: find.byType(ChatRow),
            matching: find.text(contextLine),
          ),
          findsOneWidget,
        );
      });
    },
  );

  group(
    "Given Search's team in a desktop window, its implementer answering a message of yours at 14:20, neither chat ever opened,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: [
            TeamState.teamOf(ChatState.search, [TeamState.implementer]),
            TeamState.implementer.copyWith(
              answeredAt: DateTime(2026, 11, 6, 14, 20),
            ),
            ChatState.triage,
          ],
          clock: Clock(() => DateTime(2026, 11, 6, 14, 30)),
        ),
      );

      testWidgets('when you open Search at 14:30, and then Triage, '
          "then Search's avatar carries no dot.", (tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(tester, backend: backend, frame: FakeFrame());

        await showChat(tester, ChatState.search.id);
        await showChat(tester, ChatState.triage.id);
        await settle(tester);

        expect(avatarOf(tester, 'Search · Larch').mark, isNull);
      });
    },
  );

  testWidgets(
    "Given Search open in a desktop window, its team's implementer at rest, "
    'when the implementer answers a message of yours, '
    "then Search's avatar carries no dot while Search shows.",
    (tester) async {
      final backend = FakeBackend(
        chats: [
          TeamState.teamOf(ChatState.search, [TeamState.implementer]),
          TeamState.implementer,
          ChatState.triage,
        ],
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);
      await settle(tester);

      backend.chats = changed(
        backend.chats,
        TeamState.implementer.id,
        (chat) => chat.copyWith(answeredAt: ChatState.drawnAt),
      );
      await deliver(tester);
      await settle(tester);

      expect(avatarOf(tester, 'Search · Larch').mark, isNull);
    },
  );

  testWidgets('Given Search in a desktop window, its agent stopped, '
      'when you open Search, and then Triage, '
      "then Search's avatar still carries the dot of a stop.", (tester) async {
    final backend = FakeBackend(
      chats: [
        ChatState.search.copyWith(state: AgentState.stopped),
        ChatState.triage,
      ],
    );
    setDesktopDrawingSize(tester);
    await pumpApp(tester, backend: backend, frame: FakeFrame());

    await showChat(tester, ChatState.search.id);
    await showChat(tester, ChatState.triage.id);
    await settle(tester);

    expect(avatarOf(tester, 'Search · Larch').mark, AvatarMark.stop);
  });

  // Leaving a chat never flashes its dot (L223): its row takes the time
  // you saw it as the app tells the server, before the server's echo,
  // which the fake server here never sends.
  group(
    'Given Retry fix open in the desktop window at 14:00, over a server that holds back its echo of each seen,',
    () {
      late FakeApi api;
      late DateTime now;

      setUp(() {
        api = FakeApi();
        now = DateTime(2026, 11, 6, 14);
      });

      Future<void> openAt14(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await openRetryFix(tester, api, clock: Clock(() => now));
      }

      testWidgets(
        'when its agent answers a message of yours at 14:01 while it shows, and you open Search at 14:02, '
        "then Retry fix's avatar carries no dot.",
        (tester) async {
          await openAt14(tester);

          now = DateTime(2026, 11, 6, 14, 1);
          await tellRetryFix(tester, api, answeredAt: now);
          now = DateTime(2026, 11, 6, 14, 2);
          await showChat(tester, const ChatId(2));
          await settle(tester);

          expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, isNull);
        },
      );

      testWidgets(
        'when you open Search at 14:02, and Retry fix\'s agent answers a message of yours at 14:03, '
        "then Retry fix's avatar carries the dot of what needs you.",
        (tester) async {
          await openAt14(tester);

          now = DateTime(2026, 11, 6, 14, 2);
          await showChat(tester, const ChatId(2));
          now = DateTime(2026, 11, 6, 14, 3);
          await tellRetryFix(tester, api, answeredAt: now);

          expect(
            avatarOf(tester, 'Retry fix · pebble_sync').mark,
            AvatarMark.need,
          );
        },
      );

      testWidgets(
        'when you open Search at 14:02, and the server tells Retry fix seen at 14:05 on another device, its agent having answered a message of yours at 14:04, '
        "then Retry fix's avatar carries no dot.",
        (tester) async {
          await openAt14(tester);

          now = DateTime(2026, 11, 6, 14, 2);
          await showChat(tester, const ChatId(2));
          now = DateTime(2026, 11, 6, 14, 5);
          await tellRetryFix(
            tester,
            api,
            answeredAt: DateTime(2026, 11, 6, 14, 4),
            seenAt: now,
          );

          expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, isNull);
        },
      );
    },
  );

  testWidgets(
    'Given Retry fix open on the phone at 14:00, over a server that holds back its echo of each seen, '
    'when its agent answers a message of yours at 14:01 while it shows, and you go Back to the list at 14:02, '
    "then Retry fix's avatar carries no dot.",
    (tester) async {
      var now = DateTime(2026, 11, 6, 14);
      final api = FakeApi();
      setPhoneDrawingSize(tester);
      await openRetryFix(tester, api, clock: Clock(() => now));

      now = DateTime(2026, 11, 6, 14, 1);
      await tellRetryFix(tester, api, answeredAt: now);
      now = DateTime(2026, 11, 6, 14, 2);
      await pressBack(tester);

      expect(avatarOf(tester, 'Retry fix · pebble_sync').mark, isNull);
    },
  );
}
