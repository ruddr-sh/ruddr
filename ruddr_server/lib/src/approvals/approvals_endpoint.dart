import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// The chats' Allow? cards (SPEC §10, §12.3). Errors are [AgentException]s.
class ApprovalsEndpoint extends Endpoint {
  /// Answers the approval [approvalId] with Allow or Deny. The first answer
  /// wins: a later one gets `alreadyAnswered`, with the first.
  ///
  /// [message] is for a deny's reason; the hook gives Claude its own, "Denied
  /// from the chat" (§8.4), so it isn't used yet. The owner's answer: an
  /// agent's process is refused (§20, Only the app speaks for you).
  Future<ApprovalAnswer> answer(
    Session session,
    String approvalId,
    bool allow, {
    String? message,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    return RuddrServices.approvals.answer(
      approvalId,
      allow: allow,
      yours: true,
    );
  });
}
