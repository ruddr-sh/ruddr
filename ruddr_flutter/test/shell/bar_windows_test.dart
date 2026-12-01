import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/shell/bar_windows.dart';
import 'package:ruddr_flutter/src/shell/machine_state.dart';

// Which windows the status bar leaves out, as this device keeps them
// between starts (other-agents.md, *Usage, read alike*; subscriptions.md,
// *Providers*): those whose eye in Providers was turned off.

void main() {
  group(
    'Given a folder this device keeps the windows taken off the status bar in,',
    () {
      late Directory folder;
      late BarWindowsFile kept;

      setUp(() {
        folder = Directory.systemTemp.createTempSync('bar_windows.');
        kept = BarWindowsFile(File('${folder.path}/bar_models.json'));
      });

      tearDown(() {
        folder.deleteSync(recursive: true);
      });

      test('when nothing was kept yet, '
          'then the next window shows every window on the bar.', () async {
        expect(await kept.read(), isEmpty);
      });

      test(
        "when Claude's 5 h eye is turned off, "
        "then the device keeps Claude's 5 h off for the next window.",
        () async {
          final container = ProviderContainer(
            overrides: [barWindowsFileProvider.overrideWithValue(kept)],
          );
          addTearDown(container.dispose);

          container
              .read(barWindowsHiddenProvider.notifier)
              .toggle(
                AgentKind.claude,
                const BarWindow(name: '5 h', length: '5 h', left: Figure(66)),
              );
          await container.read(barWindowsHiddenProvider.notifier).kept();

          expect(await kept.read(), {(AgentKind.claude, '5 h')});
        },
      );

      test(
        'when Fable · week, kept off by its own name before A192, has its eye turned on again, '
        'then the device keeps no window off for the next window.',
        () async {
          await kept.write({(AgentKind.claude, 'Fable')});
          final container = ProviderContainer(
            overrides: [
              barWindowsFileProvider.overrideWithValue(kept),
              barWindowsHiddenAtStartProvider.overrideWithValue(
                await kept.read(),
              ),
            ],
          );
          addTearDown(container.dispose);

          container
              .read(barWindowsHiddenProvider.notifier)
              .toggle(
                AgentKind.claude,
                const BarWindow(
                  name: 'Fable · week',
                  own: 'Fable',
                  length: 'week',
                  left: Figure(71),
                ),
              );
          await container.read(barWindowsHiddenProvider.notifier).kept();

          expect(await kept.read(), isEmpty);
        },
      );
    },
  );
}
