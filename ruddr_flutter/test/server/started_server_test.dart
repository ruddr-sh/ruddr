@Tags(['server'])
@Timeout(Duration(minutes: 4))
library;

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../support/scratch_core.dart';
import '../support/started_server.dart';

/// The server the app's tests start, as `command_server/tool/test_server.sh`
/// keeps its build: `flutter test --tags server --run-skipped`.
void main() {
  late ScratchCore core;

  setUpAll(() async {
    core = await ScratchCore.start();
    addTearDown(core.stop);
  });

  group(
    'Given a started server whose build was last started ten minutes ago,',
    () {
      late StartedServer server;
      late File mark;
      late DateTime aged;

      setUpAll(() async {
        server = await StartedServer.start(core: core);
        addTearDown(server.stop);
        mark = File(
          '${File(server.executable).parent.parent.parent.path}/used',
        );
        aged = DateTime.now().subtract(const Duration(minutes: 10));
        await mark.setLastModified(aged);
      });

      group('when the server restarts,', () {
        late DateTime renewed;

        setUpAll(() async {
          await server.restart();
          renewed = await mark.lastModified();
        });

        test("then its build's mark is renewed to the restart, "
            'so the build is kept an hour from then.', () {
          expect(
            renewed.difference(aged),
            greaterThan(const Duration(minutes: 9)),
          );
        });
      });
    },
  );
}
