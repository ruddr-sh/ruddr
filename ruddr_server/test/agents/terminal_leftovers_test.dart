import 'dart:io';

import 'package:ruddr_server/src/agents/terminal_leftovers.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../support/process_runs.dart';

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

  setUpAll(() async {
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
            socket: '$sockets/atlas.sock',
            server: pid,
          ).end('t1', grace: const Duration(seconds: 5));

          expect(runs(left), isFalse);
        },
      );
    },
  );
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
