import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/box_draft.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/draft_sync.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/drafts.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import 'composer_test.dart' show written;
import 'new_chat_test.dart' show SlowStarts;

void main() {
  group('Given Search open,', () {
    testWidgets('when you write and stop for the pause, '
        'then what you wrote goes to the server as its draft, once.', (
      tester,
    ) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'Both widths, please.');
      await tester.pump(draftPause);
      await deliver(tester);

      expect(backend.draftsWritten, [
        (ChatState.search.id, 'Both widths, please.'),
      ]);
    });

    testWidgets('when you write on before the pause ends, '
        'then nothing goes until you stop for a whole pause.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await writeInComposer(tester, 'Both');
      await tester.pump(draftPause ~/ 2);
      await writeInComposer(tester, 'Both widths');
      await tester.pump(draftPause * 3 ~/ 4);
      await deliver(tester);

      expect(backend.draftsWritten, isEmpty);
    });

    testWidgets(
      'when you write on before the pause ends, then stop for a whole pause, '
      'then only what you wrote last goes, once.',
      (tester) async {
        final backend = FakeBackend(chats: ChatState.atRest);
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);

        await writeInComposer(tester, 'Both');
        await tester.pump(draftPause ~/ 2);
        await writeInComposer(tester, 'Both widths');
        await tester.pump(draftPause);
        await deliver(tester);

        expect(backend.draftsWritten, [(ChatState.search.id, 'Both widths')]);
      },
    );

    testWidgets('when you send what you wrote before the pause ends, '
        'then no draft goes, since the send clears it.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      await sendFromComposer(tester, 'Both widths, please.');
      await tester.pump(draftPause);
      await deliver(tester);

      expect(backend.draftsWritten, isEmpty);
    });

    testWidgets('when another device writes its draft, '
        'then the composer takes it.', (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);

      backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
      await deliver(tester);

      expect(written(tester), 'From the phone.');
    });
  });

  testWidgets("Given Search's draft written on another device, "
      'when you open Search, '
      'then its composer holds that draft.', (tester) async {
    final backend = FakeBackend(
      chats: ChatState.atRest,
      drafts: {
        ChatState.search.id: const ChatDraft(
          text: 'From the phone.',
          version: 4,
        ),
      },
    );
    await pumpApp(tester, backend: backend);

    await showChat(tester, ChatState.search.id);
    await deliver(tester);

    expect(written(tester), 'From the phone.');
  });

  testWidgets("Given another device's draft taken into Search's composer, "
      'when the pause passes, '
      'then the composer writes nothing back.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
    await deliver(tester);

    await tester.pump(draftPause);
    await deliver(tester);

    expect(backend.draftsWritten, isEmpty);
  });

  testWidgets("Given another device's draft taken into Search's composer, "
      'when that device sends it, '
      'then the composer empties.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
    await deliver(tester);

    await backend.send(ChatState.search.id, 'From the phone.');
    await deliver(tester);

    expect(written(tester), isEmpty);
  });

  testWidgets('Given what you wrote in Search saved, '
      'when another device writes its draft after it, '
      'then the composer takes it.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await writeInComposer(tester, 'Both widths');
    await tester.pump(draftPause);
    await deliver(tester);

    backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
    await deliver(tester);

    expect(written(tester), 'From the phone.');
  });

  testWidgets('Given what you wrote in Search, before the pause ends, '
      'when another device writes its draft, '
      'then the composer keeps what you wrote.', (tester) async {
    final backend = FakeBackend(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await writeInComposer(tester, 'Both widths');

    backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
    await deliver(tester);

    expect(written(tester), 'Both widths');
  });

  testWidgets('Given what you wrote in Search on its way to the server, '
      'when another device writes its draft, '
      'then the composer keeps what you wrote.', (tester) async {
    final backend = HeldDrafts(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await writeInComposer(tester, 'Both widths');
    await tester.pump(draftPause);

    backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
    await deliver(tester);

    expect(written(tester), 'Both widths');
  });

  testWidgets('Given what you wrote in Search on its way to the server, '
      'when you send, '
      'then the message goes once the write is answered, after it.', (
    tester,
  ) async {
    final backend = HeldDrafts(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await writeInComposer(tester, 'Both widths');
    await tester.pump(draftPause);

    await sendFromComposer(tester, 'Both widths, please.');
    await tester.pump();
    backend.letThrough();
    await deliver(tester);

    expect(backend.reached, [
      ('draft', 'Both widths'),
      ('send', 'Both widths, please.'),
    ]);
  });

  testWidgets('Given a message of yours to Search on its way to the server, '
      'when you write and stop for the pause, '
      'then what you wrote goes once the message is answered, after it.', (
    tester,
  ) async {
    final backend = HeldSends(chats: ChatState.atRest);
    await pumpApp(tester, backend: backend);
    await showChat(tester, ChatState.search.id);
    await sendFromComposer(tester, 'Both widths, please.');
    await tester.pump();

    await writeInComposer(tester, 'And the dark theme.');
    await tester.pump(draftPause);
    backend.letThrough();
    await deliver(tester);

    expect(backend.reached, [
      ('send', 'Both widths, please.'),
      ('draft', 'And the dark theme.'),
    ]);
  });

  testWidgets(
    "Given your two drafts of Search answered, the server's word of the first still on its way, "
    'when that word comes, '
    'then the composer keeps the second.',
    (tester) async {
      final backend = LateDrafts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, 'Both');
      await tester.pump(draftPause);
      await writeInComposer(tester, 'Both widths');
      await tester.pump(draftPause);
      await deliver(tester);

      backend.bring(
        ChatState.search.id,
        const ChatDraft(text: 'Both', version: 1),
      );
      await deliver(tester);

      expect(written(tester), 'Both widths');
    },
  );

  testWidgets(
    'Given a new chat in Larch, '
    'when you write in it and stop for the pause, '
    "then what you wrote goes to the server as the new chat's draft, no chat's (S748).",
    (tester) async {
      final backend = FakeBackend(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();

      await writeInComposer(tester, 'Next: the empty state for Search.');
      await tester.pump(draftPause);
      await deliver(tester);

      final (place, draft) = backend.boxDrafts.written.last;
      expect(
        (place.kind, draft.text, backend.draftsWritten.length),
        (DraftPlaceKind.newChat, 'Next: the empty state for Search.', 0),
      );
    },
  );

  testWidgets(
    'Given a new chat in Larch whose agent is starting, what you wrote since its first message not yet saved, '
    'when its agent starts and its stream starts with its empty draft, '
    'then the composer keeps what you wrote.',
    (tester) async {
      final backend = SlowStarts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();
      await writeInComposer(tester, 'And the dark theme.');

      backend.letThrough();
      await deliver(tester);
      await deliver(tester);

      expect(written(tester), 'And the dark theme.');
    },
  );

  testWidgets(
    'Given a new chat in Larch whose agent is starting, what you wrote since its first message past its pause, '
    'when its agent starts, '
    'then what you wrote is saved.',
    (tester) async {
      final backend = SlowStarts(chats: ChatState.atRest);
      await pumpApp(tester, backend: backend, seeds: () => 'as56');
      await showChat(tester, ChatState.search.id);
      await tapPlus(tester);
      await tester.pump(motionLimit);
      await tester.pump();
      await sendFromComposer(tester, 'Next: the empty state for Search.');
      await tester.pump();
      await writeInComposer(tester, 'And the dark theme.');
      await tester.pump(draftPause);

      backend.letThrough();
      await deliver(tester);
      await deliver(tester);

      expect(backend.draftsWritten, [(const ChatId(9), 'And the dark theme.')]);
    },
  );

  testWidgets(
    'Given what you wrote in Search, its draft empty on the server, whose save failed while the server was out of reach, the server back since, '
    'when you visit Retry fix and come back to Search, '
    'then the composer keeps what you wrote.',
    (tester) async {
      final backend = UnreachableDrafts(
        chats: ChatState.atRest,
        drafts: {ChatState.search.id: const ChatDraft(text: '', version: 0)},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, 'Keep these notes.');
      await tester.pump(draftPause);
      await deliver(tester);
      final failure = tester.takeException();
      backend.reachable = true;

      await showChat(tester, ChatState.retryFix.id);
      await showChat(tester, ChatState.search.id);
      await deliver(tester);

      expect(failure, isA<StateError>());
      expect(written(tester), 'Keep these notes.');
    },
  );

  testWidgets(
    'Given what you wrote in Search, its draft empty on the server, whose save failed while the server was out of reach, '
    "when the server is back and the chats' models come whole again, "
    'then what you wrote is saved.',
    (tester) async {
      final backend = UnreachableDrafts(
        chats: ChatState.atRest,
        drafts: {ChatState.search.id: const ChatDraft(text: '', version: 0)},
      );
      await pumpApp(tester, backend: backend);
      await showChat(tester, ChatState.search.id);
      await writeInComposer(tester, 'Keep these notes.');
      await tester.pump(draftPause);
      await deliver(tester);
      final failure = tester.takeException();

      backend.reachable = true;
      await backend.dropModels();
      await deliver(tester);

      expect(failure, isA<StateError>());
      expect(backend.draftOf(ChatState.search.id)?.text, 'Keep these notes.');
    },
  );

  group(
    'Given "Both widths" written in Search, its write hanging as the connection went and came back,',
    () {
      Future<HangingDraft> writeIt(WidgetTester tester) async {
        final backend = HangingDraft(
          chats: ChatState.atRest,
          drafts: {ChatState.search.id: const ChatDraft(text: '', version: 0)},
        );
        await pumpApp(tester, backend: backend);
        await showChat(tester, ChatState.search.id);
        await writeInComposer(tester, 'Both widths');
        await tester.pump(draftPause);
        await backend.dropAndComeBack();
        await deliver(tester);
        return backend;
      }

      testWidgets(
        'when nothing else is written, '
        'then the server has it, though its first write never got there (A568).',
        (tester) async {
          final backend = await writeIt(tester);

          expect(backend.draftOf(ChatState.search.id)?.text, 'Both widths');
        },
      );

      testWidgets(
        'when another device writes "From the phone." and the write is then lost, '
        "then the composer and the server hold the other device's.",
        (tester) async {
          final backend = await writeIt(tester);

          backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
          await deliver(tester);
          backend.isLost();
          await deliver(tester);

          expect(
            (
              box: written(tester),
              server: backend.draftOf(ChatState.search.id)?.text,
            ),
            (box: 'From the phone.', server: 'From the phone.'),
          );
        },
      );

      testWidgets(
        'when another device writes "From the phone." and the write then reaches the server, '
        "then the composer and the server hold the other device's.",
        (tester) async {
          final backend = await writeIt(tester);

          backend.writeDraftElsewhere(ChatState.search.id, 'From the phone.');
          await deliver(tester);
          backend.lands();
          await deliver(tester);

          expect(
            (
              landed: backend.landed,
              box: written(tester),
              server: backend.draftOf(ChatState.search.id)?.text,
            ),
            (landed: true, box: 'From the phone.', server: 'From the phone.'),
          );
        },
      );

      testWidgets(
        'when you write "Both widths, please.", and the first write reaches the server after it, '
        'then the composer and the server hold what you wrote last.',
        (tester) async {
          final backend = await writeIt(tester);

          await writeInComposer(tester, 'Both widths, please.');
          await tester.pump(draftPause);
          await deliver(tester);
          backend.lands();
          await deliver(tester);

          expect(
            (
              landed: backend.landed,
              box: written(tester),
              server: backend.draftOf(ChatState.search.id)?.text,
            ),
            (
              landed: true,
              box: 'Both widths, please.',
              server: 'Both widths, please.',
            ),
          );
        },
      );
    },
  );
}
