import 'dart:async';

import 'package:test/test.dart';

import '../../hc/support/waits.dart';
import '../../integration/test_tools/serverpod_test_tools.dart';
import 'held_sessions.dart';

void main() {
  withServerpod('Held sessions', (sessionBuilder, _) {
    group(
      'Given a hold on the write that leaves "Soon." in a box, and a read of that box asked before it,',
      () {
        late HeldSessions sessions;
        late String box;
        late Completer<void> written;
        late Future<String> read;

        setUp(() {
          sessions = HeldSessions(sessionBuilder);
          addTearDown(sessions.release);
          box = '';
          written = Completer<void>();
          sessions.holdOnceWritten((_) async => box == 'Soon.');
          read = sessions.call((_) async {
            await untilDone(written.future, 'the write');
            return box;
          });
        });

        test(
          'when "Soon." is written, and the read finds it there before the write has its answer, '
          'then the write waits all the same, until it\'s let go (A670).',
          () async {
            var ended = false;
            final write = sessions
                .call((_) async {
                  box = 'Soon.';
                  written.complete();
                  await untilDone(sessions.held, 'the read held');
                })
                .whenComplete(() => ended = true);
            await untilDone(sessions.held, 'the read held');
            await pumpEventQueue();
            final waited = !ended;
            sessions.release();
            await untilDone((read, write).wait, 'the read and the write');

            expect((waited, ended), (true, true));
          },
        );
      },
    );
  });
}
