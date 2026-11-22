import 'dart:async';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/warm_chat_test.dart' show rowOf;
import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/kept_chats.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// L194, A131 on the phone: every chat opens at once, as its model stands,
// with nothing read for it.

/// Starts the phone on Home, and lets every chat's model come, as slow as
/// [backend] is.
Future<void> startOnHome(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(tester, backend: backend);
  await tester.pump(const Duration(seconds: 10));
  await settle(tester);
}

/// Holds the server's next read of [chat]'s thread until the test ends.
void holdNextRead(FakeBackend backend, ChatId chat) {
  final held = Completer<void>();
  addTearDown(held.complete);
  backend.threadReadsWait[chat] = held.future;
}

/// Back to Home, and lets it settle.
Future<void> backHome(WidgetTester tester) async {
  await tester.binding.handlePopRoute();
  await settle(tester);
}

/// Taps each of [chats] open from Home in turn, and back, and gives back,
/// for each frame of the second and a half after each tap, what [read]
/// reads of the chat tapped.
Future<List<T>> switchThrough<T>(
  WidgetTester tester,
  List<ChatId> chats,
  T Function(ChatId chat) read,
) async {
  final seen = <T>[];
  for (final chat in chats) {
    await tester.tap(rowOf(chat));
    await tester.pump();
    seen
      ..add(read(chat))
      ..addAll(
        await eachFrame(
          tester,
          const Duration(milliseconds: 1500),
          () => read(chat),
        ),
      );
    await backHome(tester);
  }
  return seen;
}

/// Ten switches, Marketing every other one.
final tenSwitches = [
  marketing.id,
  payments.id,
  marketing.id,
  ChatState.search.id,
  marketing.id,
  payments.id,
  marketing.id,
  ChatState.search.id,
  marketing.id,
  payments.id,
];

void main() {
  group(
    'Given Marketing at work on "$nowTheClip" on the phone, in chat 29\'s shape: its newest page of $keptPageSize items, mostly calls, '
    'saying nothing of where its turn began, two pages and a half back at "$launchPost", '
    'and the phone started on Home,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SlowPages(
          chats: [ChatState.search, marketing],
          threads: {marketing.id: marketingThread()},
        ),
      );

      testWidgets(
        'when it is tapped while the server takes its time with its thread, '
        'then its reply "$postDrawn" and your "$nowTheClip" show in the first frame.',
        (tester) async {
          await startOnHome(tester, backend);
          holdNextRead(backend, marketing.id);

          await tester.tap(rowOf(marketing.id));
          await tester.pump();

          expect(
            (
              drawn: inKeptThread(marketing.id, postDrawn).evaluate().length,
              clip: inKeptThread(marketing.id, nowTheClip).evaluate().length,
            ),
            (drawn: 1, clip: 1),
          );
        },
      );

      testWidgets(
        'when it is opened, left for Home, its agent replies "The clip is cut." while it\'s away, '
        'and it is tapped while the server takes its time with its thread, '
        'then "The clip is cut." shows in the first frame.',
        (tester) async {
          await startOnHome(tester, backend);
          await tester.tap(rowOf(marketing.id));
          await settle(tester);
          await backHome(tester);
          backend.write(marketing.id, [
            AgentMessage(
              id: 'mk-cut',
              at: ChatState.drawnAt,
              text: 'The clip is cut.',
            ),
          ]);
          await deliver(tester);
          holdNextRead(backend, marketing.id);

          await tester.tap(rowOf(marketing.id));
          await tester.pump();

          expect(
            inKeptThread(marketing.id, 'The clip is cut.'),
            findsOneWidget,
          );
        },
      );
    },
  );

  group(
    'Given Marketing in chat 29\'s shape, Payments and Search on the phone, each with its turns, a server that takes a second over each page, '
    "and the phone started on Home, every chat's model in,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = SlowPages(
          chats: [ChatState.search, marketing, payments],
          threads: {
            marketing.id: marketingThread(),
            payments.id: keptTurnsOf('Payments', 30),
            ChatState.search.id: keptTurnsOf('Search', 8),
          },
          delay: const Duration(seconds: 1),
        ),
      );

      testWidgets(
        'when you open them from Home ten times, going back each time, '
        "then no frame shows the line where a chat's history will stand.",
        (tester) async {
          await startOnHome(tester, backend);

          final lines = await switchThrough(
            tester,
            tenSwitches,
            (_) => historyLineShows(),
          );

          expect(lines, everyElement(isFalse));
        },
      );

      testWidgets(
        'when you open them from Home ten times, going back each time, '
        'then every frame draws the text of the chat tapped.',
        (tester) async {
          await startOnHome(tester, backend);

          final drawn = await switchThrough(
            tester,
            tenSwitches,
            threadDrawsText,
          );

          expect(drawn, everyElement(isTrue));
        },
      );

      testWidgets(
        'when you open them from Home ten times, going back each time, '
        'then the server is asked for none of their pages, history or models.',
        (tester) async {
          await startOnHome(tester, backend);

          await switchThrough(tester, tenSwitches, (_) => null);

          expect(
            [backend.pagesAsked, backend.historyRead, backend.modelsRead],
            [isEmpty, isEmpty, isEmpty],
          );
        },
      );
    },
  );
}
