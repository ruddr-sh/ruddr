import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart' show ChatThreadId;
import 'package:ruddr_flutter/src/model/thread.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import 'composer_test.dart' show written;
import 'queue_test.dart' show asked, inThread, shownOf;

/// Your message [text], waiting in its agent's queue since 14:30.
YourMessage waiting(String id, String text) => YourMessage(
  id: id,
  at: DateTime(2026, 11, 6, 14, 30),
  text: text,
  queued: true,
);

/// Presses Up in the open chat's composer, and lets what the press brings
/// reach the window.
Future<void> pressUp(WidgetTester tester) async {
  await tester.showKeyboard(composerField);
  await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
  await deliver(tester);
}

/// Where the caret stands in the open chat's composer.
TextSelection caretOf(WidgetTester tester) =>
    tester.widget<EditableText>(composerField).controller.selection;

/// A backend whose pulls find nothing, as when the agent takes what you
/// queued as the pull goes.
class EmptyPulls extends FakeBackend {
  EmptyPulls({super.chats, super.threads});

  @override
  Future<List<PulledMessage>> pullQueueOf(
    ChatId chat, {
    ChatThreadId? thread,
  }) async {
    pulledFrom.add(chat);
    return const [];
  }
}

/// A backend that fails to pull, as a server that is down does.
class FailingPulls extends FakeBackend {
  FailingPulls({super.chats, super.threads});

  @override
  Future<List<PulledMessage>> pullQueueOf(
    ChatId chat, {
    ChatThreadId? thread,
  }) async => throw StateError('The server is down.');
}

void main() {
  group(
    "Given Design pages open in a desktop's window, with your message queued while its agent works,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              waiting('live:q:1', 'And the same in dark theme.'),
            ],
          },
        ),
      );

      testWidgets('when you press Up in the empty composer, '
          'then the composer holds your message, the caret at its end.', (
        tester,
      ) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);

        expect(
          tester.widget<EditableText>(composerField).controller.value,
          const TextEditingValue(
            text: 'And the same in dark theme.',
            selection: TextSelection.collapsed(
              offset: 'And the same in dark theme.'.length,
            ),
          ),
        );
      });

      testWidgets('when you press Up in the empty composer, '
          'then your message starts folding away at once.', (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);
        final full = shownOf(tester, 'And the same in dark theme.');

        await pressUp(tester);
        await tester.pump(midMotion);

        expect(
          shownOf(tester, 'And the same in dark theme.'),
          inExclusiveRange(0, full),
        );
      });

      testWidgets(
        'when you press Up in the empty composer, '
        "then within motion.md's limit your message and its Queued line are gone.",
        (tester) async {
          await pumpApp(tester, backend: backend, frame: FakeFrame());
          await showChat(tester, ChatState.designPages.id);

          await pressUp(tester);
          await tester.pump(motionLimit);
          await tester.pump();

          expect(inThread('And the same in dark theme.'), findsNothing);
          expect(find.textContaining('Queued'), findsNothing);
        },
      );

      testWidgets('when you press Up in the empty composer and then Enter, '
          'then your message goes to the agent again.', (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);

        await pressUp(tester);
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
        await tester.pump();

        expect(backend.sent, [
          (ChatState.designPages.id, 'And the same in dark theme.'),
        ]);
      });
    },
  );

  group(
    "Given Design pages open in a desktop's window, with your message queued while its agent works and two lines written in the composer,",
    () {
      late FakeBackend backend;

      setUp(
        () => backend = FakeBackend(
          chats: ChatState.chats,
          threads: {
            ChatState.designPages.id: [
              asked('Draw the Projects view.'),
              waiting('live:q:1', 'And the same in dark theme.'),
            ],
          },
        ),
      );

      testWidgets('when you press Up, '
          'then nothing is pulled back.', (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);
        await writeInComposer(tester, 'Then the phone width.\nAnd the tablet.');

        await pressUp(tester);

        expect(backend.pulledFrom, isEmpty);
      });

      testWidgets('when you press Up, '
          'then the caret moves up to the first line.', (tester) async {
        await pumpApp(tester, backend: backend, frame: FakeFrame());
        await showChat(tester, ChatState.designPages.id);
        await writeInComposer(tester, 'Then the phone width.\nAnd the tablet.');

        await pressUp(tester);

        expect(
          caretOf(tester).baseOffset,
          lessThanOrEqualTo('Then the phone width.'.length),
        );
      });
    },
  );

  testWidgets(
    "Given Design pages open in a desktop's window while its agent works, with nothing queued, "
    'when you press Up in the empty composer, '
    'then nothing is pulled back.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [asked('Draw the Projects view.')],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.designPages.id);

      await pressUp(tester);

      expect(backend.pulledFrom, isEmpty);
    },
  );

  testWidgets(
    "Given Design pages open in a desktop's window, with a message of yours the server keeps until its agent is up, "
    'when you press Up in the empty composer, '
    'then nothing is pulled back.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            YourMessage(
              id: 'held',
              at: DateTime(2026, 11, 6, 14, 30),
              text: 'And the same in dark theme.',
              queued: true,
              held: true,
            ),
          ],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.designPages.id);

      await pressUp(tester);

      expect(backend.pulledFrom, isEmpty);
    },
  );

  testWidgets(
    "Given the tester's chat open in a desktop's window, its Codex agent at work, with your message queued, "
    'when you press Up in the empty composer, '
    'then the composer stays empty.',
    (tester) async {
      final backend = FakeBackend(
        chats: TeamState.chats,
        threads: {
          TeamState.tester.id: [
            waiting('live:q:1', 'And the integration tests on the phone.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, TeamState.tester.id);

      await pressUp(tester);

      expect(written(tester), '');
    },
  );

  testWidgets(
    "Given Design pages open in a desktop's window, with your message queued, and a server whose pull finds nothing, "
    'when you press Up in the empty composer, '
    'then the composer stays empty.',
    (tester) async {
      final backend = EmptyPulls(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            waiting('live:q:1', 'And the same in dark theme.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.designPages.id);

      await pressUp(tester);

      expect(written(tester), '');
    },
  );

  testWidgets(
    "Given Design pages open in a desktop's window, with your message queued, and a server that fails to pull, "
    'when you press Up in the empty composer, '
    'then the failure is reported.',
    (tester) async {
      final backend = FailingPulls(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            waiting('live:q:1', 'And the same in dark theme.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend, frame: FakeFrame());
      await showChat(tester, ChatState.designPages.id);

      await pressUp(tester);

      expect(tester.takeException(), isA<StateError>());
    },
  );

  testWidgets(
    'Given Design pages open on the phone, with your message queued while its agent works, '
    'when you press Up in the empty composer, '
    'then nothing is pulled back.',
    (tester) async {
      setPhoneDrawingSize(tester);
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            waiting('live:q:1', 'And the same in dark theme.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);

      await pressUp(tester);

      expect(backend.pulledFrom, isEmpty);
    },
  );

  testWidgets(
    'Given your message queued in Design pages while its agent works, '
    'when the TUI pulls it back, '
    'then it starts folding away at once.',
    (tester) async {
      final backend = FakeBackend(
        chats: ChatState.chats,
        threads: {
          ChatState.designPages.id: [
            asked('Draw the Projects view.'),
            waiting('live:q:1', 'And the same in dark theme.'),
          ],
        },
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.designPages.id);
      final full = shownOf(tester, 'And the same in dark theme.');

      backend.write(
        ChatState.designPages.id,
        const [],
        gone: ['live:q:1'],
        pulled: ['live:q:1'],
      );
      await deliver(tester);
      await tester.pump(midMotion);

      expect(
        shownOf(tester, 'And the same in dark theme.'),
        inExclusiveRange(0, full),
      );
    },
  );

  testWidgets('Given Design pages open while its agent works, '
      'when one change brings your message queued and pulled back by the TUI, '
      'then no bubble of it shows.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.chats,
      threads: {
        ChatState.designPages.id: [asked('Draw the Projects view.')],
      },
    );
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.designPages.id);

    backend.write(
      ChatState.designPages.id,
      [waiting('live:q:1', 'And the same in dark theme.')],
      gone: ['live:q:1'],
      pulled: ['live:q:1'],
    );
    await deliver(tester);
    await tester.pump(motionLimit);

    expect(inThread('And the same in dark theme.'), findsNothing);
  });
}
