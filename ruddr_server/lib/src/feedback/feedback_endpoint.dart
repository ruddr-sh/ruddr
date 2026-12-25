import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../pairing/pairing.dart' show Pairing;
import '../services.dart';

/// What you send Ruddr's makers from the app (S581; feedback.md): an
/// agent's answer you report, from your desktop or a paired phone.
class FeedbackEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call takes a paired app's token,
  /// your desktop's or a phone's, as Serverpod's dispatch checks it; an
  /// agent's is refused there.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// Reports [answer], an agent's answer you quote, to Ruddr's makers, with
  /// no account, signed in or not (feedback.md, How it travels): sent, past
  /// the day's 10, or ruddr.sh out of reach, which nothing tries again
  /// (AnswerReports). Nothing of it is kept.
  ///
  /// With [sendId], the app's id for it, it's sent once (S714): a call of
  /// an id that went is answered `sent`, and sends nothing; an app built
  /// before S714 calls without.
  ///
  /// Throws [AgentException] `invalid` for a quote past 16,000 characters
  /// or words past 4,000, before anything leaves.
  Future<AnswerReportOutcome> answer(
    Session session,
    AnsweredWrong answer, {
    String? sendId,
  }) => RuddrServices.feedback.report(answer, sendId: sendId);
}
