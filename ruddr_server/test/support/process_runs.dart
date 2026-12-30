import 'dart:io';

import 'package:ruddr_server/src/machine/system_reader.dart';

import '../hc/support/waits.dart';
import 'kernel_programs.dart';

/// Whether process [pid] runs, neither gone nor a zombie waiting for its
/// parent, as `ps` tells it on Linux and on a Mac alike.
bool runs(int pid) {
  final shown = Process.runSync('ps', ['-o', 'stat=', '-p', '$pid']);
  final state = '${shown.stdout}'.trim();
  return state.isNotEmpty && !state.startsWith('Z');
}

/// Ends each of [pids] that still runs, by its pid alone: what a test
/// started that its run left (mechanics only).
void endStillRunning(Iterable<int> pids) {
  for (final pid in pids) {
    if (runs(pid)) Process.killPid(pid, ProcessSignal.sigkill);
  }
}

/// The command that runs the Dart program [source], written to [name] in
/// [folder] and compiled there to kernel once ([kernelProgram]): this
/// VM's `dart` and the program, each quoted for a shell. A program of the
/// user's own, as an agent and what it runs are, whose environment a Mac
/// shows, where it shows none of its own programs' (mechanics only).
Future<String> dartCommand(
  String source, {
  required String name,
  required String folder,
}) async {
  final script = '$folder/$name';
  await File(script).writeAsString(source);
  final program = await kernelProgram(
    script,
    packages: '.dart_tool/package_config.json',
    folder: folder,
  );
  return '"${Platform.resolvedExecutable}" "$program"';
}

/// The command of a Dart program that runs for ten minutes and, given a
/// file's name, first writes its pid there, whole once it's there
/// ([leftIn]), written to `runs.dart` in [folder] ([dartCommand]): one a
/// terminal leaves running (mechanics only).
Future<String> pidProgram(String folder) => dartCommand(
  """
import 'dart:async';
import 'dart:io';

void main(List<String> args) {
  if (args case [final name]) {
    File('\$name.part').writeAsStringSync('\$pid');
    File('\$name.part').renameSync(name);
  }
  Timer(const Duration(minutes: 10), () {});
}
""",
  name: 'runs.dart',
  folder: folder,
);

/// [pidProgram]'s, but one that ignores TERM and HUP, so that only KILL
/// ends it, and, given a file's name, writes `<name>.termed` as each TERM
/// comes, written to `ignores_term.dart` in [folder] ([dartCommand])
/// (mechanics only).
Future<String> ignoresTermProgram(String folder) => dartCommand(
  """
import 'dart:async';
import 'dart:io';

void main(List<String> args) {
  final name = args.isEmpty ? null : args.single;
  ProcessSignal.sigterm.watch().listen((_) {
    if (name != null) File('\$name.termed').writeAsStringSync('\$pid');
  });
  ProcessSignal.sighup.watch().listen((_) {});
  if (name != null) {
    File('\$name.part').writeAsStringSync('\$pid');
    File('\$name.part').renameSync(name);
  }
  Timer(const Duration(minutes: 10), () {});
}
""",
  name: 'ignores_term.dart',
  folder: folder,
);

/// The pid each program left running wrote to its file of [names] in
/// [folder], as [pidProgram]'s writes it, in their order, once written
/// whole (mechanics only).
Future<List<int>> leftIn(String folder, List<String> names) async {
  for (final name in names) {
    await until(File('$folder/$name').existsSync, what: '$folder/$name');
  }
  return [
    for (final name in names)
      int.parse(File('$folder/$name').readAsStringSync()),
  ];
}

/// [system]'s reader, for a test's own to tell some of it otherwise.
base class ReaderOver implements SystemReader {
  ReaderOver(this.system);

  final SystemReader system;

  @override
  Future<SystemReading?> read() => system.read();

  @override
  String? startOf(int pid) => system.startOf(pid);

  @override
  int? startedAt(int pid) => system.startedAt(pid);

  @override
  int? parentOf(int pid) => system.parentOf(pid);

  @override
  List<String>? commandOf(int pid) => system.commandOf(pid);

  @override
  String? variableOf(int pid, String name) => system.variableOf(pid, name);

  @override
  Map<String, List<int>> holding(String folder) => system.holding(folder);

  @override
  int? get userId => system.userId;

  @override
  ({int held, int most})? get fileWatchers => system.fileWatchers;
}

/// This machine's processes as [system] reads them, but for the
/// environments of [hidden]'s, of which it shows none, as a Mac shows none
/// of its own programs', your login shell's among them (mechanics only).
final class ShowsNoEnvironmentOf extends ReaderOver {
  ShowsNoEnvironmentOf(super.system, this.hidden);

  final Set<int> hidden;

  @override
  String? variableOf(int pid, String name) =>
      hidden.contains(pid) ? null : super.variableOf(pid, name);
}
