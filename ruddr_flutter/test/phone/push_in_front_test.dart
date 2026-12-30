import 'dart:async';

import 'package:flutter/widgets.dart' show AppLifecycleState;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/call.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show ChatId;
import 'package:ruddr_flutter/src/shell/calls.dart' show threadWithin;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show PanelKind, sidePanelProvider;

import '../support/app.dart';
import '../support/calls.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/page_fixtures.dart';
import '../support/pages.dart' show goThrough, letPageSettle;
import '../support/system.dart' show moveAppTo;
import '../support/thread_fixtures.dart';
import '../support/threads.dart' show startThreadedPhone;
import 'back_from_notification_test.dart' show startPhone;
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

/// Search's turn, which finished.
final searchFinished = Call(
  id: 48,
  item: CallItem(CallType.finished, ChatState.search.id),
  at: CallsPage.at,
  showAs: CallShow.toast,
  chatName: ChatState.search.name,
  avatarSeed: ChatState.search.seed!,
  project: ChatState.search.project,
  title: ChatState.search.latest,
);

/// Drops the phone's line to its PC, [backend], which tells nothing of [chat] as
/// it's back: neither with its other chats nor as the phone asks for it alone.
Future<void> dropOn(
  WidgetTester tester,
  FakeBackend backend,
  ChatId chat,
) async {
  backend
    ..modelsHeldBack.add(chat)
    ..modelReadsWait[chat] = Completer<void>().future;
  await backend.dropModels();
  await deliver(tester);
}

/// Starts the phone on [push] on Search's chat, whose line to its PC,
/// [backend], then drops, and tells nothing of Search as it's back.
Future<void> dropOnSearch(
  WidgetTester tester,
  FakeBackend backend,
  FakePush push,
) async {
  await startWithPush(tester, backend, push);
  await showChat(tester, ChatState.search.id);
  await dropOn(tester, backend, ChatState.search.id);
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

  group("Given the phone app in front on Search's chat, its line to the PC dropped, "
      'and nothing of Search told since it came back,', () {
    late FakeBackend backend;
    late FakePush push;

    setUp(() {
      backend = callsBackend();
      push = FakePush();
    });

    testWidgets(
      "when its finished turn's push comes, then its messages, "
      'then no toast shows, and the server hears you have it before you (A674).',
      (tester) async {
        await dropOnSearch(tester, backend, push);

        await bring(tester, push, searchFinished);
        final before = backend.places.last.shown.join(',');
        backend.tailFollows(ChatState.search.id);
        await deliver(tester);
        await tester.pump(motionLimit);

        expect(
          (
            toasts: toasts(),
            before: before,
            shown: backend.places.last.shown.join(','),
          ),
          (toasts: 0, before: '', shown: '${searchFinished.id}'),
        );
      },
    );

    testWidgets("when its finished turn's push comes, and no message does, "
        'then its toast shows (A674).', (tester) async {
      await dropOnSearch(tester, backend, push);

      await bring(tester, push, searchFinished);
      await tester.pump(threadWithin);
      await tester.pump(motionLimit);

      expect(toasts(), 1);
    });

    testWidgets(
      "when its finished turn's push comes, and the phone's shade comes over Ruddr before its messages, "
      'then its notification is posted (A674).',
      (tester) async {
        await dropOnSearch(tester, backend, push);
        addTearDown(() => moveAppTo(tester, AppLifecycleState.resumed));

        await bring(tester, push, searchFinished);
        await moveAppTo(tester, AppLifecycleState.inactive);
        await deliver(tester);

        expect(
          [for (final (:item, words: _) in push.posted) item.call],
          [searchFinished.id],
        );
      },
    );
  });

  group("Given the phone app in front on Design pages' chat,", () {
    /// Its turn, which finished.
    final finished = Call(
      id: 49,
      item: CallItem(CallType.finished, PagesPage.chat.id),
      at: CallsPage.at,
      showAs: CallShow.toast,
      chatName: PagesPage.chat.name,
      avatarSeed: 'design',
      title: 'The page is up.',
    );
    late FakeBackend backend;

    setUp(() => backend = PagesPage.backend());

    /// Opens its page over the chat, which covers its thread.
    Future<void> opensItsPage(WidgetTester tester) async {
      containerOf(
        tester,
      ).read(sidePanelProvider.notifier).openPage(PagesPage.id);
      await letPageSettle(tester);
    }

    testWidgets(
      "when its line drops, its finished turn's push comes ahead of its messages, and you open its page, "
      'then its toast shows over the page (A674).',
      (tester) async {
        final push = await startPhone(tester, backend);
        await showChat(tester, PagesPage.chat.id);
        await dropOn(tester, backend, PagesPage.chat.id);
        await bring(tester, push, finished);
        final before = toasts();

        await opensItsPage(tester);

        expect((before: before, now: toasts()), (before: 0, now: 1));
      },
    );

    testWidgets(
      "when you open its page, and its finished turn's push comes, its thread as the server has it, "
      'then its toast shows over the page (A674).',
      (tester) async {
        final push = await startPhone(tester, backend);
        await showChat(tester, PagesPage.chat.id);
        await opensItsPage(tester);

        await bring(tester, push, finished);

        expect(toasts(), 1);
      },
    );
  });

  testWidgets("Given the phone app in front on Design pages' chat, "
      'when you open its Threads, and the turn in its conversation finishes, '
      'then its toast shows over them (A674).', (tester) async {
    final backend = Threaded.backend();
    await startThreadedPhone(tester, backend);
    await goThrough(tester, PanelKind.threads);

    await deliverCall(
      tester,
      backend,
      Call(
        id: 52,
        item: CallItem(CallType.finished, Threaded.chat.id),
        at: CallsPage.at,
        showAs: CallShow.toast,
        chatName: Threaded.chat.name,
        avatarSeed: 'design',
        title: 'The page is up.',
      ),
    );

    expect(toasts(), 1);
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
