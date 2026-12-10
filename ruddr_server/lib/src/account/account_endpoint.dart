import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';

/// This machine's Ruddr account (S418; payments.md, Signing in and the
/// pass): where it stands, its sign-in through your browser, and its
/// sign-out, for the owner alone. Errors are [AgentException]s:
/// `unauthorized` for an agent's process.
class AccountEndpoint extends Endpoint {
  /// Where the machine stands now, then again at each change: signed out;
  /// signing in, with its link and when that ends; or signed in, with its
  /// account, and its pass's plan and end, or none.
  Stream<RuddrAccount> watch(Session session) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.account.watch();
  }

  /// Starts signing the machine in: the link for the app to open in your
  /// browser and show to copy. The server collects the sign-in once your
  /// browser finished it, which [watch] tells. A sign-in under way gives
  /// its own link again.
  ///
  /// Throws `invalid` while it's signed in, or when Ruddr's cloud refused
  /// it, in its words; `unavailable` when the machine's id couldn't be
  /// read, or the cloud couldn't be reached.
  Future<String> signIn(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.signIn);

  /// Cancels the sign-in under way: signed out, nothing kept.
  Future<void> cancelSignIn(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.cancel);

  /// Signs the machine out: Ruddr's cloud is told, and the server forgets
  /// its credential and its pass, even when the cloud can't be reached.
  Future<void> signOut(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.signOut);
}
