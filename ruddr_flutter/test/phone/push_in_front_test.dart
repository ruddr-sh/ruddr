import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/call.dart';

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart' show moveAppTo;
import 'calls_push_test.dart' show startWithPush;

// A call its push brings with Ruddr before you (S834): its toast, once,
// where its line to the PC never told it, as a phone's in a tunnel. Google
// is a stand-in.

/// The toasts that show.
int toasts() => onToast(find.text('Open')).evaluate().length;

/// Brings the phone [call]'s push, and lets what it shows come in.
Future<void> bring(WidgetTester tester, FakePush push, Call call) async {
  push.bring(call);
  await deliver(tester);
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    "Given the phone app in front on Home, its line to the PC gone as Retry fix's Allow? called, "
    'when its push comes, '
    'then its toast shows, and the server hears that it did.',
    (tester) async {
      final backend = callsBackend();
      final push = FakePush();
      await startWithPush(tester, backend, push);

      await bring(tester, push, CallsPage.retryPush);

      expect(toasts(), 1);
      expect(backend.places.last.shown, [CallsPage.retryPush.id]);
    },
  );

  testWidgets(
    "Given Observações's check in the phone's toast, called on its line to the PC, its time then up, "
    'when its push comes too, '
    'then no toast shows again.',
    (tester) async {
      final backend = callsBackend();
      final push = FakePush();
      await startWithPush(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(motionLimit);

      await bring(tester, push, CallsPage.screenCheck);

      expect(toasts(), 0);
    },
  );

  testWidgets(
    "Given Observações's check in the phone's toast by its push, its time then up, "
    'when its call comes on the line to the PC too, '
    'then no toast shows again.',
    (tester) async {
      final backend = callsBackend();
      final push = FakePush();
      await startWithPush(tester, backend, push);
      await bring(tester, push, CallsPage.screenCheck);
      await tester.pump(const Duration(seconds: 30));
      await tester.pump(motionLimit);

      await deliverCall(tester, backend, CallsPage.screenCheck);
      await tester.pump(motionLimit);

      expect(toasts(), 0);
    },
  );

  testWidgets("Given the phone app in front on Search's chat, "
      "when Search's own decision's push comes, "
      'then no toast shows, and the server hears you have it before you.', (
    tester,
  ) async {
    final backend = callsBackend();
    final push = FakePush();
    await startWithPush(tester, backend, push);
    await showChat(tester, ChatState.search.id);

    await bring(tester, push, CallsPage.searchDecision);

    expect(toasts(), 0);
    expect(backend.places.last.shown, [CallsPage.searchDecision.id]);
  });

  testWidgets("Given the phone app under the phone's own shade, "
      "when Search's decision's push comes, "
      'then its notification is posted, and no toast shows.', (tester) async {
    final push = FakePush();
    await startWithPush(tester, callsBackend(), push);
    await moveAppTo(tester, AppLifecycleState.inactive);

    await bring(tester, push, CallsPage.searchDecision);

    expect(
      [for (final (:item, words: _) in push.posted) item.call],
      [CallsPage.searchDecision.id],
    );
    expect(toasts(), 0);
  });

  testWidgets(
    "Given Observações's check shown in the phone's toast, and the phone's own shade then over Ruddr, "
    'when its push comes, late, '
    'then no notification is posted: you had it.',
    (tester) async {
      final backend = callsBackend();
      final push = FakePush();
      await startWithPush(tester, backend, push);
      await deliverCall(tester, backend, CallsPage.screenCheck);
      final shown = toasts();
      await moveAppTo(tester, AppLifecycleState.inactive);

      await bring(tester, push, CallsPage.screenCheck);

      expect((shown, push.posted.length), (1, 0));
    },
  );

  testWidgets(
    "Given Retry fix's Allow? answered on the PC, its gone heard on the phone, and the phone's own shade then over Ruddr, "
    'when its push comes, late, '
    'then no notification is posted: it waits no longer.',
    (tester) async {
      final push = FakePush();
      await startWithPush(tester, callsBackend(), push);
      push.tellGone(pushedAs(CallsPage.retryPush.id, CallsPage.retryPush.item));
      await deliver(tester);
      await moveAppTo(tester, AppLifecycleState.inactive);

      await bring(tester, push, CallsPage.retryPush);

      expect(push.posted, isEmpty);
    },
  );

  testWidgets("Given Retry fix's Allow? in the phone's toast, "
      'when FCM tells it stopped waiting on you, '
      'then the toast goes.', (tester) async {
    final push = FakePush();
    await startWithPush(tester, callsBackend(), push);
    await bring(tester, push, CallsPage.retryPush);

    push.tellGone(pushedAs(CallsPage.retryPush.id, CallsPage.retryPush.item));
    await deliver(tester);
    await tester.pump(motionLimit);

    expect(toasts(), 0);
  });

  testWidgets(
    "Given the phone app in front, told that Retry fix's Allow? stopped waiting on you, "
    'when the push of it, held on its way, comes after, '
    'then no toast shows.',
    (tester) async {
      final push = FakePush();
      await startWithPush(tester, callsBackend(), push);
      push.tellGone(pushedAs(CallsPage.retryPush.id, CallsPage.retryPush.item));
      await deliver(tester);

      await bring(tester, push, CallsPage.retryPush);

      expect(toasts(), 0);
    },
  );

  testWidgets(
    "Given the phone app in front on Home, whose foot says your PC's disk is full, "
    "when the push of the disk's call comes, "
    'then no toast shows.',
    (tester) async {
      final push = FakePush();
      await startWithPush(tester, callsBackend(), push);

      await bring(
        tester,
        push,
        Call(
          id: -3,
          item: const CallItem(CallType.disk, null),
          at: CallsPage.at,
          avatarSeed: 'disk',
          title: 'Your agents stop where they are.',
        ),
      );

      expect(toasts(), 0);
    },
  );
}
