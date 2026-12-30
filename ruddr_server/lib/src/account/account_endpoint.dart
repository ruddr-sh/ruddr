import 'package:ruddr_cloud_client/ruddr_cloud_client.dart'
    as cloud
    show MachinePlanCycle, MachinePlanName, SiteLinkPage;
import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../services.dart';
import 'built_here.dart';

/// This machine's Ruddr account (S418; payments.md, Signing in and the
/// plan): where it stands, its sign-in through your browser, and its
/// sign-out; and its plan, as the R reads it, and the site opened signed
/// in (S419; payments.md, Your plan, in the app). For the owner alone.
/// Errors are [AgentException]s: `unauthorized` for an agent's process.
class AccountEndpoint extends Endpoint {
  /// Where the machine stands now, then again at each change: signed out;
  /// signing in, with its link and when that ends; or signed in, with its
  /// account, the plan it holds, its email and its end, or none, and that
  /// plan as the R shows it, as Ruddr's cloud last read it. It ends as the
  /// app that watches is unpaired (S574).
  Stream<RuddrAccount> watch(Session session) async* {
    await RuddrServices.ownerVoice.check(session);
    final account = RuddrServices.account;
    yield* switch (RuddrServices.pairingIfSet) {
      final pairing? => pairing.whilePaired(session, account.watch),
      null => account.watch(),
    };
  }

  /// Starts signing the machine in: the link for the app to open in your
  /// browser and show to copy. With [plan] and [cycle], as the paywall's
  /// Start asks, the site goes on from your account to that plan's
  /// checkout, which the server looks for once signed in, until your
  /// account holds a plan (A438); without, it's a plain sign-in. The server collects the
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
  /// its credential and what its account holds, even when the cloud can't be
  /// reached.
  Future<void> signOut(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.signOut);

  /// Reads your account again, as the R opens: [watch] tells what it holds and
  /// its plan once read, and all the server does by the plan goes by it from
  /// then on (S891). While a sign-in is under way, or a checkout looked for,
  /// Ruddr's cloud is asked of it at once. Nothing happens while the machine
  /// is signed out; a read that failed leaves all as it was.
  ///
  /// [atFront], as Ruddr comes to the front, it's read only while a sign-in or
  /// a checkout is waited for (S784), or no plan is held, once a minute at
  /// most: one that comes sooner is read then. Null, or false, as the R opens
  /// and from an app before S891, which asks at the front only for what's
  /// waited for.
  Future<void> readPlan(Session session, {bool? atFront}) {
    final account = RuddrServices.account;
    return RuddrServices.ownerVoice.speak(
      session,
      atFront ?? false ? account.cameToFront : account.readPlan,
    );
  }

  /// Anywhere's price by the month, as ruddr.sh sells it, for the offer in
  /// the R (A438; payments.md, The paywall): read from Ruddr's cloud, which
  /// takes no account, as the R opens, and kept for a while. None when the
  /// cloud couldn't be reached and none was read before.
  Future<RuddrPrice?> price(Session session) =>
      RuddrServices.ownerVoice.speak(session, RuddrServices.account.price);

  /// A link that opens the site's [page] once, signed in as your account:
  /// your plan's page, for Manage your plan and Update card, its fragment
  /// carrying what you've built here after its own part, for Cancel's
  /// lines ([BuiltHere]); or the checkout, for [plan] each [cycle], for
  /// Start and Renew, with nothing more, which the server then looks for
  /// until your account holds a plan (A438).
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
