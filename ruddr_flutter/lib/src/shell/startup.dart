import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/reach.dart';
import '../model/pairing.dart';
import '../widgets/buttons.dart';
import 'carried_server.dart';
import 'changes_state.dart';
import 'machine_state.dart';
import 'on_its_way.dart';
import 'out_of_reach.dart';
import 'pairing_state.dart';
import 'wsl.dart';

// What isn't running, brought back from the window's foot (startup.md;
// design page 41, 3; startup/p3 A): with no server, the Windows app asks
// WSL whether it runs, which starts nothing; with WSL off, the foot offers
// Start the WSL, and each step after your click says what it waits for,
// WSL, the server, then hc's core, a step that fails saying so in its own
// words, which try again. With the server up and no core answering it, the
// foot says so once, and starts it on a click. A Mac app whose server runs
// another build than the one it carries asks it once to restart from its
// own, and says so until it does (S309).

/// A step of the way back, by what it waits for, with its words and how
/// long it may take (startup.md's timeouts).
enum StartStep {
  /// WSL starts, while its `wsl.exe` runs.
  wsl('Starting WSL', Duration(seconds: 30)),

  /// The server starts, until it answers.
  server('Starting the server', Duration(seconds: 60)),

  /// hc's core starts, until the server says its core answers.
  core("Starting hc's core", Duration(seconds: 15)),

  /// The server the Mac app carries restarts from the app's build, until
  /// it says it runs that one (S309), in the server's time.
  update('Updating the server', Duration(seconds: 60));

  const StartStep(this.words, this.within);

  /// What the foot says while it's on its way, beside Ruddr's moving face,
  /// which ends them in … ([underWay]).
  final String words;

  final Duration within;
}

/// Where the way back stands (startup.md): nothing on it, WSL asked
/// whether it runs, WSL off, a step on its way, WSL's start failed, or hc's
/// core's refused.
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

/// The server couldn't start hc's core: [why], in its words.
final class StartupCoreRefused extends Startup {
  const StartupCoreRefused(this.why);

  final String why;
}

/// Whether the look for this machine's server as the window started found
/// one on 8740 to 8742, which `main` sets: with none found, WSL is asked
/// at once (startup.md; the map's answer 3). Found, unless one says.
final serverFoundAtStartProvider = Provider<bool>((ref) => true);

/// The way back, for the whole window (startup.md, *The app, on Windows*),
/// which keeps the distro each machine reading names for it (S250).
final startupProvider = NotifierProvider<StartupState, Startup>(
  StartupState.new,
);

class StartupState extends Notifier<Startup> {
  /// When the step on its way runs out of time.
  Timer? _limit;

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
  /// carries (S309): once at most.
  var _updateAsked = false;

  @override
  Startup build() {
    ref.onDispose(() => _limit?.cancel());
    ref.listen(serverReachProvider.select((reach) => reach.lost), (_, lost) {
      lost ? _lost() : _reached();
    });
    ref.listen(machineProvider, (_, machine) {
      if (machine case AsyncData(:final value)) {
        if (value.wslDistro case final distro?) {
          ref.read(wslDistroProvider.notifier).named(distro);
        }
        _readSinceLost = (answers: value.coreAnswers);
        _answers ? _read(value.coreAnswers) : _reached();
      }
    });
    ref.listen(
      changesProvider.select((known) => known.serverBuild),
      (_, _) => _compareBuilds(),
    );
    ref.listen(appPairingProvider, (_, _) => _compareBuilds());
    _answers =
        !ref.read(serverReachProvider).lost &&
        ref.read(serverFoundAtStartProvider);
    if (!_answers && ref.read(wslProvider) != null) {
      _ask(++_course);
      return const StartupChecking();
    }
    return const StartupIdle();
  }

  /// Opens every stream waiting to open again, at once, as a click on
  /// "Can't reach the server" asks, and asks WSL again whether it runs.
  void tryNow() {
    ref.read(serverReachProvider.notifier).tryNow();
    if (state is StartupIdle && !_answers) _check();
  }

  /// Starts WSL, as Start the WSL, or the words of a start that failed,
  /// ask: in the distro its server last named, else WSL's default; then
  /// waits for the server, then for hc's core.
  void startWsl() {
    final wsl = ref.read(wslProvider);
    if (wsl == null) return;
    _startWsl(wsl, _step(StartStep.wsl));
  }

  /// Starts hc's core, as "start it" asks, within the core's time from
  /// the click: the server says once its core answers, and in its words
  /// why it couldn't start one.
  void startCore() => _startCore(_step(StartStep.core));

  /// The server was lost: unless the way back is on it already, WSL is
  /// asked whether it runs.
  void _lost() {
    _answers = false;
    _readSinceLost = null;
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
  void _reached() {
    if (_answers) return;
    _answers = true;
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
  /// (S309; run-anywhere/p1 A). On a Mac whose app carries another build
  /// than the server runs, the start asks the server once to restart from
  /// the app's, and Updating the server… is on its way until the server
  /// says it runs the app's; a server that won't, or an ask that fails,
  /// ends it. The ask speaks for you, so it goes once the app is paired,
  /// with its token: one sent while its claim is under way would be
  /// refused. Either build unknown asks nothing.
  void _compareBuilds() {
    final carried = ref.read(carriedServerBuildProvider) ?? '';
    final build = ref.read(changesProvider).serverBuild;
    if (carried.isEmpty || build.isEmpty) return;
    if (build == carried) {
      if (state case StartupOnItsWay(step: StartStep.update)) _idle();
      return;
    }
    if (_updateAsked || ref.read(appPairingProvider) != AppPairing.paired) {
      return;
    }
    _updateAsked = true;
    unawaited(_update(_step(StartStep.update)));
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

  /// Asks WSL whether it runs, where there's a WSL to ask.
  void _check() {
    if (ref.read(wslProvider) == null) return _idle();
    final course = ++_course;
    _limit?.cancel();
    state = const StartupChecking();
    _ask(course);
  }

  /// WSL is off when the distro its server last named, else its default,
  /// isn't among those running. One that can't be read leaves today's
  /// words.
  Future<void> _ask(int course) async {
    final wsl = ref.read(wslProvider)!;
    var off = false;
    try {
      final running = await wsl.running();
      if (!ref.mounted) return;
      final distro = ref.read(wslDistroProvider) ?? await wsl.defaultDistro();
      off = distro == null ? running.isEmpty : !running.contains(distro);
    } catch (_) {
      // Unknown: the server is out of reach, as it says.
    }
    if (!ref.mounted || course != _course) return;
    state = off ? const StartupWslOff() : const StartupIdle();
  }

  Future<void> _startWsl(Wsl wsl, int course) async {
    String? why;
    try {
      await wsl.start(
        ref.read(wslDistroProvider),
        within: StartStep.wsl.within,
      );
    } on WslFailed catch (failed) {
      why = failed.words;
    } catch (error) {
      why = '$error';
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
    _step(StartStep.server);
    ref.read(serverReachProvider.notifier).tryNow();
  }

  /// Asks the server to start hc's core; once it has, the machine's
  /// reading says the core answers, within the time left.
  Future<void> _startCore(int course) async {
    try {
      await ref.read(backendProvider).startCore();
    } catch (error) {
      if (!ref.mounted || course != _course) return;
      _limit?.cancel();
      state = StartupCoreRefused(whyOf(error) ?? '$error');
    }
  }

  /// Puts [step] on its way, as a new course, which ends in its time with
  /// the foot as the reach and the core say; WSL's start ends itself in
  /// its own, stopping its `wsl.exe` ([Wsl.start]), as failed. Returns the
  /// course.
  int _step(StartStep step) {
    final course = ++_course;
    _limit?.cancel();
    state = StartupOnItsWay(step);
    if (step != StartStep.wsl) {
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
}

/// The server can't be reached: today's words, which try again.
final class FootUnreached extends FootLine {
  const FootUnreached(this.reach);

  final ServerReach reach;

  @override
  bool get painted => true;
}

/// WSL doesn't run, beside Start the WSL: nothing is wrong.
final class FootWslOff extends FootLine {
  const FootWslOff();

  @override
  bool get painted => false;
}

/// [step] is on its way, beside Ruddr's moving face.
final class FootOnItsWay extends FootLine {
  const FootOnItsWay(this.step);

  final StartStep step;

  @override
  bool get painted => false;
}

/// WSL didn't start, and [why]: the words try again.
final class FootWslFailed extends FootLine {
  const FootWslFailed(this.why);

  final String why;

  @override
  bool get painted => true;
}

/// No core answers the server; [why] its start was refused, else none
/// started yet: the words start it, the figures dimmed (design page 41,
/// 6).
final class FootCoreMissing extends FootLine {
  const FootCoreMissing([this.why]);

  final String? why;

  @override
  bool get painted => true;
}

/// Another holds this app's claim (S269; the pairing page, 12): the words
/// name `ruddr pairing reset`, which you run in your own terminal, with
/// nothing to click. The figures are as current as ever.
final class FootUnpaired extends FootLine {
  const FootUnpaired();

  @override
  bool get painted => true;

  @override
  bool get dimmed => false;
}

/// What the status bar's start says now; none for the bar as always. A
/// step, and the ask whether WSL runs, show nothing for their first
/// [onItsWayAfter], so one that's quicker never flickers (loading.md);
/// from then on each next step shows at once, as a wait that replaces one
/// already showing keeps it, with no new 500 ms (loading/p4 A).
FootLine? useFootLine(WidgetRef ref) {
  final reach = ref.watch(serverReachProvider);
  final startup = ref.watch(startupProvider);
  final core = ref.watch(
    machineProvider.select((machine) => machine.value?.coreAnswers),
  );
  final unpaired = ref.watch(appPairingProvider) == AppPairing.held;
  final step = useOnItsWay(switch (startup) {
    StartupOnItsWay(:final step) => step,
    _ => null,
  });
  final asked = useOnItsWay(startup is StartupChecking ? startup : null);
  return switch (startup) {
    StartupWslOff() => const FootWslOff(),
    StartupWslFailed(:final why) => FootWslFailed(why),
    StartupOnItsWay() => step == null ? null : FootOnItsWay(step),
    StartupChecking() =>
      asked != null && reach.lost ? FootUnreached(reach) : null,
    StartupReading() => null,
    StartupCoreRefused(:final why) =>
      reach.lost ? FootUnreached(reach) : FootCoreMissing(why),
    StartupIdle() =>
      reach.lost
          ? FootUnreached(reach)
          : unpaired
          ? const FootUnpaired()
          : core == false
          ? const FootCoreMissing()
          : null,
  };
}

/// [line] at the status bar's start (design page 41's `.reach`): painted
/// words that set it right on a click; WSL's off beside the gold Start the
/// WSL (n3); or a step, Ruddr's face moving beside its words. Each swaps
/// for the next at once: the face's loop is all that moves (motion.md).
class FootLineView extends ConsumerWidget {
  const FootLineView(this.line, {super.key});

  final FootLine line;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final startup = ref.read(startupProvider.notifier);
    return switch (line) {
      FootUnreached(:final reach) => UnreachedButton(
        reach: reach,
        onTap: startup.tryNow,
      ),
      FootWslOff() => Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 12,
        children: [
          const FootWords(words: "WSL isn't running"),
          Button(
            label: 'Start the WSL',
            look: ButtonLook.primary,
            small: true,
            onPressed: startup.startWsl,
          ),
        ],
      ),
      FootOnItsWay(:final step) => FootWords(
        words: underWay(step.words),
        going: true,
      ),
      FootWslFailed(:final why) => FootButton(
        words: "Couldn't start WSL",
        detail: why,
        tip: 'Try again',
        onTap: startup.startWsl,
      ),
      FootCoreMissing(:final why) => FootButton(
        words: "hc's core isn't running",
        detail: why ?? 'start it',
        tip: "Start hc's core",
        onTap: startup.startCore,
      ),
      FootUnpaired() => const FootWords(
        words: unpairedWords,
        detail: unpairedDetail,
      ),
    };
  }
}
