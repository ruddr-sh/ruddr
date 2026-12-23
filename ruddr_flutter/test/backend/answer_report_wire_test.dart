import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/model/feedback.dart';

import '../support/fake_api.dart';
import 'server_backend_test.dart' show backendOver;

// An agent's answer you report, on the wire (A403; feedback.md, *How it
// travels*; S581's `feedback.answer`): the app hands your server the quote,
// your words, the agent and its model, and nothing that names the chat, its
// project or a path; what came of it reads back as sent, past the day's 10,
// or out of reach, a word the app doesn't know as out of reach.

/// Search's reply, cut, with what you say of it, as Claude on Opus 5.5
/// wrote it.
const cut = AnswerReport(
  quote: "Codex's second opinion prefers B for one-handed use",
  words: 'Codex was never asked.',
  agent: AgentKind.claude,
  model: 'claude-opus-5-5',
);

void main() {
  test(
    'Given a server that takes an agent\'s answer, '
    'when Search\'s reply is reported, cut, with your words, '
    'then the call carries the quote, your words, claude and claude-opus-5-5, and no other field (feedback.md#27, #39).',
    () async {
      final api = FakeApi();

      await backendOver(api).reportAnswer(cut);

      final [name, answer as wire.AnsweredWrong] = api.calls.single;
      expect(
        {'call': name, ...answer.toJson()..remove('__className__')},
        {
          'call': 'reportAnswer',
          'quote': "Codex's second opinion prefers B for one-handed use",
          'words': 'Codex was never asked.',
          'agent': 'claude',
          'model': 'claude-opus-5-5',
        },
      );
    },
  );

  test('Given a server whose ruddr.sh took 10 from this address today, '
      'when an answer is reported, '
      'then it reads past the day\'s 10.', () async {
    final api = FakeApi()..answerOutcome = wire.AnswerReportOutcome.tooMany;

    final reported = await backendOver(api).reportAnswer(cut);

    expect(reported, AnswerReported.tooMany);
  });

  test('Given a server that says a word this app doesn\'t know of a report, '
      'when an answer is reported, '
      'then it reads out of reach (S581).', () async {
    final api = FakeApi()..answerOutcome = wire.AnswerReportOutcome.unknown;

    final reported = await backendOver(api).reportAnswer(cut);

    expect(reported, AnswerReported.unreachable);
  });
}
