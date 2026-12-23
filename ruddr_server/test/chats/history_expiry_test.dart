import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/chats/chat_streams.dart';
import 'package:ruddr_server/src/chats/history_expiry.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:test/test.dart';

import '../hc/support/fake_core.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';
import '../support/file_watchers.dart';
import 'support/chat_world.dart';
import 'support/settings_io.dart';
import '../support/sessions.dart';

/// When Claude deletes a chat's history (SPEC §9.1): its transcripts' last
/// writes plus `cleanupPeriodDays`, from a scratch HOME's
/// `.claude/settings.json`, never the owner's.
void main() {
  withServerpod(
    'History retention',
    (
      sessionBuilder,
      endpoints,
    ) {
      final october1 = DateTime.utc(2026, 10, 1, 8);
      final october20 = DateTime.utc(2026, 10, 20, 8);

      /// A scratch HOME whose `.claude/settings.json` holds [settings], or
      /// none when it's null.
      Future<String> scratchHome({String? settings}) async {
        final home = await Directory.systemTemp.createTemp('home.');
        addTearDown(() => home.delete(recursive: true));
        await Directory('${home.path}/.claude').create();
        if (settings != null) {
          await File(
            '${home.path}/.claude/settings.json',
          ).writeAsString(settings);
        }
        return home.path;
      }

      /// Writes [text] whole into [home]'s `.claude/settings.json`, as an
      /// atomic writer does: a file beside it, then a rename over it. A
      /// write in place empties the file first, and a look in between
      /// would find no period and move the date by Claude's default
      /// (S248).
      Future<void> writeSettings(String home, String text) async {
        final next = File('$home/.claude/settings.json.next');
        await next.writeAsString(text);
        await next.rename('$home/.claude/settings.json');
      }

      /// An ended chat of [kind] whose transcripts were last written at
      /// [writes], in a scratch folder, its agent's terminal [hcAddress]; those at [gone] were deleted. Returns
      /// the chat and its transcripts' paths.
      Future<(Chat, List<String>)> endedChat(
        AgentKind kind, {
        required List<DateTime> writes,
        Set<int> gone = const {},
        String? hcAddress = 't90',
      }) async {
        final folder = await Directory.systemTemp.createTemp('transcripts.');
        addTearDown(() => folder.delete(recursive: true));
        final session = sessionBuilder.build();
        final chat = await Chat.db.insertRow(
          session,
          withState(
            Chat(
              agentKind: kind,
              cwd: '/work/demo',
              createdAt: DateTime.utc(2026, 9, 30),
              avatarSeed: 'a1b2',
            ),
            AgentColumns(
              hcAddress: hcAddress,
              endedAt: DateTime.utc(2026, 10, 21),
            ),
          ),
        );
        final paths = <String>[];
        for (final (index, at) in writes.indexed) {
          final path = '${folder.path}/s-$index.jsonl';
          paths.add(path);
          await ChatTranscript.db.insertRow(
            session,
            ChatTranscript(
              chatId: chat.id!,
              sessionId: 's-$index',
              path: path,
              source: index == 0 ? 'startup' : 'clear',
              at: at,
            ),
          );
          if (gone.contains(index)) continue;
          File(path)
            ..writeAsStringSync('{}\n')
            ..setLastModifiedSync(at);
        }
        return (chat, paths);
      }

      /// The chat streams of [world] with the history read from [home],
      /// looked at again every [recheckEvery].
      Future<ChatStreams> historyOn(
        ChatWorld world,
        String home, {
        Duration recheckEvery = const Duration(milliseconds: 50),
      }) async {
        final history = HistoryExpiry(
          transcripts: world.transcripts,
          chatOf: world.agents.chat,
          home: home,
          recheckEvery: recheckEvery,
        );
        await history.start();
        addTearDown(history.close);
        return ChatStreams(
          agents: world.agents,
          transcripts: world.transcripts,
          history: history,
        );
      }

      /// [stream]'s events as they come, cancelled after the test or group.
      List<ChatEvent> collect(Stream<ChatEvent> stream) {
        final events = <ChatEvent>[];
        final subscription = stream.listen(events.add);
        addTearDown(subscription.cancel);
        return events;
      }

      List<ChatEvent> expiries(List<ChatEvent> events) => [
        for (final event in events)
          if (event.kind == ChatEventKind.historyExpiry) event,
      ];

      group(
        'Given settings that keep transcripts 90 days and an ended Claude chat last written on Oct 1 and Oct 20,',
        () {
          late Chat chat;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"model": "opus", "cleanupPeriodDays": 90}\n',
            );
            (chat, _) = await endedChat(
              AgentKind.claude,
              writes: [october1, october20],
            );
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
          });

          group('when the chat is watched,', () {
            late List<ChatEvent> events;

            setUpAll(() async {
              events = collect(streams.watch(chat.id!));
              await until(() => events.isNotEmpty);
            });

            test(
              'then its resync says Claude deletes its history from Dec 30, Oct 1 plus 90 days.',
              () {
                expect(
                  (events.first.kind, events.first.historyExpiresAt),
                  (ChatEventKind.resync, DateTime.utc(2026, 12, 30, 8)),
                );
              },
            );
          });
        },
      );

      group(
        'Given settings that keep transcripts 90 days and an ended Claude chat whose Oct 1 transcript is gone and whose Oct 20 one stays,',
        () {
          late Chat chat;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 90}',
            );
            (chat, _) = await endedChat(
              AgentKind.claude,
              writes: [october1, october20],
              gone: {0},
            );
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
          });

          test(
            'when the chat is watched, '
            'then its resync counts Oct 20 only: Jan 18.',
            () async {
              final events = collect(streams.watch(chat.id!));
              await until(() => events.isNotEmpty);

              expect(
                events.first.historyExpiresAt,
                DateTime.utc(2027, 1, 18, 8),
              );
            },
          );
        },
      );

      group(
        'Given settings that keep transcripts 90 days and an ended Claude chat whose transcripts are all gone,',
        () {
          late Chat chat;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 90}',
            );
            (chat, _) = await endedChat(
              AgentKind.claude,
              writes: [october1, october20],
              gone: {0, 1},
            );
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
          });

          test(
            'when the chat is watched, '
            'then its resync gives no date.',
            () async {
              final events = collect(streams.watch(chat.id!));
              await until(() => events.isNotEmpty);

              expect(
                (events.first.kind, events.first.historyExpiresAt),
                (ChatEventKind.resync, null),
              );
            },
          );
        },
      );

      group(
        'Given settings that keep transcripts 90 days and an ended Codex chat last written on Oct 1,',
        () {
          late Chat chat;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 90}',
            );
            (chat, _) = await endedChat(AgentKind.codex, writes: [october1]);
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
          });

          test(
            'when the chat is watched, '
            'then its resync gives no date.',
            () async {
              final events = collect(streams.watch(chat.id!));
              await until(() => events.isNotEmpty);

              expect(
                (events.first.kind, events.first.historyExpiresAt),
                (ChatEventKind.resync, null),
              );
            },
          );
        },
      );

      group(
        'Given settings that keep transcripts 90 days and a live Claude agent whose session\'s transcript was last written on Oct 1,',
        () {
          late AgentView agent;
          late String path;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 90}',
            );
            final world = await ChatWorld.start(sessionBuilder);
            streams = await historyOn(world, home);
            agent = await world.launch();
            final folder = await Directory.systemTemp.createTemp(
              'transcripts.',
            );
            addTearDown(() => folder.delete(recursive: true));
            path = '${folder.path}/s-live.jsonl';
            File(path)
              ..writeAsStringSync('{}\n')
              ..setLastModifiedSync(october1);
            await world.labelSession(agent.id, sessionId: 's-live', path: path);
            // Taken by its chat before it's watched (L531, as L508): a
            // resync read first would find no history.
            await world.holdsTranscript(agent.chatId, path);
          });

          group(
            'when the chat is watched and the agent writes to its transcript,',
            () {
              late List<ChatEvent> events;
              late DateTime written;

              setUpAll(() async {
                events = collect(streams.watch(agent.chatId));
                await until(() => events.isNotEmpty);
                File(path).writeAsStringSync('{}\n', mode: FileMode.append);
                await until(() => expiries(events).isNotEmpty);
                written = FileStat.statSync(path).modified.toUtc();
                events = List.of(events);
              });

              test('then its resync says Dec 30.', () {
                expect(
                  (events.first.kind, events.first.historyExpiresAt),
                  (ChatEventKind.resync, DateTime.utc(2026, 12, 30, 8)),
                );
              });

              test(
                'then a historyExpiry event moves the date to 90 days after that write.',
                () {
                  expect(
                    [
                      for (final event in expiries(events))
                        event.historyExpiresAt,
                    ],
                    [
                      DateTime.fromMillisecondsSinceEpoch(
                        written
                            .add(const Duration(days: 90))
                            .millisecondsSinceEpoch,
                        isUtc: true,
                      ),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given settings that keep transcripts 90 days and a watched ended Claude chat last written on Oct 1, which never had an hc address,',
        () {
          late List<String> paths;
          late List<ChatEvent> events;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 90}',
            );
            final Chat chat;
            (chat, paths) = await endedChat(
              AgentKind.claude,
              writes: [october1],
              hcAddress: null,
            );
            final streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
            events = collect(streams.watch(chat.id!));
            await until(() => events.isNotEmpty);
          });

          test(
            'when Claude deletes its transcript, '
            'then a historyExpiry event takes the date away.',
            () async {
              File(paths[0]).deleteSync();
              await until(() => expiries(events).isNotEmpty);

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [null],
              );
            },
          );
        },
      );

      group(
        'Given settings that keep transcripts a million days and an ended Claude chat last written on Oct 1,',
        () {
          late Chat chat;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 1000000}',
            );
            (chat, _) = await endedChat(AgentKind.claude, writes: [october1]);
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
          });

          test(
            'when the chat is watched, '
            'then its resync counts the capped 100000 days: Jul 17, 2300.',
            () async {
              final events = collect(streams.watch(chat.id!));
              await until(() => events.isNotEmpty);

              expect(
                events.first.historyExpiresAt,
                DateTime.utc(2300, 7, 17, 8),
              );
            },
          );
        },
      );

      group(
        'Given a HOME with no Claude settings and an ended Claude chat last written on Oct 1,',
        () {
          late Chat chat;
          late ChatStreams streams;

          setUpAll(() async {
            final home = await scratchHome();
            (chat, _) = await endedChat(AgentKind.claude, writes: [october1]);
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
          });

          test(
            'when the chat is watched, '
            'then its resync counts Claude\'s default 30 days: Oct 31.',
            () async {
              final events = collect(streams.watch(chat.id!));
              await until(() => events.isNotEmpty);

              expect(
                events.first.historyExpiresAt,
                DateTime.utc(2026, 10, 31, 8),
              );
            },
          );
        },
      );

      group(
        'Given a watched ended Claude chat last written on Oct 1 and Oct 20, settings that keep transcripts 90 days, and its files looked at often,',
        () {
          late String home;
          late Chat chat;
          late ChatStreams streams;
          late List<String> paths;
          late List<ChatEvent> events;

          setUp(() async {
            home = await scratchHome(settings: '{"cleanupPeriodDays": 90}');
            (chat, paths) = await endedChat(
              AgentKind.claude,
              writes: [october1, october20],
            );
            streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
            );
            events = collect(streams.watch(chat.id!));
            await until(() => events.isNotEmpty);
          });

          test(
            'when the settings change to 60 days, '
            'then a historyExpiry event moves the date to Nov 30.',
            () async {
              await writeSettings(home, '{"cleanupPeriodDays": 60}');
              await until(() => expiries(events).isNotEmpty);

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [DateTime.utc(2026, 11, 30, 8)],
              );
            },
          );

          test(
            'when the settings file is removed, '
            'then a historyExpiry event moves the date to Claude\'s default, Oct 31.',
            () async {
              await File('$home/.claude/settings.json').delete();
              await until(() => expiries(events).isNotEmpty);

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [DateTime.utc(2026, 10, 31, 8)],
              );
            },
          );

          test(
            'when the Oct 1 transcript is written today, '
            'then a historyExpiry event moves the date to Oct 20 plus 90 days, Jan 18.',
            () async {
              File(paths[0]).writeAsStringSync('{}\n', mode: FileMode.append);
              await until(() => expiries(events).isNotEmpty);

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [DateTime.utc(2027, 1, 18, 8)],
              );
            },
          );

          test(
            'when Claude deletes the Oct 1 transcript, '
            'then a historyExpiry event moves the date to Jan 18.',
            () async {
              File(paths[0]).deleteSync();
              await until(() => expiries(events).isNotEmpty);

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [DateTime.utc(2027, 1, 18, 8)],
              );
            },
          );

          test(
            'when Claude deletes both transcripts, '
            'then a historyExpiry event takes the date away.',
            () async {
              File(paths[0]).deleteSync();
              File(paths[1]).deleteSync();
              await until(
                () =>
                    expiries(events).lastOrNull?.historyExpiresAt == null &&
                    expiries(events).isNotEmpty,
              );

              expect(
                expiries(events).last.historyExpiresAt,
                isNull,
              );
            },
          );

          test(
            'when both transcripts are deleted, one path becomes a directory and the chat is watched again, '
            'then the chat has no remaining history expiry date.',
            () async {
              File(paths[0]).deleteSync();
              File(paths[1]).deleteSync();
              Directory(paths[0]).createSync();
              final resync = await streams.watch(chat.id!).first;
              final expiry = resync.historyExpiresAt;

              expect(expiry, isNull);
            },
          );

          test(
            'when another setting changes and many looks pass, '
            'then no historyExpiry event comes.',
            () async {
              await writeSettings(
                home,
                '{"model": "opus", "cleanupPeriodDays": 90}',
              );
              await Future<void>.delayed(const Duration(milliseconds: 500));

              expect(expiries(events), isEmpty);
            },
          );
        },
      );

      group(
        'Given an ended Claude chat last written on Oct 1 and Oct 20, settings that keep transcripts 90 days, its date followed, and its files looked at often,',
        () {
          late String home;
          late List<String> paths;
          late SettingsIo io;
          late StreamController<FileSystemEvent> changes;
          late List<DateTime?> moves;

          setUp(() async {
            home = await scratchHome(settings: '{"cleanupPeriodDays": 90}');
            final Chat chat;
            (chat, paths) = await endedChat(
              AgentKind.claude,
              writes: [october1, october20],
            );
            final world = await ChatWorld.start(sessionBuilder);
            changes = StreamController<FileSystemEvent>.broadcast(sync: true);
            addTearDown(changes.close);
            io = SettingsIo()..events = changes.stream;
            final history = HistoryExpiry(
              transcripts: world.transcripts,
              chatOf: world.agents.chat,
              home: home,
              recheckEvery: const Duration(milliseconds: 50),
            );
            await io.run(history.start);
            addTearDown(history.close);
            final follow = await io.run(() => history.follow(chat.id!));
            addTearDown(follow.close);
            moves = [];
            final subscription = follow.moves.listen(moves.add);
            addTearDown(subscription.cancel);
          });

          test(
            'when a look at its files begun with 90 days waits, the settings change to 60 days, and that look goes on, '
            'then its follow hears Nov 30 alone, never the 90 days\' Dec 30 after it.',
            () async {
              final looking = Completer<void>();
              final goOn = Completer<void>();
              io.beforeStat = (path) async {
                if (path != paths[0] || looking.isCompleted) return;
                looking.complete();
                await untilDone(goOn.future, 'the held look let go on');
              };
              await untilDone(
                looking.future,
                'a look at the Oct 1 transcript begun with 90 days',
              );
              await writeSettings(home, '{"cleanupPeriodDays": 60}');
              changes.add(
                FileSystemMoveEvent(
                  '$home/.claude/settings.json.next',
                  false,
                  '$home/.claude/settings.json',
                ),
              );
              // The test's IO answers each look at once, so a look of the
              // change's own that ran beside the one waiting would end
              // within this turn: it comes first, as under a land's load.
              await Future<void>.delayed(Duration.zero);
              final looked = io.stats.where((path) => path == paths[0]).length;
              goOn.complete();
              // Two looks after it, so the one that waited has told its date.
              await until(
                () =>
                    moves.isNotEmpty &&
                    io.stats.where((path) => path == paths[0]).length >=
                        looked + 2,
                what: 'Nov 30, and two looks after the one that waited',
              );

              expect(moves, [DateTime.utc(2026, 11, 30, 8)]);
            },
          );

          test(
            'when a look at its files begun with 90 days waits, the settings change to 60 days, the Oct 1 transcript is written on Oct 10, and that look goes on, '
            'then its follow hears Dec 9 alone, never the 90 days\' Jan 8 before it.',
            () async {
              final looking = Completer<void>();
              final goOn = Completer<void>();
              io.beforeStat = (path) async {
                if (path != paths[0] || looking.isCompleted) return;
                looking.complete();
                await untilDone(goOn.future, 'the held look let go on');
              };
              await untilDone(
                looking.future,
                'a look at the Oct 1 transcript begun with 90 days',
              );
              await writeSettings(home, '{"cleanupPeriodDays": 60}');
              changes.add(
                FileSystemMoveEvent(
                  '$home/.claude/settings.json.next',
                  false,
                  '$home/.claude/settings.json',
                ),
              );
              await File(
                paths[0],
              ).setLastModified(DateTime.utc(2026, 10, 10, 8));
              goOn.complete();
              await until(
                () => moves.contains(DateTime.utc(2026, 12, 9, 8)),
                what: 'Dec 9, Oct 10 plus 60 days',
              );

              expect(moves, [DateTime.utc(2026, 12, 9, 8)]);
            },
          );

          test(
            'when a read of the settings changed to 60 days waits, the settings change to 120 days, and that read goes on, '
            'then its follow hears Jan 29 alone, never the 60 days\' Nov 30 before it.',
            () async {
              final reading = Completer<void>();
              final goOn = Completer<void>();
              io.afterRead = (text) async {
                if (text == '{"cleanupPeriodDays": 60}' &&
                    !reading.isCompleted) {
                  reading.complete();
                  await untilDone(goOn.future, 'the held read let go on');
                }
                return text;
              };
              await writeSettings(home, '{"cleanupPeriodDays": 60}');
              changes.add(
                FileSystemMoveEvent(
                  '$home/.claude/settings.json.next',
                  false,
                  '$home/.claude/settings.json',
                ),
              );
              await untilDone(
                reading.future,
                'a read of the settings at 60 days',
              );
              await writeSettings(home, '{"cleanupPeriodDays": 120}');
              changes.add(
                FileSystemMoveEvent(
                  '$home/.claude/settings.json.next',
                  false,
                  '$home/.claude/settings.json',
                ),
              );
              goOn.complete();
              await until(
                () => moves.contains(DateTime.utc(2027, 1, 29, 8)),
                what: 'Jan 29, Oct 1 plus 120 days',
              );

              expect(moves, [DateTime.utc(2027, 1, 29, 8)]);
            },
          );
        },
      );

      group(
        'Given a watched ended Claude chat last written on Oct 1, settings that keep transcripts 90 days, and its files looked at only hourly,',
        () {
          late String home;
          late List<ChatEvent> events;

          setUpAll(() async {
            home = await scratchHome(settings: '{"cleanupPeriodDays": 90}');
            final (chat, _) = await endedChat(
              AgentKind.claude,
              writes: [october1],
            );
            final streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
              recheckEvery: const Duration(hours: 1),
            );
            events = collect(streams.watch(chat.id!));
            await until(() => events.isNotEmpty);
          });

          test(
            'when the settings are replaced through a rename with 120 days, '
            'then a historyExpiry event moves the date to Jan 29 at once.',
            () async {
              final next = File('$home/.claude/settings.json.tmp');
              await next.writeAsString('{"cleanupPeriodDays": 120}');
              await next.rename('$home/.claude/settings.json');
              await until(() => expiries(events).isNotEmpty);

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [DateTime.utc(2027, 1, 29, 8)],
              );
            },
          );
        },
      );

      group(
        'Given no file watcher left on the machine, and a watched ended Claude chat last written on Oct 1, settings that keep transcripts 90 days, and its files looked at every 50 ms,',
        () {
          late String home;
          late List<ChatEvent> events;

          setUpAll(() async {
            FileWatchers.allTaken();
            home = await scratchHome(settings: '{"cleanupPeriodDays": 90}');
            final (chat, _) = await endedChat(
              AgentKind.claude,
              writes: [october1],
            );
            final streams = await historyOn(
              await ChatWorld.start(sessionBuilder),
              home,
              recheckEvery: const Duration(milliseconds: 50),
            );
            events = collect(streams.watch(chat.id!));
            await until(() => events.isNotEmpty, what: 'its resync');
          });

          test(
            'when the settings change to 120 days, '
            'then a historyExpiry event moves the date to Jan 29.',
            () async {
              await writeSettings(home, '{"cleanupPeriodDays": 120}');
              await until(
                () => expiries(events).isNotEmpty,
                what: 'the date moved',
              );

              expect(
                [for (final event in expiries(events)) event.historyExpiresAt],
                [DateTime.utc(2027, 1, 29, 8)],
              );
            },
          );
        },
      );

      group(
        'Given a blocked Claude chat last written on Oct 1 with 90-day retention and a resync waiting for its screen,',
        () {
          late String home;
          late StreamController<FileSystemEvent> changes;
          late HistoryFollow observer;
          late List<DateTime?> moves;
          late List<ChatEvent> events;
          _ScreenTimeout? screenTimeout;

          setUpAll(() async {
            home = await scratchHome(settings: '{"cleanupPeriodDays": 90}');
            final world = await ChatWorld.start(sessionBuilder);
            final agent = await world.launch();
            final path = '$home/live.jsonl';
            await File(path).writeAsString('{}\n');
            await File(path).setLastModified(october1);
            await world.labelSession(agent.id, sessionId: 'live', path: path);
            // Taken by its chat before it's followed (L531, as L508).
            await world.holdsTranscript(agent.chatId, path);
            world.terminals.status(agent.id, 'blocked', kind: 'question');
            await until(
              () =>
                  world.agents.agents[agent.id]?.status?.state ==
                  AgentState.blocked,
            );
            final normal = world.core.onCall;
            world.core.onCall = (method, params) => method == 'terminal.read'
                ? FakeHcCore.noReply
                : normal(method, params);
            changes = StreamController<FileSystemEvent>.broadcast(sync: true);
            addTearDown(changes.close);
            final io = SettingsIo()..events = changes.stream;
            final history = HistoryExpiry(
              transcripts: world.transcripts,
              chatOf: world.agents.chat,
              home: home,
              recheckEvery: const Duration(hours: 1),
            );
            await io.run(history.start);
            addTearDown(history.close);
            observer = await history.follow(agent.chatId);
            addTearDown(observer.close);
            moves = [];
            final subscription = observer.moves.listen(moves.add);
            addTearDown(subscription.cancel);
            final streams = ChatStreams(
              agents: world.agents,
              transcripts: world.transcripts,
              history: history,
              screenWait: const Duration(hours: 2),
            );
            events = runZoned(
              () => collect(streams.watch(agent.chatId)),
              zoneSpecification: ZoneSpecification(
                createTimer: (self, parent, zone, delay, callback) {
                  if (delay == const Duration(hours: 2)) {
                    return screenTimeout = _ScreenTimeout(callback);
                  }
                  return parent.createTimer(zone, delay, callback);
                },
              ),
            );
            await until(() => screenTimeout != null);
          });

          group(
            'when retention changes to 60 then 120 days before the screen wait ends,',
            () {
              late List<ChatEvent> received;

              setUpAll(() async {
                final settings = File('$home/.claude/settings.json');
                await settings.writeAsString('{"cleanupPeriodDays": 60}');
                changes.add(FileSystemModifyEvent(settings.path, false, true));
                await until(() => moves.length == 1);
                await settings.writeAsString('{"cleanupPeriodDays": 120}');
                changes.add(FileSystemModifyEvent(settings.path, false, true));
                await until(() => moves.length == 2);
                screenTimeout!.fire();
                await until(
                  () =>
                      events.isNotEmpty &&
                      events.last.historyExpiresAt ==
                          DateTime.utc(2027, 1, 29, 8),
                );
                await Future<void>.delayed(Duration.zero);
                received = List.of(events);
              });

              test(
                'then the expiry dates follow the changes without replaying an older date after the latest.',
                () {
                  final dates = [
                    for (final event in received)
                      if (event.kind == ChatEventKind.resync ||
                          event.kind == ChatEventKind.historyExpiry)
                        event.historyExpiresAt,
                  ];
                  // A resync may retain its initial snapshot or coalesce changes
                  // while waiting. Either way the following events must advance
                  // from that snapshot, never replay a superseded setting.
                  expect(received.first.kind, ChatEventKind.resync);
                  expect(
                    dates,
                    anyOf(
                      equals([
                        DateTime.utc(2026, 12, 30, 8),
                        DateTime.utc(2026, 11, 30, 8),
                        DateTime.utc(2027, 1, 29, 8),
                      ]),
                      equals([
                        DateTime.utc(2026, 11, 30, 8),
                        DateTime.utc(2027, 1, 29, 8),
                      ]),
                      equals([DateTime.utc(2027, 1, 29, 8)]),
                    ),
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a server serving its endpoints, settings that keep transcripts 90 days and an ended Claude chat last written on Oct 1,',
        () {
          late Chat chat;

          setUpAll(() async {
            final home = await scratchHome(
              settings: '{"cleanupPeriodDays": 90}',
            );
            (chat, _) = await endedChat(AgentKind.claude, writes: [october1]);
            final world = await ChatWorld.start(sessionBuilder);
            RuddrServices.agents = world.agents;
            RuddrServices.chats = await historyOn(world, home);
            addTearDown(() {
              RuddrServices.agents = null;
              RuddrServices.chats = null;
            });
          });

          test(
            'when the app watches the chat through chat.watch, '
            'then its resync says Dec 30.',
            () async {
              final first = await endpoints.chat
                  .watch(asOwner(sessionBuilder), chat.id!)
                  .first
                  .timeout(hangAfter);

              expect(
                (first.kind, first.historyExpiresAt),
                (ChatEventKind.resync, DateTime.utc(2026, 12, 30, 8)),
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}

/// Completes the screen wait explicitly after both settings changes have
/// reached the service. No real-time threshold races the test's actions.
final class _ScreenTimeout implements Timer {
  _ScreenTimeout(this.callback);

  final void Function() callback;
  var _active = true;
  var _tick = 0;

  void fire() {
    if (!_active) return;
    _active = false;
    _tick = 1;
    callback();
  }

  @override
  void cancel() => _active = false;

  @override
  bool get isActive => _active;

  @override
  int get tick => _tick;
}
