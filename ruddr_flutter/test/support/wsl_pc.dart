import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';
import 'package:ruddr_flutter/src/shell/windows_processor.dart';
import 'package:ruddr_flutter/src/shell/windows_version.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';
import 'package:ruddr_flutter/src/shell/wsl_set_up.dart';

import 'first_minutes.dart';
import 'registry.dart';
import 'server_setup.dart';
import 'wsl.dart';

// A Windows PC as the app meets it while WSL goes in (A465; startup.md,
// *The first minutes*), in place of `wsl.exe`, Windows' prompt and its
// registry: what's on it, and all the app asks of it, in order.

/// What Windows gives as you say No to its prompt: ERROR_CANCELLED.
const yourNo = 1223;

/// What it gives where a rule of the PC's refuses:
/// ERROR_ACCESS_DISABLED_BY_POLICY.
const theRulesNo = 1260;

/// WSL's words as its machine can't start, with virtualization off, as
/// Windows 11 gave them (S636's report).
const virtualizationIsOff = (
  code: -1,
  out:
      'WSL2 is unable to start since virtualization is not enabled on this '
      'machine.\r\n'
      'Error code: Wsl/Service/RegisterDistro/CreateVm/HCS/'
      'HCS_E_HYPERV_NOT_INSTALLED\r\n',
  err: '',
);

/// A PC [withWsl], whose distros are its default, none unless named, and
/// [others]; whose Windows [hasPart], the one WSL's machine runs on; whose
/// [virtualization] is on; and whose processor is [machine]'s, Intel's or
/// AMD's unless told, null for one Windows doesn't say. One of Windows
/// [before11] answers nothing of WSL until WSL's own part of Windows, which
/// its install turns on, has started with Windows; with its [oldWsl], that part
/// is on. Where its [partsWait], a part of Windows was turned on or off, and
/// Windows' own mark says that it waits for a restart. Each thing the app asks of it is kept in [asked], in order. What
/// takes time there, Windows' prompt, its installer and Ubuntu's, ends as the
/// test says.
class WslPc extends FakeWsl implements WslInstaller {
  WslPc({
    this.withWsl = true,
    super.defaultName,
    super.others,
    super.running,
    bool hasPart = true,
    this.virtualization = true,
    this.machine = WindowsProcessor.x64,
    this.version,
    this.before11 = false,
    this.oldWsl = false,
    bool partsWait = false,
  }) : _itsPartStarted = oldWsl {
    if (partsWait) registry.ofMachine.add(_partsWait);
    if (hasPart) registry.ofMachine.add(_machineService);
    if (oldWsl) {
      registry.ofMachine.add(r'SYSTEM\CurrentControlSet\Services\LxssManager');
    }
  }

  static const _machineService = r'SYSTEM\CurrentControlSet\Services\vmcompute';
  static const _partsWait =
      r'SOFTWARE\Microsoft\Windows\CurrentVersion\Component Based Servicing'
      r'\RebootPending';
  static const _waitsForRestart =
      r'Software\Microsoft\Windows\CurrentVersion\Lxss\InstallStatus';

  /// The processes of Windows' installer and of Ubuntu's.
  static const windowsInstaller = 41;
  static const ubuntuInstaller = 52;

  bool withWsl;
  bool virtualization;
  final int? machine;

  /// Its Windows, null for one that doesn't say, until an update brings
  /// another.
  WindowsVersion? version;
  final bool before11;

  /// Whether Windows' old WSL is on, whose `wsl.exe` knows no install but a
  /// distro's, and brings today's WSL in as its update (A508's look).
  final bool oldWsl;

  /// Whether WSL's own part of Windows has started, on a PC of Windows
  /// [before11].
  bool _itsPartStarted;

  /// Whether the installer that runs is the old WSL's update.
  var _updates = false;

  /// Whether another administrator gave Windows' prompt its Yes, whose
  /// registry then has the mark that a restart is due.
  var anotherGives = false;

  final registry = MemoryRegistry();
  final kept = KeptWslSetUp();

  /// The distro its server last named; none until one did.
  final named = KeptDistro();

  /// Each thing asked of it, in order.
  final asked = <String>[];

  /// The installers running now, by their processes.
  final processes = <int>{};

  /// Whether Windows restarts as it's asked.
  var restarts = true;

  /// How many starts of the new Ubuntu its user's systemd misses, as one
  /// that comes too late for WSL.
  var startsWithNoSystemd = 0;

  /// What the app waits on now, each made as it starts to, so that it's
  /// told in the test's own time.
  Completer<InstallAnswer>? _prompt;
  Completer<int>? _installer;
  Completer<CommandRun>? _ubuntu;
  Completer<void>? _pause;

  /// Windows' prompt ends with no Yes, with [error].
  void refuses(int error) => _prompt!.complete(InstallRefused(error));

  /// You say Yes to Windows' prompt, and its installer runs.
  void youSayYes() {
    processes.add(windowsInstaller);
    final installer = _installer = Completer();
    _prompt!.complete(InstallGiven(windowsInstaller, installer.future));
  }

  /// Windows' installer ends, with [code]: WSL is in when it ended well, and
  /// a part of Windows it turned on waits for a restart.
  void installerEnds({int code = 0}) {
    processes.remove(windowsInstaller);
    if (oldWsl && !withWsl) {
      _installer?.complete(_updates ? code : -1);
      return;
    }
    if (code == 0) {
      withWsl = true;
      final waits = [
        if (before11 && !_itsPartStarted) 'Microsoft-Windows-Subsystem-Linux',
        if (!registry.ofMachine.contains(_machineService))
          'VirtualMachinePlatform',
      ];
      if (waits.isNotEmpty && !anotherGives) {
        registry.seed(_waitsForRestart, '', waits.join(','));
      }
    }
    _installer?.complete(code);
  }

  /// WSL's own files come in, a while after the update that brought them
  /// ended.
  void itsFilesComeIn() => withWsl = true;

  /// Ubuntu's download ends, and it's in, never opened by anyone.
  void ubuntuIsIn() {
    processes.remove(ubuntuInstaller);
    _goesIn();
    here.add('Ubuntu');
    stands['Ubuntu'] = DistroStand.unopened;
    _ubuntu?.complete((code: 0, out: '', err: ''));
  }

  /// WSL turned a part of Windows on in Ubuntu's place, and waits for a
  /// restart, having ended with [code]: 0, as if all went well, unless told.
  void ubuntuWaitsForRestart({int code = 0}) {
    processes.remove(ubuntuInstaller);
    registry.seed(_waitsForRestart, '', 'VirtualMachinePlatform');
    _ubuntu?.complete((code: code, out: '', err: ''));
  }

  /// What WSL writes in place of running a command in Ubuntu; none unless
  /// told, and it runs.
  String? cannotRun;

  /// The windows WSL opened of its own, over whatever was there.
  final windows = <String>[];

  /// Whether WSL keeps that its welcome was seen.
  var welcomeSeen = false;

  /// A distro goes in: WSL welcomes you as its first does, once.
  void _goesIn() {
    if (here.isEmpty && !welcomeSeen) windows.add('Welcome to WSL');
    welcomeSeen = true;
  }

  /// Why Windows runs no `wsl.exe` that would download; none unless told.
  String? blocks;

  /// Ubuntu's download ends with [words], as WSL says them, and nothing in.
  void ubuntuFails(String words) {
    processes.remove(ubuntuInstaller);
    _ubuntu?.complete((code: -1, out: words, err: ''));
  }

  /// Someone puts [distro] in, with a user of their own there, and WSL with
  /// it where it wasn't.
  void someonePutsIn(String distro) {
    withWsl = true;
    here.add(distro);
    theirs.add(distro);
  }

  /// The distros someone else put in, which start as a user of theirs.
  final theirs = <String>{};

  /// How each distro stands by WSL's own marks, those named nowhere as one
  /// that's been opened.
  final stands = <String, DistroStand>{};

  /// The distros whose windows ask for a user's name now.
  final asking = <String>{};

  /// Someone runs `wsl --install` in a terminal: WSL is in, and its distro
  /// still downloads.
  void someonesWslIsIn() => withWsl = true;

  /// Then [distro] goes in, downloaded.
  void someonesGoesIn(String distro) {
    withWsl = true;
    here.add(distro);
    stands[distro] = DistroStand.goingIn;
  }

  /// Then it's in, and its terminal asks for a user's name.
  void someonesAsks(String distro) {
    withWsl = true;
    if (!here.contains(distro)) here.add(distro);
    stands[distro] = DistroStand.unopened;
    runningNow.add(distro);
    asking.add(distro);
  }

  /// Someone puts [distro] in with `--no-launch`, and opens it nowhere.
  void someoneLeaves(String distro) {
    here.add(distro);
    stands[distro] = DistroStand.unopened;
  }

  /// They give [distro] a user's name.
  void theyAnswer(String distro) {
    asking.remove(distro);
    stands.remove(distro);
    theirs.add(distro);
    _letIn(distro);
  }

  /// They close [distro]'s window without a name, and it stops a while later.
  void theyClose(String distro) {
    asking.remove(distro);
    _letIn(distro);
    runningNow.remove(distro);
  }

  /// Whether WSL holds a distro's commands back while its window asks, as
  /// one of now does (2.5.10 to 3.1.0, `WslCoreInstance.cpp`); what an older
  /// one did isn't published.
  var holdsBack = true;

  /// The commands held back so.
  final _heldBack = <Completer<CommandRun?>>[];

  /// The questions of [distro] are over, so its commands run.
  void _letIn(String distro) {
    final held = [..._heldBack];
    _heldBack.clear();
    for (final each in held) {
      each.complete(_whoseIs(distro));
    }
  }

  /// The questions stay open for longer than Ruddr waits on a command.
  void theyTakeTheirTime() {
    final held = [..._heldBack];
    _heldBack.clear();
    for (final each in held) {
      each.complete(null);
    }
  }

  /// What [distro] says of its person as it's asked inside.
  CommandRun _whoseIs(String distro) =>
      (code: 0, out: theirs.contains(distro) ? '' : 'unasked\n', err: '');

  /// What happens while the app tries WSL's machine; nothing unless told.
  void Function()? whileTried;

  /// The time between two of the app's looks passes; nothing where it waits
  /// on a command instead.
  void aMomentPasses() {
    final passed = _pause;
    _pause = null;
    passed?.complete();
  }

  /// Another part of Windows, WSL's or not, waits for a restart, as each of
  /// Windows' own updates does.
  void anotherUpdateWaits() => registry.ofMachine.add(_partsWait);

  /// When its Windows started, by its clock, which is set a little between
  /// two starts of the app.
  var _started = DateTime(2026, 12, 24, 8);

  /// Windows starts again, minutes later: what waited for that is done, and
  /// nothing the app was at runs any more.
  void startsAgain() {
    _started = _started.add(const Duration(minutes: 5));
    registry
      ..forget(_waitsForRestart)
      ..ofMachine.remove(_partsWait)
      ..ofMachine.add(_machineService);
    _itsPartStarted = true;
    appCloses();
    processes.clear();
  }

  /// The app closes: what it waited on answers it no more, though what it
  /// started goes on.
  void appCloses() {
    _prompt = null;
    _installer = null;
    _ubuntu = null;
    _pause = null;
  }

  /// WSL in this PC, as a Windows app that carries its server puts it in,
  /// as one that has just opened.
  WslSetUp get setUp => WslSetUp(
    wsl: this,
    installer: this,
    registry: registry,
    again: OpensAgain(registry: registry, executable: ruddrHere),
    kept: kept,
    person: 'Zoë',
    machine: machine,
    windows: version,
    installScript: () => Stream.value(utf8.encode(_installSh)),
    started: _started = _started.add(const Duration(milliseconds: 40)),
    named: named.read,
    pause: () => (_pause = Completer()).future,
  );

  /// The app's own path there.
  static const ruddrHere = r'C:\Apps\ruddr\ruddr.exe';

  /// What the app opens by itself at the next sign-in; none unless asked.
  Object? get opensAgain => registry.valueOf(OpensAgain.key, 'Ruddr');

  @override
  Future<bool> installed() async => withWsl;

  /// Any call of `wsl.exe` on a PC with no WSL opens a window of Windows'.
  void _calls(String what) =>
      asked.add(withWsl ? what : "$what, which opens Windows' own window");

  @override
  Future<Set<String>> running() async {
    if (!withWsl) _calls('which run');
    return super.running();
  }

  @override
  Future<List<String>?> distros() async {
    if (!withWsl) _calls('which are here');
    if (await lacksPart()) return null;
    return super.distros();
  }

  @override
  Future<bool> lacksPart() async {
    if (withWsl) listens();
    return withWsl && before11 && !_itsPartStarted;
  }

  @override
  Future<void> start(String? distro, {required Duration within}) {
    _calls('start ${distro ?? 'the default'}');
    return super.start(distro, within: within);
  }

  @override
  Future<CommandRun?> exec(
    String? distro,
    List<String> command, {
    String? user,
    required Duration within,
    Stream<List<int>>? input,
  }) async {
    if (silent || distroFrozen) return null;
    if (command.last == '--systemd') {
      _calls('turn systemd on in $distro as $user');
      runningNow.add(distro!);
      final given = await input!.transform(utf8.decoder).join();
      if (given != _installSh) throw StateError('Not install.sh: $given');
      if (writes case final writes?) await writes.future;
      if (writeFails case final words?) return (code: 1, out: '', err: words);
      _written.add(distro);
      return (code: 0, out: '', err: '');
    } else if (command.last.contains('echo none')) {
      looksInside++;
      if (looksFail || asking.contains(distro)) {
        return (code: 1, out: '', err: '');
      }
      if (!runningNow.contains(distro)) _calls('start $distro to look at it');
      runningNow.add(distro!);
      return (
        code: 0,
        out: [
          if (withoutSystemd.contains(distro))
            'none'
          else if (systemdOff.contains(distro)) ...[
            'off',
            ...?itRuns[distro],
          ] else
            'on',
        ].join('\n'),
        err: '',
      );
    } else if (user == 'root') {
      _calls('make the user ${command.last} in $distro');
    } else if (command.any((each) => each.contains('[oobe'))) {
      _calls('ask whether $distro has a person');
      runningNow.add(distro!);
      if (!asking.contains(distro)) return _whoseIs(distro);
      if (!holdsBack) return (code: 0, out: 'asking\n', err: '');
      final held = Completer<CommandRun?>();
      _heldBack.add(held);
      return held.future;
    } else if (command.any((each) => each.contains('id -u'))) {
      _calls('ask whose $distro is');
      if (cannotRun case final words?) return (code: -1, out: '', err: words);
      runningNow.add(distro!);
      return (code: 0, out: theirs.contains(distro) ? 'yours\n' : '', err: '');
    } else {
      _calls('ask for systemd in ${distro ?? 'the default'}');
      if (startsWithNoSystemd > 0) {
        startsWithNoSystemd--;
        return (code: 1, out: '', err: '');
      }
    }
    runningNow.add(distro ?? here.first);
    return (code: 0, out: '', err: '');
  }

  @override
  Future<CommandRun?> tryMachine() async {
    _calls('try its machine');
    _goesIn();
    whileTried?.call();
    return virtualization ? (code: 0, out: '', err: '') : virtualizationIsOff;
  }

  @override
  Future<CommandRun> install(
    String distro, {
    required void Function(int process) started,
  }) {
    _calls('download $distro');
    if (blocks case final words?) throw WslFailed(words);
    processes.add(ubuntuInstaller);
    started(ubuntuInstaller);
    return (_ubuntu = Completer()).future;
  }

  @override
  Future<void> skipWelcome() async => welcomeSeen = true;

  /// The distros of WSL's version 1, which has no systemd.
  final ofVersion1 = <String>{};

  /// Those that have systemd, and run without it until their settings turn it
  /// on and they start again; and those that have none (A510).
  final systemdOff = <String>{};
  final withoutSystemd = <String>{};

  /// What runs in each, by name, but WSL's own.
  final itRuns = <String, List<String>>{};

  /// Whether its distros answer no command, though WSL's own lists do (A683).
  var distroFrozen = false;

  /// How many times a distro was looked at inside for its systemd, and whether
  /// such a look fails, as it does while the distro asks its questions.
  var looksInside = 0;
  var looksFail = false;

  /// What the write of a distro's settings waits for, while it's set.
  Completer<void>? writes;

  /// Why install.sh can't write them; none unless told.
  String? writeFails;

  /// The distros whose settings turn systemd on from their next start.
  final _written = <String>{};

  /// The app's install.sh, which it gives a distro to turn systemd on by.
  static const _installSh = "Ruddr's install.sh";

  @override
  Future<bool> isVersion1(String distro) async => ofVersion1.contains(distro);

  @override
  Future<DistroStand> standOf(String distro) async =>
      stands[distro] ?? DistroStand.opened;

  @override
  Future<void> open(String distro) async {
    _calls('open $distro in a window');
    someonesAsks(distro);
  }

  @override
  Future<void> terminate(String distro) async {
    listens();
    _calls('end $distro');
    runningNow.remove(distro);
    itRuns.remove(distro);
    if (_written.remove(distro)) systemdOff.remove(distro);
  }

  @override
  Future<InstallAnswer> ask({bool updates = false}) {
    _updates = updates;
    asked.add('ask Windows ${updates ? 'to update its' : 'for'} WSL');
    return (_prompt = Completer()).future;
  }

  @override
  Future<bool> runs(int process) async => processes.contains(process);

  @override
  Future<bool> restart() async {
    asked.add('restart');
    return restarts;
  }
}

/// What the PC keeps of a WSL going in, in memory.
class KeptWslSetUp extends WslSetUpFile {
  KeptWslSetUp() : super(File('wsl-set-up.json'));

  WslLeft left = WslSetUpFile.nothing;

  @override
  Future<WslLeft> read() async => left;

  @override
  Future<void> write(WslLeft left) async => this.left = left;
}

/// The distro the PC's server last named, in memory.
class KeptDistro extends WslFile {
  KeptDistro() : super(File('wsl.json'));

  String? distro;

  @override
  Future<String?> read() async => distro;

  @override
  Future<void> write(String distro) async => this.distro = distro;
}

/// The Windows app on [pc], whose server it would set up with [setup] and
/// didn't find as it started.
List<Override> windowsOn(WslPc pc, FakeServerSetup setup) => [
  wslProvider.overrideWithValue(pc),
  wslSetUpProvider.overrideWithValue(pc.setUp),
  wslFileProvider.overrideWithValue(pc.named),
  wslDistroAtStartProvider.overrideWithValue(pc.named.distro),
  serverSetupProvider.overrideWithValue(setup),
  serverFoundAtStartProvider.overrideWithValue(false),
];

/// Opens the app on [pc], its server not answering yet, and lets it go as
/// far as it does by itself: where no server of Ruddr's has answered yet,
/// unless [later], or as [computer] keeps. It's set up as [setup] answers.
Future<FakeServerSetup> openOn(
  WidgetTester tester,
  WslPc pc, {
  bool later = false,
  NewComputer? computer,
  FakeServerSetup? setup,
  FakeBackend? backend,
  List<Override> overrides = const [],
}) async {
  setup ??= FakeServerSetup();
  await startFirst(
    tester,
    backend ?? notAnsweringYet(),
    later: later,
    computer: computer,
    overrides: [...windowsOn(pc, setup), ...overrides],
  );
  await letItMove(tester);
  return setup;
}

/// Opens the app on [pc], whose WSL has no distro, as [openOn] does, and
/// clicks Install WSL there.
Future<FakeServerSetup> openAndInstall(
  WidgetTester tester,
  WslPc pc, {
  FakeBackend? backend,
  List<Override> overrides = const [],
}) async {
  final setup = await openOn(
    tester,
    pc,
    backend: backend,
    overrides: overrides,
  );
  await press(tester, 'Install WSL');
  return setup;
}

/// [minutes] pass on [pc], the app looking at it each 2 seconds.
Future<void> minutesPass(WidgetTester tester, WslPc pc, int minutes) async {
  for (var look = 0; look < minutes * 30; look++) {
    pc.aMomentPasses();
    await tester.pump();
  }
  await letItMove(tester);
}

/// Closes the app that's open on [pc].
Future<void> closeOn(WidgetTester tester, WslPc pc) async {
  await tester.pumpWidget(const SizedBox());
  pc.appCloses();
}

/// Clicks the first minutes' button saying [words], and lets what it asks
/// go as far as it does.
Future<void> press(WidgetTester tester, String words) async {
  await tester.tap(firstButton(words));
  await letItMove(tester);
}
