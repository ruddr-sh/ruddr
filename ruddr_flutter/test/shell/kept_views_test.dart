import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/long_turn.dart' show inThread;
import 'thread_view_test.dart' show bash;

// A131, the coordinator's answer: the window keeps the views of the chats
// left last built out of sight, six on the desktop (A811), each coming back as it
// stood, and as its model stands, in its first frame.

/// Search idle after a run of four calls.
FakeBackend searchAfterFourCalls() => FakeBackend(
  chats: ChatState.chats,
  threads: {
    ChatState.search.id: [
      bash('call-1', 'call 1'),
      bash('call-2', 'call 2'),
      bash('call-3', 'call 3'),
      bash('call-4', 'call 4'),
    ],
  },
);

/// Opens Search, and its run to all its lines, as a click on its last line
/// does.
Future<void> openSearchRun(WidgetTester tester) async {
  await showChat(tester, ChatState.search.id);
  await tester.tap(inThread('call 4'));
  await settle(tester);
}

void main() {
  group(
    'Given Search idle after a run of four calls, which you opened to all its lines,',
    () {
      late FakeBackend backend;

      setUp(() => backend = searchAfterFourCalls());

      testWidgets(
        'when you open Retry fix and come back to Search, '
        'then its run rests on its last line again, folded as the chat opens (A396).',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await openSearchRun(tester);

          await showChat(tester, ChatState.retryFix.id);
          await showChat(tester, ChatState.search.id);

          expect(
            [inThread('call 1'), inThread('call 4')],
            [findsNothing, findsOneWidget],
          );
        },
      );

      testWidgets(
        'when you open Retry fix, Design pages, Observações, Contagens, Triage, Cadernos and Home in turn and come back to Search, '
        'then its run shows its last line alone, as a chat left seven chats back opens drawn anew.',
        (tester) async {
          await pumpApp(tester, backend: backend);
          await openSearchRun(tester);

          await showChat(tester, ChatState.retryFix.id);
          await showChat(tester, ChatState.designPages.id);
          await showChat(tester, ChatState.observacoes.id);
          await showChat(tester, ChatState.contagens.id);
          await showChat(tester, ChatState.triage.id);
          await showChat(tester, ChatState.cadernos.id);
          await showChat(tester, ChatState.home.id);
          await showChat(tester, ChatState.search.id);

          expect(
            [inThread('call 1'), inThread('call 4')],
            [findsNothing, findsOneWidget],
          );
        },
      );
    },
  );

  testWidgets('Given Search left for Retry fix, '
      "when Search's agent replies meanwhile and Search opens again, "
      'then its first frame draws the reply.', (tester) async {
    final backend = searchAfterFourCalls();
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await showChat(tester, ChatState.retryFix.id);

    backend.write(ChatState.search.id, [
      AgentMessage(
        id: 'reply',
        at: DateTime(2026, 11, 6, 14, 13),
        text: 'The four calls passed.',
      ),
    ]);
    await deliver(tester);
    openChat(tester, ChatState.search.id);
    await tester.pump();

    expect(inThread('The four calls passed.'), findsOneWidget);
  });
}
