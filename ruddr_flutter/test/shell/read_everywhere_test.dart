import 'package:clock/clock.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/backend/backend.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/calls.dart' show awayAfter;
import 'package:ruddr_flutter/src/shell/news.dart';
import 'package:ruddr_flutter/src/widgets/avatar.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fake_api.dart';
import '../support/fixtures.dart';
import '../support/phone.dart';
import '../support/retry_fix.dart';
import '../support/thread_fixtures.dart';
import '../support/wire_fixtures.dart';
import 'chat_avatar_test.dart' show avatarOf;
import 'seen_in_front_test.dart' show atThePc, readPresence;

// What comes for you in a chat while you read it leaves no dot on any
// device (A512; round2.html, rback 2, "Its chat gets the dot if it isn't
// open"): the server hears you saw it once as it comes, by the rule of the
// dot itself, and nothing of it while you aren't there to read it.

/// Your other device at its list, no chat open on it, over [backend], the
/// server of both.
ProviderContainer otherDevice(FakeBackend backend, {required ChatId lists}) {
  final device = ProviderContainer(
    overrides: [
      backendProvider.overrideWithValue(backend),
      shownChatProvider.overrideWithValue(null),
    ],
  )..listen(chatNewsProvider(lists), (_, _) {});
  addTearDown(device.dispose);
  return device;
}

/// Lets chat [id]'s turn end at [at] with its agent's reply, what its
/// machine says is for you.
Future<void> replies(
  WidgetTester tester,
  FakeBackend backend,
  ChatId id, {
  required DateTime at,
}) => changeChat(
  tester,
  backend,
  id,
  (chat) => chat.copyWith(
    machineAtWork: false,
    latest: 'The brief is in.',
    latestAt: at,
    answeredAt: at,
    forYouAt: at,
  ),
);

/// Each time the server over [api] heard you see a chat: its id, and
/// whether it shows from then on.
List<List<Object?>> seensOf(FakeApi api) => [
  for (final call in api.calls)
    if (call.first == 'seenChat') call,
];

void main() {
  group(
    'Given Brief open at 14:00 in the desktop window, you at the PC, its agent at work, and your phone at its list,',
    () {
      late DateTime now;
      late FakeBackend backend;
      late FakeFrame frame;
      late FakePresence presence;

      setUp(() {
        now = DateTime(2026, 11, 6, 14);
        backend = DecisionsPage.backend(
          decisions: const [],
          clock: Clock(() => now),
        );
        frame = FakeFrame();
        presence = FakePresence();
      });

      /// Opens it, and gives your phone.
      Future<ProviderContainer> readBrief(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await pumpApp(
          tester,
          backend: backend,
          frame: frame,
          overrides: atThePc(presence),
        );
        await changeChat(
          tester,
          backend,
          DecisionsPage.brief.id,
          (chat) => chat.copyWith(machineAtWork: true),
        );
        await showChat(tester, DecisionsPage.brief.id);
        return otherDevice(backend, lists: DecisionsPage.brief.id);
      }

      testWidgets('when its turn ends with a reply at 14:01, '
          "then Brief has no dot in your phone's list.", (tester) async {
        final phone = await readBrief(tester);

        now = DateTime(2026, 11, 6, 14, 1);
        await replies(tester, backend, DecisionsPage.brief.id, at: now);

        expect(phone.read(chatNewsProvider(DecisionsPage.brief.id)), isFalse);
      });

      testWidgets('when a turn of twenty lines ends with a reply at 14:02, '
          'then the server hears once that you saw it.', (tester) async {
        await readBrief(tester);

        for (var line = 1; line <= 20; line++) {
          now = DateTime(2026, 11, 6, 14, 1, line);
          await changeChat(
            tester,
            backend,
            DecisionsPage.brief.id,
            (chat) => chat.copyWith(latest: 'Step $line', latestAt: now),
          );
        }
        now = DateTime(2026, 11, 6, 14, 2);
        await replies(tester, backend, DecisionsPage.brief.id, at: now);

        expect(backend.seens, [
          (chat: DecisionsPage.brief.id, shows: true),
          (chat: DecisionsPage.brief.id, shows: null),
        ]);
      });

      testWidgets('when its agent replies at 14:01 and again at 14:05, '
          'then the server hears you saw each.', (tester) async {
        await readBrief(tester);

        now = DateTime(2026, 11, 6, 14, 1);
        await replies(tester, backend, DecisionsPage.brief.id, at: now);
        now = DateTime(2026, 11, 6, 14, 5);
        await replies(tester, backend, DecisionsPage.brief.id, at: now);

        expect(backend.seens, [
          (chat: DecisionsPage.brief.id, shows: true),
          (chat: DecisionsPage.brief.id, shows: null),
          (chat: DecisionsPage.brief.id, shows: null),
        ]);
      });

      testWidgets(
        'when another window comes in front, and its turn ends with a reply at 14:01, '
        'then Brief has its dot on both devices.',
        (tester) async {
          final phone = await readBrief(tester);

          frame.focused.value = false;
          await deliver(tester);
          now = DateTime(2026, 11, 6, 14, 1);
          await replies(tester, backend, DecisionsPage.brief.id, at: now);

          expect(
            (
              here: avatarOf(tester, 'Brief · kestrel').mark,
              onThePhone: phone.read(chatNewsProvider(DecisionsPage.brief.id)),
            ),
            (here: AvatarMark.need, onThePhone: true),
          );
        },
      );

      testWidgets(
        'when you leave the PC for 5 minutes, and its turn ends with a reply at 14:06, '
        'then Brief has its dot on both devices.',
        (tester) async {
          final phone = await readBrief(tester);

          now = DateTime(2026, 11, 6, 14, 5);
          presence.idle = awayAfter;
          await readPresence(tester);
          now = DateTime(2026, 11, 6, 14, 6);
          await replies(tester, backend, DecisionsPage.brief.id, at: now);

          expect(
            (
              here: avatarOf(tester, 'Brief · kestrel').mark,
              onThePhone: phone.read(chatNewsProvider(DecisionsPage.brief.id)),
            ),
            (here: AvatarMark.need, onThePhone: true),
          );
        },
      );
    },
  );

  testWidgets(
    'Given Brief open at 14:00 on the phone, its agent at work, and the desktop at its list, '
    'when its turn ends with a reply at 14:01, '
    "then Brief has no dot in the desktop's list.",
    (tester) async {
      var now = DateTime(2026, 11, 6, 14);
      final backend = DecisionsPage.backend(
        decisions: const [],
        clock: Clock(() => now),
      );
      setPhoneDrawingSize(tester);
      await pumpApp(tester, backend: backend);
      await changeChat(
        tester,
        backend,
        DecisionsPage.brief.id,
        (chat) => chat.copyWith(machineAtWork: true),
      );
      await showChat(tester, DecisionsPage.brief.id);
      final desktop = otherDevice(backend, lists: DecisionsPage.brief.id);

      now = DateTime(2026, 11, 6, 14, 1);
      await replies(tester, backend, DecisionsPage.brief.id, at: now);

      expect(desktop.read(chatNewsProvider(DecisionsPage.brief.id)), isFalse);
    },
  );

  testWidgets(
    "Given Search open at 14:25 in the desktop window, its team's prototyper at work, and your phone at its list, "
    "when Search forwards you the prototyper's Allow? at 14:28, "
    "then Search has no dot in your phone's list.",
    (tester) async {
      var now = DateTime(2026, 11, 6, 14, 25);
      final backend = FakeBackend(
        chats: [
          TeamState.teamOf(ChatState.search, [
            TeamState.prototyper,
          ]).copyWith(machineAtWork: false),
          TeamState.prototyper.copyWith(
            state: AgentState.idle,
            machineAtWork: true,
          ),
        ],
        clock: Clock(() => now),
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.search.id);
      final phone = otherDevice(backend, lists: ChatState.search.id);

      now = DateTime(2026, 11, 6, 14, 28);
      await changeChat(
        tester,
        backend,
        TeamState.prototyper.id,
        (chat) => chat.copyWith(
          approvals: ForwardState.forwarded.approvals,
          machineAtWork: false,
          forYouAt: now,
        ),
      );

      expect(phone.read(chatNewsProvider(ChatState.search.id)), isFalse);
    },
  );

  testWidgets(
    "Given Design pages open at 15:20 in the desktop window, from a server that tells no news of its agent's machine, and your phone at its list, "
    'when its agent replies in A context with no window at 15:21, '
    "then Design pages has no dot in your phone's list.",
    (tester) async {
      var now = Threaded.at(15, 20);
      final backend = FakeBackend(
        chats: [Threaded.chat],
        clock: Clock(() => now),
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, Threaded.chat.id);
      final phone = otherDevice(backend, lists: Threaded.chat.id);

      now = Threaded.at(15, 21);
      await changeChat(
        tester,
        backend,
        Threaded.chat.id,
        (chat) => chat.copyWith(newsThread: Threaded.context),
      );

      expect(phone.read(chatNewsProvider(Threaded.chat.id)), isFalse);
    },
  );

  group('Given Retry fix open in the desktop window at 14:00,', () {
    late DateTime now;
    late FakeApi api;

    setUp(() {
      now = DateTime(2026, 11, 6, 14);
      api = FakeApi();
    });

    Future<void> readRetryFix(WidgetTester tester) async {
      setDesktopDrawingSize(tester);
      await openRetryFix(tester, api, clock: Clock(() => now));
    }

    testWidgets(
      "when its agent replies at 14:01 by the server's clock, a minute ahead of this PC's, and its row changes twice before the server's echo, "
      'then the server hears once that you saw it.',
      (tester) async {
        await readRetryFix(tester);

        for (final latest in ['Pushed.', 'Pushed to main.', 'Pushed, green.']) {
          api.send(
            wire.ChatListEvent(
              kind: wire.ChatListEventKind.changed,
              row: retryFixRow().copyWith(
                latestMessage: latest,
                forYouAt: DateTime(2026, 11, 6, 14, 1),
              ),
            ),
          );
          await deliver(tester);
        }

        expect(seensOf(api), [
          ['seenChat', retryFix.value, true],
          [
            'seenChat',
            retryFix.value,
            null,
            DateTime(2026, 11, 6, 14, 1).toUtc(),
          ],
        ]);
      },
    );

    testWidgets(
      'when the server goes out of reach, its agent replies at 14:01, and the server is back at 14:02, '
      'then the server hears once that you saw it.',
      (tester) async {
        await readRetryFix(tester);

        final back = api.listOpened;
        await api.lists.last.close();
        now = DateTime(2026, 11, 6, 14, 2);
        await tester.pump(const Duration(seconds: 4));
        await back;
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.snapshot,
            rows: [
              retryFixRow().copyWith(forYouAt: DateTime(2026, 11, 6, 14, 1)),
            ],
          ),
        );
        await deliver(tester);

        expect(seensOf(api), [
          ['seenChat', retryFix.value, true],
          [
            'seenChat',
            retryFix.value,
            null,
            DateTime(2026, 11, 6, 14, 1).toUtc(),
          ],
        ]);
      },
    );
  });

  group(
    'Given Retry fix open in the desktop window, seen up to its answer of 13:00, and the connection back after a drop, its agent having answered at 14:01,',
    () {
      final before = DateTime.utc(2026, 11, 6, 13);
      final since = DateTime.utc(2026, 11, 6, 14, 1);
      late FakeApi api;

      /// Its agent's answer of [at].
      wire.ChatItem answerOf(DateTime at) => wire.ChatItem(
        id: 'answer-${at.toIso8601String()}',
        kind: wire.ChatItemKind.assistantText,
        text: 'Pushed.',
        truncated: false,
        running: false,
        queued: false,
        at: at,
      );

      /// Its row, as its agent last answered at [at].
      wire.ChatListRow answered(DateTime at) =>
          retryFixRow().copyWith(forYouAt: at, line: answerOf(at));

      setUp(() {
        api = FakeApi()
          ..pages[(retryFix.value, null)] = wire.ChatPage(
            items: [answerOf(before)],
          );
      });

      /// Comes back to it, the row told and its messages still in line.
      Future<void> comesBack(WidgetTester tester) async {
        setDesktopDrawingSize(tester);
        await openRetryFix(tester, api, row: answered(before));
        api.modelsInLine.add(retryFix.value);
        final back = api.listOpened;
        await api.close();
        await tester.pump(const Duration(seconds: 4));
        await back;
        api.send(
          wire.ChatListEvent(
            kind: wire.ChatListEventKind.snapshot,
            rows: [
              answered(since),
              retryFixRow(name: 'Search').copyWith(chatId: 2, agentId: 't8'),
            ],
          ),
        );
        await deliver(tester);
      }

      testWidgets('when its row alone has come, '
          'then the server has heard of nothing you saw since 13:00.', (
        tester,
      ) async {
        await comesBack(tester);

        expect({for (final seen in seensOf(api)) seen.last}, {before});
      });

      testWidgets('when its messages come after its row, '
          'then the server hears that you saw it up to 14:01.', (tester) async {
        await comesBack(tester);

        api.pages[(retryFix.value, null)] = wire.ChatPage(
          items: [answerOf(before), answerOf(since)],
        );
        api.letModelCome(retryFix.value);
        await deliver(tester);

        expect(seensOf(api).last, ['seenChat', retryFix.value, null, since]);
      });

      testWidgets(
        'when its messages come after its row, as they stood before that answer, '
        'then the server has heard of nothing you saw since 13:00.',
        (tester) async {
          await comesBack(tester);

          api.letModelCome(retryFix.value);
          await deliver(tester);

          expect({for (final seen in seensOf(api)) seen.last}, {before});
        },
      );

      testWidgets(
        'when its messages come after its row, as they stood before that answer, a message of yours of 14:02 waiting under them, '
        'then the server has heard of nothing you saw since 13:00.',
        (tester) async {
          await comesBack(tester);

          api.pages[(retryFix.value, null)] = wire.ChatPage(
            items: [
              answerOf(before),
              wire.ChatItem(
                id: 'waits',
                kind: wire.ChatItemKind.userText,
                text: 'And the tests?',
                truncated: false,
                running: false,
                queued: true,
                at: DateTime.utc(2026, 11, 6, 14, 2),
              ),
            ],
          );
          api.letModelCome(retryFix.value);
          await deliver(tester);

          expect({for (final seen in seensOf(api)) seen.last}, {before});
        },
      );

      testWidgets(
        'when its messages come after its row, as they stood before that answer, and the answer comes next, '
        'then the server hears that you saw it up to 14:01.',
        (tester) async {
          await comesBack(tester);
          api.letModelCome(retryFix.value);
          await deliver(tester);

          api.chats[retryFix.value]!.last.add(
            wire.ChatEvent(
              kind: wire.ChatEventKind.items,
              items: [answerOf(since)],
            ),
          );
          await deliver(tester);

          expect(seensOf(api).last, ['seenChat', retryFix.value, null, since]);
        },
      );

      testWidgets('when Search is opened before its messages come, '
          'then the server hears that you left it as you saw it at 13:00.', (
        tester,
      ) async {
        await comesBack(tester);

        await showChat(tester, const ChatId(2));

        expect(
          seensOf(api),
          contains(orderedEquals(['seenChat', retryFix.value, false, before])),
        );
      });
    },
  );

  testWidgets(
    'Given Brief open at 14:00 in the desktop window, over a server that loses the next seen, and your phone at its list, '
    'when its agent replies at 14:01 and again at 14:05, '
    "then Brief has no dot in your phone's list.",
    (tester) async {
      var now = DateTime(2026, 11, 6, 14);
      final backend = LosesSeens(
        chats: [DecisionsPage.brief],
        clock: Clock(() => now),
      );
      setDesktopDrawingSize(tester);
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, DecisionsPage.brief.id);
      backend.losing = 1;
      final phone = otherDevice(backend, lists: DecisionsPage.brief.id);

      now = DateTime(2026, 11, 6, 14, 1);
      await replies(tester, backend, DecisionsPage.brief.id, at: now);
      now = DateTime(2026, 11, 6, 14, 5);
      await replies(tester, backend, DecisionsPage.brief.id, at: now);

      expect(phone.read(chatNewsProvider(DecisionsPage.brief.id)), isFalse);
    },
  );
}

/// A server that loses the next [losing] times you see a chat, as one out of
/// reach does.
class LosesSeens extends FakeBackend {
  LosesSeens({super.chats, super.clock});

  var losing = 0;

  @override
  Future<void> seeChat(ChatId id, {bool? shows, DateTime? upTo}) {
    if (losing == 0) return super.seeChat(id, shows: shows, upTo: upTo);
    losing--;
    return Future.error(StateError('out of reach'));
  }
}
