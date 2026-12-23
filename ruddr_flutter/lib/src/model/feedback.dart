import 'package:flutter/foundation.dart';

import 'chat.dart' show AgentKind;

/// An agent's answer you report to Ruddr's makers (feedback.md, *An agent's
/// answer*; stores/p1 A; A403), as the form hands it to your own server,
/// which adds Ruddr's version and sends it with no account (S581): the
/// answer as the form quotes it, which you may have cut, what you say of
/// it, which may be empty, its agent, and its model by its id where the
/// app knows it. Nothing in it names the chat, its project or a path.
@immutable
class AnswerReport {
  const AnswerReport({
    required this.quote,
    required this.words,
    required this.agent,
    this.model,
  });

  final String quote;
  final String words;
  final AgentKind agent;
  final String? model;

  /// The most of a quote a report takes, as Dart's `String.length` counts
  /// it: the form starts a longer answer cut there.
  static const quoteMost = 16000;

  /// The most of your words a report takes.
  static const wordsMost = 4000;

  @override
  bool operator ==(Object other) =>
      other is AnswerReport &&
      other.quote == quote &&
      other.words == words &&
      other.agent == agent &&
      other.model == model;

  @override
  int get hashCode => Object.hash(quote, words, agent, model);

  @override
  String toString() => 'AnswerReport($agent, $model, $quote, $words)';
}

/// What came of an [AnswerReport] (S581's `AnswerReportOutcome`): it went
/// to ruddr.sh, ruddr.sh took its 10 from your address today already, or
/// ruddr.sh couldn't be reached, which nothing tries again. A word the app
/// doesn't know reads as out of reach.
enum AnswerReported { sent, tooMany, unreachable }
