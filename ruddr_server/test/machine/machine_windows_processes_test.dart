import 'dart:convert';

import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:test/test.dart';

import 'support/machine_world.dart';

/// The loop's reading of the app's processes and its pages' web views on
/// Windows (S143), each turn from `Process V2`'s counters: `ruddr.exe`'s,
/// and the WebView2 processes whose command line names `ruddr.exe` as their
/// `--webview-exe-name`, or whose parent's does, as the crash handler's.
/// Run in Windows' PowerShell with stand-ins for the counters and for
/// `Win32_Process`, never the owner's processes.
void main() {
  group(
    "Given Process V2 reading ruddr.exe's process 10 holding 300 MiB, busy 2 s, and WebView2's 11, naming ruddr.exe, holding 200 MiB, 12, its crash handler, naming none, holding 10 MiB, and 13, naming WhatsApp.Root.exe, holding 400 MiB,",
    () {
      late String standIns;

      setUp(() {
        standIns = processesReading(
          counters: {
            'ruddr:10': (memory: 300, seconds: 2),
            'msedgewebview2:11': (memory: 200, seconds: 5),
            'msedgewebview2:12': (memory: 10, seconds: 0),
            'msedgewebview2:13': (memory: 400, seconds: 9),
          },
          commandLines: {
            11: (
              parent: 99,
              line:
                  '"C:\\Program Files (x86)\\Microsoft\\EdgeWebView\\msedgewebview2.exe" --embedded-browser-webview=1 --webview-exe-name=ruddr.exe --webview-exe-version=1.0.0',
            ),
            12: (
              parent: 11,
              line:
                  '"C:\\Program Files (x86)\\Microsoft\\EdgeWebView\\msedgewebview2.exe" --type=crashpad-handler',
            ),
            13: (
              parent: 98,
              line:
                  '"C:\\Program Files (x86)\\Microsoft\\EdgeWebView\\msedgewebview2.exe" --embedded-browser-webview=1 --webview-exe-name=WhatsApp.Root.exe',
            ),
          },
        );
      });

      test(
        'when the loop reads its processes, '
        "then the app is 10, and its pages 11 and 12, not WhatsApp's.",
        () async {
          final procs = await powershellWrites(
            '$standIns${MachineService.processState}'
            '${MachineService.processReader}\$out.Write(\$procs)\n',
          );

          expect(
            jsonDecode(procs),
            unorderedEquals([
              [10, 300 * mib, 20000000, 'app'],
              [11, 200 * mib, 50000000, 'pages'],
              [12, 10 * mib, 0, 'pages'],
            ]),
          );
        },
      );
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );

  test(
    'Given a Windows without Process V2, '
    'when the loop reads its processes, '
    'then it reads none, null.',
    () async {
      final procs = await powershellWrites(
        '\$v2 = \$null\n${MachineService.processState}'
        '${MachineService.processReader}\$out.Write(\$procs)\n',
      );

      expect(procs, 'null');
    },
    tags: 'here',
    skip: windowsPowerShell ? false : 'no Windows PowerShell here',
  );
}
