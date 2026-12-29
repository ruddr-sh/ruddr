import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/phone/push.dart';
import 'package:ruddr_flutter/src/phone/threads_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart';
import 'package:ruddr_flutter/src/shell/open_chat.dart';
import 'package:ruddr_flutter/src/shell/system_notifications.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show threadsTime;
import '../support/way_back.dart';

// The tap on a call of an answer in a side thread (S834): its chat, with
// that thread open, on the phone and on a desktop.

/// The answer in Pause beside the name, a side thread of Design pages, as
/// its call names it.
final answer = Call(
  id: 51,
  item: CallItem(
    CallType.finished,
    Threaded.chat.id,
    thread: Threaded.pause.id,
  ),
  at: threadsTime,
  showAs: CallShow.notification,
  chatName: Threaded.chat.name,
  avatarSeed: 'design',
  title: 'Beside the name, then.',
);

/// The chat that's open, and the thread its panel has open.
({ChatId? chat, ChatThreadId? thread}) opened(WidgetTester tester) {
  final container = containerOf(tester);
  return (
    chat: container.read(openChatIdProvider),
    thread: switch (container.read(sidePanelProvider).threadShows) {
      ThreadFocus(:final thread) => thread,
      _ => null,
    },
  );
}

void main() {
  readsSemantics();

  group('Given the phone app on Home,', () {
    late FakePush push;

    Future<void> startPhone(WidgetTester tester) async {
      push = FakePush();
      setPhoneDrawingSize(tester);
      await pumpApp(
        tester,
        backend: Threaded.backend(),
        clock: drawingClock(threadsTime),
        overrides: [pushProvider.overrideWithValue(push)],
      );
      await readDecisions(tester);
    }

    testWidgets(
      "when you tap the notification of an answer in Design pages' side thread, "
      'then that thread shows, open.',
      (tester) async {
        await startPhone(tester);

        push.tap(pushedAs(answer.id, answer.item));
        await letPageSettle(tester);

        expect(
          (opened(tester), find.byType(ThreadsScreen).evaluate().length),
          ((chat: Threaded.chat.id, thread: Threaded.pause.id), 1),
        );
      },
    );

    testWidgets('when you tap it, and go back to the end, '
        'then you go through Design pages to Home.', (tester) async {
      await startPhone(tester);
      push.tap(pushedAs(answer.id, answer.item));
      await letPageSettle(tester);

      final back = await backToHome(tester);

      expect(back.sublist(back.length - 2), ['Design pages', 'Home']);
    });
  });

  testWidgets(
    "Given Windows' notification of an answer in Design pages' side thread, Ruddr behind, "
    'when you open it, '
    'then Design pages shows with that thread open beside it.',
    (tester) async {
      final backend = Threaded.backend();
      final notifications = FakeNotifications();
      await pumpApp(
        tester,
        backend: backend,
        frame: FakeFrame(focused: false),
        clock: drawingClock(threadsTime),
        overrides: [
          systemNotificationsProvider.overrideWithValue(notifications),
        ],
      );
      await readDecisions(tester);
      await deliverCall(tester, backend, answer);

      notifications.open(answer);
      await letPageSettle(tester);

      expect(opened(tester), (
        chat: Threaded.chat.id,
        thread: Threaded.pause.id,
      ));
    },
  );
}
