import 'dart:io';

import 'package:ruddr_server/src/agents/terminal_leftovers.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../machine/support/held_reader.dart';
import '../machine/support/processes.dart' show LoopReads;
import '../support/process_runs.dart';
import '../support/scratch_files.dart' show takeAway;

/// What a terminal left running (S628), as the server ends it: the
/// processes that carry its address on its core, `HC_TERMINAL_ID` and
/// `HC_TERMINAL_SOCKET`, and never the server, what runs under it, nor
/// hc's own processes, which carry `HC_RUNTIME`; on this machine's
/// processes, Linux's or a Mac's, each a Dart program the test starts, as
/// a Mac shows the environment of the user's own programs. The sockets are
/// files of the test's own, which nothing listens on.
void main() {
  late String program;
  late String sockets;
  late ProcessReads processes;

  setUpAll(() async {
    processes = IsolateReads(SystemReader.here);
    addTearDown(processes.close);
    final folder = await Directory.systemTemp.createTemp('leftovers.');
    addTearDown(() => folder.delete(recursive: true));
    program = await dartCommand(
      '''
import 'dart:async';

void main() {
  Timer(const Duration(minutes: 10), () {});
}
''',
      name: 'runs.dart',
      folder: folder.path,
    );
    sockets = (await Directory('${folder.path}/sockets').create()).path;
    for (final core in ['atlas', 'harbor']) {
      await File('$sockets/$core.sock').create();
    }
  });

  group(
    'Given a program left running with HC_TERMINAL_ID=t1 and HC_TERMINAL_SOCKET=atlas.sock, its parent gone, '
    'and one with them under the server, one with them and HC_RUNTIME=1, as hc\'s own carry, one left running with t1 of harbor.sock, and one with t2 of atlas.sock,',
    () {
      late int left;
      late Process underServer;
      late int hcOwn;
      late int otherCore;
      late int otherTerminal;

      setUp(() async {
        final atlas = '$sockets/atlas.sock';
        left = await _leftRunning(program, {
          'HC_TERMINAL_ID': 't1',
          'HC_TERMINAL_SOCKET': atlas,
        });
        underServer = await Process.start(
          'sh',
          ['-c', 'exec $program'],
          environment: {'HC_TERMINAL_ID': 't1', 'HC_TERMINAL_SOCKET': atlas},
        );
        hcOwn = await _leftRunning(program, {
          'HC_TERMINAL_ID': 't1',
          'HC_TERMINAL_SOCKET': atlas,
          'HC_RUNTIME': '1',
        });
        otherCore = await _leftRunning(program, {
          'HC_TERMINAL_ID': 't1',
          'HC_TERMINAL_SOCKET': '$sockets/harbor.sock',
        });
        otherTerminal = await _leftRunning(program, {
          'HC_TERMINAL_ID': 't2',
          'HC_TERMINAL_SOCKET': atlas,
        });
        addTearDown(
          () => endStillRunning([
            left,
            underServer.pid,
            hcOwn,
            otherCore,
            otherTerminal,
          ]),
        );
      });

      test(
        'when the server, this test\'s process, ends what t1 of atlas.sock left, '
        'then the first has ended, and the server\'s, hc\'s, harbor.sock\'s t1\'s and t2\'s run on.',
        () async {
          await TerminalLeftovers(
            SystemReader.here(),
            processes: processes,
            socket: '$sockets/atlas.sock',
            server: pid,
          ).end('t1', grace: const Duration(seconds: 5));

          expect(
            [
              runs(left),
              runs(underServer.pid),
              runs(hcOwn),
              runs(otherCore),
              runs(otherTerminal),
            ],
            [false, true, true, true, true],
          );
        },
      );
    },
  );

  group(
    'Given a program left running with HC_TERMINAL_ID=t1 and its core\'s socket named through a link to its folder, as a Mac\'s /var names /private/var,',
    () {
      late int left;

      setUp(() async {
        final link = Link('$sockets/../linked');
        await link.create(sockets);
        addTearDown(link.delete);
        left = await _leftRunning(program, {
          'HC_TERMINAL_ID': 't1',
          'HC_TERMINAL_SOCKET': '${link.path}/atlas.sock',
        });
        addTearDown(() => endStillRunning([left]));
      });

      test(
        'when the server, of that socket by its own path, ends what t1 left, '
        'then it has ended.',
        () async {
          await TerminalLeftovers(
            SystemReader.here(),
            processes: processes,
            socket: '$sockets/atlas.sock',
            server: pid,
          ).end('t1', grace: const Duration(seconds: 5));

          expect(runs(left), isFalse);
        },
      );
    },
  );

  group(
    'Given a program left running with t1 of atlas.sock, whose pid was another\'s that t1 left as the processes were read, ended since,',
    () {
      late int left;

      setUp(() async {
        left = await _leftRunning(program, {
          'HC_TERMINAL_ID': 't1',
          'HC_TERMINAL_SOCKET': '$sockets/atlas.sock',
        });
        addTearDown(() => endStillRunning([left]));
      });

      test(
        'when the server ends what t1 left, '
        'then the program runs on.',
        () async {
          await TerminalLeftovers(
            SystemReader.here(),
            processes: LoopReads(_StartedBefore(SystemReader.here(), left)),
            socket: '$sockets/atlas.sock',
            server: pid,
          ).end('t1', grace: const Duration(seconds: 5));

          expect(runs(left), isTrue);
        },
      );
    },
  );

  group(
    'Given a terminal stopping, the processes being read for it still, and forty more, none of which left anything running,',
    () {
      late MadeUpProc proc;
      late TerminalLeftovers leftovers;
      late Future<void> stopping;

      setUp(() async {
        final folder = await Directory.systemTemp.createTemp('proc.');
        addTearDown(() => takeAway(folder));
        proc = MadeUpProc(folder.path);
        final held = IsolateReads(proc.held);
        addTearDown(held.close);
        addTearDown(proc.letGo);
        leftovers = TerminalLeftovers(
          proc.read(),
          processes: held,
          socket: '$sockets/atlas.sock',
          server: pid,
        );
        stopping = leftovers.end('t0', grace: const Duration(seconds: 5));
        await proc.begun(1);
      });

      group('when the forty stop at once,', () {
        late bool wentOn;

        setUp(() async {
          var ended = 0;
          final ends = [
            stopping.whenComplete(() => ended++),
            for (var terminal = 1; terminal <= 40; terminal++)
              leftovers
                  .end('t$terminal', grace: const Duration(seconds: 5))
                  .whenComplete(() => ended++),
          ];
          // A turn of the server's loop, which none held would come to.
          await Future<void>.delayed(Duration.zero);
          wentOn = ended == 0;
          proc.letGo();
          await untilDone(Future.wait(ends), 'every end');
        });

        test('then the server goes on while the processes are read.', () {
          expect(wentOn, isTrue);
        });

        test('then they are read once more, never once for each.', () {
          expect(proc.readings, 2);
        });
      });
    },
  );
}

/// This machine's processes, but [pid]'s as another's that had it before
/// (mechanics only).
final class _StartedBefore extends ReaderOver {
  _StartedBefore(super.system, this.pid);

  final int pid;

  @override
  Future<SystemReading?> read() async {
    final reading = await super.read();
    final now = reading!.processes![pid]!;
    return SystemReading(
      processes: {
        ...reading.processes!,
        pid: ProcessSample(
          pid: pid,
          parent: now.parent,
          start: now.start - 1,
          name: now.name,
          memory: now.memory,
          ticks: now.ticks,
          childTicks: now.childTicks,
          command: now.command,
        ),
      },
    );
  }
}

/// Starts [command] with [environment] from a shell that ends at once, so
/// that it runs on with no parent of the test's, as a program a terminal
/// left running does once its terminal ended; returns its pid (mechanics
/// only).
Future<int> _leftRunning(
  String command,
  Map<String, String> environment,
) async {
  final started = await Process.run('sh', [
    '-c',
    '$command </dev/null >/dev/null 2>&1 & echo \$!',
  ], environment: environment);
  return int.parse('${started.stdout}'.trim());
}
