import 'package:test/test.dart';

import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// What came before the server first made calls never calls (S51's rule,
/// `call_since`). Its own file: a database no calls ever started on.
void main() {
  withServerpod('The first start of the calls', (sessionBuilder, _) {
    group(
      'Given a chat whose Allow? opened before the server ever made calls,',
      () {
        late CallWorld world;

        setUp(() async {
          world = await CallWorld.start(sessionBuilder, calling: false);
          final agent = await world.launch();
          await world.ask(agent, 'git push origin main');
        });

        test(
          'when the server starts making calls, '
          'then the Allow? doesn\'t call.',
          () async {
            await world.restart();

            expect(await world.made(), isEmpty);
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
