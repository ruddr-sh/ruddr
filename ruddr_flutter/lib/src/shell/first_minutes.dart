import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/refusal_words.dart' show sentenceOf;
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/machine.dart';
import '../model/pairing.dart';
import '../model/phone_platform.dart';
import '../phone/pair_with_pc.dart' show tryDemoProvider;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/touch_target.dart';
import '../widgets/view_swap.dart';
import 'bring_in.dart';
import 'changes_state.dart';
import 'chat_area.dart' show viewRise;
import 'copy_button.dart' show copiedFor;
import 'mac_install.dart';
import 'machine_state.dart';
import 'message_text.dart' show launchLinkProvider;
import 'new_chat.dart';
import 'on_its_way.dart';
import 'open_chat.dart';
import 'out_of_reach.dart' show serverReachProvider;
import 'pairing_state.dart';
import 'rail_state.dart';
import 'roles_view.dart';
import 'startup.dart';
import 'wsl_set_up.dart';

// The first minutes (startup.md, *The first minutes*; release/p2 B; design
// page 104, *The first minutes*): one thing at a time, in the chat's place,
// over a line of what's done and what's next: WSL on Windows, Ruddr, An
// agent and Your first chat. A PC with no WSL has it put in behind one
// permission of Windows' ([WslSetUp]; A465). Ruddr's server and hc go in by
// themselves, named only when one fails; an agent goes in from one of four
// tiles, then signs in in your browser; then a new chat on it opens by
// itself, or your running agents, as a first start shows them. What's there
// already is passed by itself, and an agent found signed out is a start,
// not a rule: Another agent brings the four tiles (L559). On a Mac, opened
// from anywhere but Applications, Ruddr offers to install itself there before
// any of it (A408; page 107, *A Mac's first open*).

/// A stop on the line, in its words.
enum FirstStop {
  /// WSL, on Windows alone: done where it's here already.
  wsl('WSL'),

  /// Ruddr's server, and hc with its core.
  ruddr('Ruddr'),

  /// An agent of yours, in and signed in.
  agent('An agent'),

  /// The chat it ends on.
  firstChat('Your first chat');

  const FirstStop(this.words);

  final String words;
}

/// What a stop shows over the line: one sentence, at most one thing to do.
sealed class FirstStep {
  const FirstStep();
}

/// Ruddr offers to install itself in Applications, on a Mac, before
/// anything else: Install, [installing] once pressed, or why it [failed].
final class InstallRuddr extends FirstStep {
  const InstallRuddr({this.installing = false, this.failed});

  final bool installing;
  final String? failed;

  @override
  bool operator ==(Object other) =>
      other is InstallRuddr &&
      other.installing == installing &&
      other.failed == failed;

  @override
  int get hashCode => Object.hash(installing, failed);
}

/// WSL goes in, at [at], whose own words it shows.
final class WslGoingIn extends FirstStep {
  const WslGoingIn(this.at);

  final WslStopped at;

  @override
  bool operator ==(Object other) => other is WslGoingIn && other.at == at;

  @override
  int get hashCode => at.hashCode;
}

/// Ruddr's server is set up, then hc goes in and its core starts, with
/// nothing to press.
final class RuddrSettingUp extends FirstStep {
  const RuddrSettingUp();
}

/// This computer's keyring is locked, and asks for its password, before the
/// app knows whether it's paired (A542): it waits for your answer there.
final class KeyringAsks extends FirstStep {
  const KeyringAsks();
}

/// Another app holds this computer's pairing, as after Ruddr is put in again
/// on it (A537): Pair this app pairs this one in its place, [pairing] once
/// pressed, or says why the server [refused] it, and the chats that were
/// there come.
final class PairRuddr extends FirstStep {
  const PairRuddr({this.pairing = false, this.refused});

  final bool pairing;
  final String? refused;

  @override
  bool operator ==(Object other) =>
      other is PairRuddr &&
      other.pairing == pairing &&
      other.refused == refused;

  @override
  int get hashCode => Object.hash(pairing, refused);
}

/// What of Ruddr's stop failed: WSL's start, as a first start makes it
/// (A459), the server's set-up, hc's install, or its core's start.
enum RuddrFailure { wsl, server, hc, core }

/// Ruddr's stop failed at [what], in its own [words]: Try again.
final class RuddrFailed extends FirstStep {
  const RuddrFailed(this.what, [this.words]);

  final RuddrFailure what;
  final String? words;

  /// Its sentence, and after it why, where it has some words: hc's core that
  /// didn't answer in its time has none, nor does one a server from before
  /// L554 couldn't start. The core's stand alone, as they say that hc didn't
  /// start (S839).
  String get sentence {
    final failed = switch (what) {
      RuddrFailure.wsl => "WSL couldn't start",
      RuddrFailure.server => "Ruddr's server couldn't be installed",
      RuddrFailure.hc => "hc couldn't be installed",
      RuddrFailure.core => "hc's core couldn't start",
    };
    return switch (words) {
      null => '$failed.',
      final why when what == RuddrFailure.core => sentenceOf(why),
      final why => '$failed · ${sentenceOf(why)}',
    };
  }

  @override
  bool operator ==(Object other) =>
      other is RuddrFailed && other.what == what && other.words == words;

  @override
  int get hashCode => Object.hash(what, words);
}

/// One of the agents to pick, as the registry describes it, with the name
/// of its command's gap, which [Backend.addToMachine] adds; null for one
/// that's here already, signed out, whose sign-in it goes to (L559).
typedef AgentTile = ({AgentDescriptor agent, String? what});

/// Which agent do you use: a tile for each the registry lists, with none
/// here, or once you pressed Another agent (L559); the one [installing] at
/// work, or the one that [failed], with its installer's words.
final class AgentPick extends FirstStep {
  const AgentPick(this.tiles, {this.installing, this.failed});

  final List<AgentTile> tiles;
  final AgentKind? installing;
  final ({AgentKind agent, String words})? failed;

  @override
  bool operator ==(Object other) =>
      other is AgentPick &&
      listEquals(other.tiles, tiles) &&
      other.installing == installing &&
      other.failed == failed;

  @override
  int get hashCode => Object.hash(Object.hashAll(tiles), installing, failed);
}

/// Sign in to [agent], in your browser: [waiting] there, or [refused], in
/// the server's words.
final class AgentSignIn extends FirstStep {
  const AgentSignIn(
    this.agent, {
    this.ways = const [],
    this.waiting = false,
    this.refused,
  });

  final AgentDescriptor agent;
  final List<AgentSignInWay> ways;
  final bool waiting;
  final String? refused;

  @override
  bool operator ==(Object other) =>
      other is AgentSignIn &&
      other.agent == agent &&
      listEquals(other.ways, ways) &&
      other.waiting == waiting &&
      other.refused == refused;

  @override
  int get hashCode =>
      Object.hash(agent, Object.hashAll(ways), waiting, refused);
}

/// [agent], which is here, didn't say whether you're signed in, for [why], in
/// the server's words (S864): Try again asks it once more, [asking] while it
/// does.
final class AgentUnread extends FirstStep {
  const AgentUnread(this.agent, this.why, {this.asking = false});

  final AgentDescriptor agent;
  final String why;
  final bool asking;

  @override
  bool operator ==(Object other) =>
      other is AgentUnread &&
      other.agent == agent &&
      other.why == why &&
      other.asking == asking;

  @override
  int get hashCode => Object.hash(agent, why, asking);
}

/// Where a first start stands: its line's [stops], the one it's [at], its
/// work there [underWay], and what that stop shows, [step].
@immutable
final class FirstMinutes {
  const FirstMinutes({
    required this.stops,
    required this.at,
    required this.step,
    this.underWay = false,
  });

  final List<FirstStop> stops;
  final FirstStop at;
  final FirstStep step;
  final bool underWay;

  /// How far its line fills, in stops from the first: to the one it's at,
  /// and halfway on to the next while its work there is under way.
  double get filled => stops.indexOf(at) + (underWay ? .5 : 0);

  @override
  bool operator ==(Object other) =>
      other is FirstMinutes &&
      listEquals(other.stops, stops) &&
      other.at == at &&
      other.step == step &&
      other.underWay == underWay;

  @override
  int get hashCode => Object.hash(Object.hashAll(stops), at, step, underWay);
}

/// Where this window's first start stands (startup.md, *The first
/// minutes*); null while none shows. Worked out from what the app knows,
/// the startup's state, the machine's reading and the chats, it keeps
/// nothing of its own but what you pressed:
///
/// - **Before anything else,** a Mac's Ruddr opened from anywhere but
///   Applications offers to install itself there ([installOfferProvider]),
///   whatever its server says: it goes on from Applications.
/// - **While WSL has yet to go in,** it shows on every start, since nothing
///   else can come before it, and one closed there comes back to it (A465).
/// - **Before the server answers,** it shows only where none has answered here
///   yet ([KnownChanges.awaitsServer]; A523), or goes on from WSL's stop: a
///   start whose set-up failed comes back to it, and a later one with a slow
///   server never flashes it.
/// - **Once it answers,** it shows while the server holds no chat and a
///   stop isn't done: hc missing, or no agent signed in. Someone who closed
///   Ruddr halfway comes back to the stop they left. A server whose
///   reading tells no agents' logins, from before S580, shows none of it.
/// - **Once it's done, it goes on by itself,** from a view that showed: to
///   your running agents, as a first start does (agents.md), or else to a
///   new chat on the agent you picked. A later start that shows none goes on
///   there too while the server holds no chat (L633), but where the last
///   window had a chat or a project's view open.
final firstMinutesProvider = NotifierProvider<FirstMinutesState, FirstMinutes?>(
  FirstMinutesState.new,
);

/// Whether all that a first start's minutes read is known, so that ones not
/// shown now never show this run, and they've gone on to what comes after
/// them.
final firstMinutesKnownProvider = Provider<bool>((ref) {
  final settled = FirstMinutesState._settled(
    ref.watch(machineProvider).value,
    ref.watch(chatsProvider).value,
    ref.watch(agentsProvider).value,
  );
  if (!settled) return false;
  // Read once it's worked out with the same, which starts its going on.
  ref.watch(firstMinutesProvider);
  final goesOn = ref.read(firstMinutesProvider.notifier)._goesOn;
  if (goesOn == null) return true;
  unawaited(
    goesOn.whenComplete(() {
      if (ref.mounted) ref.invalidateSelf();
    }),
  );
  return false;
});

class FirstMinutesState extends Notifier<FirstMinutes?> {
  /// Whether it showed this run, which it goes on from by itself once done.
  var _showed = false;

  /// Whether it showed Pair this app this run (A537).
  var _paired = false;

  /// Whether it's over for this run: gone on from, or, as what it reads
  /// was all known, never to show.
  var _over = false;

  /// Its going on to what comes after it ([_goOn]), under way; null before
  /// and since.
  Future<void>? _goesOn;

  /// Whether Ruddr installs itself, from Install until this one ends; and
  /// why it couldn't, until it's tried again.
  var _installing = false;
  String? _notInstalled;

  /// The agent you picked from the tiles, until you press Another agent;
  /// and whether you pressed it, which has the tiles stand, over an agent
  /// found signed out too, until the one you pick from them is here (L559).
  AgentKind? _picked;
  var _another = false;

  /// What you asked to add, until the server's reading has it under way or
  /// the server refuses it; and an add whose ask the server refused, in its
  /// words, until another is asked.
  String? _adding;
  ({String what, String words})? _addRefused;

  /// The server's failed add you asked again past, which stands no more
  /// while the server tells it still.
  MachineAdding? _retried;

  /// The sign-in asked last, until the server refuses it, ends it, or
  /// Cancel lets it go; whether the server's reading said it waits in your
  /// browser since; whether Cancel was pressed since; and its refusal, in
  /// the server's words.
  Object? _asking;
  var _sawWaiting = false;
  var _cancelled = false;
  String? _refused;

  /// The Cancel the server is still ending, its sign-in's terminal
  /// stopping: a sign-in asked meanwhile is asked once it's ended, as the
  /// server refuses another while one waits (A459).
  Future<void>? _cancelling;

  /// The agent asked again whether you're signed in (S864), until it
  /// answered, or couldn't.
  AgentKind? _askedAgain;

  /// The agent whose sign-in Cancel stopped, while it may still read as
  /// waiting: until a reading of the server's says it doesn't, or the
  /// server answers the sign-in asked after it. What the server says of it
  /// meanwhile is of the one cancelled, never of the one asked since
  /// (A459), whichever agent's stop you went to meanwhile (L559).
  AgentKind? _cancelledReads;

  @override
  FirstMinutes? build() {
    // A phone pairs with a PC, which has had its own.
    if (isPhone(defaultTargetPlatform)) return null;
    if (ref.watch(installOfferProvider) != null) {
      return FirstMinutes(
        stops: _stops,
        at: FirstStop.ruddr,
        step: InstallRuddr(installing: _installing, failed: _notInstalled),
        underWay: _installing,
      );
    }
    final known = ref.watch(changesAtStartProvider);
    final machine = ref.watch(machineProvider).value;
    final chats = ref.watch(chatsProvider).value;
    final startup = ref.watch(startupProvider);
    final agents = ref.watch(agentsProvider).value;
    if (startup case StartupWslSetUp(:final at)) {
      _showed = true;
      return FirstMinutes(
        stops: _stops,
        at: FirstStop.wsl,
        step: WslGoingIn(at),
        underWay: at.stop.begun,
      );
    }
    if (_over) return null;
    // A failed add asked again stands no more once the server tells
    // another add: one under way, done, or another attempt's failure, in
    // the same words too (A459).
    if (_retried != null && machine?.adding != _retried) _retried = null;
    // What you asked to add is the server's to tell once its reading has
    // it, under way or failed, never while it still tells the failure
    // before it (A459): an add a restart dropped leaves its tile free. One
    // whose gap is gone, with no add of it told, ended, as one that went
    // in before a reading told it (A459, round 1).
    if (_adding case final what?
        when machine != null &&
            machine.adding?.what != what &&
            !machine.missing.any((gap) => gap.what == what)) {
      _adding = null;
    }
    if (machine?.adding case MachineAdding(
      :final what,
      :final failed,
    ) when what == _adding && (failed == null || machine?.adding != _retried)) {
      _adding = null;
    }
    final shown = _shown(
      awaitsServer: known.awaitsServer,
      pairs: _pairs(),
      locked: ref.watch(appPairingProvider) == AppPairing.locked,
      machine: machine,
      chats: chats,
      startup: startup,
      agents: agents,
    );
    if (shown != null) {
      _showed = true;
      if (shown.step is PairRuddr) _paired = true;
    } else if (_settled(machine, chats, agents)) {
      _over = true;
      ref.read(startupProvider.notifier).firstMinutesOver();
      // A server that tells no logins leaves the start as it was before, and
      // one paired by Pair this app opens on the chats it went on with
      // (A537).
      final onChats = _paired && (chats?.isNotEmpty ?? false);
      final goesOn = _showed ? !onChats : _opensNew(chats);
      if (machine?.signedOut != null && goesOn) {
        _goesOn = Future.microtask(_goOn).whenComplete(() => _goesOn = null);
      }
    }
    return shown;
  }

  /// Whether a start that showed none goes on as one that did: the server
  /// holds no chat among [chats], and the last window left neither a chat
  /// nor a project's view open (L633).
  bool _opensNew(List<Chat>? chats) =>
      chats != null &&
      chats.isEmpty &&
      ref.read(startChatProvider) == null &&
      ref.read(startRailProvider).page == null;

  /// Whether what it reads is all known, the server's reading, its chats
  /// and the registry's agents, so that one not shown now never shows this
  /// run.
  static bool _settled(Machine? machine, List<Chat>? chats, Agents? agents) =>
      machine != null &&
      (machine.signedOut == null || (chats != null && agents != null));

  /// The line's stops: WSL's on Windows alone.
  static List<FirstStop> get _stops => [
    if (defaultTargetPlatform == TargetPlatform.windows) FirstStop.wsl,
    FirstStop.ruddr,
    FirstStop.agent,
    FirstStop.firstChat,
  ];

  /// What Ruddr's stop shows while its server answers and another app holds
  /// this computer's pairing (A537); null while none does.
  PairRuddr? _pairs() {
    final held = ref.watch(appPairingProvider) == AppPairing.heldHere;
    final pressed = ref.watch(pairHereProvider);
    if (!held || ref.watch(serverReachProvider.select((it) => it.lost))) {
      return null;
    }
    return switch (pressed) {
      null => const PairRuddr(),
      (refused: null) => const PairRuddr(pairing: true),
      (:final refused) => PairRuddr(refused: refused),
    };
  }

  FirstMinutes? _shown({
    required bool awaitsServer,
    required PairRuddr? pairs,
    required bool locked,
    required Machine? machine,
    required List<Chat>? chats,
    required Startup startup,
    required Agents? agents,
  }) {
    final stops = _stops;
    FirstMinutes ruddr() {
      final failed = _ruddrFailed(machine, startup);
      return FirstMinutes(
        stops: stops,
        at: FirstStop.ruddr,
        step: failed ?? const RuddrSettingUp(),
        underWay: failed == null,
      );
    }

    // The server answers, and tells an app that isn't paired nothing more;
    // nor does one that waits for its keyring ask it.
    if (locked ? const KeyringAsks() : pairs case final step?
        when machine == null) {
      final stands = ref.read(startupProvider.notifier).firstMinutes;
      return awaitsServer || _showed || stands
          ? FirstMinutes(
              stops: stops,
              at: FirstStop.ruddr,
              step: step,
              underWay: pairs?.pairing ?? false,
            )
          : null;
    }
    if (machine == null) {
      final stands = ref.read(startupProvider.notifier).firstMinutes;
      return awaitsServer || _showed || stands ? ruddr() : null;
    }
    final signedOut = machine.signedOut;
    if (signedOut == null) return null;
    if (chats == null || agents == null) return _showed ? ruddr() : null;
    if (chats.isNotEmpty) return null;
    final kinds = agents.kinds;
    final here = [
      for (final kind in kinds)
        if (machine.gapOf(kind) == null) kind,
    ];
    // Ruddr's stop stands while hc is missing, or goes in still, or the
    // startup works at it, its core's start too, before an agent signed in
    // passes the rest.
    if (machine.hcGap != null ||
        _addsHc(machine) ||
        _ruddrAtWork(startup) ||
        machine.coreAnswers == false) {
      return ruddr();
    }
    if (here.any(machine.signedInTo)) return null;
    // One just found here says whether it's in within moments: until then
    // what showed stands.
    final signingOn = [
      for (final kind in here)
        if (signedOut.contains(kind) || machine.unreadOf(kind)?.why != null)
          kind,
    ];
    final pickedHere = signingOn.contains(_picked);
    if (signingOn.isNotEmpty && (pickedHere || !_another)) {
      final kind = pickedHere ? _picked! : signingOn.first;
      _signingInOn = kind;
      if (_cancelledReads case final cancelled?) {
        if (machine.signingIn != cancelled) _cancelledReads = null;
      } else if (machine.signingIn == kind) {
        _sawWaiting = true;
      } else if (_sawWaiting) {
        // The server ended the sign-in it waited on, the agent still
        // signed out: that ask is over, and Sign in asks afresh.
        _asking = null;
        _sawWaiting = false;
      }
      final waiting =
          !_cancelled &&
          (machine.signingIn == kind || (_asking != null && !_sawWaiting));
      // A sign-in is asked for only where the agent said you're out.
      if (machine.unreadOf(kind)?.why case final why? when !waiting) {
        final asking = _askedAgain == kind;
        return FirstMinutes(
          stops: stops,
          at: FirstStop.agent,
          step: AgentUnread(agents.of(kind), why, asking: asking),
          underWay: asking,
        );
      }
      return FirstMinutes(
        stops: stops,
        at: FirstStop.agent,
        step: AgentSignIn(
          agents.of(kind),
          ways: machine.waysOf(kind),
          waiting: waiting,
          refused: _refused,
        ),
        underWay: waiting,
      );
    }
    final tiles = [
      for (final kind in kinds)
        (agent: agents.of(kind), what: machine.gapOf(kind)?.what),
    ];
    final adding = machine.adding;
    final serverFailed = adding?.failed != null && adding != _retried;
    ({AgentKind agent, String words})? failed;
    AgentKind? installing;
    for (final tile in tiles) {
      if (tile.what == null) continue;
      if (_addRefused case (:final what, :final words) when what == tile.what) {
        failed = (agent: tile.agent.kind, words: words);
      } else if (serverFailed && adding!.what == tile.what) {
        failed = (agent: tile.agent.kind, words: adding.failed!);
      } else if ((adding?.what == tile.what && adding?.failed == null) ||
          _adding == tile.what) {
        installing = tile.agent.kind;
      }
    }
    return FirstMinutes(
      stops: stops,
      at: FirstStop.agent,
      step: AgentPick(tiles, installing: installing, failed: failed),
      underWay: installing != null,
    );
  }

  /// The agent its sign-in stop is on now.
  AgentKind? _signingInOn;

  /// Whether the startup works at Ruddr's stop still: WSL started, as a
  /// first start does (A459), its server set up, started, or its core
  /// started, or one of them failed.
  static bool _ruddrAtWork(Startup startup) => switch (startup) {
    StartupOnItsWay(
      step: StartStep.wsl || StartStep.setup || StartStep.server,
    ) =>
      true,
    StartupOnItsWay(step: StartStep.core) => true,
    StartupWslFailed() => true,
    StartupSetupFailed(update: false) => true,
    StartupCoreRefused() => true,
    _ => false,
  };

  /// Whether hc goes in still, as you asked or as the server reads it: an
  /// add under way, its core's start too.
  bool _addsHc(Machine machine) =>
      _adding == MachineGap.hc ||
      switch (machine.adding) {
        MachineAdding(what: MachineGap.hc, failed: null) => true,
        _ => false,
      };

  /// What of Ruddr's stop failed, and why: WSL's start, in its own words,
  /// the server's set-up, in install.sh's, hc's install, in its
  /// installer's, or its core's start, in the server's; none while nothing
  /// did. What Ruddr adds by itself is named only once it fails, and its
  /// button tries again (startup.md, *The first minutes*; A459).
  RuddrFailed? _ruddrFailed(Machine? machine, Startup startup) {
    if (startup case StartupWslFailed(:final why)) {
      return RuddrFailed(RuddrFailure.wsl, why);
    }
    if (startup case StartupSetupFailed(:final why, update: false)) {
      return RuddrFailed(RuddrFailure.server, why);
    }
    if (_addRefused case (
      :final what,
      :final words,
    ) when what == MachineGap.hc) {
      return RuddrFailed(RuddrFailure.hc, words);
    }
    if (machine?.adding case MachineAdding(
      what: MachineGap.hc,
      :final failed?,
    ) when machine?.adding != _retried) {
      return RuddrFailed(RuddrFailure.hc, failed);
    }
    if (startup case StartupCoreRefused(:final why)) {
      return RuddrFailed(RuddrFailure.core, why);
    }
    // hc here, its core not answering once the startup stopped waiting on
    // it, nor its add: one under way starts its core as it ends (A459). Its
    // reading says why, from a server that tells it (L554).
    if (machine != null &&
        machine.hcGap == null &&
        machine.coreAnswers == false &&
        startup is StartupIdle &&
        !_addsHc(machine)) {
      return RuddrFailed(RuddrFailure.core, machine.coreFailure);
    }
    return null;
  }

  /// Installs Ruddr, as Install or Try again asks: the one in Applications
  /// opens, and this one ends. One that can't says why.
  Future<void> install() async {
    final offer = ref.read(installOfferProvider);
    if (offer == null || _installing) return;
    _installing = true;
    _notInstalled = null;
    ref.invalidateSelf();
    try {
      await offer.install();
    } on NotInstalled catch (error) {
      if (!ref.mounted) return;
      _installing = false;
      _notInstalled = error.why;
      ref.invalidateSelf();
    }
  }

  /// Goes on with putting WSL in, as its stop's button asks.
  void goOnWithWsl() => ref.read(startupProvider.notifier).goOnWithWsl();

  /// Picks [kind] from the tiles, which adds it with its maker's
  /// installer, or goes to its sign-in, for one that's here (L559).
  void pick(AgentKind kind) {
    final machine = ref.read(machineProvider).value;
    if (machine == null) return;
    _picked = kind;
    if (machine.gapOf(kind) case final gap?) {
      unawaited(_add(gap.what));
    } else {
      ref.invalidateSelf();
    }
  }

  /// Brings the four tiles from a sign-in's stop, as with no agent here:
  /// what you picked is let go, and what a sign-in's refusal or an add's
  /// failure said before stands no more (L559).
  void another() {
    _another = true;
    _picked = null;
    _refused = null;
    _addRefused = null;
    if (ref.read(machineProvider).value?.adding case final adding?
        when adding.failed != null) {
      _retried = adding;
    }
    ref.invalidateSelf();
  }

  /// Tries again what failed: WSL's start, Ruddr's server's set-up, hc's
  /// install or its core's start, the agent's install, or asking it whether
  /// you're signed in.
  void tryAgain() {
    switch (state?.step) {
      case RuddrFailed(what: RuddrFailure.wsl):
        ref.read(startupProvider.notifier).startWsl();
      case RuddrFailed(what: RuddrFailure.server):
        ref.read(startupProvider.notifier).setUp();
      case RuddrFailed(what: RuddrFailure.hc):
        unawaited(_add(MachineGap.hc));
      case RuddrFailed(what: RuddrFailure.core):
        ref.read(startupProvider.notifier).startCore();
      case AgentPick(:final failed?, :final tiles):
        final tile = tiles.where((each) => each.agent.kind == failed.agent);
        if (tile.firstOrNull?.what case final what?) unawaited(_add(what));
      case AgentUnread(:final agent):
        unawaited(_askAgain(agent.kind));
      case _:
    }
  }

  /// Has the server ask [kind] again whether you're signed in, whose answer
  /// its reading tells; a press meanwhile asks nothing more. One that can't
  /// be asked leaves what it said standing.
  Future<void> _askAgain(AgentKind kind) async {
    if (_askedAgain != null) return;
    _askedAgain = kind;
    ref.invalidateSelf();
    try {
      await ref.read(backendProvider).readAgentSignIn(kind);
    } on Object {
      // Its reading's words stand.
    }
    if (!ref.mounted) return;
    _askedAgain = null;
    ref.invalidateSelf();
  }

  /// Asks the server to add [what]; one it refuses says so, in its words.
  Future<void> _add(String what) async {
    _retried = ref.read(machineProvider).value?.adding;
    _adding = what;
    _addRefused = null;
    ref.invalidateSelf();
    try {
      await ref.read(backendProvider).addToMachine(what);
    } on Object catch (error, stack) {
      if (!ref.mounted || _adding != what) return;
      _adding = null;
      _addRefused = (
        what: what,
        words: failureWords(error, stack, 'while adding $what'),
      );
      ref.invalidateSelf();
    }
  }

  /// Signs the agent its stop is on in, with the kind of account you chose,
  /// [way], for one that takes more than one: the server starts its own
  /// sign-in, once a Cancel before it has ended, and your browser opens at
  /// its maker's page, unless the agent opened it itself, or Cancel was
  /// pressed before the server answered. A press while one is asked asks
  /// nothing more.
  Future<void> signIn({String? way}) async {
    if (_asking != null) return;
    final kind = _signingInOn;
    if (kind == null) return;
    final asking = _asking = Object();
    _sawWaiting = false;
    _cancelled = false;
    _refused = null;
    ref.invalidateSelf();
    final open = ref.read(launchLinkProvider);
    try {
      await _cancelling;
      if (!ref.mounted || !identical(_asking, asking)) return;
      final link = await ref.read(backendProvider).signInAgent(kind, way: way);
      if (!ref.mounted || !identical(_asking, asking)) return;
      // From the server's answer, what it says waits is this one.
      _cancelledReads = null;
      _sawWaiting = ref.read(machineProvider).value?.signingIn == kind;
      if (link == null) return;
      await open(Uri.parse(link), mode: LaunchMode.externalApplication);
    } on Object catch (error, stack) {
      if (!ref.mounted || !identical(_asking, asking)) return;
      _asking = null;
      _refused = failureWords(error, stack, 'while signing an agent in');
      ref.invalidateSelf();
    }
  }

  /// Stops the sign-in under way, as Cancel does: Sign in comes back, and
  /// the one asked opens nothing as the server answers it.
  Future<void> cancelSignIn() async {
    _asking = null;
    _cancelled = true;
    _cancelledReads = _signingInOn;
    ref.invalidateSelf();
    final backend = ref.read(backendProvider);
    final cancelling = _cancelling = () async {
      try {
        await backend.cancelAgentSignIn();
      } on Object {
        // The server out of reach, which the bar's foot says.
      }
    }();
    await cancelling;
    if (identical(_cancelling, cancelling)) _cancelling = null;
  }

  /// Goes on from the view, once done: to your running agents, which Bring
  /// in's look at what runs now opens by itself, else to a new chat on the
  /// agent you picked, or on the first signed in; nothing when you opened
  /// something meanwhile. One the last window left open in a project waits
  /// for the server to list the projects, to start there again (L633).
  Future<void> _goOn() async {
    final place = ref.read(startNewChatProvider);
    if (place?.project != null) {
      // Projects that can't be read leave it in No project.
      await ref.read(projectsProvider.future).then((_) {}, onError: (_) {});
      if (!ref.mounted) return;
    }
    final opened = await ref.read(bringInProvider.notifier).look();
    if (!ref.mounted || opened || _elseOpen()) return;
    final machine = ref.read(machineProvider).value;
    final agents = ref.read(agentsProvider).value;
    // One not known to be in or out keeps its place, as it does wherever
    // nobody chose ([agentOn]).
    final runs = [
      for (final kind in agents?.kinds ?? const <AgentKind>[])
        if (machine?.gapOf(kind) == null &&
            !(machine?.signedOut?.contains(kind) ?? false))
          kind,
    ];
    final chats = ref.read(newChatProvider.notifier)..open(at: place);
    final kind = runs.contains(_picked) ? _picked : runs.firstOrNull;
    if (kind != null) chats.runOn(kind);
  }

  /// Whether a new chat, a chat, a project's view, Bring in or Roles and
  /// teams is open, which you opened meanwhile.
  bool _elseOpen() =>
      ref.read(newChatProvider) != null ||
      ref.read(openChatIdProvider) != null ||
      ref.read(openPageProvider) != null ||
      ref.read(bringInProvider) != null ||
      ref.read(rolesViewProvider) != null;
}

/// The first minutes in the chat's place (design page 104, *The first
/// minutes*): Ruddr's face, one sentence, at most one thing to do, and the
/// line under them, which stands in one place throughout as each stop's
/// words cross-fade over it (motion.md: another view fades in).
class FirstMinutesView extends HookConsumerWidget {
  const FirstMinutesView({super.key, required this.minutes});

  final FirstMinutes minutes;

  /// How far down the window's room its words start where there's room
  /// for them, giving way first where there isn't, how far over the
  /// window's foot its line stands (page 104's `.fs-c` and `.fs-p`), and
  /// how far in from the room's sides both stand.
  static const top = 176.0;
  static const lineFoot = 92.0;
  static const sides = 40.0;

  /// Try a demo's words, in each stop (A402).
  static const tryDemoLabel = 'Try a demo';

  /// How often the server looks again for the agents on this computer while a
  /// stop stands on one, as you may install yours yourself (S864).
  static const lookEvery = Duration(seconds: 3);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final onAgent = minutes.at == FirstStop.agent;
    useEffect(() {
      if (!onAgent) return null;
      final look = ref.read(agentLooksProvider);
      unawaited(look());
      return Timer.periodic(lookEvery, (_) => unawaited(look())).cancel;
    }, [onAgent]);
    final step = _keyOf(minutes.step);
    final last = useRef(step);
    final rise = useRef(0.0);
    if (step != last.value) {
      rise.value = _orderOf(step) < _orderOf(last.value) ? -viewRise : viewRise;
      last.value = step;
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          // The next step's words rise from below, an earlier one's come
          // down from above, as the last one's fade.
          child: ViewSwap(
            rise: rise.value,
            child: KeyedSubtree(
              key: ValueKey(step),
              child: _StepView(step: minutes.step),
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(sides, 24, sides, lineFoot),
          child: Center(child: FirstLine(minutes: minutes)),
        ),
      ],
    );
  }

  /// What tells one step's view from another's, which cross-fade: its kind,
  /// and the agent a sign-in names.
  static Object _keyOf(FirstStep step) => switch (step) {
    InstallRuddr() => #install,
    // The one that waits on Windows is the one before it, its button gone.
    WslGoingIn(:final at) => switch (at.stop) {
      WslStop.asking => WslStop.asked,
      WslStop.restarting => WslStop.restart,
      final stop => stop,
    },
    RuddrSettingUp() || RuddrFailed() => FirstStop.ruddr,
    KeyringAsks() => #locked,
    PairRuddr() => #pair,
    AgentPick() => FirstStop.agent,
    AgentSignIn(:final agent) => (FirstStop.agent, agent.kind),
    AgentUnread(:final agent) => (#unread, agent.kind),
  };

  /// Where a step's view, by [_keyOf], comes in a first start's order.
  static int _orderOf(Object step) => switch (step) {
    WslStop.asked ||
    WslStop.notAllowed ||
    WslStop.oldWindows ||
    WslStop.armProcessor => 0,
    WslStop() => 1,
    #locked => 2,
    FirstStop.ruddr => 3,
    #pair => 4,
    FirstStop.agent => 5,
    _ => 6,
  };
}

/// A stop's face, its words and what it offers to press.
class _StepView extends ConsumerWidget {
  const _StepView({required this.step});

  final FirstStep step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final first = ref.read(firstMinutesProvider.notifier);
    final tryDemo = ref.watch(tryDemoProvider);
    final windows = defaultTargetPlatform == TargetPlatform.windows;
    final (heading, sentence) = switch (step) {
      InstallRuddr(:final failed) => (
        'Install Ruddr',
        failed == null
            ? 'It goes into Applications and opens again from there.'
            : "Ruddr couldn't be installed · $failed",
      ),
      WslGoingIn(:final at) => (at.heading, at.sentence),
      RuddrSettingUp() => ('Setting up Ruddr', _ruddrSentence),
      final RuddrFailed failed => ('Setting up Ruddr', failed.sentence),
      KeyringAsks() => (lockedWords, lockedDetail),
      PairRuddr(:final refused) => (
        defaultTargetPlatform == TargetPlatform.macOS
            ? 'Ruddr is on this Mac already'
            : 'Ruddr is on this PC already',
        refused ?? 'Pair this app to open your chats.',
      ),
      AgentPick(failed: (:final agent, :final words)?, :final tiles) => (
        _pickHeading,
        "${tiles.firstWhere((tile) => tile.agent.kind == agent).agent.program} "
            "couldn't be installed · ${sentenceOf(words)}",
      ),
      AgentPick() => (
        _pickHeading,
        windows
            ? 'Ruddr installs it in WSL, and you sign in with your own plan.'
            : 'Ruddr installs it, and you sign in with your own plan.',
      ),
      AgentSignIn(:final agent, :final refused) => (
        'Sign in to ${agent.program}',
        refused ??
            "With your own plan, on its maker's page in your browser. Ruddr "
                'never sees your password.',
      ),
      AgentUnread(:final agent, :final why) => (
        agent.program,
        sentenceOf(
          "${agent.program} didn't say whether you're signed in: $why",
        ),
      ),
    };
    // Page 104's room over its words, which a short window's room takes
    // first, then a scroll, so that nothing it offers stands out of reach.
    return LayoutBuilder(
      builder: (context, room) => SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: FirstMinutesView.sides),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: room.maxHeight),
          child: IntrinsicHeight(
            child: _words(context, first, heading, sentence, tryDemo, ref),
          ),
        ),
      ),
    );
  }

  /// The step's face, its words and what it offers, under the room over
  /// them, which gives way first; Try a demo, [tryDemo], where the
  /// window's roots open it, last in its row of buttons, or in a row of
  /// its own under tiles and where there are none (page 104, A402).
  Widget _words(
    BuildContext context,
    FirstMinutesState first,
    String heading,
    String sentence,
    VoidCallback? tryDemo,
    WidgetRef ref,
  ) => Column(
    children: [
      Flexible(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxHeight: FirstMinutesView.top),
          child: const SizedBox(height: double.infinity),
        ),
      ),
      const Padding(
        padding: EdgeInsets.only(bottom: 20),
        child: WaitFace(size: 56, working: false),
      ),
      _Heading(heading),
      const SizedBox(height: 8),
      _Sentence(
        sentence,
        link: switch (step) {
          WslGoingIn(:final at) => at.stop.link,
          _ => null,
        },
      ),
      if (step case AgentPick(:final tiles, :final installing))
        Padding(
          padding: const EdgeInsets.only(top: 24),
          child: _Tiles(
            tiles: tiles,
            installing: installing,
            onPick: first.pick,
          ),
        ),
      switch (step) {
        InstallRuddr(installing: true) => _Buttons([
          _Waits(underWay('Installing')),
          ?_tryDemo(tryDemo),
        ]),
        InstallRuddr(:final failed) => _Buttons([
          Button(
            label: failed == null ? 'Install' : 'Try again',
            look: ButtonLook.primary,
            onPressed: () => unawaited(first.install()),
          ),
          ?_tryDemo(tryDemo),
        ]),
        WslGoingIn(
          at: WslStopped(:final command?, stop: WslStop(:final press?)),
        ) =>
          _Buttons([_Copies(command, label: press), ?_tryDemo(tryDemo)]),
        WslGoingIn(at: WslStopped(stop: WslStop(:final press?))) => _Buttons([
          Button(
            label: press,
            look: ButtonLook.primary,
            onPressed: first.goOnWithWsl,
          ),
          ?_tryDemo(tryDemo),
        ]),
        WslGoingIn(at: WslStopped(stop: WslStop(:final waits?))) => _Buttons([
          _Waits(underWay(waits)),
          ?_tryDemo(tryDemo),
        ]),
        PairRuddr(pairing: true) => _Buttons([
          _Waits(underWay('Pairing')),
          ?_tryDemo(tryDemo),
        ]),
        PairRuddr() => _Buttons([
          Button(
            label: PairHere.label,
            look: ButtonLook.primary,
            onPressed: () =>
                unawaited(ref.read(pairHereProvider.notifier).pair()),
          ),
          ?_tryDemo(tryDemo),
        ]),
        RuddrFailed() || AgentPick(failed: _?) => _Buttons([
          Button(
            label: 'Try again',
            look: ButtonLook.primary,
            onPressed: first.tryAgain,
          ),
          ?_tryDemo(tryDemo),
        ]),
        AgentUnread(:final agent, asking: true) => _Buttons([
          _Waits(underWay('Asking ${agent.program}')),
          ?_tryDemo(tryDemo),
        ]),
        AgentUnread() => _Buttons([
          Button(
            label: 'Try again',
            look: ButtonLook.primary,
            onPressed: first.tryAgain,
          ),
          _another(first),
          ?_tryDemo(tryDemo),
        ]),
        AgentSignIn(waiting: true) => _Buttons([
          _Waits(underWay('Sign in, in your browser')),
          Button(
            label: 'Cancel',
            look: ButtonLook.ghost,
            onPressed: () => unawaited(first.cancelSignIn()),
          ),
          ?_tryDemo(tryDemo),
        ]),
        // An agent that takes more than one kind of account asks which,
        // Ruddr never picking one for you.
        AgentSignIn(:final ways) when ways.isNotEmpty => Column(
          children: [
            _WayTiles(
              ways: ways,
              onPick: (way) => unawaited(first.signIn(way: way.id)),
            ),
            _Buttons([_another(first), ?_tryDemo(tryDemo)]),
          ],
        ),
        AgentSignIn() => _Buttons([
          Button(
            label: 'Sign in',
            look: ButtonLook.primary,
            onPressed: () => unawaited(first.signIn()),
          ),
          _another(first),
          ?_tryDemo(tryDemo),
        ]),
        WslGoingIn() ||
        KeyringAsks() ||
        RuddrSettingUp() ||
        AgentPick() => switch (_tryDemo(tryDemo)) {
          final button? => _Buttons([button]),
          null => const SizedBox.shrink(),
        },
      },
    ],
  );

  /// Another agent, a ghost beside Sign in, or in the row under the tiles
  /// of an account's kinds, before Try a demo (page 104, L559).
  static Widget _another(FirstMinutesState first) => Button(
    label: 'Another agent',
    look: ButtonLook.ghost,
    onPressed: first.another,
  );

  /// Try a demo, a ghost beside what a stop offers (page 104's `.fs-b`);
  /// none where nothing opens it.
  static Widget? _tryDemo(VoidCallback? tryDemo) => tryDemo == null
      ? null
      : Button(
          label: FirstMinutesView.tryDemoLabel,
          look: ButtonLook.ghost,
          onPressed: tryDemo,
        );

  static const _pickHeading = 'Which agent do you use?';

  /// What Ruddr's stop says it sets up: its server, inside WSL on
  /// Windows.
  static String get _ruddrSentence => switch (defaultTargetPlatform) {
    TargetPlatform.windows =>
      'Its server, inside WSL. Then it looks for your agents.',
    TargetPlatform.macOS =>
      'Its server, on this Mac. Then it looks for your agents.',
    _ => 'Its server, on this PC. Then it looks for your agents.',
  };
}

/// A stop's gold button that copies [command], for you to run in a terminal,
/// with Copy's own check for a moment once it did ([copiedFor]; A510).
class _Copies extends HookWidget {
  const _Copies(this.command, {required this.label});

  final String command;
  final String label;

  @override
  Widget build(BuildContext context) {
    final copied = useState(0);
    useEffect(() {
      if (copied.value == 0) return null;
      return Timer(copiedFor, () => copied.value = 0).cancel;
    }, [copied.value]);
    final glyph = copied.value > 0 ? Glyphs.check : Glyphs.copy;
    return Button(
      label: label,
      face: SwapInPlace(
        child: Glyph(
          glyph,
          key: ValueKey(glyph),
          size: 14,
          color: Palette.of(context).onAccent,
        ),
      ),
      look: ButtonLook.primary,
      onPressed: () {
        Clipboard.setData(ClipboardData(text: command)).ignore();
        copied.value++;
      },
    );
  }
}

class _Heading extends StatelessWidget {
  const _Heading(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => Text(
    words,
    textAlign: TextAlign.center,
    style: TextStyle(
      fontSize: 22,
      fontWeight: FontWeight.w600,
      letterSpacing: -.22,
      color: Palette.of(context).ink,
    ),
  );
}

/// A stop's sentence, whose [link], where it has one, opens outside Ruddr: a
/// page in your browser, or a page of Windows' own Settings.
class _Sentence extends HookConsumerWidget {
  const _Sentence(this.words, {this.link});

  final String words;
  final StopLink? link;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final tap = useMemoized(TapGestureRecognizer.new);
    useEffect(() => tap.dispose, [tap]);
    final link = this.link;
    tap.onTap = link == null
        ? null
        : () => unawaited(
            ref.read(launchLinkProvider)(
              Uri.parse(link.opens),
              mode: LaunchMode.externalApplication,
            ),
          );
    final at = link == null ? -1 : words.indexOf(link.words);
    return ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 400),
      child: Text.rich(
        TextSpan(
          children: [
            if (link == null || at < 0)
              TextSpan(text: words)
            else ...[
              TextSpan(text: words.substring(0, at)),
              TextSpan(
                text: link.words,
                style: TextStyle(
                  color: palette.ink,
                  decoration: TextDecoration.underline,
                  decorationColor: palette.ink,
                ),
                recognizer: tap,
                mouseCursor: SystemMouseCursors.click,
              ),
              TextSpan(text: words.substring(at + link.words.length)),
            ],
          ],
        ),
        textAlign: TextAlign.center,
        style: TextStyle(
          fontSize: FontSizes.m,
          height: 1.5,
          color: palette.ink3,
        ),
      ),
    );
  }
}

/// What a stop offers to press, in a row under its words.
class _Buttons extends StatelessWidget {
  const _Buttons(this.children);

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Row(mainAxisSize: MainAxisSize.min, spacing: 8, children: children),
  );
}

/// Words that stand in a button's place while something waits on you
/// elsewhere, beside Ruddr's moving face (page 104's `.go`).
class _Waits extends StatelessWidget {
  const _Waits(this.words);

  final String words;

  @override
  Widget build(BuildContext context) => SizedBox(
    height: 28,
    child: Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 8,
      children: [
        const WaitFace(size: 16, working: true),
        Text(
          words,
          style: TextStyle(
            fontSize: FontSizes.m,
            color: Palette.of(context).ink2,
          ),
        ),
      ],
    ),
  );
}

/// The agents' tiles (page 104's `.fs-4`): each its mark over its name,
/// which a click adds; the one [installing] says so beside Ruddr's moving
/// face, the others dimmed and taking no click meanwhile.
class _Tiles extends StatelessWidget {
  const _Tiles({
    required this.tiles,
    required this.installing,
    required this.onPick,
  });

  final List<AgentTile> tiles;
  final AgentKind? installing;
  final void Function(AgentKind kind) onPick;

  /// In rows, as many to a row as its room holds, centred.
  @override
  Widget build(BuildContext context) => Wrap(
    alignment: WrapAlignment.center,
    spacing: 10,
    runSpacing: 10,
    children: [
      for (final (:agent, what: _) in tiles)
        AgentTileView(
          agent: agent,
          installing: installing == agent.kind,
          dimmed: installing != null && installing != agent.kind,
          onPressed: installing == null ? () => onPick(agent.kind) : null,
        ),
    ],
  );
}

/// One agent's tile: its mark over its name, or, while it goes in, Ruddr's
/// moving face over "Installing…".
class AgentTileView extends StatelessWidget {
  const AgentTileView({
    super.key,
    required this.agent,
    required this.installing,
    required this.dimmed,
    required this.onPressed,
  });

  final AgentDescriptor agent;
  final bool installing;
  final bool dimmed;
  final VoidCallback? onPressed;

  /// How wide each tile stands.
  static const width = 118.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    return AnimatedOpacity(
      opacity: dimmed ? .45 : 1,
      duration: motion.short,
      curve: Motion.curve,
      child: _Tile(
        width: width,
        padding: const EdgeInsets.fromLTRB(8, 18, 8, 14),
        label: agent.program,
        onPressed: onPressed,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          spacing: 10,
          children: [
            SizedBox.square(
              dimension: 24,
              child: installing
                  ? const Center(child: WaitFace(size: 20, working: true))
                  : Glyph(agentMarkOf(agent), size: 24, color: palette.ink),
            ),
            Text(
              installing ? underWay('Installing') : agent.program,
              textAlign: TextAlign.center,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _Tile.words(
                context,
              ).copyWith(color: installing ? palette.ink2 : palette.ink),
            ),
          ],
        ),
      ),
    );
  }
}

/// The kinds of account an agent signs in with, a tile each where Sign in
/// stands (page 104's `.fs-2`), as Grok Build's Cursor account and Grok
/// account: a click signs in with that one.
class _WayTiles extends StatelessWidget {
  const _WayTiles({required this.ways, required this.onPick});

  final List<AgentSignInWay> ways;
  final void Function(AgentSignInWay way) onPick;

  /// How wide each tile stands, and how tall at least.
  static const width = 160.0;
  static const height = 44.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 16),
    child: Wrap(
      alignment: WrapAlignment.center,
      spacing: 10,
      runSpacing: 10,
      children: [
        for (final way in ways)
          _Tile(
            width: width,
            height: height,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            label: way.name,
            onPressed: () => onPick(way),
            child: Center(
              child: Text(
                way.name,
                textAlign: TextAlign.center,
                style: _Tile.words(context),
              ),
            ),
          ),
      ],
    ),
  );
}

/// A tile to click, on the raised ground, which a hover lifts while it
/// takes a click: an agent's, or a kind of account's.
class _Tile extends StatefulWidget {
  const _Tile({
    required this.width,
    this.height,
    required this.padding,
    required this.label,
    required this.onPressed,
    required this.child,
  });

  final double width;
  final double? height;
  final EdgeInsets padding;
  final String label;
  final VoidCallback? onPressed;
  final Widget child;

  /// What a tile's words stand in.
  static TextStyle words(BuildContext context) => TextStyle(
    fontSize: FontSizes.m,
    height: 1.2,
    fontWeight: FontWeight.w500,
    color: Palette.of(context).ink,
  );

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final onPressed = widget.onPressed;
    return TouchTarget.heard(
      child: MouseRegion(
        cursor: onPressed == null
            ? SystemMouseCursors.basic
            : SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: Semantics(
          button: true,
          enabled: onPressed != null,
          label: widget.label,
          child: GestureDetector(
            onTap: onPressed,
            child: AnimatedContainer(
              duration: motion.short,
              curve: Motion.curve,
              width: widget.width,
              constraints: BoxConstraints(minHeight: widget.height ?? 0),
              padding: widget.padding,
              decoration: BoxDecoration(
                color: _hovered && onPressed != null
                    ? palette.hoverRaised
                    : palette.surface,
                borderRadius: BorderRadius.circular(Radii.card),
              ),
              child: widget.child,
            ),
          ),
        ),
      ),
    );
  }
}

/// The line of what's done and what's next (page 104's `.fs-p`): a dot
/// and a name for each stop, on a track that fills to the stop it's at,
/// and on toward the next while its work there is under way. A done stop
/// has its check in soft ink, the one it's at stands in ink, the next ones
/// are soft. Each fills and turns as it changes, at the app's pace.
class FirstLine extends StatelessWidget {
  const FirstLine({super.key, required this.minutes});

  final FirstMinutes minutes;

  /// How wide the line stands.
  static const width = 468.0;

  /// How big a stop's dot is.
  static const dot = 16.0;

  /// How far under its dot a stop's words stand, and how far apart two
  /// stops' words stand at least, beside each other.
  static const _under = 9.0;
  static const _apart = 8.0;

  /// How wide [words] stand on one line, as the stop it's at draws them.
  static double _wordsWide(BuildContext context, String words) {
    final painter = TextPainter(
      text: TextSpan(
        text: words,
        style: _StopWords.styleOf(context, current: true),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final wide = painter.width;
    painter.dispose();
    return wide;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final stops = minutes.stops;
    final at = stops.indexOf(minutes.at);
    final span = stops.length - 1;
    return LayoutBuilder(
      builder: (context, room) {
        // As wide as drawn, or as the room there is, when less.
        final across = room.constrainWidth(width);
        // Each stop's words under its dot where they all fit beside each
        // other; else the stop it's at keeps its words, under its dot as
        // near as the line holds them, ending in … where even they don't
        // fit, as a phone's head's name does, and the others their dots
        // alone.
        final slot = across / stops.length;
        final beside = stops.every(
          (stop) => _wordsWide(context, stop.words) <= slot - _apart,
        );
        return SizedBox(
          width: across,
          child: Stack(
            children: [
              // The track runs from the first stop's middle to the last's.
              Positioned(
                left: across / stops.length / 2,
                right: across / stops.length / 2,
                top: dot / 2 - 1,
                height: 2,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(Radii.round),
                  child: ColoredBox(
                    color: palette.line,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: TweenAnimationBuilder<double>(
                        tween: Tween(
                          end: span == 0 ? 0 : minutes.filled / span,
                        ),
                        duration: motion.long,
                        curve: Motion.curve,
                        builder: (context, filled, _) => FractionallySizedBox(
                          key: const ValueKey(#filled),
                          widthFactor: filled.clamp(0, 1),
                          heightFactor: 1,
                          child: ColoredBox(color: palette.ink3),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Each stop's dot on the track, whatever lines its words
                  // take.
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      for (final (index, stop) in stops.indexed)
                        Expanded(
                          child: _StopView(
                            stop: stop,
                            done: index < at,
                            current: index == at,
                            named: beside,
                          ),
                        ),
                    ],
                  ),
                  if (!beside && at >= 0)
                    Padding(
                      padding: const EdgeInsets.only(top: _under),
                      child: Align(
                        alignment: Alignment(
                          -1 + 2 * (at + .5) / stops.length,
                          0,
                        ),
                        child: _StopWords(stops[at], current: true),
                      ),
                    ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// A stop on the line: its dot, checked once done, and its name.
class _StopView extends StatelessWidget {
  const _StopView({
    required this.stop,
    required this.done,
    required this.current,
    required this.named,
  });

  final FirstStop stop;
  final bool done;
  final bool current;

  /// Whether its words stand under its dot, beside the others'.
  final bool named;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    return Column(
      spacing: FirstLine._under,
      children: [
        AnimatedContainer(
          duration: motion.short,
          curve: Motion.curve,
          width: FirstLine.dot,
          height: FirstLine.dot,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: done ? palette.ink3 : palette.page,
            border: Border.all(
              color: current
                  ? palette.ink
                  : done
                  ? palette.ink3
                  : palette.line2,
              width: current ? 5 : 1.5,
            ),
            // The page's ground around it, over the track.
            boxShadow: [BoxShadow(color: palette.page, spreadRadius: 5)],
          ),
          child: done
              ? Center(
                  child: Glyph(Glyphs.check, size: 10, color: palette.page),
                )
              : null,
        ),
        if (named) _StopWords(stop, current: current),
      ],
    );
  }
}

/// A stop's words under its dot, in ink at the stop it's at, soft at the
/// others, on one line, ending in … where it holds them not.
class _StopWords extends StatelessWidget {
  const _StopWords(this.stop, {required this.current});

  final FirstStop stop;
  final bool current;

  /// What a stop's words stand in, over the app's own, whose font they
  /// keep.
  static TextStyle styleOf(BuildContext context, {required bool current}) {
    final palette = Palette.of(context);
    return DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: FontSizes.s,
        height: 16 / FontSizes.s,
        fontWeight: current ? FontWeight.w600 : FontWeight.w400,
        color: current ? palette.ink : palette.ink3,
      ),
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedDefaultTextStyle(
    duration: Motion.of(context).short,
    curve: Motion.curve,
    style: styleOf(context, current: current),
    child: Text(
      stop.words,
      textAlign: TextAlign.center,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
    ),
  );
}
