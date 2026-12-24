import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../support/app.dart';
import '../support/builds.dart';
import '../support/captures.dart' show setDesktopDrawingSize;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'kept_views_test.dart' show openFromHome;
import 'opens_from_memory_test.dart' show backHome, startOnHome;

// The phone back after a minute locked (A460; phone-open/p1): its stream of
// chats opens again, and the chat you read stands as it was, nothing of it
// drawn again, unless it changed meanwhile.

/// The agent's reply number [at] in Search, a minute after the one before.
AgentMessage numbered(int at) => AgentMessage(
  id: 'reply-$at',
  at: DateTime(2026, 11, 6, 13, at),
  text: 'Reply $at.',
);

/// Where Search's reply [at] stands.
Offset placeOf(WidgetTester tester, int at) =>
    tester.getTopLeft(find.text('Reply $at.', findRichText: true));

/// The connection drops and comes back, [written] in Search meanwhile.
Future<void> comesBackTo(
  WidgetTester tester,
  FakeBackend backend,
  List<ThreadItem> written,
) async {
  backend.modelsHeldBack.add(ChatState.search.id);
  await backend.dropModels();
  await deliver(tester);
  backend
    ..write(ChatState.search.id, written)
    ..tailFollows(ChatState.search.id);
  await settle(tester);
}

void main() {
  group('Given Search, forty replies in it,', () {
    late FakeBackend backend;

    setUp(
      () => backend = FakeBackend(
        chats: ChatState.atRest,
        threads: {
          ChatState.search.id: [for (var at = 1; at <= 40; at++) numbered(at)],
        },
      ),
    );

    /// Opens Search in the app, sized as it stands, and scrolls up to its
    /// reply 20.
    Future<void> upInSearch(WidgetTester tester) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await tester.dragUntilVisible(
        find.text('Reply 20.', findRichText: true),
        find.byType(ThreadView),
        const Offset(0, 80),
      );
      await settle(tester);
    }

    testWidgets(
      'when you scroll up to its reply 20 on the phone, whose connection drops and comes back, '
      'then no bubble is built again.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await upInSearch(tester);

        final built = await buildsOf<BubbleView>(() async {
          await backend.dropModels();
          await settle(tester);
        });

        expect(built, 0);
      },
    );

    testWidgets(
      'when you scroll up to its reply 20 in a desktop window, whose connection drops and comes back, '
      'then no bubble is built again.',
      (tester) async {
        setDesktopDrawingSize(tester);
        await upInSearch(tester);

        final built = await buildsOf<BubbleView>(() async {
          await backend.dropModels();
          await settle(tester);
        });

        expect(built, 0);
      },
    );

    testWidgets(
      'when you scroll up to its reply 20 on the phone, whose connection drops and comes back with reply 41 written meanwhile, '
      'then reply 20 stands where it stood.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await upInSearch(tester);
        final stood = placeOf(tester, 20);

        await comesBackTo(tester, backend, [numbered(41)]);

        expect(placeOf(tester, 20), stood);
      },
    );

    testWidgets(
      'when you scroll up to its reply 20 on the phone, whose connection drops and comes back with reply 41 written meanwhile, and down to its foot, '
      'then reply 41 shows there, once.',
      (tester) async {
        setPhoneDrawingSize(tester);
        await upInSearch(tester);

        await comesBackTo(tester, backend, [numbered(41)]);
        await tester.dragUntilVisible(
          find.text('Reply 41.', findRichText: true),
          find.byType(ThreadView),
          const Offset(0, -80),
        );
        await settle(tester);

        expect(find.text('Reply 41.', findRichText: true), findsOneWidget);
      },
    );

    testWidgets(
      'when you open it on the phone and leave it for Home, the connection drops and comes back, and you open it again, '
      'then it opens on the screen you left.',
      (tester) async {
        await startOnHome(tester, backend);
        await openFromHome(tester, ChatState.search.id);
        final left = tester.element(find.byType(ThreadView));

        await backHome(tester);
        await backend.dropModels();
        await settle(tester);
        await openFromHome(tester, ChatState.search.id);

        expect(tester.element(find.byType(ThreadView)), same(left));
      },
    );
  });
}
