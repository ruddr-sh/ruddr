import 'dart:async';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show untilDone;

void main() {
  group(
    'Given a chat watch and page waiting for the initial database read,',
    () {
      final readError = StateError('the scratch database cannot be read');
      final releaseRead = Completer<void>();
      final startFailed = Completer<void>();
      final pageFailed = Completer<void>();
      final streamErrors = <Object>[];
      final escapedErrors = <Object>[];
      var ended = false;
      Object? pageError;
      late AgentService agents;
      late TranscriptService transcripts;
      late StreamSubscription<ChatEvent> watch;

      setUpAll(() {
        // Capture errors escaping an onListen callback separately from errors
        // delivered to the client. No database or hc connection is opened.
        runZonedGuarded(() {
          agents = AgentService(
            gateway: HcGateway(
              socketPath: '/unused/start-read-error.sock',
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
            ),
            hooksDirectory: '/unused/hooks',
            withSession: <T>(action) async {
              await releaseRead.future;
              throw readError;
            },
          );
          transcripts = TranscriptService(
            gateway: agents.gateway,
            withSession: agents.withSession,
            chatOf: agents.chat,
            addressOf: agents.addressOf,
          );
          final streams = ChatStreams(agents: agents, transcripts: transcripts);
          agents.start().then(
            (_) => startFailed.complete(),
            onError: (Object _) => startFailed.complete(),
          );
          watch = streams
              .watch(41)
              .listen(
                (_) {},
                onError: streamErrors.add,
                onDone: () => ended = true,
              );
          streams
              .page(41)
              .then(
                (_) => pageFailed.complete(),
                onError: (Object error) {
                  pageError = error;
                  pageFailed.complete();
                },
              );
        }, (error, _) => escapedErrors.add(error));
        addTearDown(() async {
          if (!releaseRead.isCompleted) releaseRead.complete();
          await watch.cancel();
          await transcripts.close();
          await agents.close();
        });
      });

      group('when the database read fails,', () {
        late List<Object> delivered;
        late List<Object> escaped;
        late bool streamEnded;

        setUpAll(() async {
          releaseRead.complete();
          await untilDone(startFailed.future, 'the start to fail');
          await untilDone(pageFailed.future, 'the page to fail');
          await pumpEventQueue();
          delivered = List.of(streamErrors);
          escaped = List.of(escapedErrors);
          streamEnded = ended;
        });

        test('then the page reports that read failure.', () {
          expect(pageError, same(readError));
        });

        test(
          'then the watch reports the failure through its error channel.',
          () {
            expect(delivered, [same(readError)]);
            expect(escaped, isEmpty);
          },
        );

        test('then the failed watch ends.', () {
          expect(streamEnded, isTrue);
        });
      });
    },
  );
}
