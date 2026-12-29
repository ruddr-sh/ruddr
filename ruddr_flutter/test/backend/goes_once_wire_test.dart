import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind, ChatId;
import 'package:ruddr_flutter/src/model/feedback.dart';

import '../support/fake_api.dart';
import '../support/review_fixtures.dart' show ReviewPage;
import 'pull_reviews_wire_test.dart' show reviewRow;
import 'server_backend_test.dart' show backendOver;

// What you send goes in once (A509; S714, S591): each call takes its send's
// id to the server, by which the server takes it once.

void main() {
  group('Given a server that takes what you send,', () {
    late FakeApi api;

    setUp(() => api = FakeApi());

    test('when a message is staged under send-1, '
        'then its call carries send-1.', () async {
      await backendOver(
        api,
      ).stage(const ChatId(2), 'Both widths, please.', sendId: 'send-1');

      expect(api.calls.single, [
        'stage',
        2,
        'Both widths, please.',
        'sendId: send-1',
      ]);
    });

    test('when a review is given to a chat under send-1, '
        'then its call carries send-1.', () async {
      api.pullPage = reviewRow(chatId: 72);

      await backendOver(api).giveReview(
        ReviewPage.id,
        const ChatId(72),
        'Read the tide parser.',
        sendId: 'send-1',
      );

      expect(api.calls.last, [
        'giveReview',
        ReviewPage.id.value,
        72,
        'Read the tide parser.',
        'sendId: send-1',
      ]);
    });

    test('when a reviewer is started under send-1, '
        'then its call carries send-1.', () async {
      await backendOver(api).startReviewer(
        ReviewPage.id,
        kind: AgentKind.claude,
        ask: 'Read the tide parser.',
        seed: 'ab12',
        sendId: 'send-1',
      );

      expect(api.calls.single, contains('sendId: send-1'));
    });

    test("when your review's summary is asked for under send-1, "
        'then its call carries send-1.', () async {
      await backendOver(
        api,
      ).askReviewSummary(ReviewPage.id, '', sendId: 'send-1');

      expect(api.calls.single, [
        'askReviewSummary',
        ReviewPage.id.value,
        '',
        'sendId: send-1',
      ]);
    });

    test("when an agent's answer is reported under send-1, "
        'then its call carries send-1.', () async {
      await backendOver(api).reportAnswer(
        const AnswerReport(
          quote: 'It passes.',
          words: 'It never ran.',
          agent: AgentKind.claude,
        ),
        sendId: 'send-1',
      );

      expect(api.calls.single, contains('sendId: send-1'));
    });

    test("when a page's note is resolved under send-1, "
        'then its call carries send-1.', () async {
      await backendOver(
        api,
      ).resolvePageNote(ReviewPage.id, 'n4', sendId: 'send-1');

      expect(api.calls.single, [
        'resolvePageNote',
        ReviewPage.id.value,
        'n4',
        'sendId: send-1',
      ]);
    });

    test("when GitHub's thread is resolved here under send-1, "
        'then its call carries send-1.', () async {
      await backendOver(api).resolveHere(ReviewPage.id, 501, sendId: 'send-1');

      expect(api.calls.single, [
        'resolveHere',
        ReviewPage.id.value,
        501,
        'sendId: send-1',
      ]);
    });

    test('when a note is posted as an issue under send-1, '
        'then its call carries send-1.', () async {
      await backendOver(api).postIssue(
        'note-1',
        title: 'The page first',
        body: 'Then its threads.',
        sendId: 'send-1',
      );

      expect(api.calls.firstWhere((call) => call.first == 'postIssue'), [
        'postIssue',
        'note-1',
        'The page first',
        'Then its threads.',
        'sendId: send-1',
      ]);
    });
  });
}
