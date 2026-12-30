import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:ruddr_client/refusal_words.dart' show sentenceOf;

import 'programs.dart';
import 'server_setup.dart' show installWordsOf;
import 'sign_in_start.dart';
import 'window_place.dart';
import 'windows_processor.dart';
import 'windows_version.dart';
import 'wsl.dart';

// WSL put in for you, on a PC that has none (startup.md, *The first
// minutes*; design page 104, *With no WSL*; A465): behind one permission of
// Windows', with no terminal, and no name or password of Ubuntu's asked.
// Each step reads this PC first, so that Ruddr closed at any of them goes
// on from there as it opens, and nothing goes in twice.
//
// What it runs, and what says each state, is as S636's report found it on
// Windows itself: which file says WSL is here, what Windows answers to a No
// of yours and of a rule's, which mark says a restart is due, and that a
// distro of an empty folder tells virtualization off before any download.

/// A state of WSL's stop, with its words, as startup.md's table has them:
/// one with none can't be made.
enum WslStop {
  /// There's no WSL, or a part of Windows it needs is missing.
  asked(
    heading: 'Ruddr needs WSL',
    sentence: _needs,
    press: 'Install WSL',
    begun: false,
  ),

  /// Windows asks for your permission, in a window of its own.
  asking(
    heading: 'Ruddr needs WSL',
    sentence: _needs,
    waits: 'Windows is asking you',
  ),

  /// WSL goes in, then an Ubuntu, its user and its systemd.
  installing(
    heading: 'Installing WSL',
    sentence:
        "Windows' own Linux, about 800 MB from Microsoft. A few minutes on "
        'most connections.',
  ),

  /// Windows finishes a part of it as it starts, which only a restart does.
  restart(heading: 'Restart your PC', sentence: _finishes, press: 'Restart'),

  /// You clicked Restart, and Windows is closing what runs.
  restarting(
    heading: 'Restart your PC',
    sentence: _finishes,
    waits: 'Restarting',
  ),

  /// WSL's machine can't start, as virtualization is off.
  virtualizationOff(
    heading: "This PC can't run WSL yet",
    sentence:
        "Its virtualization is off. Microsoft's page shows how to turn it "
        'on, as the PC starts.',
    // Microsoft's page on it, which WSL's own error names.
    link: (
      words: "Microsoft's page",
      opens: 'https://aka.ms/enablevirtualization',
    ),
    press: 'Try again',
  ),

  /// The PC's rules refuse it, with nobody asked.
  notAllowed(
    heading: "This PC's rules don't allow it",
    sentence:
        'Whoever manages it can install WSL. Ruddr continues automatically '
        "once it's there.",
    begun: false,
  ),

  /// There's no WSL, and this Windows is from before the update that taught
  /// its `wsl.exe` to put one in ([WindowsVersion.putsWslIn]; A508).
  oldWindows(
    heading: 'Update Windows first',
    sentence:
        'WSL needs a newer Windows than this one. Windows Update has it, and '
        "Ruddr continues from here once it's in.",
    link: (words: 'Windows Update', opens: 'ms-settings:windowsupdate'),
    begun: false,
  ),

  /// The PC's processor is ARM's, which Ruddr's server isn't made for yet:
  /// nothing goes in, and nothing is pressed but the demo (A495).
  armProcessor(
    heading: 'This PC has an ARM processor',
    sentence:
        "Ruddr's server needs an Intel or AMD one for now. Its demo runs "
        'here, and shows what an agent asks and how you answer.',
    begun: false,
  ),

  /// It didn't go in, and why follows its sentence.
  failed(
    heading: 'Installing WSL',
    sentence: "WSL couldn't be installed · ",
    press: 'Try again',
    begun: false,
  ),

  /// Yours runs without systemd, which the server runs by; what turning it on
  /// ends there follows its sentence (A510).
  noSystemd(
    heading: 'Ruddr needs systemd in $_yours',
    sentence: "It keeps Ruddr's server running. Turning it on restarts $_yours",
    press: 'Turn it on',
  ),

  /// It's turned on, by your click, and yours starts again with it.
  turningOn(
    heading: 'Turning on systemd',
    sentence: '$_yours restarts, for a few seconds.',
  ),

  /// It couldn't be, or it never came: why is its sentence.
  notTurnedOn(heading: 'Turning on systemd', sentence: '', press: 'Try again'),

  /// Yours is of WSL's version 1, where systemd can't run.
  version1(
    heading: 'Ruddr needs WSL 2',
    sentence:
        '$_yours runs on WSL 1. This command converts it, in a few minutes, '
        'and Ruddr continues automatically: $_converts',
    press: 'Copy the command',
  ),

  /// Yours has no systemd to turn on.
  withoutSystemd(
    heading: 'Ruddr needs a Linux with systemd',
    sentence:
        '$_yours has none. Once another is there, such as Ubuntu, Ruddr '
        'continues automatically.',
  );

  const WslStop({
    required this.heading,
    required this.sentence,
    this.link,
    this.press,
    this.waits,
    this.begun = true,
  });

  /// Where a stop's words name your distro ([WslStopped.distro]).
  static const _yours = '%';

  /// What converts it to version 2, in a terminal of Windows'.
  static const _converts = 'wsl --set-version $_yours 2';

  static const _needs =
      "It's Windows' own Linux, where your agents run. Windows asks for your "
      'permission, and may need a restart.';
  static const _finishes =
      'Windows finishes WSL as it starts. Ruddr opens again '
      'automatically, and continues.';

  final String heading;
  final String sentence;

  /// The words of [sentence] that open something, and what, outside Ruddr;
  /// none for most.
  final StopLink? link;

  /// What its button says; none where there's nothing to press.
  final String? press;

  /// What stands in the button's place while Windows waits on you.
  final String? waits;

  /// Whether the line fills on past the stop, its work there begun.
  final bool begun;
}

/// The words of a stop's sentence that are a link, and the address it opens.
typedef StopLink = ({String words, String opens});

/// Where putting WSL in stands: at a [WslStop], or done.
sealed class WslStand {
  const WslStand();
}

/// It stands at [stop]; one that failed says [why], in Windows' or WSL's
/// own words, and one about a distro of yours names it, [distro].
@immutable
final class WslStopped extends WslStand {
  const WslStopped(this.stop, [this.why]) : distro = null;

  const WslStopped.about(String this.distro, this.stop, [this.why]);

  final WslStop stop;
  final String? why;
  final String? distro;

  String get heading => _named(stop.heading);

  /// Its sentence, whole.
  String get sentence => '${_named(stop.sentence)}${why ?? ''}';

  /// What its button copies, for you to run in a terminal; none for most.
  String? get command =>
      stop == WslStop.version1 ? _named(WslStop._converts) : null;

  String _named(String words) =>
      distro == null ? words : words.replaceAll(WslStop._yours, distro!);

  @override
  bool operator ==(Object other) =>
      other is WslStopped &&
      other.stop == stop &&
      other.why == why &&
      other.distro == distro;

  @override
  int get hashCode => Object.hash(stop, why, distro);
}

/// There's a WSL with a distro to set the server up in: the one of yours it
/// had, or the Ubuntu Ruddr [putIn], which no server has answered from yet.
final class WslReady extends WslStand {
  const WslReady({required this.here, required this.putIn});

  /// The distros here, WSL's default first; null where WSL can't say.
  final List<String>? here;

  final bool putIn;
}

/// A distro of yours runs systemd, or can't say, so the server can be set up
/// in it (A510): the one asked about, unless it's [another].
final class WslRunsSystemd extends WslStand {
  const WslRunsSystemd([this.another]);

  final String? another;
}

/// WSL doesn't answer (A683): the stop that stands stays, and it's looked at
/// again until WSL does.
final class WslQuiet extends WslStand {
  const WslQuiet();
}

/// What Windows answered as the app asked it to install WSL.
sealed class InstallAnswer {
  const InstallAnswer();
}

/// It was given: its installer runs as [process], and [ended] is how it
/// ends.
final class InstallGiven extends InstallAnswer {
  const InstallGiven(this.process, this.ended);

  final int process;
  final Future<int> ended;
}

/// It wasn't, with Windows' own [error].
final class InstallRefused extends InstallAnswer {
  const InstallRefused(this.error);

  /// ERROR_ACCESS_DISABLED_BY_POLICY: a rule of this PC's refused it, and
  /// Windows asked nobody. Any other is a prompt that ended with no Yes, as
  /// ERROR_CANCELLED, your No.
  static const byRule = 1260;

  final int error;
}

/// What putting WSL in asks of Windows itself. Windows' is
/// [WindowsInstaller]; a test answers one of its own.
abstract interface class WslInstaller {
  /// Asks Windows to run WSL's install as an administrator, for which it
  /// asks your permission, and returns once it was answered; or, where it
  /// [updates] Windows' old WSL, that one's update, which brings today's in.
  /// One that couldn't be asked throws [WslFailed].
  Future<InstallAnswer> ask({bool updates = false});

  /// Whether an installer the app started, [process], still runs.
  Future<bool> runs(int process);

  /// Restarts this PC, as you clicked; false where Windows won't.
  Future<bool> restart();
}

/// Windows' own, through its PowerShell, `tasklist.exe` and `shutdown.exe`,
/// with no window; a test names others.
final class WindowsInstaller implements WslInstaller {
  const WindowsInstaller({
    this.powerShell = 'powershell.exe',
    this.tasklist = 'tasklist.exe',
    this.shutdown = 'shutdown.exe',
  });

  final String powerShell;
  final String tasklist;
  final String shutdown;

  /// Asks as S636's look did: "runas" on Windows' own `wsl.exe`, hidden, with
  /// `$how`. It writes `asks you` as it's about to, `given` and the process as
  /// Windows says yes, then `ended` and its code, or `refused` and Windows'
  /// error.
  static const _ask = r'''
$ErrorActionPreference = 'Stop'
[Console]::Out.WriteLine('asks you')
$start = New-Object System.Diagnostics.ProcessStartInfo "$env:SystemRoot\System32\wsl.exe", $how
$start.UseShellExecute = $true
$start.Verb = 'runas'
$start.WindowStyle = 'Hidden'
try {
  $asked = [System.Diagnostics.Process]::Start($start)
} catch {
  [Console]::Out.WriteLine("refused $($_.Exception.GetBaseException().NativeErrorCode)")
  exit
}
[Console]::Out.WriteLine("given $($asked.Id)")
$asked.WaitForExit()
[Console]::Out.WriteLine("ended $($asked.ExitCode)")
''';

  /// Why, where PowerShell gave no words of its own.
  static const _notAsked = "Windows couldn't ask for your permission.";

  /// The old WSL's `wsl.exe` knows no `--no-distribution`, and says so with
  /// -1, while its update brings in the WSL that does (A508's look at a
  /// Windows Server 2022).
  ///
  /// Windows' prompt waits for you for as long as you take, and its installer
  /// runs as long as it needs; a PowerShell that asks nothing is stopped
  /// (A683).
  @override
  Future<InstallAnswer> ask({bool updates = false}) async {
    final how = updates ? '--update' : '--install --no-distribution';
    final Process process;
    try {
      process = await Process.start(powerShell, [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        "\$how = '$how'\n$_ask",
      ]);
    } on ProcessException catch (failed) {
      throw WslFailed(firstLineOf(failed.message) ?? _notAsked);
    }
    final wrong = process.stderr
        .transform(const Utf8Decoder(allowMalformed: true))
        .join();
    final said = StreamIterator(
      process.stdout
          .transform(const Utf8Decoder(allowMalformed: true))
          .transform(const LineSplitter())
          .map((line) => line.trim().split(' '))
          .where((words) => words.length == 2),
    );
    final bool any;
    try {
      any = await said.moveNext().timeout(answersWithin);
    } on TimeoutException {
      process.kill();
      wrong.ignore();
      throw const WslFailed(_notAsked);
    }
    if (any && (said.current.first != 'asks' || await said.moveNext())) {
      switch (said.current) {
        case ['given', final id] when int.tryParse(id) != null:
          return InstallGiven(int.parse(id), _ended(said));
        case ['refused', final error] when int.tryParse(error) != null:
          return InstallRefused(int.parse(error));
      }
    }
    throw WslFailed(firstLineOf(await wrong) ?? _notAsked);
  }

  /// How the installer ended, by the line written last; -1 for one whose
  /// end nobody saw.
  static Future<int> _ended(StreamIterator<List<String>> said) async {
    while (await said.moveNext()) {
      if (said.current case ['ended', final code]) {
        return int.tryParse(code) ?? -1;
      }
    }
    return -1;
  }

  /// By its process and its name, since Windows gives an ended one's number
  /// to another.
  @override
  Future<bool> runs(int process) async {
    try {
      final ran = await runWithin(tasklist, [
        '/FI',
        'PID eq $process',
        '/FI',
        'IMAGENAME eq wsl.exe',
        '/NH',
        '/FO',
        'CSV',
      ], within: answersWithin);
      return ran != null && ran.out.contains('"$process"');
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<bool> restart() async {
    try {
      final ran = await runWithin(shutdown, [
        '/r',
        '/t',
        '0',
      ], within: answersWithin);
      return ran?.code == 0;
    } on ProcessException {
      return false;
    }
  }
}

/// What this PC keeps of a WSL that's going in: the [process] of the
/// installer that ran last, until it was seen to end; how far the [ubuntu]
/// Ruddr puts in is, none for one it hasn't begun; and, where Windows needs a
/// restart before the installer can go on, when the Windows that needs it
/// started, [restart], since any later start of Windows is that restart.
typedef WslLeft = ({int? process, UbuntuLeft? ubuntu, DateTime? restart});

/// How far the Ubuntu Ruddr puts in is, from your press of Install WSL, for
/// which alone it puts one in (A486).
enum UbuntuLeft {
  /// You pressed, and it hasn't begun, as before a restart Windows needs.
  asked,

  /// It goes in, or its user and its systemd aren't there yet.
  begun,

  /// It's in, and no server has answered from it yet.
  ready,
}

/// The file it's kept in, beside the window's other files ([keptFileHere]),
/// from the first click until a server answers.
class WslSetUpFile {
  WslSetUpFile(this.file);

  final File file;

  static WslSetUpFile? here() => switch (keptFileHere('wsl-set-up.json')) {
    final file? => WslSetUpFile(file),
    null => null,
  };

  static const nothing = (process: null, ubuntu: null, restart: null);

  Future<WslLeft> read() async {
    try {
      if (jsonDecode(await file.readAsString())
          case final Map<String, Object?> kept) {
        return (
          process: switch (kept['process']) {
            final int process => process,
            _ => null,
          },
          ubuntu: UbuntuLeft.values
              .where((left) => left.name == kept['ubuntu'])
              .firstOrNull,
          restart: switch (kept['restart']) {
            final int at => DateTime.fromMillisecondsSinceEpoch(at),
            _ => null,
          },
        );
      }
    } on FileSystemException {
      // None kept.
    } on FormatException {
      // Not one.
    }
    return nothing;
  }

  /// Keeps [left], or nothing once there's nothing left.
  Future<void> write(WslLeft left) async {
    if (left == nothing) {
      try {
        await file.delete();
      } on FileSystemException {
        // None kept.
      }
      return;
    }
    await writeWhole(
      file,
      jsonEncode({
        'process': ?left.process,
        'ubuntu': ?left.ubuntu?.name,
        'restart': ?left.restart?.millisecondsSinceEpoch,
      }),
    );
  }
}

/// WSL put in for you, which `main` sets for a Windows app that carries its
/// server; none elsewhere.
final wslSetUpProvider = Provider<WslSetUp?>((ref) => null);

/// Puts WSL in, a stand at a time: each of its streams goes on as far as it
/// can by itself, and ends where it's ready, or where it waits on you.
class WslSetUp {
  WslSetUp({
    required this.wsl,
    required this.installer,
    required this.registry,
    required this.again,
    required this.kept,
    required this.person,
    this.machine,
    this.windows,
    this.started,
    this.installScript,
    Future<String?> Function()? named,
    Future<void> Function()? pause,
  }) : _named = named ?? _none,
       _pause = pause ?? _twoSeconds;

  final Wsl wsl;
  final WslInstaller installer;
  final Registry registry;
  final OpensAgain again;
  final WslSetUpFile? kept;

  /// Your name with Windows, which the Ubuntu's user takes ([linuxNameOf]).
  final String person;

  /// This PC's processor ([WindowsProcessor.here]); null where Windows
  /// doesn't say, which is taken for one the server runs on.
  final int? machine;

  /// This PC's Windows ([WindowsVersion.here]); null where it doesn't say,
  /// which is taken for one that puts WSL in.
  final WindowsVersion? windows;

  /// When this PC's Windows started ([windowsStarted]); null where it doesn't
  /// say, and then no restart is known to be due from before.
  final DateTime? started;

  /// The install.sh the app carries, which turns systemd on in a distro as an
  /// install in a terminal does; none for an app that carries none.
  final Stream<List<int>> Function()? installScript;

  /// The distro a server of Ruddr's last named, of which nothing is asked;
  /// null for none.
  final Future<String?> Function() _named;

  static Future<String?> _none() async => null;

  /// Between two looks at what the app can't be told of: an installer an
  /// earlier start ran, a WSL someone else puts in, or a restart you cancel.
  final Future<void> Function() _pause;

  static Future<void> _twoSeconds() =>
      Future<void>.delayed(const Duration(seconds: 2));

  /// The distro Ruddr puts in, as Microsoft names it: the Ubuntu of now.
  static const ubuntu = 'Ubuntu';

  /// The key WSL's install leaves until Windows starts again, naming the
  /// parts of Windows it turned on.
  static const _waitsForRestart =
      '${SignInStart.currentVersion}\\Lxss\\InstallStatus';

  /// The service WSL's machine runs on, which its part of Windows brings.
  static const _machineService = r'SYSTEM\CurrentControlSet\Services\vmcompute';

  /// The service of Windows' old WSL, once it's on (A508).
  static const _oldService = r'SYSTEM\CurrentControlSet\Services\LxssManager';

  /// The key Windows keeps while a part of it, turned on or off, waits for
  /// its next start.
  static const _partsWait =
      r'SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing'
      r'\RebootPending';

  /// How long the Ubuntu's own start may take, and each of its commands.
  static const _startWithin = Duration(minutes: 3);

  /// Whether Windows' installer ended well since the app started: a part of
  /// Windows missing still is then waiting on a restart, one whose mark
  /// another administrator's registry has, as where they gave it.
  var _given = false;

  /// Whether you pressed Install WSL, in this start or, as [kept] says, in
  /// one before it that hadn't done what you asked. A No to Windows takes it
  /// back.
  var _pressed = false;

  /// Whether that press is this start's, and still to open an Ubuntu of
  /// yours that nobody has.
  var _opens = false;

  /// The latest of the streams asked for: a press ends the looks before it.
  var _turn = 0;

  /// Goes on from where this PC stands, and looks on for what comes to it
  /// some other way: WSL is out for a moment while it's updated, and you may
  /// be putting it in yourself, its distro minutes after it. Without your
  /// press, Ruddr adds none of its own, which would go in beside yours
  /// (A486).
  ///
  /// On an ARM PC it goes no further than to say so, whatever is there: its
  /// WSL runs ARM's programs, and Ruddr's server would never start in it.
  ///
  /// A WSL that doesn't answer ends the stream with [WslSilent], here and as
  /// WSL is put in: what's kept is as it was, and this goes on from there, asked
  /// again (A683). Under a stop for a distro's systemd it's told instead, and
  /// looked at again ([WslQuiet]).
  Stream<WslStand> goOn() async* {
    final turn = ++_turn;
    if (machine == WindowsProcessor.arm64) {
      yield const WslStopped(WslStop.armProcessor);
      return;
    }
    var left = await kept?.read() ?? WslSetUpFile.nothing;
    if (left.process case final process?) {
      while (await installer.runs(process)) {
        yield const WslStopped(WslStop.installing);
        await _pause();
      }
      left = (process: null, ubuntu: left.ubuntu, restart: left.restart);
      await kept?.write(left);
    }
    _pressed = _pressed || left.ubuntu != null;
    // What a distro said of its first questions, asked until it answers.
    final said = <String, String>{};
    while (turn == _turn) {
      var stop = WslStop.asked;
      if (await wsl.installed()) {
        final distros = await wsl.distros();
        // Before Windows 11, WSL can't say until the restart its install made
        // due (A508). Where that isn't why, what it says as it starts is what
        // you read.
        final lacks = _lacksMachine || distros == null && await wsl.lacksPart();
        if (distros == null && !lacks) {
          yield const WslReady(here: null, putIn: false);
          return;
        }
        final yours = yoursOf(distros ?? const []);
        if (left.ubuntu case UbuntuLeft.begun || UbuntuLeft.ready
            when distros != null) {
          if (yours.contains(ubuntu)) {
            if (left.ubuntu == UbuntuLeft.ready) {
              yield WslReady(here: distros, putIn: true);
            } else {
              yield* _finish();
            }
            return;
          }
          // It didn't go in, or it went since: an Ubuntu there later is yours.
          left = _asked;
          await kept?.write(left);
        }
        if (yours.isNotEmpty) {
          // It answers only once it has started, which can take a while.
          if (said.isEmpty && !await _wasOpened(yours)) {
            yield WslStopped(_pressed ? WslStop.installing : stop);
          }
          final there = await _isThere(yours, said, turn);
          // A press meanwhile looks for itself, and opens the one window.
          if (turn != _turn) return;
          if (there) {
            await kept?.write(WslSetUpFile.nothing);
            yield WslReady(here: distros, putIn: false);
            return;
          }
          if (_pressed) stop = WslStop.installing;
        } else if (registry.has(_waitsForRestart) || lacks && _given) {
          yield const WslStopped(WslStop.restart);
          return;
        } else if (_pressed && !lacks) {
          yield* _putUbuntuIn();
          return;
        }
        _opens = false;
      } else if (_isThisStart(left.restart)) {
        yield const WslStopped(WslStop.restart);
        return;
      } else if (windows?.putsWslIn == false) {
        stop = WslStop.oldWindows;
      }
      yield WslStopped(stop);
      await _pause();
    }
  }

  /// What's kept from your press on, until its Ubuntu begins to go in.
  static const _asked = (
    process: null,
    ubuntu: UbuntuLeft.asked,
    restart: null,
  );

  /// Whether [start] is when the Windows running now started, by its clock,
  /// which can be set a little between two readings: another start of it is a
  /// restart later at least.
  bool _isThisStart(DateTime? start) => switch (started) {
    final started? when start != null =>
      start.difference(started).abs() < const Duration(minutes: 1),
    _ => false,
  };

  /// Whether a distro of [yours] is there to go on in, with its person: not
  /// one that still goes in, nor one with its first questions to ask. That
  /// one starts as root until they're answered, and Ruddr and your agents
  /// would run as root in it (A486).
  ///
  /// WSL's entry says so at each look, whichever window they were answered
  /// in, and the distro itself, whether it was given its person some other
  /// way; [said] keeps its answer. WSL holds any command in it back until its
  /// questions are over, so one with no answer in [_startWithin] still asks
  /// them, and is asked again (A506). Your press opens a window on the
  /// questions, where none has them open. A window closed on them stops the
  /// distro a while later, which brings Install WSL back.
  Future<bool> _isThere(
    List<String> yours,
    Map<String, String> said,
    int turn,
  ) async {
    if (await _wasOpened(yours)) return true;
    final distro = yours.first;
    if (await wsl.standOf(distro) == DistroStand.goingIn) return false;
    final first = !said.containsKey(distro);
    if (first) {
      final ran = await wsl.exec(distro, [
        'sh',
        '-c',
        _firstQuestions,
      ], within: _startWithin);
      if (ran == null || turn != _turn) return false;
      said[distro] = ran.out.trim();
    }
    final has = said[distro];
    if (has != _unasked && has != _asking) return true;
    if (first && _opens && has == _unasked) {
      await wsl.open(distro);
    } else if (!first && _pressed && !(await wsl.running()).contains(distro)) {
      _pressed = false;
      await kept?.write(WslSetUpFile.nothing);
    }
    return false;
  }

  /// Whether nothing is left to ask of [yours]: a server runs in one, or
  /// WSL's default among them, which one would go in, was opened before.
  Future<bool> _wasOpened(List<String> yours) async =>
      yours.contains(await _named()) ||
      await wsl.standOf(yours.first) == DistroStand.opened;

  /// What [_firstQuestions] says of a distro that has them to ask, and of
  /// one that's asking them now.
  static const _unasked = 'unasked';
  static const _asking = 'asking';

  /// Says [_unasked] or [_asking] of a distro that starts as root with no
  /// user named, and has a program for its first start, which asks for one.
  static const _firstQuestions =
      r'''
[ "$(id -u)" = 0 ] || exit 0
! grep -qs '^default' /etc/wsl.conf || exit 0
asks=$(sed -n '/^\[oobe\]/,/^\[/s/^command *= *\([^ ]*\).*/\1/p' /etc/wsl-distribution.conf 2> /dev/null)
[ -n "$asks" ] || exit 0
'''
      'if printf %s "\$asks" | grep -qsFf - /proc/[0-9]*/cmdline; '
      'then echo $_asking; else echo $_unasked; fi';

  /// Whether the part of Windows WSL's machine runs on is missing.
  bool get _lacksMachine => !registry.has(_machineService, ofMachine: true);

  /// Whether a part of Windows WSL needs is missing: that one, or, before
  /// Windows 11, WSL's own, as WSL says itself (A508).
  Future<bool> get _lacksPart async => _lacksMachine || await wsl.lacksPart();

  /// Asks Windows for WSL, as Install WSL does, and goes on once it's in;
  /// where it's in already, it goes on at once, as only a distro is missing,
  /// which Windows asks nothing about. Your No brings the button back. A
  /// rule's says so. It looks from then on for a WSL that came some other
  /// way.
  ///
  /// Where Windows' old WSL is on, its update brings today's in, and turns no
  /// part of Windows on: one that's missing still is then asked for as well
  /// (A508).
  Stream<WslStand> install() async* {
    _turn++;
    _pressed = _opens = true;
    if (await wsl.installed() && !await _lacksPart) {
      final left = await kept?.read() ?? WslSetUpFile.nothing;
      if (left == WslSetUpFile.nothing) await kept?.write(_asked);
      yield* goOn();
      return;
    }
    final updates =
        !await wsl.installed() && registry.has(_oldService, ofMachine: true);
    yield const WslStopped(WslStop.asking);
    final InstallAnswer answer;
    try {
      answer = await installer.ask(updates: updates);
    } on WslFailed catch (failed) {
      yield WslStopped(WslStop.failed, failed.words);
      return;
    }
    switch (answer) {
      case InstallRefused(error: InstallRefused.byRule):
        do {
          yield const WslStopped(WslStop.notAllowed);
          await _pause();
        } while (!await wsl.installed() || await _lacksPart);
      case InstallRefused():
        _pressed = _opens = false;
        yield const WslStopped(WslStop.asked);
      case InstallGiven(:final process, :final ended):
        yield const WslStopped(WslStop.installing);
        final left = await kept?.read() ?? WslSetUpFile.nothing;
        final ubuntu = left.ubuntu ?? UbuntuLeft.asked;
        await kept?.write((process: process, ubuntu: ubuntu, restart: null));
        final code = await ended;
        await kept?.write((process: null, ubuntu: ubuntu, restart: null));
        if (code != 0 || !await _comesIn()) {
          // The old WSL, turned on or off since Windows started, takes no
          // update until it starts again (A508). Windows' mark stands for its
          // own updates too, so it's read only here, where the installer
          // failed, and what's kept is that this start of Windows can't.
          if (registry.has(_waitsForRestart) ||
              registry.has(_partsWait, ofMachine: true)) {
            await kept?.write((
              process: null,
              ubuntu: ubuntu,
              restart: started,
            ));
            yield const WslStopped(WslStop.restart);
            return;
          }
          await kept?.write(left);
          yield WslStopped(WslStop.failed, notInstalledWords(code));
          return;
        }
        if (updates && await _lacksPart) {
          yield* install();
          return;
        }
        _given = _given || !updates;
    }
    yield* goOn();
  }

  /// Whether WSL is in, its installer ended well: WSL's package can put its own
  /// files in a while after that, within a minute at A508's look.
  Future<bool> _comesIn() async {
    for (var look = 0; look < _looksForFiles; look++) {
      if (await wsl.installed()) return true;
      await _pause();
    }
    return wsl.installed();
  }

  /// How long they have, in looks: some 3 minutes.
  static const _looksForFiles = 90;

  /// Tries again what failed: WSL's install where it isn't here, which
  /// Windows asks about again, else on from where this PC stands.
  Stream<WslStand> tryAgain() async* {
    yield* await wsl.installed() ? goOn() : install();
  }

  /// Looks for a distro of yours that runs systemd, which the server runs by,
  /// before it's set up in [distro], or in WSL's default (A510). One without
  /// it stands at a stop until it runs it, by your press ([turnOn]) or by your
  /// own hand; one of WSL's version 1, until you've converted it; and where
  /// there's none to turn on, the next of yours is looked at, or waited for.
  Stream<WslStand> needsSystemd(String? distro) {
    _for = distro;
    _opens = false;
    _without.clear();
    return _untilSystemd();
  }

  /// The distro the server is for, none where it's WSL's default, and those
  /// of yours that have no systemd to turn on.
  String? _for;
  final _without = <String>{};

  /// What the stop of [WslStop.noSystemd] said runs in the distro it's about;
  /// none once your press ended it.
  var _runs = const <String>[];

  /// How many more looks go by before that distro is asked again.
  var _looksLeft = 0;

  /// How many go by between two asks: longer than the 15 s WSL leaves a distro
  /// that nothing uses, so that Ruddr doesn't hold up one whose settings you
  /// changed.
  static const _looksApart = 15;

  /// Where that stands, look after look, from [stop], what stands until then;
  /// none before the first.
  Stream<WslStand> _untilSystemd([WslStopped? stop]) async* {
    final turn = ++_turn;
    // What a distro said of its first questions, asked until it answers.
    final said = <String, String>{};
    while (turn == _turn) {
      WslStand stand;
      try {
        stand = await _systemdStand(stop, said, turn);
      } on WslSilent {
        if (stop == null) rethrow;
        // Asked again at the next look, however long ago it was before.
        _looksLeft = 0;
        stand = const WslQuiet();
      } on WslFailed {
        // It can't say: the install does, or the next look.
        stand = stop ?? const WslRunsSystemd();
      }
      if (turn != _turn) return;
      yield stand;
      if (stand is WslRunsSystemd) return;
      if (stand case final WslStopped stands) stop = stands;
      await _pause();
    }
  }

  /// Where that stands now. The first look takes the distro the server is for
  /// as it is, since what came before waited for its person; any other, and
  /// one put in anew under a stop, is waited for ([_isThere]). One that a stop
  /// asks to turn on is asked again only while it runs, so that no look starts
  /// one you closed, and at once after it stopped, which is when its settings
  /// are read.
  Future<WslStand> _systemdStand(
    WslStopped? stop,
    Map<String, String> said,
    int turn,
  ) async {
    final here = await wsl.distros();
    if (here == null && stop != null) return stop;
    if (here != null) {
      said.removeWhere((distro, _) => !here.contains(distro));
      _without.retainAll(here);
    }
    final yours = {
      if (_for case final distro? when here?.contains(distro) ?? true) distro,
      ...yoursOf(here ?? const []),
    };
    if (yours.isEmpty) return stop ?? const WslRunsSystemd();
    var waits = false;
    for (final each in yours.difference(_without)) {
      if ((stop != null || each != yours.first) &&
          !await _isThere([each], said, turn)) {
        waits = true;
        continue;
      }
      if (await wsl.isVersion1(each)) {
        return WslStopped.about(each, WslStop.version1);
      }
      final stands = stop?.stop == WslStop.noSystemd && stop?.distro == each;
      if (stands) {
        if (!(await wsl.running()).contains(each)) {
          _looksLeft = 0;
          return stop!;
        }
        if (_looksLeft-- > 0) return stop!;
      }
      _looksLeft = _looksApart;
      final (:systemd, :runs) = await _systemdIn(
        each,
        within: stands ? answersWithin : _startWithin,
      );
      switch (systemd) {
        case _Systemd.on:
          return WslRunsSystemd(
            each == (_for ?? here?.firstOrNull) ? null : each,
          );
        case _Systemd.none:
          _without.add(each);
        case _Systemd.off:
          if (stands) return stop!;
          _runs = runs;
          return WslStopped.about(each, WslStop.noSystemd, _endsWith(runs));
      }
    }
    return waits && stop != null
        ? stop
        : WslStopped.about(yours.first, WslStop.withoutSystemd);
  }

  /// Turns systemd on in the distro [stop] is about, as your press asks, and
  /// starts it again; what runs there ends. Where something runs that the stop
  /// didn't say, nothing ends: it says it anew, that first, and waits for
  /// another press.
  Stream<WslStand> turnOn(WslStopped stop) async* {
    final turn = ++_turn;
    final distro = stop.distro!;
    var systemd = _Systemd.on;
    var runs = const <String>[];
    try {
      if (await _isThere([distro], {}, turn)) {
        (:systemd, :runs) = await _systemdIn(distro, within: _startWithin);
      }
    } on WslSilent {
      if (turn != _turn) return;
      _looksLeft = 0;
      yield const WslQuiet();
    } on WslFailed {
      // It can't say: the next look does.
    }
    if (turn != _turn) return;
    if (systemd != _Systemd.off) {
      yield* _untilSystemd(stop);
      return;
    }
    final come = {...runs}..removeAll(_runs);
    if (come.isNotEmpty) {
      _runs = [...come, ...runs.where((name) => !come.contains(name))];
      final anew = WslStopped.about(
        distro,
        WslStop.noSystemd,
        _endsWith(_runs),
      );
      yield anew;
      yield* _untilSystemd(anew);
      return;
    }
    yield WslStopped.about(distro, WslStop.turningOn);
    WslStopped notWritten(String why) => WslStopped.about(
      distro,
      WslStop.notTurnedOn,
      "systemd couldn't be turned on · ${sentenceOf(why)}",
    );
    try {
      final written = await wsl.exec(
        distro,
        ['sh', '-s', '--', '--systemd'],
        user: 'root',
        within: _startWithin,
        input: installScript?.call(),
      );
      if (written == null || written.code != 0) {
        yield notWritten(
          written == null
              ? _lastWords(null, distro)
              : installWordsOf(written.err),
        );
        return;
      }
      _runs = const [];
      if (!await _startsWithSystemd(distro)) {
        yield WslStopped.about(distro, WslStop.notTurnedOn, _noSystemd(distro));
        return;
      }
    } on WslFailed catch (wrong) {
      yield notWritten(wrong.words);
      return;
    }
    yield* _untilSystemd(WslStopped.about(distro, WslStop.turningOn));
  }

  /// How [distro] stands with systemd, and what runs in it, by their names,
  /// each once: a terminal's shells last, and none of WSL's own programs, nor
  /// the `sleep` that Ruddr holds WSL with. One that can't say is taken for one
  /// that runs it: the install then says what's wrong. One that hasn't answered
  /// [within] throws [WslSilent] (A683).
  Future<({_Systemd systemd, List<String> runs})> _systemdIn(
    String distro, {
    required Duration within,
  }) async {
    CommandRun? ran;
    try {
      ran = await wsl.exec(
        distro,
        ['sh', '-c', _systemdAsk],
        user: 'root',
        within: within,
      );
      if (ran == null) throw const WslSilent();
    } on WslSilent {
      rethrow;
    } on WslFailed {
      // It can't say.
    }
    final [first, ...rest] = const LineSplitter().convert(
      ran == null || ran.code != 0 || ran.out.trim().isEmpty
          ? _Systemd.on.name
          : ran.out.trim(),
    );
    final names = {for (final name in rest) name.trim()}
      ..removeAll(const {'', 'sleep'});
    return (
      systemd: _Systemd.values.asNameMap()[first.trim()] ?? _Systemd.on,
      runs: [...names.difference(_shells), ...names.intersection(_shells)],
    );
  }

  static const _shells = {'sh', 'bash', 'dash', 'zsh', 'fish'};

  /// Says `on` where systemd runs, `none` where it isn't there to turn on,
  /// else `off`, then what runs, a name a line. WSL's own programs are each
  /// `/init`, and the shell that asks is the only other one that isn't yours.
  ///
  /// Each is named as it was started, since `comm` calls every node
  /// `MainThread`: by its file's name, or, for one that wrote a title of its
  /// own there, as `postgres: 14/main: checkpointer`, the title's first word;
  /// by `comm` where it says nothing.
  static const _systemdAsk = r'''
if [ -d /run/systemd/system ]; then echo on; exit 0; fi
if [ ! -x /lib/systemd/systemd ] && [ ! -x /usr/lib/systemd/systemd ]; then echo none; exit 0; fi
echo off
for each in /proc/[0-9]*; do
  [ "${each##*/}" != "$$" ] || continue
  runs=$(readlink "$each/exe" 2> /dev/null) || continue
  [ "$runs" != /init ] || continue
  name=$(tr '\0' '\n' < "$each/cmdline" 2> /dev/null | head -n 1)
  [ -e "$name" ] || name=${name%%[: ]*}
  name=${name##*/}
  name=${name#-}
  [ -n "$name" ] || name=$(cat "$each/comm" 2> /dev/null) || :
  echo "$name"
done
''';

  /// Restarts this PC, as you clicked, the app open again after it. The
  /// button comes back where Windows won't, and once the app has stood for
  /// [_looksAtRestart] looks: a program with work not saved holds a restart,
  /// and you may cancel it there, of which Windows tells nobody.
  Stream<WslStand> restart() async* {
    yield const WslStopped(WslStop.restarting);
    await again.ask();
    if (await installer.restart()) {
      for (var look = 0; look < _looksAtRestart; look++) {
        await _pause();
      }
    }
    yield const WslStopped(WslStop.restart);
  }

  /// How long a restart under way has to close the app, in looks: some 16 s,
  /// where Windows gives each program 5.
  static const _looksAtRestart = 8;

  /// A server answers, so nothing is left to go on with.
  Future<void> over() async => await kept?.write(WslSetUpFile.nothing);

  /// Puts an Ubuntu in, once WSL's machine is known to start, which takes a
  /// moment where Ubuntu's download takes minutes, unless one of yours came
  /// meanwhile, before it or first of the two, which it then goes on in. That
  /// Ruddr puts it in is kept as it begins, for a start after this one, and
  /// not past an install that failed, of which your press alone is: an Ubuntu
  /// there after it is yours, and with none, the next start tries again
  /// (A523).
  Stream<WslStand> _putUbuntuIn() async* {
    yield const WslStopped(WslStop.installing);
    try {
      // The one it's tried with is WSL's first as well.
      await wsl.skipWelcome();
      final tried = await wsl.tryMachine();
      if (tried != null && _saysOff(tried)) {
        yield const WslStopped(WslStop.virtualizationOff);
        return;
      }
      if (await _yoursCame) {
        yield* goOn();
        return;
      }
      await kept?.write(_begun);
      Future<void>? noted;
      final put = await wsl.install(
        ubuntu,
        started: (process) => noted = kept?.write((
          process: process,
          ubuntu: UbuntuLeft.begun,
          restart: null,
        )),
      );
      await noted;
      await kept?.write(_begun);
      // Where WSL has a part of Windows to turn on first, it does that alone,
      // puts no distro in, and says that all went well, with a restart due
      // (`WslClient.cpp`'s Install). So it does beside Hyper-V, which has the
      // service of WSL's machine, though not its part (A508).
      if (registry.has(_waitsForRestart) ||
          put.code == 0 && await _isntIn(ubuntu)) {
        yield const WslStopped(WslStop.restart);
        return;
      }
      if (put.code != 0) {
        await kept?.write(_asked);
        if (await _yoursCame) {
          yield* goOn();
          return;
        }
        yield _saysOff(put)
            ? const WslStopped(WslStop.virtualizationOff)
            : WslStopped(WslStop.failed, installWhy(put, ubuntu));
        return;
      }
    } on WslSilent {
      // What's kept stands: its Ubuntu may be in.
      rethrow;
    } on WslFailed catch (failed) {
      await kept?.write(_asked);
      yield WslStopped(WslStop.failed, failed.words);
      return;
    }
    yield* _finish();
  }

  /// What's kept while its Ubuntu goes in, with no installer running.
  static const _begun = (
    process: null,
    ubuntu: UbuntuLeft.begun,
    restart: null,
  );

  /// Whether [distro] isn't here, by a list WSL can give.
  Future<bool> _isntIn(String distro) async =>
      (await wsl.distros())?.contains(distro) == false;

  Future<bool> get _yoursCame async =>
      yoursOf(await wsl.distros() ?? const []).isNotEmpty;

  /// Whether WSL [said] its machine can't start, as virtualization is off:
  /// by its error's name, which no language changes.
  static bool _saysOff(CommandRun said) =>
      said.code != 0 &&
      '${said.out}${said.err}'.contains('HCS_E_HYPERV_NOT_INSTALLED');

  /// Makes the new Ubuntu's user, whom it starts as from its next start on,
  /// then starts it until their systemd answers, which the server runs on:
  /// a first start's can come too late for WSL, and then only another start
  /// has it (S636's report). Each part does nothing where it's done. One
  /// that starts as a user Ruddr didn't make is yours, and is left as it is:
  /// Ruddr's own may have failed with the app closed, and yours gone in
  /// since, under the same name.
  Stream<WslStand> _finish() async* {
    yield const WslStopped(WslStop.installing);
    try {
      final whose = await wsl.exec(ubuntu, [
        'sh',
        '-c',
        _whose,
      ], within: _startWithin);
      if (whose == null || whose.code != 0) {
        yield WslStopped(WslStop.failed, _lastWords(whose));
        return;
      }
      if (whose.out.trim() == _yours) {
        await kept?.write(WslSetUpFile.nothing);
        yield WslReady(here: await wsl.distros(), putIn: false);
        return;
      }
      if (await wsl.isVersion1(ubuntu)) {
        // Ruddr asks WSL not to make one ([WslExe.install]): the stop's command
        // converts it, and this goes on once it has (A508).
        final turn = _turn;
        yield WslStopped.about(ubuntu, WslStop.version1);
        do {
          await _pause();
          if (turn != _turn) return;
        } while (await wsl.isVersion1(ubuntu));
        yield const WslStopped(WslStop.installing);
      }
      final made = await wsl.exec(
        ubuntu,
        ['sh', '-c', _makeUser, 'sh', linuxNameOf(person)],
        user: 'root',
        within: _startWithin,
      );
      if (made == null || made.code != 0) {
        yield WslStopped(WslStop.failed, _lastWords(made));
        return;
      }
      if (!await _startsWithSystemd(ubuntu)) {
        yield WslStopped(WslStop.failed, _noSystemd(ubuntu));
        return;
      }
    } on WslSilent {
      rethrow;
    } on WslFailed catch (failed) {
      yield WslStopped(WslStop.failed, failed.words);
      return;
    }
    await kept?.write((process: null, ubuntu: UbuntuLeft.ready, restart: null));
    yield WslReady(here: await wsl.distros(), putIn: true);
  }

  /// Ends [distro] and starts it again until its systemd answers, three times
  /// at most, and whether it did.
  Future<bool> _startsWithSystemd(String distro) async {
    for (var start = 0; start < 3; start++) {
      await wsl.terminate(distro);
      final up = await wsl.exec(distro, [
        'sh',
        '-c',
        _systemd,
      ], within: _startWithin);
      if (up?.code == 0) return true;
    }
    return false;
  }

  static String _noSystemd(String distro) => "$distro's systemd didn't start";

  /// Why what [ran] in Ubuntu failed: a command's last words, or WSL's own
  /// first ones, whose last send you to its issues, after its error's name.
  static String _lastWords(CommandRun? ran, [String distro = ubuntu]) {
    if (ran == null) {
      return "$distro didn't start in ${_startWithin.inMinutes} minutes";
    }
    String? wordsIn(String text) =>
        text.contains(' Wsl/') ? firstLineOf(text) : lastLineOf(text);
    return wordsIn(ran.err) ??
        wordsIn(ran.out) ??
        '$distro stopped before it was ready (code ${ran.code}).';
  }

  /// Waits for systemd to say it's up, 2 minutes at most: right after a
  /// start it takes no question yet.
  static const _waitUp = r'''
until case $(systemctl is-system-running 2> /dev/null) in running | degraded) ;; *) false ;; esac; do
  [ "$(cut -d. -f1 /proc/uptime)" -lt "$until" ] || exit 1
  sleep 1
done
''';

  static const _until =
      r'until=$(($(cut -d. -f1 /proc/uptime) + 120))'
      '\n';

  /// The first line of the `/etc/wsl.conf` Ruddr writes.
  static const _ruddrs = '# Ruddr put this Ubuntu in.';

  /// What [_whose] says of an Ubuntu that's yours.
  static const _yours = 'yours';

  /// Says [_yours] of one that starts as a user of its own, unless it's the
  /// one Ruddr made there. A new one starts as root until its first start
  /// asked for a name, which Ruddr's never does.
  static const _whose =
      '[ "\$(id -u)" = 0 ] || '
      "grep -qxF '$_ruddrs' /etc/wsl.conf 2> /dev/null || "
      'echo $_yours';

  /// The user $1, or `ruddr` where a user or a group of the system's has
  /// that name, as `staff` is a group and no user: as Ubuntu's own first
  /// start makes one, but with no password, so `sudo` asks for none (the
  /// coordinator, 2026-12-23): `wsl.exe -u root` gives root there to anyone
  /// on this PC already. Its first start is then seen to its end, however
  /// long, as the next one is quicker for it.
  static const _makeUser =
      r'''
set -e
name=$1
if uid=$(id -u "$name" 2> /dev/null); then
  [ "$uid" -ge 1000 ] || name=ruddr
elif getent group "$name" > /dev/null; then
  name=ruddr
fi
id -u "$name" > /dev/null 2>&1 ||
  useradd --create-home --shell /bin/bash --groups adm,cdrom,sudo,dip,plugdev "$name"
printf '%s ALL=(ALL) NOPASSWD:ALL\n' "$name" > /etc/sudoers.d/ruddr
chmod 440 /etc/sudoers.d/ruddr
'''
      "printf '$_ruddrs\\n[boot]\\nsystemd=true\\n\\n[user]\\ndefault=%s\\n' "
      r'"$name" > /etc/wsl.conf'
      '\n'
      '($_until$_waitUp) || :';

  /// Ends well once systemd is up and the user's own answers.
  static const _systemd =
      '$_until$_waitUp'
      'systemctl --user show --property=Version > /dev/null 2>&1';
}

/// How a distro stands with systemd.
enum _Systemd {
  /// It runs, or nothing says otherwise.
  on,

  /// It's there, and WSL doesn't start it.
  off,

  /// It isn't there.
  none,
}

/// How the sentence that a distro restarts ends, by what [runs] there, by
/// name: the first three, then how many more.
String _endsWith(List<String> runs) => switch (runs) {
  [] => ', for a few seconds.',
  [final one] => '$_endsThere$one.',
  [final one, final two] => '$_endsThere$one and $two.',
  [final one, final two, final three] => '$_endsThere$one, $two and $three.',
  [final one, final two, final three, ...final rest] =>
    '$_endsThere$one, $two, $three and ${rest.length} more.',
};

const _endsThere = ' and ends what runs there: ';

/// Why WSL didn't go in, where Windows' installer gave its [code] alone.
String notInstalledWords(int code) =>
    "Windows couldn't finish installing WSL (code $code).";

/// Why [distro] didn't go in, from what WSL [said] of it: its first line
/// past those on its way, which end in the distro's name.
String installWhy(CommandRun said, String distro) {
  final lines = [
    for (final line in const LineSplitter().convert('${said.out}\n${said.err}'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  return lines.where((line) => !line.endsWith(distro)).firstOrNull ??
      notInstalledWords(said.code);
}

/// Your [name] with Windows as Linux takes one: small letters, digits, `-`
/// and `_`, a letter first, its accents gone; `ruddr` where nothing is left.
String linuxNameOf(String name) {
  const accented = 'àáâãäåçèéêëìíîïñòóôõöøùúûüýÿ';
  const plain = 'aaaaaaceeeeiiiinoooooouuuuyy';
  final small = [
    for (final letter in name.toLowerCase().split(''))
      switch (accented.indexOf(letter)) {
        -1 => letter,
        final at => plain[at],
      },
  ].join();
  final taken = small
      .replaceAll(RegExp('[^a-z0-9_-]'), '')
      .replaceFirst(RegExp('^[^a-z]+'), '');
  if (taken.isEmpty) return 'ruddr';
  return taken.length > 32 ? taken.substring(0, 32) : taken;
}
