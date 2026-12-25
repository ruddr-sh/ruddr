@Tags(['hc'])
library;

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/machine/machine_service.dart';
import 'package:ruddr_server/src/machine/process_reads.dart';
import 'package:ruddr_server/src/machine/system_reader.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import 'support/scratch_session.dart';

/// The foot's word on hc's core (S232; startup.md): the machine's
/// `coreAnswers`, whether the server's gateway is connected to its core,
/// told as the core goes and comes. On a scratch session, never your core.
void main() {
  group(
    'Given the machine watched, its gateway connected to a scratch session\'s core,',
    () {
      late ScratchSession session;
      late List<bool> read;

      setUpAll(() async {
        session = await ScratchSession.make();
        addTearDown(session.stop);
        await session.startCore();
        final gateway = HcGateway(
          socketPath: session.socketPath,
          filter: ServerHc.filter,
          requiredFeatures: ServerHc.requiredFeatures,
          minBackoff: const Duration(milliseconds: 50),
          maxBackoff: const Duration(milliseconds: 500),
        );
        gateway.start();
        addTearDown(gateway.stop);
        await until(() => gateway.connected, what: 'the gateway connected');
        final processes = IsolateReads(SystemReader.here);
        addTearDown(processes.close);
        final machine = MachineService(
          gateway: gateway,
          loop: null,
          processes: processes,
        );
        await machine.start();
        addTearDown(machine.close);
        read = [];
        final watching = machine.watch().listen((MachineEvent event) {
          final answers = event.machine?.coreAnswers;
          if (answers != null && (read.isEmpty || read.last != answers)) {
            read.add(answers);
          }
        });
        addTearDown(watching.cancel);
        await until(() => read.isNotEmpty, what: 'the first reading');
      });

      group('when the core stops, then starts again,', () {
        setUpAll(() async {
          await session.stopCore();
          await until(() => read.last == false, what: 'it reading false');
          await session.startCore();
          await until(() => read.last, what: 'it reading true again');
        });

        test(
          'then the app reads it answering, then not, then answering again.',
          () {
            expect(read, [true, false, true]);
          },
        );
      });
    },
  );
}
