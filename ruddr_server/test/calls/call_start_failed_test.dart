import 'dart:async';

import 'package:ruddr_server/src/agents/agent_service.dart' show WithSession;
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/call_world.dart';

/// The calls follow what their conditions read before they read the calls
/// made (S343), and a start whose read fails makes no call of what it
/// heard meanwhile: with none of the calls made read, it would make each
/// again.
void main() {
  withServerpod(
    'A start of the calls that can\'t read them',
    (sessionBuilder, _) {
      group(
        'Given a chat at work, and the calls\' sessions holding their read of the calls made, then failing it with "the calls made could not be read",',
        () {
          late CallWorld world;
          late AgentView agent;
          late WithSession sessions;
          final held = Completer<void>();
          final fails = Completer<void>();
          final failure = StateError('the calls made could not be read');

          setUpAll(() async {
            world = await CallWorld.start(sessionBuilder, calling: false);
            agent = await world.launch();
            // The start's first read, of its first start's time, goes
            // through; its second, of the calls made, is held, then fails.
            var reads = 0;
            sessions = <T>(action) async {
              reads++;
              if (reads == 2) {
                held.complete();
                await fails.future;
                throw failure;
              }
              return action(sessionBuilder.build());
            };
          });

          group(
            'when the calls start again, and the chat opens an Allow? for "git status" while that read is held, before it fails,',
            () {
              late Object? error;
              late List<Call> made;

              setUpAll(() async {
                final starting = world
                    .restart(withSession: sessions)
                    .then<Object?>(
                      (_) => null,
                      onError: (Object error) => error,
                    );
                await untilDone(held.future, 'the read of the calls made');
                await world.ask(agent, 'git status');
                fails.complete();
                error = await starting;
                made = await world.made();
              });

              test('then the calls\' start fails with that read\'s error.', () {
                expect(error, same(failure));
              });

              test('then the Allow? makes no call.', () {
                expect(made, isEmpty);
              });

              test('then nothing is pushed.', () {
                expect(world.pushes, isEmpty);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
