import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/programs.dart';

import '../support/windows_programs.dart';
import '../support/wsl.dart' show ends, said, timeUp;

// The runner of the programs the app asks something of (A683): none holds the
// app for ever, not one that won't stop once its time is up, nor one whose
// output something else still holds open after it ended.

/// Whether the process a stand-in wrote to [file] runs now.
bool runs(File file) =>
    Directory('/proc/${file.readAsStringSync().trim()}').existsSync();

void main() {
  group(
    "Given a program that never answers, and won't stop when it's told,",
    () {
      late WindowsPrograms programs;
      late File pid;

      setUp(() async {
        programs = await WindowsPrograms.scratch();
        pid = File(programs.pathOf('pid'));
        await programs.put(
          'frozen',
          "trap '' TERM\necho \$\$ > \"${pid.path}\"\n"
              'while :; do sleep 0.1; done',
        );
      });

      test(
        'when its 30 s are up, and those it has to stop, '
        'then the app goes on with no answer, and the program is ended.',
        () async {
          final ran = await timeUp(
            endsWithin,
            once: () => said(pid),
            run: () => timeUp(
              const Duration(seconds: 30),
              once: () => said(pid),
              run: () => runWithin(
                programs.pathOf('frozen'),
                const [],
                within: const Duration(seconds: 30),
              ),
            ),
          );
          final ended = await ends(pid);

          expect((ran: ran, ended: ended), (ran: null, ended: true));
        },
      );
    },
  );

  group(
    'Given a program that says "ready" and ends, while one it started holds its output open,',
    () {
      late WindowsPrograms programs;
      late File held;

      setUp(() async {
        programs = await WindowsPrograms.scratch();
        held = File(programs.pathOf('held'));
        await programs.put(
          'starts-another',
          'echo ready\nsleep 600 &\necho \$! > "${held.path}"',
        );
      });

      tearDown(() {
        if (said(held)) Process.killPid(int.parse(held.readAsStringSync()));
      });

      test(
        'when it is run, and the time its output has past its end is up, '
        'then the app goes on with what it said, and the other runs on.',
        () async {
          // Some looks after it ended, so that what it said has come.
          var looks = 0;
          final ran = await timeUp(
            endsWithin,
            once: () => said(held) && ++looks > 50,
            run: () => runWithin(
              programs.pathOf('starts-another'),
              const [],
              within: const Duration(seconds: 30),
            ),
          );

          expect(
            (ran: ran, goesOn: runs(held)),
            (ran: (code: 0, out: 'ready\n', err: ''), goesOn: true),
          );
        },
      );
    },
  );
}
