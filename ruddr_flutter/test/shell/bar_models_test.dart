import 'dart:io';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart' show AgentKind;
import 'package:ruddr_flutter/src/shell/bar_models.dart';

// Which models' figures the status bar leaves out, as this device keeps
// them between starts (subscriptions.md, *Providers*; the providers page's
// n4 and n8).

void main() {
  group(
    'Given a folder this device keeps the models hidden from the status bar in,',
    () {
      late Directory folder;
      late BarModelsFile kept;

      setUp(() {
        folder = Directory.systemTemp.createTempSync('bar_models.');
        kept = BarModelsFile(File('${folder.path}/bar_models.json'));
      });

      tearDown(() {
        folder.deleteSync(recursive: true);
      });

      test('when nothing was kept yet, '
          "then the next window shows every model's figure.", () async {
        expect(await kept.read(), isEmpty);
      });

      test("when Fable's eye is turned off, "
          'then the device keeps Fable hidden for the next window.', () async {
        final container = ProviderContainer(
          overrides: [barModelsFileProvider.overrideWithValue(kept)],
        );
        addTearDown(container.dispose);

        container.read(barModelsHiddenProvider.notifier).toggle((
          AgentKind.claude,
          'Fable',
        ));
        await container.read(barModelsHiddenProvider.notifier).kept();

        expect(await kept.read(), {(AgentKind.claude, 'Fable')});
      });

      test(
        "when Fable's eye, kept off, is turned on again, "
        'then the device keeps no model hidden for the next window.',
        () async {
          await kept.write({(AgentKind.claude, 'Fable')});
          final container = ProviderContainer(
            overrides: [
              barModelsFileProvider.overrideWithValue(kept),
              barModelsHiddenAtStartProvider.overrideWithValue(
                await kept.read(),
              ),
            ],
          );
          addTearDown(container.dispose);

          container.read(barModelsHiddenProvider.notifier).toggle((
            AgentKind.claude,
            'Fable',
          ));
          await container.read(barModelsHiddenProvider.notifier).kept();

          expect(await kept.read(), isEmpty);
        },
      );
    },
  );
}
