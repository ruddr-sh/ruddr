import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

import '../hc/support/waits.dart';
import 'support/machine_world.dart';

/// What a phone calls this PC (S448; phone.md, On your own Wi-Fi): the name
/// you gave it, kept in the settings file, else its host's, as the
/// machine's reading names it for every paired app.
void main() {
  /// A settings file in a scratch folder, holding [text].
  Future<String> settingsHolding(String text) async {
    final folder = await Directory.systemTemp.createTemp('machine-name.');
    addTearDown(() => folder.delete(recursive: true));
    final settings = '${folder.path}/settings.yaml';
    await File(settings).writeAsString(text);
    return settings;
  }

  group(
    'Given a machine its network knows as studio with an open watch and a settings file holding your comment and port 8740,',
    () {
      late MachineWorld world;
      late String settings;
      late List<MachineEvent> watch;

      setUp(() async {
        settings = await settingsHolding('# yours\nport: 8740\n');
        world = await MachineWorld.start(
          vm: null,
          os: 'Ubuntu 24.04',
          host: 'studio',
          settingsFile: settings,
        );
        watch = world.watching();
        await until(() => watch.isNotEmpty);
      });

      test(
        'when another app watches the machine, then its reading names it studio.',
        () async {
          final events = world.watching();
          await until(() => events.isNotEmpty);

          expect(events.first.machine?.name, 'studio');
        },
      );

      group('when you rename it Studio PC,', () {
        late String? named;
        late List<String?> watchNames;

        setUp(() async {
          named = await world.machine.rename('Studio PC');
          await until(
            () => watch.any((event) => event.machine?.name == 'Studio PC'),
          );
          watchNames = [watch.first.machine?.name, watch.last.machine?.name];
        });

        test('then the rename says it\'s named Studio PC.', () {
          expect(named, 'Studio PC');
        });

        test('then the machine\'s reading names it Studio PC.', () {
          expect(world.machine.machine.name, 'Studio PC');
        });

        test(
          'then an open machine watch updates from studio to Studio PC.',
          () {
            expect(watchNames, ['studio', 'Studio PC']);
          },
        );

        test(
          'then the settings file keeps the name, with your comment and port.',
          () {
            final text = File(settings).readAsStringSync();

            expect(
              [text.contains('# yours'), loadYaml(text)],
              [
                true,
                {'name': 'Studio PC', 'port': 8740},
              ],
            );
          },
        );
      });
    },
  );

  group(
    'Given a machine its network knows as studio, which you named Studio PC in its settings file beside port 8740,',
    () {
      late MachineWorld world;
      late String settings;

      setUp(() async {
        settings = await settingsHolding('name: Studio PC\nport: 8740\n');
        world = await MachineWorld.start(
          vm: null,
          os: 'Ubuntu 24.04',
          host: 'studio',
          named: 'Studio PC',
          settingsFile: settings,
        );
      });

      group('when you rename it with spaces alone,', () {
        late String? named;

        setUp(() async {
          named = await world.machine.rename('   ');
        });

        test('then the rename says it\'s named studio again.', () {
          expect(named, 'studio');
        });

        test('then the machine\'s reading names it studio again.', () {
          expect(world.machine.machine.name, 'studio');
        });

        test('then the settings file keeps port 8740 alone.', () {
          expect(loadYaml(File(settings).readAsStringSync()), {'port': 8740});
        });
      });
    },
  );
}
