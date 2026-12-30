import 'dart:async';

import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/history_expiry.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

void main() {
  withServerpod(
    'Cancellation during history loading',
    (builder, _) {
      group(
        'Given a live chat watch has its tail but is still reading its history date,',
        () {
          late StreamSubscription<ChatEvent> watch;
          late Completer<void> releaseHistory;
          Timer? recheck;

          setUpAll(() async {
            final world = await ChatWorld.start(builder);
            final agent = await world.launch();
            final folder = (await scratchFolder()).path;
            final path = '$folder/history.jsonl';
            await writeLines(path, []);
            await world.labelSession(
              agent.id,
              sessionId: 'cancel-history',
              path: path,
            );
            await world.transcripts.transcriptsOf(agent.chatId);
            final readingHistory = Completer<void>();
            releaseHistory = Completer<void>();
            var hold = true;
            final transcripts = TranscriptService(
              gateway: world.agents.gateway,
              chatOf: world.agents.chat,
              addressOf: world.agents.addressOf,
              withSession: <T>(action) async {
                final result = await action(builder.build());
                if (hold && result is List<ChatTranscript>) {
                  hold = false;
                  readingHistory.complete();
                  await releaseHistory.future;
                }
                return result;
              },
            )..start();
            addTearDown(transcripts.close);
            // The chat's one tail, which its stream follows (S520), as `run`
            // has it.
            final list = ChatList(
              agents: world.agents,
              transcripts: transcripts,
            )..start();
            addTearDown(list.close);
            final history = HistoryExpiry(
              transcripts: transcripts,
              chatOf: world.agents.chat,
              home: folder,
              recheckEvery: const Duration(hours: 1),
            );
            await history.start();
            addTearDown(history.close);
            final streams = ChatStreams(
              agents: world.agents,
              transcripts: transcripts,
              history: history,
            );
            watch = runZoned(
              () => streams.watch(agent.chatId).listen((_) {}),
              zoneSpecification: ZoneSpecification(
                createPeriodicTimer: (self, parent, zone, duration, callback) {
                  final timer = parent.createPeriodicTimer(
                    zone,
                    duration,
                    callback,
                  );
                  if (duration == const Duration(hours: 1)) recheck = timer;
                  return timer;
                },
              ),
            );
            addTearDown(watch.cancel);
            await untilDone(
              readingHistory.future,
              'the read of its history\'s date',
            );
          });

          group('when the client cancels before the history read finishes,', () {
            late bool leftRunning;

            setUpAll(() async {
              await watch.cancel().timeout(hangAfter);
              releaseHistory.complete();
              await until(() => recheck != null);
              await until(() => !recheck!.isActive);
              leftRunning = recheck!.isActive;
            });

            test(
              'then cancellation completes and the late history poll is stopped.',
              () {
                expect(leftRunning, isFalse);
              },
            );
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
