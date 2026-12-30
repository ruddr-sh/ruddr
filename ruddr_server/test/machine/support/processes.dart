import 'dart:io';

import 'package:ruddr_client/ruddr_client.dart' as wire;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import 'machine_world.dart';

/// A tree of processes a test starts in a scratch folder of its own: a
/// shell at [root], as an agent's terminal runs one, the tool it runs at
/// [child], and the test that tool runs at [grandchild], each waiting, and
/// the shell and the tool waiting on once what they wait for ends. Each is
/// stopped by its pid after the test, and the folder removed.
final class ProcessTree {
  ProcessTree._(this.root, this.child, this.grandchild);

  final int root;
  final int child;
  final int grandchild;

  /// Its processes, root first.
  List<int> get pids => [root, child, grandchild];

  /// Starts the tree and waits until each of its three runs.
  static Future<ProcessTree> start() async {
    final folder = await Directory.systemTemp.createTemp('tree.');
    addTearDown(() => folder.delete(recursive: true));
    final path = folder.path;
    await File('$path/tool.sh').writeAsString(
      'sleep 600 &\necho \$! > "$path/test.pid"\nwait\nexec sleep 600\n',
    );
    await File('$path/shell.sh').writeAsString(
      'sh "$path/tool.sh" &\necho \$! > "$path/tool.pid"\nwait\nexec sleep 600\n',
    );
    final shell = await Process.start('sh', ['$path/shell.sh']);
    final pids = <int>[shell.pid];
    addTearDown(() async {
      for (final pid in pids.reversed) {
        Process.killPid(pid);
      }
      await shell.exitCode;
    });
    Future<int> pidIn(String file) async {
      await until(() => File(file).existsSync() && _read(file) != null);
      return _read(file)!;
    }

    final tool = await pidIn('$path/tool.pid');
    pids.add(tool);
    final test = await pidIn('$path/test.pid');
    pids.add(test);
    return ProcessTree._(shell.pid, tool, test);
  }

  static int? _read(String file) =>
      int.tryParse(File(file).readAsStringSync().trim());
}

/// What [pids] hold in RAM now, as Linux tells it: their resident memory
/// less their shared pages, in bytes.
int residentAnonymous(List<int> pids) {
  final page = int.parse(
    '${Process.runSync('getconf', ['PAGESIZE']).stdout}'.trim(),
  );
  var bytes = 0;
  for (final pid in pids) {
    final [_, resident, shared, ...] = File(
      '/proc/$pid/statm',
    ).readAsStringSync().split(' ');
    bytes += (int.parse(resident) - int.parse(shared)) * page;
  }
  return bytes;
}

/// A system's reader that gives the readings a test scripts: its [n]th
/// read, from 1, gives `reading(n)`, so that each reading can advance the
/// busy times by what the test says; null for a system that can't be read
/// at all. It's asked of no process by its pid.
final class ScriptedReader implements SystemReader {
  ScriptedReader(this.reading);

  final SystemReading? Function(int n) reading;
  var _reads = 0;

  @override
  Future<SystemReading?> read() async => reading(++_reads);

  @override
  String? startOf(int pid) => throw UnimplementedError('startOf');

  @override
  int? startedAt(int pid) => throw UnimplementedError('startedAt');

  @override
  int? parentOf(int pid) => throw UnimplementedError('parentOf');

  @override
  List<String>? commandOf(int pid) => throw UnimplementedError('commandOf');

  @override
  String? variableOf(int pid, String name) =>
      throw UnimplementedError('variableOf');

  @override
  Map<String, List<int>> holding(String folder) =>
      throw UnimplementedError('holding');

  @override
  int? get userId => throw UnimplementedError('userId');

  @override
  ({int held, int most})? get fileWatchers => null;
}

/// Makes Linux's reader of a made-up [proc] and [meminfo], where the
/// processes are read: what it's made by holds nothing else of the test's,
/// as it's sent there.
SystemReader Function() procReads(String proc, String meminfo) =>
    () => ProcReader(proc: proc, meminfo: meminfo);

/// What reads the processes by [system] in the test's own isolate, one
/// reading for each ask, for a reader that lives there, as a scripted one
/// does; the server's reads off its loop (IsolateReads).
final class LoopReads implements ProcessReads {
  LoopReads(SystemReader system) : _reader = ProcessReader(system);

  final ProcessReader _reader;

  @override
  Future<R?> read<R extends Object>(ProcessAsk<R> ask) async {
    final [ProcessAnswer(:value, :error)] = await _reader.read([ask]);
    if (error != null) throw StateError(error);
    return value as R?;
  }

  @override
  void close() {}
}

/// One process of a scripted reading: [pid] under [parent], holding
/// [memory] GiB, busy [ticks] of its own and [childTicks] of the children
/// it waited for, named [name], running [command], none when not given.
ProcessSample processOf(
  int pid, {
  required int parent,
  required double memory,
  int ticks = 0,
  int childTicks = 0,
  String name = 'sh',
  List<String> command = const [],
}) => ProcessSample(
  pid: pid,
  parent: parent,
  start: pid,
  name: name,
  memory: (memory * gib).round(),
  ticks: ticks,
  childTicks: childTicks,
  command: command,
);

/// [samples] by their pids, as a reading holds them.
Map<int, ProcessSample> processesOf(List<ProcessSample> samples) => {
  for (final sample in samples) sample.pid: sample,
};

/// The holder of [machine] that is chat [chatId]'s agent; null for none.
MachineHolder? agentOf(Machine? machine, int chatId) => machine?.holders
    ?.where(
      (holder) =>
          holder.kind == MachineHolderKind.agent && holder.chatId == chatId,
    )
    .singleOrNull;

/// The holder of [machine] of [kind], in the VM or not as [inVm] says; null
/// for none.
MachineHolder? holderOf(
  Machine? machine,
  MachineHolderKind kind, {
  required bool inVm,
}) => machine?.holders
    ?.where((holder) => holder.kind == kind && holder.inVm == inVm)
    .singleOrNull;

/// The part of [holder] of [kind]; null for none.
MachinePart? partOf(MachineHolder? holder, MachinePartKind kind) =>
    holder?.parts?.where((part) => part.kind == kind).singleOrNull;

/// [part] as its fact names it: its units, and its commands.
Map<String, List<String>> factOf(MachinePart part) => {
  'units': part.units,
  'commands': part.commands,
};

/// [holder] as its group, kind, chat, memory, CPU and processes.
List<Object?> figuresOf(MachineHolder holder) => [
  holder.group,
  holder.kind,
  holder.chatId,
  holder.memory,
  holder.cpu,
  holder.processes,
];

/// [event]'s machine as the app reads it off the wire: encoded as the
/// server's stream sends it, then decoded by the app's client.
wire.Machine onTheWire(MachineEvent event) =>
    (wire.Protocol().decodeWithType(
              Protocol().encodeWithTypeForProtocol(event),
            )
            as wire.MachineEvent)
        .machine!;

/// The holder of the app's [machine] of [kind], in the VM or not as [inVm]
/// says, chat [chatId]'s for an agent; null for none.
wire.MachineHolder? wireHolderOf(
  wire.Machine machine,
  wire.MachineHolderKind kind, {
  required bool inVm,
  int? chatId,
}) => machine.holders
    ?.where(
      (holder) =>
          holder.kind == kind && holder.inVm == inVm && holder.chatId == chatId,
    )
    .singleOrNull;
