import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../shell/kept_views_test.dart' show searchAfterFourCalls;
import '../shell/warm_chat_test.dart' show rowOf;
import '../support/fixtures.dart';
import '../support/long_turn.dart' show inThread;
import '../support/motion.dart';
import 'opens_from_memory_test.dart' show backHome, startOnHome;

// A131 on the phone, the coordinator's answer: the screens of the 3 chats
// left last stay in the stack, hidden where they stand, each coming back as
// it stood, and as its model stands, in its first frame.

/// Opens [chat] from its row on Home, and lets it slide in.
Future<void> openFromHome(WidgetTester tester, ChatId chat) async {
  await tester.tap(rowOf(chat));
  await settle(tester);
}

/// Opens Search from Home, and its run to all its lines, as a tap on its
/// last line does.
Future<void> openSearchRun(WidgetTester tester) async {
  await openFromHome(tester, ChatState.search.id);
  await tester.tap(inThread('call 4'));
  await settle(tester);
}

void main() {
  group(
    'Given Search idle after a run of four calls, which you opened to all its lines on the phone,',
    () {
      late FakeBackend backend;

      setUp(() => backend = searchAfterFourCalls());

      testWidgets(
        'when Back takes you Home, you open Retry fix and come back to Search, '
        'then its run rests on its last line again, folded as the chat opens (A396).',
        (tester) async {
          await startOnHome(tester, backend);
          await openSearchRun(tester);

          await backHome(tester);
          await openFromHome(tester, ChatState.retryFix.id);
          await backHome(tester);
          await openFromHome(tester, ChatState.search.id);

          expect(
            [inThread('call 1'), inThread('call 4')],
            [findsNothing, findsOneWidget],
          );
        },
      );

      testWidgets(
        'when you open Retry fix, Design pages, Observações and Contagens from Home in turn and come back to Search, '
        'then its run shows its last line alone, as a chat left four chats back opens drawn anew.',
        (tester) async {
          await startOnHome(tester, backend);
          await openSearchRun(tester);

          for (final chat in [
            ChatState.retryFix,
            ChatState.designPages,
            ChatState.observacoes,
            ChatState.contagens,
          ]) {
            await backHome(tester);
            await openFromHome(tester, chat.id);
          }
          await backHome(tester);
          await openFromHome(tester, ChatState.search.id);

          expect(
            [inThread('call 1'), inThread('call 4')],
            [findsNothing, findsOneWidget],
          );
        },
      );
    },
  );

  testWidgets('Given Search left for Home on the phone, '
      "when Search's agent replies meanwhile and Search opens again from its row, "
      'then its first frame draws the reply.', (tester) async {
    final backend = searchAfterFourCalls();
    await startOnHome(tester, backend);
    await openFromHome(tester, ChatState.search.id);
    await backHome(tester);

    backend.write(ChatState.search.id, [
      AgentMessage(
        id: 'reply',
        at: DateTime(2026, 11, 6, 14, 13),
        text: 'The four calls passed.',
      ),
    ]);
    await tester.pump();
    await tester.pump();
    await tester.tap(rowOf(ChatState.search.id));
    await tester.pump();

    expect(inThread('The four calls passed.'), findsOneWidget);
  });

  testWidgets(
    'Given Search and Retry fix left for Home on the phone, their screens kept, '
    'when Back is pressed on Home, '
    'then the app leaves, as Android does.',
    (tester) async {
      final backend = searchAfterFourCalls();
      final left = <String>[];
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        SystemChannels.platform,
        (call) async {
          left.add(call.method);
          return null;
        },
      );
      addTearDown(
        () => tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
          SystemChannels.platform,
          null,
        ),
      );
      await startOnHome(tester, backend);
      await openFromHome(tester, ChatState.search.id);
      await backHome(tester);
      await openFromHome(tester, ChatState.retryFix.id);
      await backHome(tester);
      left.clear();

      await backHome(tester);

      expect(left, contains('SystemNavigator.pop'));
    },
  );
}
