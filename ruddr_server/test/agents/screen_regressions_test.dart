import 'dart:async';

import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../integration/test_tools/serverpod_test_tools.dart';

void main() {
  withServerpod('Screen regressions', (sessionBuilder, endpoints) {
    group('Given a listener to live lines from a running agent service,', () {
      late ChatWorld world;
      late Completer<void> ended;

      setUpAll(() async {
        world = await ChatWorld.start(sessionBuilder);
        ended = Completer<void>();
        final subscription = world.agents.liveLines.listen(
          (_) {},
          onDone: ended.complete,
        );
        addTearDown(subscription.cancel);
      });

      test(
        'when the service closes, '
        'then its live line stream ends.',
        () async {
          await world.agents.close();

          expect(ended.isCompleted, isTrue);
        },
      );
    });
  }, rollbackDatabase: RollbackDatabase.disabled);
}
