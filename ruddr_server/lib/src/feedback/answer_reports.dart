import 'package:ruddr_cloud_client/ruddr_cloud_client.dart' as cloud;

import '../agents/agent_programs.dart' show programOf;
import '../agents/send_once.dart';
import '../generated/protocol.dart';

/// An agent's answer you report to Ruddr's makers (S581; feedback.md, An
/// agent's answer and How it travels; stores/p1 A): the app hands it to
/// your own server, a phone's through its pairing, and the server adds
/// Ruddr's version and the agent's own name and sends it to ruddr.sh's
/// `feedback.answer`, the one call there that takes no credential. Signed
/// in or not, it carries none, so nothing ties it to your account or to
/// this machine.
///
/// It keeps nothing of a report: no store, no try again by itself, and no
/// line it logs holds the quote, your words or the agent's name. The id the
/// app gave one that went is all that stays, a day ([SendOnce.call]; S714).
/// What came of it is its answer, for the form to say; one that couldn't
/// reach ruddr.sh is yours to send again.
final class AnswerReports {
  AnswerReports({
    required this.client,
    required this.version,
    required this.sendOnce,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Ruddr's cloud's client, the account's own (CloudAccount.client), whose
  /// `feedback.answer` carries no credential.
  final cloud.Client client;

  /// Ruddr's version as this server's build names it, read at each report
  /// (BakedChanges.version): empty for a build that names none, as one
  /// from a checkout.
  final Future<String> Function() version;

  /// The ids the app gave the reports that went.
  final SendOnce sendOnce;

  final void Function(String message) _log;

  /// The most of a quote a report takes, as Dart's `String.length` counts
  /// it, as the form cuts it.
  static const quoteMost = 16000;

  /// The most of your words a report takes.
  static const wordsMost = 4000;

  /// Sends [answer] to ruddr.sh with Ruddr's [version] and its agent's own
  /// name (AgentProgram.productName), as "Claude Code", and says what came
  /// of it: sent; past the 10 ruddr.sh takes from an address in a day; or
  /// out of reach, as with no network, a timeout, a failing ruddr.sh or one
  /// with no such call. ruddr.sh refusing it for a reason this server
  /// doesn't know is `unknown`, which the app reads as out of reach.
  ///
  /// Throws [AgentException] `invalid`, before anything leaves, for a quote
  /// past [quoteMost] or words past [wordsMost], and for an agent with no
  /// program; and when ruddr.sh refused it as too long, as for a model
  /// whose id is past its 100 characters.
  ///
  /// With the app's [sendId], it's sent once (S714): the same again, once
  /// it went, is answered sent, and nothing leaves. One that didn't go
  /// goes again as a first.
  Future<AnswerReportOutcome> report(AnsweredWrong answer, {String? sendId}) =>
      sendOnce.call(sendId, (taken) async {
        final outcome = await _report(answer);
        if (outcome == AnswerReportOutcome.sent) await taken();
        return outcome;
      }, again: (_) => AnswerReportOutcome.sent);

  Future<AnswerReportOutcome> _report(AnsweredWrong answer) async {
    if (answer.quote.length > quoteMost || answer.words.length > wordsMost) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message:
            'that\'s more than a report takes: an answer of 16,000 '
            'characters at most, and 4,000 of your words',
      );
    }
    final agent = programOf(answer.agent)?.productName;
    if (agent == null) {
      throw AgentException(
        kind: AgentErrorKind.invalid,
        message: 'no agent of kind ${answer.agent.name} to report',
      );
    }
    final report = cloud.AnswerReport(
      quote: answer.quote,
      words: answer.words,
      agent: agent,
      model: answer.model,
      version: await version(),
    );
    try {
      await client.feedback.answer(report: report);
    } on cloud.AnswerReportRefused catch (refused) {
      switch (refused.reason) {
        case cloud.AnswerReportRefusal.tooMany:
          _log('ruddr.sh took no more answers from this address today');
          return AnswerReportOutcome.tooMany;
        case cloud.AnswerReportRefusal.tooLong:
          _log('ruddr.sh refused an agent\'s answer as too long');
          throw AgentException(
            kind: AgentErrorKind.invalid,
            message: 'ruddr.sh refused it as too long',
          );
        case cloud.AnswerReportRefusal.unknown:
          _log(
            'ruddr.sh refused an agent\'s answer for a reason this server '
            'doesn\'t know',
          );
          return AnswerReportOutcome.unknown;
      }
    } on Exception catch (error) {
      // By its kind alone: what it says may hold what was sent.
      _log(
        'could not reach ruddr.sh with an agent\'s answer: '
        '${error.runtimeType}',
      );
      return AnswerReportOutcome.unreachable;
    }
    _log('an agent\'s answer went to ruddr.sh');
    return AnswerReportOutcome.sent;
  }
}
