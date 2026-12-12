import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    as cloud
    show MachinePlanCycle, MachinePlanName, SiteLinkPage;
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import 'built_here.dart';

/// This machine's Ruddr account (S418; payments.md, Signing in and the
/// pass): where it stands, its sign-in through your browser, and its
/// sign-out; and its plan, as the R reads it, the site opened signed in,
/// and the move from Desk to Anywhere (S419; payments.md, Your plan, in the
/// app). For the owner alone. Errors are [AgentException]s:
/// `unauthorized` for an agent's process.
class AccountEndpoint extends Endpoint {
  /// Where the machine stands now, then again at each change: signed out;
  /// signing in, with its link and when that ends; or signed in, with its
  /// account, its pass's plan and end, or none, and the plan its account
  /// holds, as Ruddr's cloud last read it.
  Stream<RuddrAccount> watch(Session session) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.account.watch();
  }

  /// Starts signing the machine in: the link for the app to open in your
  /// browser and show to copy. With [plan] and [cycle], as the paywall's
  /// Start asks, the site goes on from your account to that plan's
  /// checkout; without, it's a plain sign-in. The server collects the
  /// sign-in once your browser finished it, which [watch] tells. A sign-in
  /// under way gives its own link again.
  ///
  /// Throws `invalid` for a plan or a cycle this server doesn't know, while
  /// it's signed in, or when Ruddr's cloud refused it, in its words;
  /// `unavailable` when the machine's id couldn't be read, or the cloud
  /// couldn't be reached.
  Future<String> signIn(
    Session session, {
    cloud.MachinePlanName? plan,
    cloud.MachinePlanCycle? cycle,
  }) => RuddrServices.ownerVoice.speak(
    session,
    () => RuddrServices.account.signIn(plan: plan, cycle: cycle),
  );

  /// Cancels the sign-in under way: signed out, nothing kept.
  Future<void> cancelSignIn(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.cancel);

  /// Signs the machine out: Ruddr's cloud is told, and the server forgets
  /// its credential and its pass, even when the cloud can't be reached.
  Future<void> signOut(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.signOut);

  /// Reads the plan your account holds again, as the R opens: [watch]
  /// tells it once read. Nothing happens while the machine isn't signed
  /// in; a read that failed leaves the plan as it was.
  Future<void> readPlan(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.readPlan);

  /// Moves your account from Desk to Anywhere, in one click, then renews
  /// its pass at once; done once [watch] tells Anywhere.
  ///
  /// Throws `invalid` while the machine isn't signed in, when Ruddr's cloud
  /// refused the move, in its words, or no longer knows the machine's
  /// sign-in, signed out; `unavailable` when the cloud couldn't be reached,
  /// or couldn't make it.
  Future<void> moveToAnywhere(Session session) => RuddrServices.ownerVoice
      .speak(session, RuddrServices.account.moveToAnywhere);

  /// A link that opens the site's [page] once, signed in as your account:
  /// your plan's page, for Manage your plan and Update card, its fragment
  /// carrying what you've built here after its own part, for Cancel's
  /// lines ([BuiltHere]); or the checkout, for [plan] each [cycle], for
  /// Renew, with nothing more.
  ///
  /// Throws `invalid` for a plan or a cycle this server doesn't know, while
  /// the machine isn't signed in, or when Ruddr's cloud no longer knows its
  /// sign-in, signed out; `unavailable` when the cloud couldn't be reached.
  Future<String> siteLink(
    Session session,
    cloud.SiteLinkPage page, {
    cloud.MachinePlanName? plan,
    cloud.MachinePlanCycle? cycle,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    final link = await RuddrServices.account.siteLink(
      page,
      plan: plan,
      cycle: cycle,
    );
    return switch (page) {
      cloud.SiteLinkPage.account => (await BuiltHere.count(session)).after(
        link,
      ),
      cloud.SiteLinkPage.checkout => link,
    };
  });
}
