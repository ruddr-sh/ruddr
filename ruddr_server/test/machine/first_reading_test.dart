import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/machine_world.dart';
import 'support/sign_in_world.dart';
import 'support/subscriptions.dart';

/// The machine's first reading says which agents are signed out (S580;
/// first-minutes-wire.md: `signedOut` is null from an older server
/// alone), so it waits for the server's start to read their logins: an
/// app that opens its watch while a login is still being read gets that
/// agent out, never null, which would end its first minutes. The machine
/// is the server's, off a VM, and its sign-ins are told to it as the
/// server's start tells them (`server.dart`); each agent here is a fake
/// hc's terminal, its own login read as the test says.
void main() {
  withServerpod('The machine\'s first reading', (builder, endpoints) {
    group(
      'Given a machine whose sign-ins read Claude\'s own login, signed out, only once the test lets them,',
      () {
        late MachineWorld world;
        late Completer<void> lets;

        setUpAll(() async {
          lets = Completer<void>();
          final signIns = await SignInWorld.make();
          await signIns.serverStarts(
            await keptSubscriptions(builder, logins: signIns.folders),
            readsAs: null,
            here: {AgentKind.claude},
            ownAfter: lets.future,
          );
          world = await MachineWorld.start(
            vm: null,
            beforeStart: (machine) {
              machine.signIns = signIns.signIns;
              signIns.signIns.onChange = () => unawaited(machine.tellNow());
            },
          );
          unawaited(signIns.signIns.readOwn());
        });

        group(
          'when the app opens its watch of the machine, and the login\'s read then ends,',
          () {
            late MachineEvent first;

            setUpAll(() async {
              final reading = world.machine.watch().first;
              lets.complete();
              first = await untilDone(reading, 'its first reading');
            });

            test('then its first reading names Claude signed out.', () {
              expect(first.machine?.signedOut, [AgentKind.claude]);
            });
          },
        );
      },
    );
  });
}
