import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_thread.dart';
import 'package:ruddr_flutter/src/model/quoted_words.dart';
import 'package:ruddr_flutter/src/model/thread.dart';
import 'package:ruddr_flutter/src/shell/chat_threads.dart'
    show QuotedMessage, ThreadCard, ThreadWhole;
import 'package:ruddr_flutter/src/shell/decisions_state.dart'
    show sidePanelProvider;

import '../phone/thread_words_test.dart' show sendFromCard;
import '../support/app.dart';
import '../support/calls.dart' show containerOf;
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/selection.dart';
import '../support/thread_fixtures.dart';
import '../support/threads.dart';
import 'chat_threads_test.dart' show fieldIn;

// A thread on words quotes those words alone under its head, whole and in
// quotation marks, never their whole message (thread-words/p1 B, design
// page 86's #card-d), as you write it and once it's sent and answered
// (L421); Reply in thread, on no words, still holds its whole message.

/// The coordinator's answer's three paragraphs.
const folds =
    'Two questions wait on the page: whether a resolved thread folds to '
    'its topic, and whether the levels show their counts.';
const picks = 'My picks are first on each.';
const rest = 'The rest is drawn as the page had it.';

/// The words the tests start a thread on, in its first paragraph.
const chosen = 'whether a resolved thread folds to its topic';

/// The coordinator's answer, last in Design pages.
final answer = AgentMessage(
  id: 'answer-paragraphs',
  at: Threaded.at(15, 35),
  text: '$folds\n\n$picks\n\n$rest',
);

/// Design pages as [Threaded.backend] has it, with [answer] last in its
/// chat.
FakeBackend withAnswer() => FakeBackend(
  chats: [Threaded.chat],
  projects: Projects.all,
  threads: {
    Threaded.chat.id: [...Threaded.items, answer],
  },
  chatThreads: {Threaded.chat.id: Threaded.threads},
  threadItems: Threaded.threadItems,
);

/// How many of the texts in [card] hold [words].
int inCard(String words, {Finder? card}) => find
    .descendant(
      of: card ?? replyCard,
      matching: find.textContaining(words, findRichText: true),
    )
    .evaluate()
    .length;

/// How many quotes in [card] say [words] and nothing else.
int quotes(String words, {Finder? card}) => find
    .descendant(
      of: find.descendant(
        of: card ?? replyCard,
        matching: find.byType(QuotedMessage),
      ),
      matching: find.text(words, findRichText: true),
    )
    .evaluate()
    .length;

/// What [card], the new thread's unless given, shows of the answer: a
/// quote of the words alone, in quotation marks, and each of the answer's
/// paragraphs.
({int quote, int folds, int picks, int rest}) shownInCard({Finder? card}) => (
  quote: quotes('“$chosen”', card: card),
  folds: inCard(folds, card: card),
  picks: inCard(picks, card: card),
  rest: inCard(rest, card: card),
);

/// [thread] as it shows once sent: its card in the desktop's Threads, or
/// the phone's thread whole.
Finder sentOf(ChatThread thread) => find.byWidgetPredicate(
  (widget) => switch (widget) {
    ThreadCard(thread: ChatThread(:final id)) ||
    ThreadWhole(thread: ChatThread(:final id)) => id == thread.id,
    _ => false,
  },
);

/// What [thread] shows once sent of your [words] and its agent's
/// [answer]: how many of its texts say each, whole.
({int yours, int answer}) yoursAndAnswerIn(
  ChatThread thread, {
  required String words,
  required String answer,
}) => (
  yours: find
      .descendant(
        of: sentOf(thread),
        matching: find.text(words, findRichText: true),
      )
      .evaluate()
      .length,
  answer: find
      .descendant(
        of: sentOf(thread),
        matching: find.text(answer, findRichText: true),
      )
      .evaluate()
      .length,
);

/// The thread its server started last in Design pages.
ChatThread startedLast(FakeBackend backend) =>
    backend.threadsOf(Threaded.chat.id).last;

/// Its agent's [text] in the thread [backend] started last, at 15:40, as
/// its answer comes.
Future<void> answerInIt(
  WidgetTester tester,
  FakeBackend backend,
  String text,
) async {
  backend.writeToThread(startedLast(backend).id, [
    AgentMessage(id: 'its-answer', at: Threaded.at(15, 40), text: text),
  ]);
  await settle(tester);
}

/// The answer's first paragraph, in the chat.
Finder get foldsInChat => find.descendant(
  of: messageOf(folds),
  matching: find.text(folds, findRichText: true),
);

void main() {
  group(
    'Given Design pages with an answer of three paragraphs last, on the desktop,',
    () {
      late FakeBackend backend;

      setUp(() => backend = withAnswer());

      testWidgets(
        'when "$chosen" in its first paragraph is selected and Start a thread clicked, '
        'then the new card quotes those words alone, whole and in quotation marks, and none of its paragraphs.',
        (tester) async {
          await startThreaded(tester, backend);
          await selectThenRightClick(tester, foldsInChat, chosen);
          await tester.tap(inMenu('Start a thread'));
          await settle(tester);

          expect(shownInCard(), (quote: 1, folds: 0, picks: 0, rest: 0));
        },
      );

      testWidgets("when the answer's Reply in thread is clicked, "
          'then the new card holds its three paragraphs, with no quote.', (
        tester,
      ) async {
        await startThreaded(tester, backend);
        await restOn(tester, find.text(folds, findRichText: true));
        await tapThenSettle(tester, replyInThreadOn(answer.text));

        expect(shownInCard(), (quote: 0, folds: 1, picks: 1, rest: 1));
      });

      group('when "$chosen" in its first paragraph is selected, Start a thread clicked, "Which first?" sent from its card, '
          'and its agent answers "Folds first." in it,', () {
        Future<void> sendThenAnswer(WidgetTester tester) async {
          await startThreaded(tester, backend);
          await selectThenRightClick(tester, foldsInChat, chosen);
          await tester.tap(inMenu('Start a thread'));
          await settle(tester);
          await tester.enterText(fieldIn(replyCard), 'Which first?');
          await ctrlEnter(tester);
          await settle(tester);
          await answerInIt(tester, backend, 'Folds first.');
        }

        testWidgets(
          'then its card in Threads quotes those words alone, whole and in quotation marks, and none of its paragraphs (L421).',
          (tester) async {
            await sendThenAnswer(tester);

            expect(shownInCard(card: sentOf(startedLast(backend))), (
              quote: 1,
              folds: 0,
              picks: 0,
              rest: 0,
            ));
          },
        );

        testWidgets(
          'then its card in Threads shows your words alone, then its agent\'s answer (L421).',
          (tester) async {
            await sendThenAnswer(tester);

            expect(
              yoursAndAnswerIn(
                startedLast(backend),
                words: 'Which first?',
                answer: 'Folds first.',
              ),
              (yours: 1, answer: 1),
            );
          },
        );
      });

      testWidgets(
        "when the answer's Reply in thread is clicked, \"Which first?\" sent from its card, "
        'and its agent answers "Folds first." in it, '
        'then its card in Threads holds its three paragraphs, with no quote (L421).',
        (tester) async {
          await startThreaded(tester, backend);
          await restOn(tester, find.text(folds, findRichText: true));
          await tapThenSettle(tester, replyInThreadOn(answer.text));
          await tester.enterText(fieldIn(replyCard), 'Which first?');
          await ctrlEnter(tester);
          await settle(tester);

          await answerInIt(tester, backend, 'Folds first.');

          expect(shownInCard(card: sentOf(startedLast(backend))), (
            quote: 0,
            folds: 1,
            picks: 1,
            rest: 1,
          ));
        },
      );
    },
  );

  group('Given Design pages with an answer of three paragraphs last, on the phone,', () {
    late FakeBackend backend;

    setUp(() => backend = withAnswer());

    testWidgets(
      'when a thread is started on "$chosen" in its first paragraph, '
      'then the new card quotes those words alone, whole and in quotation marks, and none of its paragraphs.',
      (tester) async {
        await startThreadedPhone(tester, backend);
        containerOf(tester)
            .read(sidePanelProvider.notifier)
            .replyInThread(
              Threaded.chat.id,
              answer.id,
              words: QuotedWords(text: chosen, start: folds.indexOf(chosen)),
            );
        await settle(tester);

        expect(shownInCard(), (quote: 1, folds: 0, picks: 0, rest: 0));
      },
    );

    testWidgets("when the answer is tapped and its Reply in thread after it, "
        'then the new card holds its three paragraphs, with no quote.', (
      tester,
    ) async {
      await startThreadedPhone(tester, backend);
      final at = tester.getRect(find.text(rest, findRichText: true));
      await tester.tapAt(Offset(at.center.dx, at.bottom - 4));
      await settle(tester);
      await tester.ensureVisible(replyInThreadOn(answer.text));
      await settle(tester);
      await tapThenSettle(tester, replyInThreadOn(answer.text));

      expect(shownInCard(), (quote: 0, folds: 1, picks: 1, rest: 1));
    });

    group('when a thread is started on "$chosen" in its first paragraph, "Which first?" sent from its card, '
        'and its agent answers "Folds first." in it,', () {
      Future<void> sendThenAnswer(WidgetTester tester) async {
        await startThreadedPhone(tester, backend);
        containerOf(tester)
            .read(sidePanelProvider.notifier)
            .replyInThread(
              Threaded.chat.id,
              answer.id,
              words: QuotedWords(text: chosen, start: folds.indexOf(chosen)),
            );
        await settle(tester);
        await sendFromCard(tester, 'Which first?');
        await answerInIt(tester, backend, 'Folds first.');
      }

      testWidgets(
        'then the thread quotes those words alone, whole and in quotation marks, and none of its paragraphs (L421).',
        (tester) async {
          await sendThenAnswer(tester);

          expect(shownInCard(card: sentOf(startedLast(backend))), (
            quote: 1,
            folds: 0,
            picks: 0,
            rest: 0,
          ));
        },
      );

      testWidgets(
        'then the thread shows your words alone, then its agent\'s answer (L421).',
        (tester) async {
          await sendThenAnswer(tester);

          expect(
            yoursAndAnswerIn(
              startedLast(backend),
              words: 'Which first?',
              answer: 'Folds first.',
            ),
            (yours: 1, answer: 1),
          );
        },
      );
    });

    testWidgets(
      'when a thread is started from the whole answer, "Which first?" sent from its card, '
      'and its agent answers "Folds first." in it, '
      'then the thread holds its three paragraphs, with no quote (L421).',
      (tester) async {
        await startThreadedPhone(tester, backend);
        containerOf(tester)
            .read(sidePanelProvider.notifier)
            .replyInThread(Threaded.chat.id, answer.id);
        await settle(tester);
        await sendFromCard(tester, 'Which first?');

        await answerInIt(tester, backend, 'Folds first.');

        expect(shownInCard(card: sentOf(startedLast(backend))), (
          quote: 0,
          folds: 1,
          picks: 1,
          rest: 1,
        ));
      },
    );
  });
}
