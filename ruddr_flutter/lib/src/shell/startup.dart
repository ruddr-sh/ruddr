import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/reach.dart';
import '../backend/server_address.dart' show LocalServer;
import '../model/machine.dart';
import '../model/pairing.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart' show Fonts;
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/reported.dart';
import '../widgets/tip.dart';
import 'carried_server.dart';
import 'changes_state.dart';
import 'copy_button.dart' show CopiesCommand;
import 'disk_trouble.dart';
import 'file_watchers.dart';
import 'first_minutes.dart' show FirstStop, PairRuddr, firstMinutesProvider;
import 'mac_install.dart' show installOfferProvider;
import 'machine_state.dart';
import 'notifications_off.dart';
import 'on_its_way.dart';
import 'out_of_reach.dart';
import 'pairing_state.dart';
import 'programs.dart' show answersWithin;
import 'server_service.dart';
import 'server_setup.dart';
import 'theme_choice.dart';
import 'time.dart';
import 'wsl.dart';
import 'wsl_set_up.dart';

// What isn't running, brought back from the window's foot (startup.md;
// design page 41, 3; startup/p3 A): with no server, the Windows app asks
// WSL whether it runs, which starts nothing; with WSL off, the foot offers
// Start the WSL, and each step after your click says what it waits for,
// WSL, the server, then hc's core, a step that fails saying so in its own
// words, which try again. With the server up and no core answering it, the
// foot says so once, and starts it on a click. A Mac app whose server runs
// another build than the one it carries asks it once to restart from its
// own, and says so until it does (S309). A Linux or Windows app that
// carries its server sets it up with the install.sh it carries when systemd
// has none, and updates one older than it, once a start (S282). On a PC with
// no WSL, or none it can set the server up in, a Windows app puts it in
// first ([WslSetUp]; A465), which the first minutes show.

/// A step of the way back, by what it waits for, with its words and how
/// long it may take (startup.md's timeouts).
enum StartStep {
  /// WSL starts, while its `wsl.exe` runs.
  wsl('Starting WSL', Duration(seconds: 30)),

  /// The server starts, until it answers.
  server('Starting the server', Duration(seconds: 60)),

  /// hc's core starts, until the server says its core answers.
  core("Starting hc's core", Duration(seconds: 15)),

  /// The server the app carries is set up by its install.sh, on Linux and
  /// in WSL, where systemd had none (S282), within install.sh's own time
  /// ([installWithin]); its start is waited for after.
  setup('Setting up the server', installWithin),

  /// The server runs the app's build: the Mac's restarts from it (S309),
  /// and on Linux and in WSL install.sh installs it (S282), within its own
  /// time ([installWithin]), until the server says it runs that one, in the
  /// server's time.
  update('Updating the server', Duration(seconds: 60));

  const StartStep(this.words, this.within);

  /// What the foot says while it's on its way, beside Ruddr's moving face,
  /// which ends them in … ([underWay]).
  final String words;

  final Duration within;
}

/// Where the way back stands (startup.md): nothing on it, WSL asked
/// whether it runs, silent, or off, a step on its way, WSL's start failed,
/// or hc's core's refused.
sealed class Startup {
  const Startup();
}

/// Nothing on its way: the foot says what the reach and the core say.
final class StartupIdle extends Startup {
  const StartupIdle();
}

/// WSL is asked whether it runs, as the server was lost, or none answered
/// as the window started.
final class StartupChecking extends Startup {
  const StartupChecking();
}

/// The server answers again after a loss the way back didn't start: its
/// machine's next reading says whether hc's core answers, before the foot
/// says anything of it.
final class StartupReading extends Startup {
  const StartupReading();
}

/// WSL doesn't run: the foot offers Start the WSL.
final class StartupWslOff extends Startup {
  const StartupWslOff();
}

/// WSL doesn't answer what it's asked, as while it's frozen: the foot says so,
/// and it's asked again until it does (A683).
final class StartupWslSilent extends Startup {
  const StartupWslSilent();
}

/// WSL isn't here to run, or has nothing to set the server up in: putting it
/// in stands at [at] (A465), which the first minutes say in the chat's place,
/// while the foot says that WSL doesn't answer, when it's [silent] (A683).
final class StartupWslSetUp extends Startup {
  const StartupWslSetUp(this.at, {this.silent = false});

  final WslStopped at;
  final bool silent;

  @override
  bool operator ==(Object other) =>
      other is StartupWslSetUp && other.at == at && other.silent == silent;

  @override
  int get hashCode => Object.hash(at, silent);
}

/// You switched the server off in a Mac's Login Items, where it stays off:
/// the foot opens them (A539).
final class StartupSwitchedOff extends Startup {
  const StartupSwitchedOff();
}

/// The server ended as it started: [why], as it said (S814).
final class StartupServerFailed extends Startup {
  const StartupServerFailed(this.why);

  final String why;
}

/// [step] is on its way.
final class StartupOnItsWay extends Startup {
  const StartupOnItsWay(this.step);

  final StartStep step;
}

/// WSL didn't start: [why], in WSL's own words, or that it didn't in time.
final class StartupWslFailed extends Startup {
  const StartupWslFailed(this.why);

  final String why;
}

/// install.sh didn't set the server up, or, when [update], didn't update
/// it: [why], in its own words (S282).
final class StartupSetupFailed extends Startup {
  const StartupSetupFailed(this.why, {required this.update});

  final String why;
  final bool update;
}

/// The server couldn't start hc's core: [why], in its words.
final class StartupCoreRefused extends Startup {
  const StartupCoreRefused(this.why);

  final String why;
}

/// Whether the look for this machine's server as the window started found
/// one on 8740 to 8742, which `main` sets ([foundAtStart]): with none found,
/// WSL is asked at once (startup.md; the map's answer 3). Null while the look
/// goes on, behind the window (A614). Found, unless one says.
final serverFoundAtStartProvider = Provider<bool?>((ref) => true);

/// [serverFoundAtStartProvider] of [local], this machine's server as `main`
/// looks for it; found where the build names its server, which it looks for
/// nowhere.
bool? foundAtStart(Ref ref, LocalServer? local) {
  if (local == null) return true;
  final found = local.foundAtStart;
  void ended() => ref.invalidateSelf();
  found.addListener(ended);
  ref.onDispose(() => found.removeListener(ended));
  return found.value;
}

/// Whether this start came before its first server, so that until one
/// answers there's nothing of it to read (startup.md, *The first minutes*;
/// L561): the look as the window started found none, and the first minutes
/// stand. Once a server answered here, a start shows none of them before its
/// own does, but for a Mac's Ruddr that offers to install itself, which stands
/// whatever ran here: that one came before its first server only where none
/// answered yet ([KnownChanges.awaitsServer]; A523). While that look goes on,
/// where none answered here yet is before it too.
final beforeFirstServerProvider = Provider<bool>((ref) {
  final awaits = ref.watch(changesAtStartProvider).awaitsServer;
  if (ref.watch(serverFoundAtStartProvider) ?? !awaits) return false;
  if (ref.watch(firstMinutesProvider.select((first) => first == null))) {
    return false;
  }
  return ref.watch(installOfferProvider) == null || awaits;
});

/// The way back, for the whole window (startup.md, *The app, on Windows*),
/// which keeps the distro each machine reading names for it (S250).
final startupProvider = NotifierProvider<StartupState, Startup>(
  StartupState.new,
);

class StartupState extends Notifier<Startup> {
  /// When the step on its way runs out of time.
  Timer? _limit;

  /// Looks, while the server doesn't answer, for why it couldn't start
  /// ([_lookForWhy]).
  Timer? _whyLooks;

  /// Each course the way back took, counted: an answer to an earlier one
  /// changes nothing.
  var _course = 0;

  /// Whether the server answered since it was last lost, or since the
  /// window opened: as the look as it started found it, as its streams
  /// heard it again, or as its machine was read, which only an answer
  /// brings.
  var _answers = true;

  /// What the machine's latest reading since the server was last lost said
  /// of hc's core; none while no reading came since.
  ({bool? answers})? _readSinceLost;

  /// Whether this start asked the server to restart from the build the app
  /// carries (S309), or installed that build over it (S282): once at most.
  var _updateAsked = false;

  /// Whether this start asked systemd whether it has the server, to set it
  /// up where it has none (S282): once at most.
  var _setUpAsked = false;

  /// Whether the install.sh the app carries runs (S282): until it ends, it
  /// alone ends its step, whatever the server does meanwhile, as an install
  /// stops it, starts it, or puts the old one back.
  var _installing = false;

  /// Whether the first minutes stand (startup.md, *The first minutes*):
  /// from a start where no server of Ruddr's has answered yet (A523), or that
  /// goes on in the Ubuntu an earlier one put in (A465), until they say
  /// they're over
  /// ([firstMinutesOver]). While they do, WSL off is started as part of
  /// setting the server up (A459). They read the way back, so they tell it,
  /// as it can't read them.
  bool get firstMinutes => _firstMinutes;
  var _firstMinutes = false;

  /// The first minutes are over: from now on, a WSL off, as one you shut
  /// down yourself, is offered Start the WSL.
  void firstMinutesOver() => _firstMinutes = false;

  /// The distro the server named in a reading of its machine since the
  /// window started, which an update from Windows installs into (S282).
  String? _serverDistro;

  /// The distro of yours to go on in until a server names its own, where
  /// WSL's default is a tool's ([yoursOf]); none while the default is yours.
  String? _yours;

  /// The distro the server's in: the one it last named, else [_yours], else
  /// WSL's default.
  String? get _distro => ref.read(wslDistroProvider) ?? _yours;

  /// Whether a server answered since the window started, by a reading of its
  /// machine: nothing is left then of putting WSL in, and one that's lost is
  /// one that was here.
  var _heard = false;

  @override
  Startup build() {
    ref
      ..onDispose(() => _limit?.cancel())
      ..onDispose(() => _whyLooks?.cancel());
    ref.listen(serverReachProvider.select((reach) => reach.lost), (_, lost) {
      lost ? _lost() : _reached();
    });
    ref.listen(machineProvider, (_, machine) {
      if (machine case AsyncData(:final value)) {
        if (value.wslDistro case final distro?) {
          ref.read(wslDistroProvider.notifier).named(distro);
          _serverDistro = distro;
        }
        if (!_heard) {
          _heard = true;
          unawaited(ref.read(wslSetUpProvider)?.over());
        }
        _readSinceLost = (answers: value.coreAnswers);
        _answers ? _read(value.coreAnswers) : _reached();
        _compareBuilds();
      }
    });
    ref.listen(
      changesProvider.select((known) => known.serverBuild),
      (_, _) => _compareBuilds(),
    );
    ref.listen(appPairingProvider, (_, _) => _compareBuilds());
    _firstMinutes = ref.read(changesAtStartProvider).awaitsServer;
    // The look as the window started goes on behind it (A614): once it ends
    // with none found, and never before, the way back starts there.
    ref.listen(serverFoundAtStartProvider, (_, found) {
      if (found != false || !_answers || _heard) return;
      _answers = false;
      state = _noneFound();
    });
    _answers =
        !ref.read(serverReachProvider).lost &&
        (ref.read(serverFoundAtStartProvider) ?? true);
    return _answers ? const StartupIdle() : _noneFound();
  }

  /// The way back's first step where the window started with no server
  /// found.
  Startup _noneFound() {
    _lookForWhy();
    if (ref.read(wslProvider) != null) {
      _ask(++_course);
      return const StartupChecking();
    }
    if (ref.read(serverSetupProvider) != null) {
      _setUpAsked = true;
      final course = ++_course;
      unawaited(_setUpIfNone(course, otherwise: () => _startEnded(course)));
      return const StartupChecking();
    }
    if (ref.read(serverServiceProvider) != null) {
      unawaited(_startEnded(++_course));
      return const StartupChecking();
    }
    return const StartupIdle();
  }

  /// Opens every stream waiting to open again, at once, as a click on
  /// "Can't reach the server" asks, and asks WSL again whether it runs; or
  /// has a server that couldn't start started again, as "Couldn't start the
  /// server" asks.
  void tryNow() {
    ref.read(serverReachProvider.notifier).tryNow();
    if (state is StartupIdle || state is StartupServerFailed) {
      if (!_answers) _check();
    }
  }

  /// Looks each second, until the server answers, whether it said why it
  /// couldn't start ([ServerService.whyNotStarted]; S814), which then stands
  /// in place of its wait, or of its being out of reach.
  void _lookForWhy() {
    final service = ref.read(serverServiceProvider);
    if (service == null) return;
    _whyLooks?.cancel();
    _whyLooks = Timer.periodic(const Duration(seconds: 1), (_) async {
      final course = _course;
      final why = await service.whyNotStarted();
      if (why == null || !ref.mounted || _answers || course != _course) return;
      switch (state) {
        case StartupIdle() ||
            StartupOnItsWay(step: StartStep.server || StartStep.update):
          ++_course;
          _limit?.cancel();
          state = StartupServerFailed(why);
        case _:
      }
    });
  }

  /// Starts WSL, as Start the WSL, or the words of a start that failed,
  /// ask: in the distro its server last named, else WSL's default; then
  /// waits for the server, then for hc's core.
  void startWsl() {
    final wsl = ref.read(wslProvider);
    if (wsl == null) return;
    _startWsl(wsl, _step(StartStep.wsl, endsItself: true));
  }

  /// Goes on with putting WSL in, as the button of the stop it stands at
  /// asks (A465): asks Windows for it, restarts the PC, or tries again.
  void goOnWithWsl() {
    final setUp = ref.read(wslSetUpProvider);
    if (setUp == null) return;
    final stands = switch (state) {
      StartupWslSetUp(at: WslStopped(stop: WslStop.asked)) => setUp.install(),
      StartupWslSetUp(at: WslStopped(stop: WslStop.restart)) => setUp.restart(),
      StartupWslSetUp(at: WslStopped(stop: WslStop.failed)) => setUp.tryAgain(),
      StartupWslSetUp(at: WslStopped(stop: WslStop.virtualizationOff)) =>
        setUp.goOn(),
      StartupWslSetUp(
        at: final at &&
            WslStopped(stop: WslStop.noSystemd || WslStop.notTurnedOn),
      ) =>
        setUp.turnOn(at),
      _ => null,
    };
    if (stands != null) unawaited(_follow(++_course, stands));
  }

  /// Starts hc's core, as "start it" asks, within the core's time from
  /// the click: the server says once its core answers, and in its words
  /// why it couldn't start one.
  void startCore() => _startCore(_step(StartStep.core));

  /// Sets the server up again, as the words of a set-up that failed ask
  /// (S282).
  void setUp() => unawaited(
    _install(
      _step(StartStep.setup, endsItself: true),
      update: false,
      distro: _distro,
    ),
  );

  /// Updates the server again, as the words of an update that failed ask
  /// (S282), in the distro the server named: only a server still older
  /// than the app's build, as the first update ([_compareBuilds]); one that
  /// isn't any more, as one you installed meanwhile, is left as it runs.
  void update() {
    if (!_olderServer()) return _idle();
    unawaited(
      _install(
        _step(StartStep.update, endsItself: true),
        update: true,
        distro: _serverDistro,
      ),
    );
  }

  /// The server was lost: unless the way back is on it already, WSL is
  /// asked whether it runs, and then the server's service (A539).
  void _lost() {
    _answers = false;
    _readSinceLost = null;
    _lookForWhy();
    switch (state) {
      case StartupIdle() ||
          StartupReading() ||
          StartupCoreRefused() ||
          StartupOnItsWay(step: StartStep.core):
        _check();
      case _:
    }
  }

  /// The server answers again, as its streams heard it, or as its machine
  /// was read, whichever comes first. A reading of its machine since says
  /// whether hc's core answers: one that doesn't is waited for, as the
  /// server starts it as it starts (startup/p1 B). With none yet, or one
  /// that doesn't know yet (S301), the steps you started wait for the core,
  /// and any other return waits, saying nothing, for the next reading.
  /// While install.sh runs, which stops and starts the server, its end
  /// decides instead (S282).
  void _reached() {
    if (_answers) return;
    _answers = true;
    _whyLooks?.cancel();
    if (!_installing) _answered();
  }

  /// The server answers again, and no install runs: as [_reached] says.
  void _answered() {
    if (_readSinceLost case (answers: final answers?)) {
      answers ? _idle() : _step(StartStep.core);
    } else if (state is StartupOnItsWay) {
      _step(StartStep.core);
    } else {
      ++_course;
      _limit?.cancel();
      state = const StartupReading();
    }
  }

  /// A reading of the machine came, saying whether hc's core answers:
  /// [answers] ends the wait for it; after a return that waited for it, one
  /// that doesn't answer is waited for. One that doesn't know yet, null, as
  /// the server's start hasn't asked its core (S301), says nothing: the
  /// wait goes on.
  void _read(bool? answers) {
    if (answers == null) return;
    switch (state) {
      case StartupReading():
        answers ? _idle() : _step(StartStep.core);
      case StartupOnItsWay(step: StartStep.core) when answers:
        _idle();
      case StartupCoreRefused() when answers == true:
        _idle();
      case _:
    }
  }

  /// The server said the build it runs, or this app's pairing moved
  /// (S309, S282; run-anywhere/p1 A). Updating the server… is on its way
  /// until the server says it runs the app's build, once a start. Either
  /// build unknown asks nothing.
  ///
  /// - **On a Mac** whose app carries another build than the server runs,
  ///   the server is asked to restart from the app's; a server that won't,
  ///   or an ask that fails, ends it. The ask speaks for you, so it goes
  ///   once the app is paired, with its token: one sent while its claim is
  ///   under way would be refused.
  /// - **On Linux and Windows,** a server older than the app's, by its
  ///   number, is installed over by the app's install.sh, so older code is
  ///   never put over newer migrations; a server with no number is older,
  ///   and an app's build with none updates nothing ([_olderServer]). From
  ///   Windows, it goes once a reading of the server's machine named its
  ///   distro, which it installs into. One that failed says so until the
  ///   server isn't older, as after one you installed.
  ///
  /// While install.sh runs, its end alone ends the step.
  void _compareBuilds() {
    if (_installing) return;
    final carried = ref.read(carriedServerProvider);
    final build = ref.read(changesProvider).serverBuild;
    if (carried == null || carried.build.isEmpty || build.isEmpty) return;
    if (build == carried.build) {
      if (state case StartupOnItsWay(step: StartStep.update)) _idle();
    }
    if (carried.folder != null && !_olderServer()) {
      // An update that failed is moot once the server isn't older, as
      // after one you installed: its words, which try again, go.
      if (state case StartupSetupFailed(update: true)) _idle();
      return;
    }
    if (build == carried.build || _updateAsked) return;
    if (carried.folder != null) {
      if (ref.read(serverSetupProvider) == null) return;
      final distro = _serverDistro;
      if (ref.read(wslProvider) != null && distro == null) return;
      _updateAsked = true;
      unawaited(
        _install(
          _step(StartStep.update, endsItself: true),
          update: true,
          distro: distro,
          unasked: true,
        ),
      );
      return;
    }
    if (ref.read(appPairingProvider) != AppPairing.paired) return;
    _updateAsked = true;
    unawaited(_update(_step(StartStep.update)));
  }

  /// Whether the server, as it said last, is older than the build the
  /// Linux or Windows app carries, by their numbers (S282): one with no
  /// number is older, and an app's build with none, or either build
  /// unknown, makes none older.
  bool _olderServer() {
    final carried = ref.read(carriedServerProvider);
    final known = ref.read(changesProvider);
    if (carried == null || carried.build.isEmpty) return false;
    if (known.serverBuild.isEmpty || known.serverBuild == carried.build) {
      return false;
    }
    final ours = carried.buildNumber;
    final theirs = known.serverBuildNumber;
    return ours != null && (theirs == null || theirs < ours);
  }

  /// Asks the server to restart from the app's build; one that won't ends
  /// the step at once.
  Future<void> _update(int course) async {
    var restarts = false;
    try {
      restarts = await ref.read(backendProvider).restartServer();
    } catch (_) {
      // Not restarting: the server keeps running what it runs.
    }
    if (!restarts && ref.mounted && course == _course) _idle();
  }

  /// WSL didn't answer what [course] asked of it (A683): the foot says so, what
  /// stands in the chat's place as it was, and WSL is asked again a moment
  /// later, from the start, until it answers, or the server does. One that
  /// [setsUp] didn't say whether it has the server, so that's asked again too.
  void _wslIsSilent(int course, {bool setsUp = false}) {
    if (!ref.mounted || course != _course) return;
    if (setsUp) _setUpAsked = false;
    _limit?.cancel();
    _saysSilent();
    final silent = ++_course;
    _limit = Timer(_asksWslAgain, () {
      if (silent == _course) unawaited(_ask(++_course));
    });
  }

  /// The foot says that WSL doesn't answer, what stands in the chat's place as
  /// it was.
  void _saysSilent() => state = switch (state) {
    StartupWslSetUp(:final at) => StartupWslSetUp(at, silent: true),
    _ => const StartupWslSilent(),
  };

  /// How long after an ask that WSL didn't answer it's asked again: that ask
  /// took its own time already ([answersWithin]).
  static const _asksWslAgain = Duration(seconds: 5);

  /// Asks systemd whether it has the server, in the distro its server last
  /// named, else WSL's default, where the app carries one to set up (S282):
  /// where it has none, Setting up the server… is on its way; where it has
  /// one, stopped or late, it goes on as [otherwise].
  Future<void> _setUpIfNone(
    int course, {
    required void Function() otherwise,
  }) async {
    final setup = ref.read(serverSetupProvider)!;
    final distro = _distro;
    final bool there;
    try {
      there = await setup.installed(distro: distro);
    } on WslSilent {
      return _wslIsSilent(course, setsUp: true);
    }
    if (!ref.mounted || course != _course) return;
    if (there) return otherwise();
    // Where it runs by a systemd that a distro of yours may not have, that
    // comes first (A510).
    if (ref.read(wslSetUpProvider) case final wsl?) {
      return _follow(course, wsl.needsSystemd(distro), setsUp: true);
    }
    await _setUpIn(distro);
  }

  /// Sets the server up in [distro], else WSL's default.
  Future<void> _setUpIn(String? distro) => _install(
    _step(StartStep.setup, endsItself: true),
    update: false,
    distro: distro,
  );

  /// Goes on once a distro of yours runs systemd (A510): one that came to run
  /// it, or that's another than was asked, [asks] whether it has the server
  /// already, which is waited for.
  Future<void> _setUpBySystemd(int course, {required bool asks}) async {
    final distro = _distro;
    var there = false;
    if (asks) {
      try {
        there = await ref.read(serverSetupProvider)!.installed(distro: distro);
      } on WslSilent {
        return _wslIsSilent(course, setsUp: true);
      }
    }
    if (!ref.mounted || course != _course) return;
    if (there) {
      _step(StartStep.server);
      return ref.read(serverReachProvider.notifier).tryNow();
    }
    await _setUpIn(distro);
  }

  /// The server goes in [another] distro of yours, where the one it would have
  /// gone in has no systemd (A510).
  void _goesOnIn(String another) {
    _yours = another;
    if (ref.read(wslDistroProvider) != null) {
      ref.read(wslDistroProvider.notifier).named(another);
    }
  }

  /// Runs the install.sh the app carries in [distro], else WSL's default,
  /// as a set-up or, when [update], an update, within its own time
  /// ([installWithin]), which its end alone ends (S282): the server stopped,
  /// started or put back meanwhile changes nothing. One that fails says so in
  /// its own words, which try again; so does one that goes by itself
  /// ([unasked]) where you went back from the version it would put in
  /// (S862). A set-up then waits for the server's
  /// start, and its core, as a return does; an update, in the server's time,
  /// for the server to say it runs the app's build.
  Future<void> _install(
    int course, {
    required bool update,
    required String? distro,
    bool unasked = false,
  }) async {
    final setup = ref.read(serverSetupProvider);
    if (setup == null) return;
    String? why;
    _installing = true;
    try {
      final command = await setup.install(
        distro: distro,
        within: installWithin,
        unasked: unasked,
      );
      if (ref.mounted) {
        ref.read(stopsAtSignOutProvider.notifier).installed(command);
      }
    } on SetupFailed catch (failed) {
      why = failed.words;
    } catch (error, stack) {
      reportError(error, stack, 'while setting up the server');
      why = "The installer couldn't start. Try again.";
    } finally {
      _installing = false;
    }
    if (!ref.mounted || course != _course) return;
    if (why != null) {
      _limit?.cancel();
      state = StartupSetupFailed(why, update: update);
      return;
    }
    if (update) {
      _step(StartStep.update);
      _compareBuilds();
      return;
    }
    if (_answers) return _answered();
    _step(StartStep.server);
    ref.read(serverReachProvider.notifier).tryNow();
  }

  /// Asks WSL whether it runs, where there's a WSL to ask, and the service
  /// of a server that has ended to start it. On Linux, where none has
  /// answered since the window started, systemd is asked first whether it has
  /// one, as where the look as it started found none: that look goes by the
  /// port the last one wrote among your data, which stays as Ruddr is
  /// uninstalled (A554). One you take out with Ruddr open stays out.
  void _check() {
    final wsl = ref.read(wslProvider) != null;
    if (!wsl && ref.read(serverServiceProvider) == null) return _idle();
    final course = ++_course;
    _limit?.cancel();
    state = const StartupChecking();
    if (wsl) {
      unawaited(_ask(course));
    } else if (!_heard && _setsUp()) {
      unawaited(_setUpIfNone(course, otherwise: () => _startEnded(course)));
    } else {
      unawaited(_startEnded(course));
    }
  }

  /// Has the service of a server that doesn't answer start it where it has
  /// ended, whatever ended it (A539), and waits for it as for any start. One
  /// that runs, as while it starts, stops or is put in anew, is left to it,
  /// and asked after again in [_asksAgain], should it end meanwhile.
  Future<void> _startEnded(int course) async {
    final service = ref.read(serverServiceProvider);
    if (service == null) return _idle();
    final ServerStands stands;
    try {
      stands = await service.startEnded(distro: _distro);
    } on WslSilent {
      return _wslIsSilent(course);
    }
    if (!ref.mounted || course != _course) return;
    switch (stands) {
      case ServerStands.starts:
        _step(StartStep.server);
        ref.read(serverReachProvider.notifier).tryNow();
      case ServerStands.switchedOff:
        _limit?.cancel();
        state = const StartupSwitchedOff();
      case ServerStands.runs:
        _idle();
        final idle = _course;
        _limit = Timer(_asksAgain, () {
          if (idle != _course || _answers) return;
          final course = ++_course;
          unawaited(
            ref.read(wslProvider) == null
                ? _startEnded(course)
                : _askRuns(course),
          );
        });
      case ServerStands.unknown:
        _idle();
    }
  }

  /// How long a server that runs, and doesn't answer, is left before its
  /// service is asked again.
  static const _asksAgain = Duration(seconds: 30);

  /// Opens the Mac's Login Items, where you switched the server off.
  void openSwitch() => unawaited(
    ref.read(serverServiceProvider)?.openSwitch() ?? Future.value(),
  );

  /// WSL is asked nothing until it's known to be here, with a distro to set
  /// the server up in: until then, it's put in ([WslSetUp]; A465).
  Future<void> _ask(int course) async => switch (ref.read(wslSetUpProvider)) {
    final setUp? => await _follow(course, setUp.goOn()),
    null => await _askRuns(course),
  };

  /// Follows putting WSL in, a stand at a time, and goes on once there's one
  /// to go on in: as part of the first minutes, where Ruddr put it in. One that
  /// [setsUp] looks for a systemd to set the server up by.
  Future<void> _follow(
    int course,
    Stream<WslStand> stands, {
    bool setsUp = false,
  }) async {
    try {
      await for (final stand in stands) {
        if (!ref.mounted || course != _course) return;
        switch (stand) {
          case WslStopped():
            state = StartupWslSetUp(stand);
          case WslQuiet():
            _saysSilent();
          case WslReady(:final here, :final putIn):
            if (putIn) _goesOnInUbuntu();
            return await _askRuns(course, here: here);
          case WslRunsSystemd(:final another):
            if (another != null) _goesOnIn(another);
            return await _setUpBySystemd(
              course,
              asks: another != null || state is StartupWslSetUp,
            );
        }
      }
    } on WslSilent {
      _wslIsSilent(course, setsUp: setsUp);
    } on Object catch (error, stack) {
      if (!ref.mounted || course != _course) return;
      // Where it was going in, the stop says why it isn't; where nothing was
      // known to be missing, it's asked as if nothing is.
      if (state is! StartupWslSetUp) return await _askRuns(course);
      reportError(error, stack, 'while putting WSL in');
      state = const StartupWslSetUp(
        WslStopped(WslStop.failed, 'It stopped before it finished.'),
      );
    }
  }

  /// The first minutes go on in the Ubuntu Ruddr put in: a distro an earlier
  /// server named went with the WSL that was here then.
  void _goesOnInUbuntu() {
    _firstMinutes = true;
    if (ref.read(wslDistroProvider) != null) {
      ref.read(wslDistroProvider.notifier).named(WslSetUp.ubuntu);
    }
  }

  /// WSL is off when the distro its server last named, else yours, isn't
  /// among those running. One that can't be read leaves today's words, and
  /// one that doesn't answer says so ([_wslIsSilent]). While the first minutes
  /// stand, WSL off, as it stops by itself once idle, is started as part of
  /// setting the server up, which they add by themselves (startup.md, *The
  /// first minutes*; A459); once they're over, on that run too, a WSL off, as
  /// one you shut down yourself, is offered Start the WSL.
  Future<void> _askRuns(int course, {List<String>? here}) async {
    final wsl = ref.read(wslProvider)!;
    var off = false;
    try {
      final running = await wsl.running();
      if (!ref.mounted) return;
      var distro = ref.read(wslDistroProvider);
      if (distro == null) {
        final distros = here ?? await wsl.distros() ?? const [];
        if (!ref.mounted) return;
        distro = yoursOf(distros).firstOrNull;
        _yours = distro == distros.firstOrNull ? null : distro;
      }
      off = distro == null ? running.isEmpty : !running.contains(distro);
    } on WslSilent {
      return _wslIsSilent(course);
    } catch (_) {
      // Unknown: the server is out of reach, as it says.
    }
    if (!ref.mounted || course != _course) return;
    if (!off && !_answers && _setsUp()) {
      return _setUpIfNone(course, otherwise: () => _startEnded(course));
    }
    if (off && _firstMinutes) {
      return _startWsl(wsl, _step(StartStep.wsl, endsItself: true));
    }
    if (!off && !_answers) return _startEnded(course);
    state = off ? const StartupWslOff() : const StartupIdle();
  }

  /// Whether this start is yet to ask systemd whether it has the server,
  /// where the app carries one to set up; it asks once (S282).
  bool _setsUp() {
    if (_setUpAsked || ref.read(serverSetupProvider) == null) return false;
    _setUpAsked = true;
    return true;
  }

  Future<void> _startWsl(Wsl wsl, int course) async {
    String? why;
    try {
      await wsl.start(_distro, within: StartStep.wsl.within);
    } on WslFailed catch (failed) {
      why = failed.words;
    } catch (error, stack) {
      reportError(error, stack, 'while starting WSL');
      why = "WSL didn't start.";
    }
    if (!ref.mounted || course != _course) return;
    if (why != null) {
      _limit?.cancel();
      state = StartupWslFailed(why);
      return;
    }
    if (_answers) {
      _step(StartStep.core);
      return;
    }
    if (_setsUp()) {
      return _setUpIfNone(
        course,
        otherwise: () {
          _step(StartStep.server);
          ref.read(serverReachProvider.notifier).tryNow();
        },
      );
    }
    _step(StartStep.server);
    ref.read(serverReachProvider.notifier).tryNow();
  }

  /// Asks the server to start hc's core; once it has, the machine's
  /// reading says the core answers, within the time left.
  Future<void> _startCore(int course) async {
    try {
      await ref.read(backendProvider).startCore();
    } catch (error, stack) {
      if (!ref.mounted || course != _course) return;
      _limit?.cancel();
      state = StartupCoreRefused(
        failureWords(error, stack, "while starting hc's core"),
      );
    }
  }

  /// Puts [step] on its way, as a new course, which ends in its time with
  /// the foot as the reach and the core say; one that [endsItself], as
  /// WSL's start and install.sh's run do, ends in its own, stopping its
  /// `wsl.exe` ([Wsl.start]) or install.sh ([ServerSetup.install]), as
  /// failed. Returns the course.
  int _step(StartStep step, {bool endsItself = false}) {
    final course = ++_course;
    _limit?.cancel();
    state = StartupOnItsWay(step);
    if (!endsItself) {
      _limit = Timer(step.within, () {
        if (course == _course) _idle();
      });
    }
    return course;
  }

  void _idle() {
    ++_course;
    _limit?.cancel();
    state = const StartupIdle();
  }
}

/// What the status bar's start says (startup.md; loading.md, *Out of
/// reach*): whether it's [painted] in the warning's tint, and whether the
/// figures after it are [dimmed], as from before.
sealed class FootLine {
  const FootLine();

  bool get painted;

  bool get dimmed => true;

  /// What it says, in few words, which the bar's figures give way to, but
  /// for the one whose panel is open (A523; L629).
  String get words;

  /// Whether it says more after its [words], which the bar cuts to the room
  /// its figures leave.
  bool get detailed;
}

/// The server can't be reached: today's words, which try again.
final class FootUnreached extends FootLine {
  const FootUnreached(this.reach);

  final ServerReach reach;

  @override
  bool get painted => true;

  @override
  String get words => unreachedWords;

  @override
  bool get detailed => true;
}

/// The server can't be reached, as you switched it off in the Mac's Login
/// Items: it says so, where nothing tries again, and opens them (A539).
final class FootSwitchedOff extends FootLine {
  const FootSwitchedOff();

  @override
  bool get painted => true;

  @override
  String get words => "Ruddr's server is switched off";

  @override
  bool get detailed => true;
}

/// The server can't be reached, as it ended as it started, and [why]: the
/// words try again (S814).
final class FootServerFailed extends FootLine {
  const FootServerFailed(this.why);

  final String why;

  @override
  bool get painted => true;

  @override
  String get words => "Couldn't start the server";

  @override
  bool get detailed => true;
}

/// WSL doesn't run, beside Start the WSL: nothing is wrong.
final class FootWslOff extends FootLine {
  const FootWslOff();

  @override
  bool get painted => false;

  @override
  String get words => "WSL isn't running";

  @override
  bool get detailed => false;
}

/// WSL doesn't answer (A683), with nothing to click, as it's asked again by
/// itself until it does.
final class FootWslSilent extends FootLine {
  const FootWslSilent();

  @override
  bool get painted => true;

  @override
  String get words => const WslSilent().words;

  @override
  bool get detailed => false;
}

/// [step] is on its way, beside Ruddr's moving face.
final class FootOnItsWay extends FootLine {
  const FootOnItsWay(this.step);

  final StartStep step;

  @override
  bool get painted => false;

  @override
  String get words => underWay(step.words);

  @override
  bool get detailed => false;
}

/// WSL didn't start, and [why]: the words try again.
final class FootWslFailed extends FootLine {
  const FootWslFailed(this.why);

  final String why;

  @override
  bool get painted => true;

  @override
  String get words => "Couldn't start WSL";

  @override
  bool get detailed => true;
}

/// install.sh didn't set the server up, or, when [update], didn't update
/// it, and [why], in its own words: the words try again (S282).
final class FootSetupFailed extends FootLine {
  const FootSetupFailed(this.why, {required this.update});

  final String why;
  final bool update;

  @override
  bool get painted => true;

  @override
  String get words =>
      update ? "Couldn't update the server" : "Couldn't set up the server";

  @override
  bool get detailed => true;
}

/// No core answers the server; [why] its start was refused, else none
/// started yet: the words start it, the figures dimmed (design page 41,
/// 6).
final class FootCoreMissing extends FootLine {
  const FootCoreMissing([this.why]);

  final String? why;

  @override
  bool get painted => true;

  @override
  String get words => "hc's core isn't running";

  @override
  bool get detailed => true;
}

/// Another holds this app's claim (S269; the pairing page, 12). On its
/// server's own computer, [here], the words stand beside Pair this app,
/// which pairs it in that one's place (A537); elsewhere they name `ruddr
/// pairing reset`, which you run in your own terminal, with nothing to
/// click. The figures are as current as ever.
final class FootUnpaired extends FootLine {
  const FootUnpaired({this.here = false});

  final bool here;

  @override
  bool get painted => true;

  @override
  bool get dimmed => false;

  @override
  String get words => unpairedWords;

  @override
  bool get detailed => !here;
}

/// The server refused to pair this app in another's place, and [why], in its
/// words: the words try again (A537).
final class FootPairFailed extends FootLine {
  const FootPairFailed(this.why);

  final String why;

  @override
  bool get painted => true;

  @override
  bool get dimmed => false;

  @override
  String get words => "Couldn't pair this app";

  @override
  bool get detailed => true;
}

/// What's wrong with the disk your agents' work stands on (A536; loading.md,
/// *A disk that takes no writes*), with nothing to click, as the server
/// looks again by itself: painted while nothing is kept, and in the bar's
/// own ground while it's only nearly full. The figures are as current as
/// ever.
final class FootDisk extends FootLine {
  const FootDisk(this.trouble);

  final DiskTrouble trouble;

  @override
  bool get painted => trouble.keepsNothing;

  @override
  bool get dimmed => false;

  @override
  String get words => diskTroubleWords(trouble);

  @override
  bool get detailed => true;
}

/// Something called you with this computer's notifications off (A599), with
/// Open Settings and ×, which takes it away: nothing is wrong with the
/// figures, nor with the server.
final class FootCalledWhileOff extends FootLine {
  const FootCalledWhileOff();

  @override
  bool get painted => false;

  @override
  bool get dimmed => false;

  @override
  String get words => calledWhileOffWords;

  @override
  bool get detailed => false;
}

/// Something this Linux needs a [command] of yours for, before anything is wrong,
/// with Copy for it: its tip says [more], then the command.
sealed class FootCommand extends FootLine {
  const FootCommand();

  String get command;

  /// What its tip says before [command].
  String get more;

  @override
  bool get painted => false;

  @override
  bool get dimmed => false;

  @override
  bool get detailed => false;
}

/// The server stops as you sign out of this computer, as this system wouldn't
/// keep it running (S953), with the [command] that keeps it, and ×, which takes
/// the line away.
final class FootStopsAtSignOut extends FootCommand {
  const FootStopsAtSignOut(this.command);

  @override
  final String command;

  @override
  String get more =>
      'Its agents stop too. Run this in a terminal to keep them:';

  @override
  String get words => 'Ruddr stops when you sign out';
}

/// Your account has nearly all the [watchers] its Linux lets it have (S972),
/// with the command that gives it more. It goes once there's room.
final class FootFileWatchers extends FootCommand {
  const FootFileWatchers(this.watchers);

  final AccountWatchers watchers;

  @override
  String get command => moreFileWatchers(watchers);

  @override
  String get more =>
      '$fileWatchersWhy Run this in a terminal to give them more:';

  @override
  String get words => fileWatchersWords(watchers);
}

/// The theme Ctrl+Shift+L turned to, said for a moment ([ThemeSaid])
/// while the start has nothing else to say (navigation.md, *Ctrl+Shift+L
/// turns the theme*): nothing is wrong.
final class FootTheme extends FootLine {
  const FootTheme(this.choice);

  final ThemeChoice choice;

  @override
  bool get painted => false;

  @override
  bool get dimmed => false;

  @override
  String get words => choice.words;

  @override
  bool get detailed => false;
}

/// The window's start line (startup.md; loading.md, *Out of reach*): one
/// fact, held once over the window's frames, which each frame draws in one
/// place, the wide one at its status bar's start, the narrow one in its
/// foot ([StartLineFoot]) (A401's round 5 ruling). What it shows, and since
/// when, is held here, so that a line in sight stays in sight, with its
/// wait and its button as they were, as the window crosses from one frame
/// to the other. None for the bar as always.
final startLineProvider = NotifierProvider<StartLine, FootLine?>(StartLine.new);

/// What the window's start line says now. A step, and the ask whether WSL
/// runs, show nothing for their first [onItsWayAfter], so one that's
/// quicker never flickers (loading.md); from then on each next step shows
/// at once, as a wait that replaces one already showing keeps it, with no
/// new 500 ms (loading/p4 A). That something called you with this computer's
/// notifications off shows where nothing's wrong with what your agents stand
/// on (A599). The theme Ctrl+Shift+L turned to shows while
/// it's said ([FootTheme]), only where none of these does: what's out of
/// reach, and its button, stand whole (loading.md, *Out of reach*). What a
/// first start's Ruddr stop says in the chat's place, the line doesn't
/// (design page 104, *The first minutes*): WSL's stays its own, and Pair
/// this app's its stop's (A537). While another app holds this one's pairing,
/// the machine is read by neither, so a wait for its reading says that.
class StartLine extends Notifier<FootLine?> {
  /// The waits on their way, a step's and the ask's, each shown once it
  /// has held for [onItsWayAfter], until it ends.
  final _step = _HeldWait();
  final _asked = _HeldWait();

  @override
  FootLine? build() {
    // Read once, then told each change: what it holds outlives what it
    // reads (Riverpod builds a notifier anew as what it watches changes).
    void again(Object? _, Object? _) => state = _said();
    ref
      ..listen(serverReachProvider, again)
      ..listen(startupProvider, again)
      ..listen<bool?>(
        machineProvider.select((machine) => machine.value?.coreAnswers),
        again,
      )
      ..listen<DiskTrouble?>(
        machineProvider.select((machine) => machine.value?.diskTrouble),
        again,
      )
      ..listen<AccountWatchers?>(
        machineProvider.select((machine) => machine.value?.fileWatchers),
        again,
      )
      ..listen(appPairingProvider, again)
      ..listen<PairingHere?>(pairHereProvider, again)
      ..listen<ThemeChoice?>(themeSaidProvider, again)
      ..listen<bool>(notificationsOffProvider.select((now) => now.said), again)
      ..listen<String?>(stopsAtSignOutProvider, again)
      ..listen<(bool, bool)>(
        firstMinutesProvider.select(
          (first) => (first?.at == FirstStop.ruddr, first?.step is PairRuddr),
        ),
        again,
      )
      ..onDispose(_step.end)
      ..onDispose(_asked.end);
    return _said();
  }

  FootLine? _said() {
    final reach = ref.read(serverReachProvider);
    final startup = ref.read(startupProvider);
    final machine = ref.read(machineProvider).value;
    final core = machine?.coreAnswers;
    final trouble = machine?.diskTrouble;
    final unpaired = switch (ref.read(appPairingProvider)) {
      _ when reach.lost => null,
      AppPairing.held => const FootUnpaired(),
      AppPairing.heldHere => switch (ref.read(pairHereProvider)) {
        (:final refused?) => FootPairFailed(refused),
        _ => const FootUnpaired(here: true),
      },
      _ => null,
    };
    void shown() => state = _said();
    final step = _step.holds(startup is StartupOnItsWay, onShown: shown);
    final asked = _asked.holds(startup is StartupChecking, onShown: shown);
    final theme = ref.read(themeSaidProvider);
    final first = ref.read(firstMinutesProvider);
    final firstAtRuddr = first?.at == FirstStop.ruddr;
    final line = switch (startup) {
      StartupWslOff() => const FootWslOff(),
      StartupWslSilent() ||
      StartupWslSetUp(silent: true) => const FootWslSilent(),
      StartupWslFailed(:final why) => FootWslFailed(why),
      StartupSetupFailed(:final why, :final update) => FootSetupFailed(
        why,
        update: update,
      ),
      StartupOnItsWay(step: StartStep.core) when unpaired != null => unpaired,
      StartupOnItsWay(step: final on) => step ? FootOnItsWay(on) : null,
      StartupChecking() => asked && reach.lost ? FootUnreached(reach) : null,
      StartupSwitchedOff() => reach.lost ? const FootSwitchedOff() : null,
      StartupServerFailed(:final why) =>
        reach.lost ? FootServerFailed(why) : null,
      // Said in the chat's place, at WSL's own stop.
      StartupWslSetUp() => null,
      StartupReading() => unpaired,
      StartupCoreRefused(:final why) =>
        reach.lost
            ? FootUnreached(reach)
            : _disk(trouble, keepsNothing: true) ?? FootCoreMissing(why),
      StartupIdle() =>
        reach.lost
            ? FootUnreached(reach)
            : unpaired ??
                  _disk(trouble, keepsNothing: true) ??
                  (core == false
                      ? const FootCoreMissing()
                      : _disk(trouble, keepsNothing: false)),
    };
    final saidThere =
        firstAtRuddr &&
        switch (line) {
          FootOnItsWay(
            step: StartStep.wsl || StartStep.setup || StartStep.server,
          ) =>
            true,
          FootOnItsWay(step: StartStep.core) => true,
          FootWslFailed() ||
          FootSetupFailed(update: false) ||
          FootCoreMissing() => true,
          FootUnpaired() || FootPairFailed() => first?.step is PairRuddr,
          _ => false,
        };
    final said = saidThere ? null : line;
    if (said != null) return said;
    if (machine?.fileWatchers case final watchers? when !reach.lost) {
      return FootFileWatchers(watchers);
    }
    if (ref.read(stopsAtSignOutProvider) case final command?) {
      return FootStopsAtSignOut(command);
    }
    if (ref.read(notificationsOffProvider).said) {
      return const FootCalledWhileOff();
    }
    return theme == null ? null : FootTheme(theme);
  }

  /// [trouble]'s line where it [keepsNothing], or where it's nearly full:
  /// a disk that keeps nothing comes before hc's core, which can't start on
  /// it, and one nearly full after it.
  static FootDisk? _disk(DiskTrouble? trouble, {required bool keepsNothing}) =>
      trouble != null && trouble.keepsNothing == keepsNothing
      ? FootDisk(trouble)
      : null;
}

/// A wait of the start line's: shown once it has held for [onItsWayAfter],
/// and for as long as it holds after; once it ends, the next starts
/// afresh.
class _HeldWait {
  Timer? _timer;
  var _shown = false;

  /// Whether the wait is shown, as it [holds] now: [onShown] is told once
  /// one that holds has held long enough.
  bool holds(bool holds, {required VoidCallback onShown}) {
    if (!holds) {
      end();
      return false;
    }
    if (_shown || _timer != null) return _shown;
    _timer = Timer(onItsWayAfter, () {
      _timer = null;
      _shown = true;
      onShown();
    });
    return false;
  }

  /// It ends.
  void end() {
    _timer?.cancel();
    _timer = null;
    _shown = false;
  }
}

/// [line] at the status bar's start (design page 41's `.reach`): painted
/// words that set it right on a click; WSL's off beside the gold Start the
/// WSL (n3); a step, Ruddr's face moving beside its words; or the theme
/// Ctrl+Shift+L turned to, by the kit's sun or moon, the one it draws now.
/// Each swaps for the next at once: the face's loop is all that moves
/// (motion.md).
///
/// One that [wraps], as the narrow frame's foot draws it ([StartLineFoot]),
/// takes as many lines as its words need, and a button stands under them
/// where it doesn't fit beside them (A401's round 5 ruling): a failure's
/// reason is read whole however narrow the window. One that doesn't is cut
/// with … in less room than it needs, and whole in its tip; its button stands
/// whole beside it (A523; L629).
class FootLineView extends ConsumerWidget {
  const FootLineView(this.line, {super.key, this.wraps = false});

  final FootLine line;
  final bool wraps;

  static const _startWsl = 'Start the WSL';
  static const _copy = 'Copy';

  /// The room between its words and the button beside them, and between the
  /// button and ×.
  static const _apart = 12.0;
  static const _beforeClose = 4.0;

  /// The least room [line] takes on the bar's one line while the figures
  /// after it can give it: its words whole ([FootWords.leastOf]), and its
  /// button.
  static double leastOf(BuildContext context, FootLine line) =>
      FootWords.leastOf(context, line.words, detailed: line.detailed) +
      _buttonWidth(context, line);

  /// What [line]'s button says; none where it has none.
  static String? _buttonOf(FootLine line) => switch (line) {
    FootWslOff() => _startWsl,
    FootUnpaired(here: true) => PairHere.label,
    FootCalledWhileOff() => openSettingsWords,
    FootCommand() => _copy,
    _ => null,
  };

  /// Whether [line] has × after its button, which takes it away.
  static bool _closes(FootLine line) =>
      line is FootCalledWhileOff || line is FootStopsAtSignOut;

  /// How wide [line]'s button stands, the room before it included; none
  /// where it has none.
  static double _buttonWidth(BuildContext context, FootLine line) =>
      switch (_buttonOf(line)) {
        final label? =>
          _apart +
              (line is FootCommand
                      ? CopiesCommand.smallWidthOf(context, label)
                      : Button.widthOf(context, label, small: true))
                  .ceilToDouble() +
              (_closes(line)
                  ? _beforeClose + IconButtonGhost.sideOf(small: true)
                  : 0),
        null => 0,
      };

  /// [words] with [line]'s button, which does [onPressed], or its [own], beside
  /// them while it fits there, else, where the line [wraps], under them. On the
  /// bar's one line, with no room for any of its words, they're the button's
  /// tip.
  /// One that closes has × after it, which does [onClose], and is no gold
  /// one: nothing waits on it.
  Widget _withButton(
    BuildContext context,
    Widget words,
    VoidCallback? onPressed, {
    Widget? own,
    VoidCallback? onClose,
  }) {
    Widget button =
        own ??
        Button(
          label: _buttonOf(line)!,
          look: onClose == null ? ButtonLook.primary : ButtonLook.plain,
          small: true,
          onPressed: onPressed,
        );
    if (onClose != null) {
      button = Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _beforeClose,
        children: [
          button,
          IconButtonGhost(glyph: Glyphs.x, label: 'Close', onPressed: onClose),
        ],
      );
    }
    if (wraps) {
      return Wrap(
        spacing: _apart,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [words, button],
      );
    }
    return LayoutBuilder(
      builder: (context, room) =>
          room.maxWidth <
              FootWords.widthOf(context, 'm…') + _buttonWidth(context, line)
          ? Tip(tip: line.words, child: button)
          : Row(
              mainAxisSize: MainAxisSize.min,
              spacing: _apart,
              children: [
                Flexible(child: words),
                button,
              ],
            ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hours = Hours.of(context);
    final startup = ref.read(startupProvider.notifier);
    Widget says(FootWords words) => wraps ? words : FootSays(line: words);
    void pairHere() => unawaited(ref.read(pairHereProvider.notifier).pair());
    return switch (line) {
      FootUnreached(:final reach) => UnreachedButton(
        reach: reach,
        onTap: startup.tryNow,
        wraps: wraps,
      ),
      FootSwitchedOff() => FootButton(
        words: line.words,
        detail: "in your Mac's Login Items",
        tip: 'Open Login Items',
        onTap: startup.openSwitch,
        wraps: wraps,
      ),
      FootServerFailed(:final why) => FootButton(
        words: line.words,
        detail: why,
        tip: 'Try again',
        onTap: startup.tryNow,
        wraps: wraps,
      ),
      FootWslOff() => _withButton(
        context,
        says(FootWords(words: line.words, wraps: wraps)),
        startup.startWsl,
      ),
      FootWslSilent() => says(FootWords(words: line.words, wraps: wraps)),
      FootOnItsWay() => says(
        FootWords(words: line.words, going: true, wraps: wraps),
      ),
      FootWslFailed(:final why) => FootButton(
        words: line.words,
        detail: why,
        tip: 'Try again',
        onTap: startup.startWsl,
        wraps: wraps,
      ),
      FootSetupFailed(:final why, :final update) => FootButton(
        words: line.words,
        detail: why,
        tip: 'Try again',
        onTap: update ? startup.update : startup.setUp,
        wraps: wraps,
      ),
      FootCoreMissing(:final why) => FootButton(
        words: line.words,
        detail: why ?? 'start it',
        tip: "Start hc's core",
        onTap: startup.startCore,
        wraps: wraps,
      ),
      FootUnpaired(here: true) => _withButton(
        context,
        says(FootWords(words: line.words, wraps: wraps)),
        pairHere,
      ),
      FootPairFailed(:final why) => FootButton(
        words: line.words,
        detail: why,
        tip: 'Try again',
        onTap: pairHere,
        wraps: wraps,
      ),
      FootUnpaired() => says(
        FootWords(words: line.words, detail: unpairedDetail, wraps: wraps),
      ),
      FootDisk(:final trouble) => HookConsumer(
        builder: (context, ref, _) {
          final now = useTime(
            ref.watch(clockProvider),
            (now) => diskTroubleChanges(trouble, now),
          );
          final detail = diskTroubleDetail(trouble, now, hours);
          return says(
            trouble.keepsNothing
                ? FootWords(words: line.words, detail: detail, wraps: wraps)
                : FootWords(
                    words: line.words,
                    detail: detail,
                    glyph: Glyphs.disk,
                    glyphInk: Palette.of(context).levelWarn,
                    wraps: wraps,
                  ),
          );
        },
      ),
      FootCalledWhileOff() => _withButton(
        context,
        says(
          FootWords(
            words: line.words,
            glyph: Glyphs.alert,
            glyphInk: Palette.of(context).levelWarn,
            wraps: wraps,
          ),
        ),
        () => unawaited(ref.read(notificationsOffProvider.notifier).open()),
        onClose: ref.read(notificationsOffProvider.notifier).close,
      ),
      FootCommand(:final command, :final more) => _withButton(
        context,
        LayoutBuilder(
          builder: (context, room) => Tip.rich(
            TextSpan(
              children: [
                // Its words first where they're cut.
                if (!wraps &&
                    FootWords.widthOf(context, line.words) > room.maxWidth)
                  TextSpan(text: '${line.words}. '),
                TextSpan(text: '$more\n'),
                TextSpan(
                  text: command,
                  style: const TextStyle(fontFamily: Fonts.mono),
                ),
              ],
            ),
            widest: FootWords.widestTip,
            child: FootWords(
              words: line.words,
              glyph: Glyphs.alert,
              glyphInk: Palette.of(context).levelWarn,
              wraps: wraps,
            ),
          ),
        ),
        null,
        own: CopiesCommand(
          command,
          label: _copy,
          look: ButtonLook.plain,
          small: true,
        ),
        onClose: _closes(line)
            ? ref.read(stopsAtSignOutProvider.notifier).close
            : null,
      ),
      FootTheme(:final choice) => says(
        FootWords(
          words: line.words,
          glyph: choice.glyph(MediaQuery.platformBrightnessOf(context)),
          wraps: wraps,
        ),
      ),
    };
  }
}
