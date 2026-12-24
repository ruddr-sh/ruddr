import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/server_setup.dart';
import 'package:ruddr_flutter/src/shell/sign_in_start.dart';
import 'package:ruddr_flutter/src/shell/startup.dart';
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
/// [others]; whose Windows [hasPart], the one WSL's machine runs on; and
/// whose [virtualization] is on. Each thing the app asks of it is kept in
/// [asked], in order. What takes time there, Windows' prompt, its installer
/// and Ubuntu's, ends as the test says.
class WslPc extends FakeWsl implements WslInstaller {
  WslPc({
    this.withWsl = true,
    super.defaultName,
    super.others,
    super.running,
    bool hasPart = true,
    this.virtualization = true,
  }) {
    if (hasPart) registry.ofMachine.add(_machineService);
  }

  static const _machineService = r'SYSTEM\CurrentControlSet\Services\vmcompute';
  static const _waitsForRestart =
      r'Software\Microsoft\Windows\CurrentVersion\Lxss\InstallStatus';

  /// The processes of Windows' installer and of Ubuntu's.
  static const windowsInstaller = 41;
  static const ubuntuInstaller = 52;

  bool withWsl;
  bool virtualization;

  final registry = MemoryRegistry();
  final kept = KeptWslSetUp();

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
    if (code == 0) {
      withWsl = true;
      if (!registry.ofMachine.contains(_machineService)) {
        registry.seed(_waitsForRestart, '', 'VirtualMachinePlatform');
      }
    }
    _installer?.complete(code);
  }

  /// Ubuntu's download ends, and it's in.
  void ubuntuIsIn() {
    processes.remove(ubuntuInstaller);
    here.add('Ubuntu');
    _ubuntu?.complete((code: 0, out: '', err: ''));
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

  /// The time between two of the app's looks passes.
  void aMomentPasses() {
    final passed = _pause;
    _pause = null;
    passed!.complete();
  }

  /// Windows starts again: what waited for that is done, and nothing the
  /// app was at runs any more.
  void startsAgain() {
    registry
      ..forget(_waitsForRestart)
      ..ofMachine.add(_machineService);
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
    return super.distros();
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
    if (user == 'root') {
      _calls('make the user ${command.last} in $distro');
    } else if (command.any((each) => each.contains('id -u'))) {
      _calls('ask whose $distro is');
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
  Future<void> terminate(String distro) async {
    _calls('end $distro');
    runningNow.remove(distro);
  }

  @override
  Future<InstallAnswer> ask() {
    asked.add('ask Windows for WSL');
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

/// The Windows app on [pc], whose server it would set up with [setup] and
/// didn't find as it started.
List<Override> windowsOn(WslPc pc, FakeServerSetup setup) => [
  wslProvider.overrideWithValue(pc),
  wslSetUpProvider.overrideWithValue(pc.setUp),
  serverSetupProvider.overrideWithValue(setup),
  serverFoundAtStartProvider.overrideWithValue(false),
];

/// Opens the app on [pc], its server not answering yet, and lets it go as
/// far as it does by itself: where no build of Ruddr ran before, unless
/// [later].
Future<FakeServerSetup> openOn(
  WidgetTester tester,
  WslPc pc, {
  bool later = false,
  FakeBackend? backend,
  List<Override> overrides = const [],
}) async {
  final setup = FakeServerSetup();
  await startFirst(
    tester,
    backend ?? notAnsweringYet(),
    later: later,
    overrides: [...windowsOn(pc, setup), ...overrides],
  );
  await letItMove(tester);
  return setup;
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
