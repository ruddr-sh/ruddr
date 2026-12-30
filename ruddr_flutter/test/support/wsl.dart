import 'dart:async';
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/shell/out_of_reach.dart'
    show unreachedFigures;
import 'package:ruddr_flutter/src/shell/startup.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/wsl.dart';
import 'package:ruddr_flutter/src/widgets/leaving.dart';

import 'registry.dart';

// WSL as the startup tests answer it (startup.md; A179), in place of
// Windows' `wsl.exe`, and the window's foot as they read it.

/// WSL as a test answers it: the distros [runningNow], those [here], its
/// default first, and
/// each start asked, by its distro, none for the default. A start waits for
/// [held] while it's set, stopped as late once its time runs out, as
/// `wsl.exe` is, unless not [stopsLate], and throws [failure] while that is
/// set; one that ends puts its distro among those running. Each command run
/// in it is kept in [execs] and answered by [answer]. While it's [silent], its
/// lists and its commands run out of their time, at once here.
class FakeWsl implements Wsl {
  FakeWsl({
    Set<String> running = const {},
    this.defaultName = 'Ubuntu',
    List<String> others = const [],
    this.stopsLate = true,
  }) : runningNow = {...running},
       here = [?defaultName, ...others];

  final Set<String> runningNow;
  final String? defaultName;

  /// The distros it has, its default first.
  final List<String> here;

  /// Whether a held start is stopped once its time runs out: a test that
  /// ends while one is under way, well within its time, leaves no timer
  /// behind without it.
  final bool stopsLate;

  /// Each start asked, in order.
  final starts = <String?>[];

  /// How many times it was asked what runs.
  var asks = 0;

  Completer<void>? held;
  WslFailed? failure;

  /// Whether it answers nothing, as while it's frozen (A683).
  var silent = false;

  /// Throws what an ask that ran out of its time does, while it's [silent].
  void listens() {
    if (silent) throw const WslSilent();
  }

  /// Each command run in it, in order, with its distro, none for the
  /// default.
  final execs = <({String? distro, List<String> command})>[];

  /// What a command run in it answers: ended well, having written nothing,
  /// unless the test says otherwise; null for one that ran out of time.
  CommandRun? Function(List<String> command) answer = (_) =>
      (code: 0, out: '', err: '');

  @override
  Future<Set<String>> running() async {
    asks++;
    listens();
    return {...runningNow};
  }

  @override
  Future<bool> installed() async => true;

  @override
  Future<List<String>?> distros() async {
    listens();
    return [...here];
  }

  @override
  Future<bool> lacksPart() async {
    listens();
    return false;
  }

  @override
  Future<void> start(String? distro, {required Duration within}) async {
    starts.add(distro);
    if (held case final held?) {
      await (stopsLate
          ? held.future.timeout(
              within,
              onTimeout: () => throw WslFailed.late(within),
            )
          : held.future);
    }
    if (failure case final failure?) throw failure;
    runningNow.add(distro ?? here.first);
  }

  @override
  Future<CommandRun?> exec(
    String? distro,
    List<String> command, {
    String? user,
    required Duration within,
    Stream<List<int>>? input,
  }) async {
    execs.add((distro: distro, command: command));
    return silent ? null : answer(command);
  }

  @override
  Future<CommandRun?> tryMachine() => throw UnimplementedError();

  @override
  Future<CommandRun> install(
    String distro, {
    required void Function(int process) started,
  }) => throw UnimplementedError();

  @override
  Future<void> skipWelcome() async {}

  @override
  Future<DistroStand> standOf(String distro) async => DistroStand.opened;

  @override
  Future<bool> isVersion1(String distro) async => false;

  @override
  Future<void> open(String distro) => throw UnimplementedError();

  @override
  Future<void> terminate(String distro) => throw UnimplementedError();
}

/// Windows' `wsl.exe`, for the app to run, that runs each command on this
/// machine, as WSL's one distro would: it goes past its own options to the
/// command after `--exec`, whose temporary folder is [temporary]. Stopped,
/// it hangs up on that command alone, none of what it started, as WSL does,
/// and ends once the command has: it can from before the command starts, so
/// one stopped as soon as its command says it runs does too (S800). It stands
/// in [folder].
Future<WslExe> wslHere(String folder, {required String temporary}) async {
  final exe = File('$folder/wsl.exe');
  await exe.writeAsString(
    '#!/bin/sh\n'
    'while [ "\$1" != --exec ]; do shift; done\n'
    'shift\n'
    'export TMPDIR="$temporary"\n'
    'exec 3<&0\n'
    "trap 'kill -s HUP \$!; wait \$!; exit 1' TERM\n"
    '"\$@" <&3 3<&- &\n'
    'wait \$!\n',
  );
  await Process.run('chmod', ['+x', exe.path]);
  return WslExe(
    registry: registryWithWsl(),
    executable: exe.path,
    program: exe.path,
  );
}

/// What [run] gives, where the time it gives something, [within], is up as
/// soon as it runs and [once] holds, and never before, however long that
/// really takes: no clock's time passes for it (S800).
Future<T> timeUp<T>(
  Duration within, {
  required bool Function() once,
  required Future<T> Function() run,
}) => runZoned(
  run,
  zoneSpecification: ZoneSpecification(
    createTimer: (self, parent, zone, duration, ring) => duration != within
        ? parent.createTimer(zone, duration, ring)
        : parent.createPeriodicTimer(zone, const Duration(milliseconds: 10), (
            timer,
          ) {
            if (!once()) return;
            timer.cancel();
            ring();
          }),
  ),
);

/// Whether a stand-in wrote [file], its last line whole.
bool said(File file) =>
    file.existsSync() && file.readAsStringSync().endsWith('\n');

/// Whether the process a stand-in wrote to [file] ends, which it's given half
/// a minute for.
Future<bool> ends(File file) async {
  final watched = await Process.run('timeout', [
    '30',
    'tail',
    '--pid=${file.readAsStringSync().trim()}',
    '-f',
    '/dev/null',
  ]);
  return watched.exitCode == 0;
}

/// The server as the window meets it when the look as it started found
/// none: no reading of its machine comes until [readMachine] gives one, as
/// once a server that starts later answers.
class ServerNotUpYet extends FakeBackend {
  final _readings = StreamController<Machine>.broadcast();

  @override
  Stream<Machine> watchMachine() => _readings.stream;

  /// The server's machine read as [machine].
  void readMachine(Machine machine) => _readings.add(machine);
}

/// The file the distro is kept in, as a test keeps it: each distro kept,
/// in turn, and the last read back; the file itself is never touched.
class KeptWsl extends WslFile {
  KeptWsl() : super(File('wsl.json'));

  final distros = <String>[];

  @override
  Future<String?> read() async => distros.lastOrNull;

  @override
  Future<void> write(String distro) async => distros.add(distro);
}

/// What the status bar's start says now, its words in their order; null
/// while it says nothing, as always, its last line folding away or gone.
String? footSays(WidgetTester tester) {
  final line = find.byType(FootLineView);
  if (line.evaluate().isEmpty || Leaving.of(tester.element(line))) return null;
  return [
    for (final text in tester.widgetList<Text>(
      find.descendant(of: line, matching: find.byType(Text)),
    ))
      text.data,
  ].join(' · ');
}

/// Whether the status bar's figures are dimmed, as out of reach dims them.
bool figuresDimmed(WidgetTester tester) => tester
    .widgetList<Opacity>(
      find.descendant(
        of: find.byType(StatusBar),
        matching: find.byType(Opacity),
      ),
    )
    .any((dim) => dim.opacity == unreachedFigures);
