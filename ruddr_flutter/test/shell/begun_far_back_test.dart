import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart' show QuotedMessage;
import 'package:ruddr_flutter/src/shell/thread_state.dart' show threadProvider;
import 'package:ruddr_flutter/src/widgets/still_bars.dart';

import '../support/app.dart';
import '../support/begun_far_back.dart';
import '../support/calls.dart' show containerOf;
import '../support/images.dart' show imageOf, searchScreen;
import '../support/motion.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A reply you began on your phone, on a message further back than your PC has
// read: its card shows the message, and the thread starts on it (A626;
// threads.md, *Reply in thread* and *The chat shows its line alone*).

void main() {
  group(
    'Given a reply "Which mooring?" begun on your phone on a message three pages back,',
    () {
      late FakeBackend backend;

      setUp(() => backend = begunFarBack(lamp, draft: 'Which mooring?'));

      testWidgets('when you open Threads on your PC, '
          'then its card shows that message.', (tester) async {
        await showThreads(tester, backend);

        expect(
          inBegun(find.text(lamp.text, findRichText: true)),
          findsOneWidget,
        );
      });

      testWidgets('when you open Threads on your PC, '
          "then the card's title is that message's first words.", (
        tester,
      ) async {
        await showThreads(tester, backend);

        expect(begunTitle(tester), 'The lamp at the far mooring stays lit');
      });

      testWidgets('when you open Threads on your PC, '
          'then the server is asked for that message alone, once.', (
        tester,
      ) async {
        await showThreads(tester, backend);

        expect(backend.messagesRead, [(Threaded.chat.id, lamp.id)]);
      });

      testWidgets('when you send it from your PC, '
          'then its thread starts on that message.', (tester) async {
        await showThreads(tester, backend);

        await sendBegun(tester);

        expect(backend.threadsStarted, [
          (
            Threaded.chat.id,
            'Which mooring?',
            topic: 'The lamp at the far mooring stays lit',
            fromItem: lamp.id,
          ),
        ]);
      });

      testWidgets('when you name it "The berth" on your PC and send it, '
          'then its thread starts on that message with your title.', (
        tester,
      ) async {
        await showThreads(tester, backend);
        await tester.enterText(
          inBegun(find.byType(EditableText)).first,
          'The berth',
        );
        await tester.pump();

        await sendBegun(tester);

        expect(backend.threadsStarted, [
          (
            Threaded.chat.id,
            'Which mooring?',
            topic: 'The berth',
            fromItem: lamp.id,
          ),
        ]);
      });

      testWidgets('when the server refuses it as you send it from your PC, '
          'then its card is back with its message and your words.', (
        tester,
      ) async {
        backend.threadRefusal = 'Its agent has ended.';
        await showThreads(tester, backend);

        await sendBegun(tester);

        expect(
          (
            inBegun(find.text(lamp.text, findRichText: true)).evaluate().length,
            tester
                .widget<EditableText>(inBegun(find.byType(EditableText)).last)
                .controller
                .text,
          ),
          (1, 'Which mooring?'),
        );
      });
    },
  );

  group(
    'Given a reply "Which mooring?" begun on your phone on a message three pages back, '
    'and a server slow to give it,',
    () {
      late FakeBackend backend;

      setUp(
        () =>
            backend = begunFarBack(lamp, draft: 'Which mooring?')
              ..messageAfter = const Duration(seconds: 2),
      );

      testWidgets('when Threads has been open for a second, '
          'then still bars stand where it will.', (tester) async {
        await showThreads(tester, backend);
        await tester.pump(const Duration(seconds: 1));

        expect(inBegun(find.byType(StillBars)), findsOneWidget);
        await tester.pump(const Duration(seconds: 2));
        await settle(tester);
      });

      testWidgets('when you name it "The berth" before the message comes, '
          'then it keeps your title as the message comes.', (tester) async {
        await showThreads(tester, backend);
        await tester.enterText(
          inBegun(find.byType(EditableText)).first,
          'The berth',
        );
        await tester.pump(const Duration(seconds: 3));
        await settle(tester);

        expect(
          (
            inBegun(find.text(lamp.text, findRichText: true)).evaluate().length,
            begunTitle(tester),
          ),
          (1, 'The berth'),
        );
      });
    },
  );

  testWidgets(
    'Given a reply begun on your phone on a message three pages back, its card open on your PC with no connection, '
    'when the connection is back, '
    'then the card shows that message.',
    (tester) async {
      final backend = begunFarBack(lamp, draft: 'Which mooring?')
        ..hasMessage = false;
      await showThreads(tester, backend);
      backend.hasMessage = true;

      await backend.dropModels();
      await deliver(tester);
      await settle(tester);

      expect(inBegun(find.text(lamp.text, findRichText: true)), findsOneWidget);
    },
  );

  testWidgets(
    'Given a reply on a message far up its chat, the chat open there with its card beside it, '
    'when the chat goes back to its latest, letting go of what it read there, '
    'then the card still shows that message.',
    (tester) async {
      final chat = Threaded.chat.id;
      // So long that what's read around it doesn't reach the latest.
      final backend = begunFarBack(lamp, draft: 'Which mooring?', drawings: 8)
        ..hasMessage = false
        ..chatMaps[chat] = mapOfFarBack(drawings: 8);
      await showThreads(tester, backend);
      final thread = containerOf(tester).read(threadProvider(chat).notifier);
      await thread.openAt(lamp.at);
      await settle(tester);

      thread.toTheFoot();
      await settle(tester);

      expect(
        (
          chatHolds: containerOf(
            tester,
          ).read(threadProvider(chat)).items.any((item) => item.id == lamp.id),
          cardShows: inBegun(
            find.text(lamp.text, findRichText: true),
          ).evaluate().length,
        ),
        (chatHolds: false, cardShows: 1),
      );
    },
  );

  testWidgets(
    'Given a reply begun on your phone on a message three pages back, and a server from before it could be asked for one, '
    'when you send it from your PC, '
    'then its thread starts on that message.',
    (tester) async {
      final backend = begunFarBack(lamp, draft: 'Which mooring?')
        ..hasMessage = false;
      await showThreads(tester, backend);

      await sendBegun(tester);

      expect(backend.threadsStarted.single.fromItem, lamp.id);
    },
  );

  group(
    'Given a thread "Which one?" begun on your phone on the words "the far mooring" of a message three pages back,',
    () {
      const words = QuotedWords(text: 'the far mooring', start: 12);
      late FakeBackend backend;

      setUp(() => backend = begunFarBack(lamp, draft: 'Which one?', on: words));

      testWidgets('when you open Threads on your PC, '
          'then its card quotes those words.', (tester) async {
        await showThreads(tester, backend);

        expect(
          tester
              .widget<QuotedMessage>(inBegun(find.byType(QuotedMessage)))
              .text,
          '“the far mooring”',
        );
      });

      testWidgets('when you send it from your PC, '
          'then its thread starts on those words of that message.', (
        tester,
      ) async {
        await showThreads(tester, backend);

        await sendBegun(tester);

        final started = backend
            .threadsOf(Threaded.chat.id)
            .firstWhere((thread) => thread.id != Threaded.done.id);
        expect((started.fromItem, started.words), (lamp.id, words));
      });
    },
  );

  group(
    'Given a reply "Is this the berth?" begun on your phone on a picture of yours three pages back,',
    () {
      late FakeBackend backend;

      setUp(() => backend = begunFarBack(quay, draft: 'Is this the berth?'));

      testWidgets('when you open Threads on your PC, '
          'then its card shows the picture.', (tester) async {
        await showThreads(tester, backend);

        expect(imageOf(searchScreen(), within: replyCard), findsOneWidget);
      });

      testWidgets('when you send it from your PC, '
          'then its thread starts on that picture.', (tester) async {
        await showThreads(tester, backend);

        await sendBegun(tester);

        expect(backend.threadsStarted.single.fromItem, quay.id);
      });
    },
  );
}
