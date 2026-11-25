import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:hc_client/hc_client.dart';
import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/agents/agent_service.dart';
import 'package:ruddr_server/src/agents/server_hc.dart';
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/history_expiry.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/transcript_service.dart';
import 'package:test/test.dart';

import '../agents/support/fake_terminals.dart';
import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';

/// Every open chat stream follows its transcript or ends, and a cancelled
/// one leaves nothing running, whatever happens while it opens (SPEC
/// §12.4).
void main() {
  withServerpod('A chat stream as it opens', (sessionBuilder, endpoints) {
    group(
      'Given a watched chat with no agent, its stream still reading the history\'s date,',
      () {
        late Chat chat;
        late AgentService agents;
        late ChatStreams streams;
        late File transcript;
        late Completer<void> reading;
        late Completer<void> read;
        late List<ChatEvent> events;
        late List<Object> errors;
        var ended = false;

        setUpAll(() async {
          final folder = (await scratchFolder()).path;
          transcript = File('$folder/arrived.jsonl');
          await transcript.writeAsString('');
          chat = await Chat.db.insertRow(
            sessionBuilder.build(),
            withState(
              Chat(
                agentKind: AgentKind.claude,
                cwd: folder,
                createdAt: DateTime.now(),
              ),
              const AgentColumns(),
            ),
          );
          final core = await FakeHcCore.start();
          addTearDown(core.stop);
          FakeTerminals(core);
          agents = AgentService(
            gateway: HcGateway(
              socketPath: core.socketPath,
              filter: ServerHc.filter,
              requiredFeatures: ServerHc.requiredFeatures,
              minBackoff: const Duration(milliseconds: 10),
              maxBackoff: const Duration(milliseconds: 40),
            ),
            hooksDirectory: '/srv/ruddr/hooks',
            withSession: <T>(action) => action(sessionBuilder.build()),
          );
          reading = Completer<void>();
          read = Completer<void>();
          var hold = true;
          // The history's date reads the chat's transcripts: the first read
          // waits until the test lets it go.
          final transcripts = TranscriptService(
            gateway: agents.gateway,
            chatOf: agents.chat,
            addressOf: agents.addressOf,
            withSession: <T>(action) async {
              final result = await action(sessionBuilder.build());
              if (hold && result is List<ChatTranscript>) {
                hold = false;
                reading.complete();
                await read.future;
              }
              return result;
            },
          )..start();
          await agents.start();
          await until(() => agents.gateway.connected);
          final history = HistoryExpiry(
            transcripts: transcripts,
            chatOf: agents.chat,
            home: folder,
          );
          await history.start();
          streams = ChatStreams(
            agents: agents,
            transcripts: transcripts,
            history: history,
          );
          addTearDown(() async {
            await history.close();
            await transcripts.close();
            await agents.close();
          });
          events = [];
          errors = [];
          final watching = streams
              .watch(chat.id!)
              .listen(
                events.add,
                onError: errors.add,
                onDone: () => ended = true,
              );
          addTearDown(watching.cancel);
          await reading.future;
        });

        group('when its agent comes before that read ends,', () {
          setUpAll(() async {
            await agents.gateway.run(
              argv: ['fixture-agent'],
              cwd: chat.cwd,
              labels: {
                'app': 'ruddr',
                'ruddr.agent': 'claude',
                'ruddr.chat': '${chat.id}',
                'ruddr.session': 'arrived',
                'ruddr.transcript': transcript.path,
                'ruddr.s.arrived': jsonEncode({
                  'path': transcript.path,
                  'source': 'startup',
                  'at': DateTime.now().millisecondsSinceEpoch,
                }),
              },
            );
            await until(() => agents.agentOf(chat.id!) != null);
            read.complete();
            try {
              await until(() => ended || errors.isNotEmpty);
            } on TimeoutException {
              // Still open and silent: the then tests say so.
            }
          });

          test(
            'then the stream ends without an error, for the app to watch it again.',
            () {
              expect(ended, isTrue);
              expect(errors, isEmpty);
            },
          );

          group('and a new watch opens before the agent writes a message,', () {
            late List<String?> texts;

            setUpAll(() async {
              final again = <ChatEvent>[];
              final watching = streams.watch(chat.id!).listen(again.add);
              addTearDown(watching.cancel);
              await until(() => again.isNotEmpty);
              await appendLines(transcript.path, [
                jsonEncode({
                  'type': 'assistant',
                  'uuid': 'arrived-message',
                  'timestamp': '2026-11-07T20:00:00.000Z',
                  'message': {
                    'id': 'message-one',
                    'content': [
                      {'type': 'text', 'text': 'The agent arrived.'},
                    ],
                  },
                }),
              ]);
              await until(
                () => again.any(
                  (event) =>
                      event.items?.any(
                        (item) => item.id == 'arrived-message',
                      ) ??
                      false,
                ),
              );

              texts = again
                  .expand((event) => event.items ?? <ChatItem>[])
                  .map((item) => item.text)
                  .toList();
            });

            test('then the new watch brings that message.', () {
              expect(texts, contains('The agent arrived.'));
            });
          });
        });
      },
    );

    group(
      'Given a live chat whose watch is still opening its transcript,',
      () {
        late ChatWorld world;
        late StreamSubscription<ChatEvent> watch;
        late Completer<void> releaseOpen;
        late HistoryExpiry history;
        Timer? recheck;

        setUpAll(() async {
          world = await ChatWorld.start(sessionBuilder);
          final agent = await world.launch();
          final folder = (await scratchFolder()).path;
          final transcript = File('$folder/history.jsonl');
          await transcript.writeAsString('');
          await world.labelSession(
            agent.id,
            sessionId: 'cancelled',
            path: transcript.path,
          );
          await world.transcripts.transcriptsOf(agent.chatId);
          history = HistoryExpiry(
            transcripts: world.transcripts,
            chatOf: world.agents.chat,
            home: folder,
            recheckEvery: const Duration(hours: 1),
          );
          await history.start();
          addTearDown(history.close);
          final streams = ChatStreams(
            agents: world.agents,
            transcripts: world.transcripts,
            history: history,
          );
          final opening = Completer<void>();
          releaseOpen = Completer<void>();
          final outside = Zone.current;
          var held = false;
          // The tail's first look at its transcript waits until the test
          // lets it go; the history's hourly recheck is the follow's timer.
          watch = runZoned(
            () => IOOverrides.runZoned(
              () => streams.watch(agent.chatId).listen((_) {}),
              createFile: (path) {
                final file = outside.run(() => File(path));
                if (path != transcript.path) return file;
                return _HeldFile(file, () async {
                  if (held) return;
                  held = true;
                  opening.complete();
                  await releaseOpen.future;
                });
              },
            ),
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
          await opening.future;
        });

        group('when the app cancels it before the transcript opens,', () {
          late bool leftRunning;

          setUpAll(() async {
            await watch.cancel();
            releaseOpen.complete();
            await until(() => recheck != null);
            try {
              await until(() => !recheck!.isActive);
            } on TimeoutException {
              // Capture the remaining resource before teardown closes history.
            }
            leftRunning = recheck!.isActive;
          });

          test('then no recheck of the history\'s date is left running.', () {
            expect(leftRunning, isFalse);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}

/// [file], whose `exists` waits for [beforeExists] once it has looked.
final class _HeldFile implements File {
  _HeldFile(this.file, this.beforeExists);

  final File file;
  final Future<void> Function() beforeExists;

  @override
  String get path => file.path;

  @override
  Future<bool> exists() async {
    final exists = await file.exists();
    await beforeExists();
    return exists;
  }

  @override
  Future<RandomAccessFile> open({FileMode mode = FileMode.read}) =>
      file.open(mode: mode);

  @override
  Stream<FileSystemEvent> watch({
    int events = FileSystemEvent.all,
    bool recursive = false,
  }) => file.watch(events: events, recursive: recursive);

  @override
  DateTime lastModifiedSync() => file.lastModifiedSync();

  @override
  dynamic noSuchMethod(Invocation invocation) =>
      throw UnsupportedError('${invocation.memberName}');
}
