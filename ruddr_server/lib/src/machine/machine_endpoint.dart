import 'dart:async';

import 'package:serverpod/serverpod.dart';

import '../generated/protocol.dart';
import '../refusals.dart';
import '../services.dart';
import '../pairing/pairing.dart' show Pairing;
import 'core_start.dart';

/// The machine and each vendor's remaining (SPEC §23), for the status bar
/// and the Machine and Providers panels.
class MachineEndpoint extends Endpoint {
  /// Yours alone (S446; SPEC §15): every call and stream takes a paired
  /// app's token, as Serverpod's dispatch checks it.
  @override
  Set<Scope> get requiredScopes => {Pairing.owner};

  /// The whole machine now, then at each change: Windows' CPU, RAM and C:,
  /// WSL's use, who holds the memory and the CPU (S143), the machine's
  /// head, and each vendor's windows.
  Stream<MachineEvent> watch(Session session) {
    // Every app watches its machine, and the CLI never does: an app came,
    // so the work a late start holds starts now (S278).
    RuddrServices.lateStart?.appConnected();
    return RuddrServices.machine.watch();
  }

  /// Starts hc's core when none answers (S232; startup.md, The server
  /// starts hc's default core), as the foot's "start it" asks, for the
  /// owner alone: hc's own start of its default core, in your login shell
  /// with a clean environment, where your systemd user manager answers. A
  /// core that answers is left as it is. Returns once one answers, as
  /// [watch]'s `coreAnswers` then tells.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `unavailable` when no core was started, in its words.
  Future<void> startCore(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        try {
          await RuddrServices.core.start();
        } on CoreStartException catch (error) {
          throw refusal(
            AgentErrorKind.unavailable,
            error.message,
            says: error.says,
          );
        }
      });

  /// Adds [what] to this machine with its maker's own installer (S580;
  /// startup.md, The first minutes), hc or an agent's own program, by its
  /// name as [watch]'s `missing` names it, or tries again after one failed,
  /// for the owner alone, from the computer's app: as you, in your login
  /// shell, with no sudo, one at a time. Returns as its installer starts;
  /// [watch]'s `adding` tells the rest, and `missing` loses it once it's
  /// found, with no restart.
  ///
  /// Throws [AgentException]: `unauthorized` for an agent's process and a
  /// phone's app; `invalid`, in words, for anything else, one here
  /// already, one with no installer for this system, and while another
  /// add runs.
  Future<void> add(Session session, String what) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await _atDesk(session);
        await RuddrServices.adds.add(what);
      });

  /// Starts [agent]'s own sign-in (S580; startup.md, The first minutes:
  /// "you sign in with your own plan"), the login it keeps for itself, by
  /// its program's own login in a terminal no view shows, for the owner
  /// alone, from the computer's app: [way] names its kind of account, one
  /// of [watch]'s `signInWays` for an agent with more than one. Returns
  /// the address of its maker's page, for the app to open in your
  /// browser; null when the agent opened it itself, as Codex does on a
  /// Mac. [watch]'s `signingIn` says it waits, and `signedOut` loses the
  /// agent once its login reads in. Ruddr reads, copies and logs no
  /// credential of it.
  ///
  /// Throws [AgentException]: `unauthorized` for an agent's process and a
  /// phone's app; `invalid`, in words, for an agent Ruddr can't sign in so,
  /// one not here, one signed in already, a way it doesn't take or none
  /// for one with more than one, and while another sign-in waits;
  /// `unavailable` while hc isn't connected, and when no page came, in
  /// words that name the command to run in a terminal of yours.
  Future<String?> signInAgent(
    Session session,
    AgentKind agent, {
    String? way,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    await _atDesk(session);
    return RuddrServices.signIns.signInOwn(agent, way: way);
  });

  /// Stops the agent's own sign-in under way (S580; [signInAgent]), as its
  /// Cancel does, for the owner alone, from the computer's app: its
  /// terminal stopped, and no file of its left. Nothing when none waits.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  Future<void> cancelAgentSignIn(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await _atDesk(session);
        await RuddrServices.signIns.cancelOwn();
      });

  /// Looks again for the agents' own programs on this machine (S864;
  /// startup.md, The first minutes), as the app asks while its first minutes
  /// stand on an agent, and as New chat opens: one you installed yourself, or
  /// removed, is told at once, in [watch]'s `missing` and in the agents each
  /// list holds. It asks for a few files, and starts none of them. Returns
  /// once it looked.
  Future<void> lookForAgents(Session session) => RuddrServices.adds.look();

  /// Asks [agent] again now whether its own login is in (S864), as Try again
  /// does where it didn't say: [watch]'s `signIns` then tells. Returns once
  /// it answered, or couldn't.
  Future<void> readAgentSignIn(Session session, AgentKind agent) =>
      RuddrServices.signIns.readOwn(only: [agent]);

  /// Refuses [session]'s call from a phone's app (S580), in [words]: what's
  /// added to this machine, and its agents' own sign-ins, are the computer's
  /// app's.
  static Future<void> _atDesk(Session session, {String? words}) async {
    if (await RuddrServices.pairingIfSet?.fromPhone(session) ?? false) {
      throw AgentException(
        kind: AgentErrorKind.unauthorized,
        message:
            words ??
            'programs are added, and agents signed in, on $yourPc itself',
      );
    }
  }

  /// What a phone's app is told of a call that says what the computer does (S892).
  static String get _ofThisPc => 'what $yourPc does, its own app says';

  /// Names this PC [name] as a phone calls it (S448; phone.md, On your own
  /// Wi-Fi), for the owner alone, in the settings file; an empty one goes
  /// back to its own name, its host's. [watch]'s `name` tells it. Returns
  /// its name now.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `unavailable` when the settings file can't keep it.
  Future<String?> rename(Session session, String name) =>
      RuddrServices.ownerVoice.speak(
        session,
        () => RuddrServices.machine.rename(name),
      );

  /// Picks when this computer is kept awake (S892; machine.md, Awake while
  /// your agents work), for the owner alone, from any app of theirs, kept in
  /// the settings file. Returns once it's kept; [watch]'s `awake` tells it.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, `invalid`
  /// for a pick this server doesn't know, and `unavailable` when the settings
  /// file can't keep it.
  Future<void> setAwakePick(Session session, AwakePick pick) => RuddrServices
      .ownerVoice
      .speak(session, () => RuddrServices.awake.setPick(pick));

  /// What the app of a computer that Ruddr's server can't hold awake itself,
  /// as Windows around its WSL, says of its own hold (S892): one at once, as
  /// [watch]'s `awake.wanted` has it, and one at each change, for as long as
  /// the app is there. The end of [says], as the app quits or falls, lets go
  /// for it alone: another one, up already as this one is replaced, holds on
  /// by its own. Gives one true as it hears the first word, and nothing after
  /// it, open for as long as [says] is, so that the app opens it again as its
  /// other streams.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  Stream<bool> awakeHeld(Session session, Stream<AwakeHeld> says) async* {
    await RuddrServices.ownerVoice.check(session);
    await _atDesk(session, words: _ofThisPc);
    yield* RuddrServices.awake.heldBy(says);
  }

  /// Says that this computer goes to sleep now (S892; loading.md, Your
  /// computer asleep), as its system tells its app: each phone hears it, on
  /// [watch] and by a push. Returns once that word is out, within 2 s at
  /// most, what couldn't leave by then left; the computer never waits for a
  /// phone's answer.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  Future<void> goesToSleep(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await _atDesk(session, words: _ofThisPc);
        await RuddrServices.awake.goesToSleep();
      });

  /// Says that this computer woke, or didn't sleep after [goesToSleep]
  /// (S892): [watch] goes on with its readings. The server finds it out by
  /// itself too, some seconds later.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process and a
  /// phone's app.
  Future<void> wokeUp(Session session) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await _atDesk(session, words: _ofThisPc);
        RuddrServices.awake.wokeUp();
      });

  /// Restarts the server from the Mac app's binary, as an app newer than
  /// the server it carries asks once as it starts (S309; AppRestart), for
  /// the owner alone: the server the app carries stops as a planned stop
  /// does, [watch] telling it's restarting, and its LaunchAgent starts it
  /// again from the app's binary. Returns whether it restarts: any other
  /// server, whose binary isn't the app's, keeps running.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process.
  Future<bool> restart(Session session) => RuddrServices.ownerVoice.speak(
    session,
    () async => RuddrServices.appRestart?.ask() ?? false,
  );

  /// Where the disk goes, by project (S144): the last reading, first, with
  /// a walk at once when there's none or it's over ten minutes old, as
  /// when Disk opens; then each new reading.
  Stream<DiskEvent> watchDisk(Session session) => RuddrServices.disk.watch();

  /// Measures the disk now, as ↻ asks: the reading comes on [watchDisk].
  Future<void> measureDisk(Session session) async {
    unawaited(RuddrServices.disk.measure());
  }

  /// Starts the PowerShell loop that reads Windows' figures again once it
  /// stopped (S270; platform.md, Windows with WSL), as the machine bar's
  /// start asks: [watch]'s `windowsStopped` goes, and its figures come with
  /// its lines. One that couldn't run, as with Windows' drive missing when
  /// the server started, is looked for again first (S287); while it still
  /// can't run, `windowsStopped` says why. A loop that runs is left as it
  /// is.
  Future<void> startLoop(Session session) => RuddrServices.machine.startLoop();

  /// Reads each vendor's account now, as Providers opens (S145): what it
  /// reads comes through [watch]. Returns once both are read or failed.
  Future<void> readProviders(Session session) =>
      RuddrServices.machine.readProviders();

  /// Adds Claude's subscription [name] (S203; subscriptions.md, Add a
  /// subscription), of [token], what `claude setup-token` printed as you
  /// signed in as its account, for the owner alone: checked by one turn
  /// of Haiku's under it, kept by the server alone, never sent back, and
  /// given to the chats that run on it as their processes start, on
  /// [plan] (S222). None leaves its plan unset, as an app from before
  /// S222 adds one, and the server asks it once a chat on it reads its
  /// windows. Providers tells it through [watch].
  ///
  /// Returns what it kept, its id, its name and its plan, within 15 s,
  /// less than a call waits (S779): with no answer of Claude's by then,
  /// it's kept unconfirmed, since when in `unconfirmedSince`, and Claude is
  /// asked on. The same call again meanwhile adds nothing more, and is
  /// answered as the first.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `invalid` for no name, Main's or one taken, no token, or a token
  /// Claude refused, with its status.
  Future<ProviderSubscription> keepSubscription(
    Session session,
    String name,
    String token, {
    SubscriptionPlan? plan,
  }) => RuddrServices.ownerVoice.speak(session, () async {
    final kept = await RuddrServices.subscriptions.add(name, token, plan: plan);
    return ProviderSubscription(
      id: kept.id,
      name: kept.name,
      plan: kept.plan,
      tokenEndsAt: kept.tokenEndsAt,
      unconfirmedSince: kept.unconfirmedSince,
    );
  });

  /// [keepSubscription], telling nothing of what it kept: kept as the last
  /// release's app calls it, as the wire only grows (startup.md).
  Future<void> addSubscription(
    Session session,
    String name,
    String token, {
    SubscriptionPlan? plan,
  }) async {
    await keepSubscription(session, name, token, plan: plan);
  }

  /// Signs a new subscription of [agent]'s in from Ruddr (S351;
  /// subscriptions.md, One machine for every agent, and Grok's
  /// subscriptions), for the owner alone: for an agent whose subscriptions
  /// are login files, as Grok's, its login (`grok login --device-auth`)
  /// runs in a terminal of the server's, its variable (`GROK_AUTH_PATH`)
  /// naming a new login file in a folder of its own, readable by you
  /// alone. This streams that terminal as `agents.sizedTerminal` streams a
  /// chat's, sized by [view] and typed into from it: its size, its output,
  /// and its end once its program ends.
  ///
  /// The sign-in ends when its program ends, as once you signed in, or
  /// when the stream is cancelled, as its view closing does: its terminal
  /// is stopped, and the subscription is kept, with its file, once its
  /// program reads the file logged in (`grok whoami`), named by the
  /// account it reads, its email (S411; grok-subs/p2 A). The stream ends
  /// then, done once it's kept, and with [AgentException] `invalid` when
  /// it didn't sign in, or signed in as an account kept already: nothing
  /// is kept, and no file stays.
  ///
  /// Fails before any terminal opens with [AgentException]: `unauthorized`
  /// for an agent's process; `invalid` for an agent Ruddr can't sign in,
  /// or one signing in already; `unavailable` while hc isn't connected.
  Stream<TerminalEvent> signInSubscription(
    Session session,
    AgentKind agent,
    Stream<TerminalView> view,
  ) async* {
    await RuddrServices.ownerVoice.check(session);
    yield* RuddrServices.signIns.signIn(agent, view);
  }

  /// Sets Claude's subscription [id]'s plan to [plan] (S222), as its row
  /// changes it, for the owner alone: the server's question of its plan,
  /// if one is open, is withdrawn. Main's plan is its login's, and no row
  /// sets it. Providers tells it through [watch].
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `notFound` for no such subscription.
  Future<void> setSubscriptionPlan(
    Session session,
    int id,
    SubscriptionPlan plan,
  ) => RuddrServices.ownerVoice.speak(session, () async {
    await RuddrServices.planQuestions.setPlan(id, plan);
  });

  /// Removes subscription [id] (S203), whichever agent's (S319), for the
  /// owner alone: its credential goes, a token, or a login file, signed
  /// out first (S411), with its folder; its chats launch on Main from
  /// their next launch, and those running keep their process until then.
  ///
  /// One Claude refused after it was added (S779;
  /// ProviderReading.refusedSubscriptions) is gone already, and Providers
  /// stops telling it.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process, and
  /// `notFound` for no such subscription.
  Future<void> removeSubscription(Session session, int id) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.subscriptions.remove(id);
      });

  /// Reset now (S145, S180; machine.md, Providers): has [agent] use one of
  /// its account's resets, as Codex can (AgentCan.resets), for the owner
  /// alone, then reads the account again, as [watch] then tells.
  ///
  /// Throws [AgentException] `unauthorized` for an agent's process,
  /// `invalid` when the account holds no reset or has no window to reset,
  /// so none was used, or the agent has no resets, and `unavailable` when
  /// its program fails.
  Future<void> resetUsage(Session session, AgentKind agent) =>
      RuddrServices.ownerVoice.speak(session, () async {
        await RuddrServices.machine.resetUsage(agent);
      });
}
