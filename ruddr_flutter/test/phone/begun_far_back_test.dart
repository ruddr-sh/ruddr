import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;

import '../support/begun_far_back.dart';
import '../support/images.dart' show imageOf, searchScreen;
import '../support/motion.dart' show settle;
import '../support/pages.dart' show goThrough;
import '../support/thread_fixtures.dart';
import '../support/threads.dart';

// A reply you began on your PC, on a message further back than your phone has
// read, on the phone's Threads (A626).

/// Starts the phone on [backend], with Design pages' Threads open.
Future<void> showPhoneThreads(WidgetTester tester, FakeBackend backend) async {
  await startThreadedPhone(tester, backend);
  await goThrough(tester, PanelKind.threads);
  await settle(tester);
}

void main() {
  group(
    'Given a reply "Which mooring?" begun on your PC on a message three pages back,',
    () {
      late FakeBackend backend;

      setUp(() => backend = begunFarBack(lamp, draft: 'Which mooring?'));

      testWidgets('when you open Threads on your phone, '
          'then its card shows that message.', (tester) async {
        await showPhoneThreads(tester, backend);

        expect(
          inBegun(find.text(lamp.text, findRichText: true)),
          findsOneWidget,
        );
      });

      testWidgets('when you send it from your phone, '
          'then its thread starts on that message.', (tester) async {
        await showPhoneThreads(tester, backend);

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
    },
  );

  testWidgets(
    'Given a thread "Which one?" begun on your PC on the words "the far mooring" of a message three pages back, '
    'when you send it from your phone, '
    'then its thread starts on those words of that message.',
    (tester) async {
      const words = QuotedWords(text: 'the far mooring', start: 12);
      final backend = begunFarBack(lamp, draft: 'Which one?', on: words);
      await showPhoneThreads(tester, backend);

      await sendBegun(tester);

      final started = backend
          .threadsOf(Threaded.chat.id)
          .firstWhere((thread) => thread.id != Threaded.done.id);
      expect((started.fromItem, started.words), (lamp.id, words));
    },
  );

  group(
    'Given a reply "Is this the berth?" begun on your PC on a picture of yours three pages back,',
    () {
      late FakeBackend backend;

      setUp(() => backend = begunFarBack(quay, draft: 'Is this the berth?'));

      testWidgets('when you open Threads on your phone, '
          'then its card shows the picture.', (tester) async {
        await showPhoneThreads(tester, backend);

        expect(imageOf(searchScreen(), within: replyCard), findsOneWidget);
      });

      testWidgets('when you send it from your phone, '
          'then its thread starts on that picture.', (tester) async {
        await showPhoneThreads(tester, backend);

        await sendBegun(tester);

        expect(backend.threadsStarted.single.fromItem, quay.id);
      });
    },
  );
}
