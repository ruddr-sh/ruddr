import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';

/// Your message [text] to Design pages' agent, waiting in its queue, or, if
/// [held], kept by the server until an agent is up.
YourMessage yours(String id, String text, {bool held = false}) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 30),
  text: text,
  queued: true,
  held: held,
);

/// The chats with Design pages' agent at work and pausing.
final pausing = [
  for (final chat in ChatState.chats)
    chat.id == ChatState.designPages.id ? chat.copyWith(pausing: true) : chat,
];

void main() {
  group('Given Design pages open while its agent works,', () {
    late FakeBackend backend;

    setUp(() => backend = FakeBackend(chats: ChatState.chats));

    testWidgets('when you write a message and press Ctrl+Enter, '
        'then it goes to the agent and its stop key stays unpressed.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await writeInComposer(tester, 'And the same in dark theme.');
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.sent, [
        (ChatState.designPages.id, 'And the same in dark theme.'),
      ]);
      expect(backend.interrupted, isEmpty);
    });

    testWidgets(
      'when a message of yours is queued and you press Ctrl+Enter with nothing written, '
      'then its stop key is pressed.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [
          yours('q', 'And the same in dark theme.'),
        ]);
        await deliver(tester);
        await tester.showKeyboard(composerField);
        await ctrlEnter(tester);
        await tester.pump();

        expect(backend.interrupted, [ChatState.designPages.id]);
      },
    );

    testWidgets(
      'when you press Ctrl+Enter with nothing written and nothing queued, '
      'then its stop key stays unpressed.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        await tester.showKeyboard(composerField);
        await ctrlEnter(tester);
        await tester.pump();

        expect(backend.interrupted, isEmpty);
      },
    );

    testWidgets(
      'when the server keeps a message of yours and you press Ctrl+Enter with nothing written, '
      'then its stop key stays unpressed.',
      (tester) async {
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.designPages.id);

        backend.write(ChatState.designPages.id, [
          yours('held', 'And the same in dark theme.', held: true),
        ]);
        await deliver(tester);
        await tester.showKeyboard(composerField);
        await ctrlEnter(tester);
        await tester.pump();

        expect(backend.interrupted, isEmpty);
      },
    );

    testWidgets('when a message of yours is queued, '
        'then its line names Ctrl+Enter after Interrupt and send.', (
      tester,
    ) async {
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        yours('q', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.pump(motionLimit);

      expect(
        find.ancestor(
          of: find.text('Interrupt and send'),
          matching: find.textContaining('(Ctrl+Enter)'),
        ),
        findsOneWidget,
      );
    });
  });

  testWidgets('Given Design pages open while its agent works and pauses, '
      'when a message of yours is queued and you press Ctrl+Enter with nothing written, '
      'then its stop key stays unpressed.', (tester) async {
    final backend = FakeBackend(chats: pausing);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.write(ChatState.designPages.id, [
      yours('q', 'And the same in dark theme.'),
    ]);
    await deliver(tester);
    await tester.showKeyboard(composerField);
    await ctrlEnter(tester);
    await tester.pump();

    expect(backend.interrupted, isEmpty);
  });

  testWidgets(
    'Given Design pages open while it pauses, its turn open as its machine tells it, at rest though, and hc reporting it idle before its transcript ends that turn, '
    'when a message of yours is queued and you press Ctrl+Enter with nothing written, '
    'then its stop key stays unpressed (S379).',
    (tester) async {
      final backend = FakeBackend(
        chats: [
          for (final chat in pausing)
            chat.id == ChatState.designPages.id
                ? chat.copyWith(
                    state: AgentState.idle,
                    machineAtWork: false,
                    machineTurnOpen: true,
                  )
                : chat,
        ],
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      backend.write(ChatState.designPages.id, [
        yours('q', 'And the same in dark theme.'),
      ]);
      await deliver(tester);
      await tester.showKeyboard(composerField);
      await ctrlEnter(tester);
      await tester.pump();

      expect(backend.interrupted, isEmpty);
    },
  );

  testWidgets('Given Design pages open on the phone while its agent works, '
      'when a message of yours is queued, '
      'then its line shows Interrupt and send without naming Ctrl+Enter.', (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    final backend = FakeBackend(chats: ChatState.chats);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.write(ChatState.designPages.id, [
      yours('q', 'And the same in dark theme.'),
    ]);
    await deliver(tester);
    await tester.pump(motionLimit);

    expect(find.text('Interrupt and send'), findsOneWidget);
    expect(find.textContaining('(Ctrl+Enter)'), findsNothing);
  });
}
