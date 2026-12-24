import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'sign_in_start.dart';
import 'window_place.dart';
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
    link: "Microsoft's page",
    press: 'Try again',
  ),

  /// The PC's rules refuse it, with nobody asked.
  notAllowed(
    heading: "This PC's rules don't allow it",
    sentence:
        "Whoever manages it can install WSL. Ruddr goes on by itself once "
        "it's there.",
    begun: false,
  ),

  /// It didn't go in, and why follows its sentence.
  failed(
    heading: 'Installing WSL',
    sentence: "WSL couldn't be installed: ",
    press: 'Try again',
    begun: false,
  );

  const WslStop({
    required this.heading,
    required this.sentence,
    this.link,
    this.press,
    this.waits,
    this.begun = true,
  });

  static const _needs =
      "It's Windows' own Linux, where your agents run. Windows asks for your "
      'permission, and may need a restart.';
  static const _finishes =
      'Windows finishes WSL as it starts. Ruddr opens again by itself, and '
      'goes on.';

  final String heading;
  final String sentence;

  /// The words of [sentence] that open [virtualizationPage]; none for most.
  final String? link;

  /// What its button says; none where there's nothing to press.
  final String? press;

  /// What stands in the button's place while Windows waits on you.
  final String? waits;

  /// Whether the line fills on past the stop, its work there begun.
  final bool begun;
}

/// Microsoft's page on turning virtualization on, which WSL's own error
/// names.
final virtualizationPage = Uri.parse('https://aka.ms/enablevirtualization');

/// Where putting WSL in stands: at a [WslStop], or done.
sealed class WslStand {
  const WslStand();
}

/// It stands at [stop]; one that failed says [why], in Windows' or WSL's
/// own words.
@immutable
final class WslStopped extends WslStand {
  const WslStopped(this.stop, [this.why]);

  final WslStop stop;
  final String? why;

  /// Its sentence, whole.
  String get sentence => '${stop.sentence}${why ?? ''}';

  @override
  bool operator ==(Object other) =>
      other is WslStopped && other.stop == stop && other.why == why;

  @override
  int get hashCode => Object.hash(stop, why);
}

/// There's a WSL with a distro to set the server up in: the one of yours it
/// had, or the Ubuntu Ruddr [putIn], which no server has answered from yet.
final class WslReady extends WslStand {
  const WslReady({required this.here, required this.putIn});

  /// The distros here, WSL's default first; null where WSL can't say.
  final List<String>? here;

  final bool putIn;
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
  /// asks your permission, and returns once it was answered. One that
  /// couldn't be asked throws [WslFailed].
  Future<InstallAnswer> ask();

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

  /// How long each of the two that only answer may take.
  static const _within = Duration(seconds: 30);

  /// Asks as S636's look did: "runas" on Windows' own `wsl.exe`, hidden. It
  /// writes `given` and the process as Windows says yes, then `ended` and
  /// its code, or `refused` and Windows' error.
  static const _ask = r'''
$ErrorActionPreference = 'Stop'
$start = New-Object System.Diagnostics.ProcessStartInfo "$env:SystemRoot\System32\wsl.exe", '--install --no-distribution'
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

  @override
  Future<InstallAnswer> ask() async {
    final Process process;
    try {
      process = await Process.start(powerShell, [
        '-NoProfile',
        '-NonInteractive',
        '-Command',
        _ask,
      ]);
    } on ProcessException catch (failed) {
      throw WslFailed(firstLineOf(failed.message) ?? 'PowerShell failed');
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
    if (await said.moveNext()) {
      switch (said.current) {
        case ['given', final id] when int.tryParse(id) != null:
          return InstallGiven(int.parse(id), _ended(said));
        case ['refused', final error] when int.tryParse(error) != null:
          return InstallRefused(int.parse(error));
      }
    }
    throw WslFailed(firstLineOf(await wrong) ?? "PowerShell couldn't ask");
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
      ], within: _within);
      return ran != null && ran.out.contains('"$process"');
    } on ProcessException {
      return false;
    }
  }

  @override
  Future<bool> restart() async {
    try {
      final ran = await runWithin(shutdown, ['/r', '/t', '0'], within: _within);
      return ran?.code == 0;
    } on ProcessException {
      return false;
    }
  }
}

/// What this PC keeps of a WSL that's going in: the [process] of the
/// installer that ran last, until it was seen to end, and how far the
/// [ubuntu] Ruddr puts in is; none for one it hasn't begun.
typedef WslLeft = ({int? process, UbuntuLeft? ubuntu});

/// How far the Ubuntu Ruddr puts in is.
enum UbuntuLeft {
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

  static const nothing = (process: null, ubuntu: null);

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
      jsonEncode({'process': ?left.process, 'ubuntu': ?left.ubuntu?.name}),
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
    Future<void> Function()? pause,
  }) : _pause = pause ?? _twoSeconds;

  final Wsl wsl;
  final WslInstaller installer;
  final Registry registry;
  final OpensAgain again;
  final WslSetUpFile? kept;

  /// Your name with Windows, which the Ubuntu's user takes ([linuxNameOf]).
  final String person;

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

  /// How long the Ubuntu's own start may take, and each of its commands.
  static const _startWithin = Duration(minutes: 3);

  /// Whether Windows' installer ended well since the app started: a part of
  /// Windows missing still is then waiting on a restart, one whose mark
  /// another administrator's registry has, as where they gave it.
  var _given = false;

  /// Goes on from where this PC stands.
  Stream<WslStand> goOn() async* {
    var left = await kept?.read() ?? WslSetUpFile.nothing;
    if (left.process case final process?) {
      while (await installer.runs(process)) {
        yield const WslStopped(WslStop.installing);
        await _pause();
      }
      left = (process: null, ubuntu: left.ubuntu);
      await kept?.write(left);
    }
    // One that comes by itself is gone on with: it's out for a moment while
    // it's updated, and you may put it in yourself.
    while (!await wsl.installed()) {
      yield const WslStopped(WslStop.asked);
      await _pause();
    }
    final distros = await wsl.distros();
    // Where WSL can't say, what it says as it starts is what you read.
    if (distros == null) {
      yield const WslReady(here: null, putIn: false);
      return;
    }
    final yours = yoursOf(distros);
    if (left.ubuntu case final far?) {
      if (yours.contains(ubuntu)) {
        if (far == UbuntuLeft.ready) {
          yield WslReady(here: distros, putIn: true);
        } else {
          yield* _finish();
        }
        return;
      }
      // It didn't go in, or it went since: an Ubuntu there later is yours.
      await kept?.write(WslSetUpFile.nothing);
    }
    // One of yours is used as it is.
    if (yours.isNotEmpty) {
      yield WslReady(here: distros, putIn: false);
      return;
    }
    if (registry.has(_waitsForRestart)) {
      yield const WslStopped(WslStop.restart);
      return;
    }
    if (_lacksPart) {
      yield WslStopped(_given ? WslStop.restart : WslStop.asked);
      return;
    }
    yield* _putUbuntuIn();
  }

  bool get _lacksPart => !registry.has(_machineService, ofMachine: true);

  /// Asks Windows for WSL, as Install WSL does, and goes on once it's in.
  /// Your No brings the button back. A rule's says so. It looks from then on
  /// for a WSL that came some other way.
  Stream<WslStand> install() async* {
    yield const WslStopped(WslStop.asking);
    final InstallAnswer answer;
    try {
      answer = await installer.ask();
    } on WslFailed catch (failed) {
      yield WslStopped(WslStop.failed, failed.words);
      return;
    }
    switch (answer) {
      case InstallRefused(error: InstallRefused.byRule):
        do {
          yield const WslStopped(WslStop.notAllowed);
          await _pause();
        } while (!await wsl.installed() || _lacksPart);
      case InstallRefused():
        yield const WslStopped(WslStop.asked);
      case InstallGiven(:final process, :final ended):
        yield const WslStopped(WslStop.installing);
        final left = await kept?.read() ?? WslSetUpFile.nothing;
        await kept?.write((process: process, ubuntu: left.ubuntu));
        final code = await ended;
        await kept?.write(left);
        if (code != 0 || !await wsl.installed()) {
          yield WslStopped(
            WslStop.failed,
            "Windows' installer ended with $code",
          );
          return;
        }
        _given = true;
    }
    yield* goOn();
  }

  /// Tries again what failed: WSL's install where it isn't here, which
  /// Windows asks about again, else on from where this PC stands.
  Stream<WslStand> tryAgain() async* {
    yield* await wsl.installed() ? goOn() : install();
  }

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
  /// moment where Ubuntu's download takes minutes. That Ruddr puts it in is
  /// kept as it begins, for a start after this one, and not past an install
  /// that failed: an Ubuntu there after it is yours.
  Stream<WslStand> _putUbuntuIn() async* {
    yield const WslStopped(WslStop.installing);
    try {
      final tried = await wsl.tryMachine();
      if (tried != null && _saysOff(tried)) {
        yield const WslStopped(WslStop.virtualizationOff);
        return;
      }
      await kept?.write((process: null, ubuntu: UbuntuLeft.begun));
      Future<void>? noted;
      final put = await wsl.install(
        ubuntu,
        started: (process) =>
            noted = kept?.write((process: process, ubuntu: UbuntuLeft.begun)),
      );
      await noted;
      await kept?.write((process: null, ubuntu: UbuntuLeft.begun));
      if (put.code != 0) {
        await kept?.write(WslSetUpFile.nothing);
        yield _saysOff(put)
            ? const WslStopped(WslStop.virtualizationOff)
            : WslStopped(WslStop.failed, installWhy(put, ubuntu));
        return;
      }
    } on WslFailed catch (failed) {
      await kept?.write(WslSetUpFile.nothing);
      yield WslStopped(WslStop.failed, failed.words);
      return;
    }
    yield* _finish();
  }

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
      CommandRun? up;
      for (var start = 0; start < 3 && up?.code != 0; start++) {
        await wsl.terminate(ubuntu);
        up = await wsl.exec(ubuntu, [
          'sh',
          '-c',
          _systemd,
        ], within: _startWithin);
      }
      if (up?.code != 0) {
        yield const WslStopped(WslStop.failed, "Ubuntu's systemd didn't start");
        return;
      }
    } on WslFailed catch (failed) {
      yield WslStopped(WslStop.failed, failed.words);
      return;
    }
    await kept?.write((process: null, ubuntu: UbuntuLeft.ready));
    yield WslReady(here: await wsl.distros(), putIn: true);
  }

  static String _lastWords(CommandRun? ran) => ran == null
      ? "Ubuntu didn't start in ${_startWithin.inMinutes} minutes"
      : lastLineOf(ran.err) ??
            lastLineOf(ran.out) ??
            'Ubuntu ended with ${ran.code}';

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

/// Why [distro] didn't go in, from what WSL [said] of it: its first line
/// past those on its way, which end in the distro's name.
String installWhy(CommandRun said, String distro) {
  final lines = [
    for (final line in const LineSplitter().convert('${said.out}\n${said.err}'))
      if (line.trim().isNotEmpty) line.trim(),
  ];
  return lines.where((line) => !line.endsWith(distro)).firstOrNull ??
      'wsl.exe ended with ${said.code}';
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
