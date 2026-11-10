import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/machine_world.dart';

/// The app's `machine.watch` (S47; SPEC §23): the machine's stream, as the
/// server's service gives it.
void main() {
  withServerpod('Watching the machine', (sessionBuilder, endpoints) {
    group('Given a machine with no PowerShell loop, and WSL using 13 GiB,', () {
      setUpAll(() async {
        final world = await MachineWorld.start(
          meminfo: meminfoOf(total: 60, available: 47),
        );
        RuddrServices.machine = world.machine;
        addTearDown(() => RuddrServices.machine = null);
      });

      group('when the app watches the machine through its endpoint,', () {
        late List<MachineEvent> events;

        setUpAll(() async {
          events = <MachineEvent>[];
          final subscription = endpoints.machine
              .watch(sessionBuilder)
              .listen(events.add);
          addTearDown(subscription.cancel);
          await until(() => events.isNotEmpty);
        });

        test('then it gets a reading with WSL\'s 13 GiB.', () {
          expect(
            [events.first.kind, events.first.machine?.wslUses],
            [MachineEventKind.reading, 13 * gib],
          );
        });
      });
    });
  });
}
