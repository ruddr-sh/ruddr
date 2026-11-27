import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/chats/chat_deletes.dart';
import 'package:ruddr_server/src/chats/chat_list.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/services.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../decisions/support/decision_world.dart'
    show DecisionWorld, chromiumPictures;
import '../hc/support/fake_core.dart' show terminalRecord;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../pages/support/picture_colours.dart';
import '../support/agent_state.dart';
import '../team/support/team_support.dart'
    show Teammate, coordinatorIn, gitRepository;
import '../transcripts/support/fixtures.dart';
import '../transcripts/support/held_reads.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeEnqueue, claudePopAll, claudePrompt, claudeReply, claudeTurnEnd;
import 'support/link_lines.dart';
import 'support/pause_world.dart';
import 'support/relaunch_fixtures.dart' show claudeIn;

/// A chat's artifacts for its Pages door, pictured, and gathered by project
/// (S113; pages/p2 A, page 15's round 2): a chat's row says whether its
/// record holds an artifact, from what its Pages read and kept of it (S103),
/// each record read once after a start and then as its first artifact goes
/// by; an artifact is its file pictured as a page's version is, light and
/// dark, kept per version, none once its file has gone; and a project's
/// artifacts are every one of its chats', each naming its chat, the newest
/// first, kept by the server and watched as they change (S171): a chat's
/// change alone as its record tells one, nothing for a line that tells
/// none, the last one an agent tells as it ends read from its record, and
/// a chat's artifacts out of its project as its Start fresh is undone, as
/// it's deleted, or as it moves to another project, whole again after a
/// restart, each through the projects' endpoint. The transcripts and the artifacts are made up.
void main() {
  withServerpod(
    'A chat\'s artifacts for its Pages door',
    (builder, endpoints) {
      DateTime at(int hour, int minute) =>
          DateTime.utc(2026, 11, 15, hour, minute);
      const chart = 'https://claude.ai/code/artifact/0a1b2c3d';

      /// A Claude chat launched in [world], in [cwd] or a scratch folder,
      /// whose record is [lines], at a scratch file named for [session]: the
      /// chat, and the record's path.
      Future<(int, String)> chatWith(
        ChatWorld world,
        String session,
        List<String> lines, {
        String? cwd,
      }) async {
        final agent = await world.launch(cwd: cwd);
        final path = '${(await scratchFolder()).path}/$session.jsonl';
        await writeLines(path, lines);
        await world.labelSession(agent.id, sessionId: session, path: path);
        return (agent.chatId, path);
      }

      /// Whether chat [chatId]'s row in [world] says yet whether its record
      /// holds an artifact.
      bool told(ChatWorld world, int chatId) =>
          world.list.rowOf(chatId)?.hasArtifacts != null;

      // Every chat the database holds is read, the earlier tests' too.
      const readBack = Duration(seconds: 30);

      /// A project service on the test's database, as `run` makes it.
      ProjectService projectsOn() => ProjectService(
        withSession: <T>(action) => action(builder.build()),
        environment: scratchGit,
      );

      /// The server's rail, the endpoints' way to its kept artifacts, as
      /// [list], until the test or group ends.
      void serving(ChatList list) {
        RuddrServices.chatList = list;
        addTearDown(() => RuddrServices.chatList = null);
      }

      /// Project [projectId]'s artifacts as `projects.watchArtifacts`
      /// streams them from [list], watched as a device does until the test
      /// or group ends, its snapshot waited for: what it's told, and its end,
      /// once the server stops.
      Future<({List<ArtifactsEvent> told, Future<void> ended})> watching(
        ChatList list,
        int projectId,
      ) async {
        serving(list);
        final told = <ArtifactsEvent>[];
        final ended = Completer<void>();
        final watch = endpoints.projects
            .watchArtifacts(builder, projectId)
            .listen(told.add, onDone: ended.complete);
        addTearDown(watch.cancel);
        await until(() => told.isNotEmpty, within: readBack);
        return (told: told, ended: ended.future);
      }

      /// What [told] holds now, as the app keeps it: each chat's artifacts
      /// by their titles, the newest first, a chat with none left out.
      Map<int, List<String?>> heldBy(List<ArtifactsEvent> told) {
        final held = <int, List<String?>>{};
        for (final event in told) {
          switch (event.kind) {
            case ArtifactsEventKind.snapshot:
              held.clear();
              for (final artifact in event.artifacts!) {
                (held[artifact.chatId!] ??= []).add(artifact.title);
              }
            case ArtifactsEventKind.changed:
              final artifacts = event.artifacts!;
              if (artifacts.isEmpty) {
                held.remove(event.chatId);
              } else {
                held[event.chatId!] = [
                  for (final artifact in artifacts) artifact.title,
                ];
              }
            // A page's and a question's tell no artifacts (S173).
            case ArtifactsEventKind.page ||
                ArtifactsEventKind.question ||
                ArtifactsEventKind.unknown:
          }
        }
        return held;
      }

      /// [told]'s events after its snapshot: each kind, its chat, and its
      /// artifacts' titles.
      List<List<Object?>> changesIn(List<ArtifactsEvent> told) => [
        for (final event in told.skip(1))
          [
            event.kind,
            event.chatId,
            [for (final artifact in event.artifacts!) artifact.title],
          ],
      ];

      group(
        'Given a Claude chat whose agent published an artifact, and one whose agent only linked a web page, on a server that then stopped,',
        () {
          late ChatWorld before;
          late int published;
          late int linked;

          setUpAll(() async {
            before = await ChatWorld.start(builder);
            (published, _) = await chatWith(before, 'published', [
              claudePrompt('ask', 'Chart the sync times', at(9, 0)),
              ...claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: '/work/demo/charts/sync.html',
                seq: 1,
                at: at(9, 5),
              ),
            ]);
            (linked, _) = await chatWith(before, 'linked', [
              claudeReply(
                'docs',
                'The [drift docs](https://pub.dev/packages/drift) say so.',
                at(9, 10),
                tokens: 30000,
              ),
            ]);
            await before.close();
          });

          group(
            'when the server starts again and reads each chat\'s record for its artifacts,',
            () {
              late ChatListRow publishedRow;
              late ChatListRow linkedRow;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  readsArtifacts: true,
                );
                await until(
                  () => told(after, published) && told(after, linked),
                  within: readBack,
                );
                publishedRow = after.list.rowOf(published)!;
                linkedRow = after.list.rowOf(linked)!;
              });

              test(
                'then the first\'s row says its record holds artifacts.',
                () {
                  expect(publishedRow.hasArtifacts, isTrue);
                },
              );

              test('then the other\'s row says its record holds none.', () {
                expect(linkedRow.hasArtifacts, isFalse);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent published an artifact, whose Pages listed it once, its reading kept in a folder of the server\'s, and whose record then went, as the server stopped,',
        () {
          late ChatWorld before;
          late String folder;
          late int chatId;

          setUpAll(() async {
            folder = (await scratchFolder()).path;
            before = await ChatWorld.start(
              builder,
              links: ChatLinkReader(directory: folder),
            );
            final (kept, path) = await chatWith(before, 'kept', [
              ...claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: '/work/demo/charts/sync.html',
                seq: 1,
                at: at(9, 5),
              ),
            ]);
            chatId = kept;
            await before.streams.links(chatId);
            await before.close();
            await File(path).delete();
          });

          test(
            'when the server starts again and reads each chat\'s record for its artifacts, '
            'then its row says its record holds artifacts, as its reading was kept.',
            () async {
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                links: ChatLinkReader(directory: folder),
                readsArtifacts: true,
              );
              await until(() => told(after, chatId), within: readBack);

              expect(after.list.rowOf(chatId)!.hasArtifacts, isTrue);
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose record holds no artifact, its row read so, and the rail\'s changes followed,',
        () {
          late ChatWorld world;
          late int chatId;
          late String path;
          late List<ChatListEvent> changes;

          setUpAll(() async {
            world = await ChatWorld.start(builder, readsArtifacts: true);
            (chatId, path) = await chatWith(world, 'first', [
              claudePrompt('ask', 'Chart the sync times', at(9, 0)),
              claudeReply('plan', 'On it.', at(9, 1), tokens: 30000),
              claudeTurnEnd('end', at(9, 2)),
            ]);
            await rowRead(
              world.list,
              chatId,
              (row) =>
                  row.hasArtifacts == false && row.lastTurnEndedAt == at(9, 2),
              within: readBack,
            );
            changes = [];
            final following = world.list.changes.listen(changes.add);
            addTearDown(following.cancel);
          });

          group('when its agent publishes its first artifact,', () {
            setUpAll(() async {
              await appendLines(
                path,
                claudePublish(
                  'toolu_chart',
                  url: chart,
                  title: 'Sync time by batch size',
                  path: '/work/demo/charts/sync.html',
                  seq: 1,
                  at: at(9, 5),
                ),
              );
              await until(() => world.list.rowOf(chatId)?.hasArtifacts == true);
            });

            test('then its row says its record holds artifacts.', () {
              expect(world.list.rowOf(chatId)!.hasArtifacts, isTrue);
            });

            test(
              'then the rail\'s watchers were told it as the row\'s change.',
              () {
                expect(
                  [
                    for (final change in changes)
                      if (change.row?.chatId == chatId)
                        (change.kind, change.row!.hasArtifacts),
                  ],
                  contains((ChatListEventKind.changed, true)),
                );
              },
            );
          });
        },
      );

      group(
        'Given a live Claude chat whose record holds no artifact, its row read so,',
        () {
          late ChatWorld world;
          late int chatId;
          late String path;

          setUpAll(() async {
            world = await ChatWorld.start(
              builder,
              readsArtifacts: true,
              typedByRuddr: typedThroughHcIn,
            );
            (chatId, path) = await chatWith(world, 'queued', [
              claudePrompt('ask', 'Chart the sync times', at(9, 0)),
              claudeReply('plan', 'On it.', at(9, 1), tokens: 30000),
            ]);
            await until(
              () =>
                  world.list.rowOf(chatId)?.hasArtifacts == false &&
                  world.list.rowOf(chatId)?.latestMessage == 'On it.',
              within: readBack,
            );
          });

          test(
            'when you queue a message linking an artifact, and take it back with Up before it goes in, '
            'then its row still says its record holds none.',
            () async {
              final queued = world.list.tailEvents.firstWhere(
                (told) =>
                    told.chatId == chatId &&
                    switch (told.event) {
                      TailItems(:final items) => items.any(
                        (item) => item.queued,
                      ),
                      _ => false,
                    },
              );
              await appendLines(path, [
                claudeEnqueue('See [the chart]($chart)', at(9, 2)),
              ]);
              await queued;
              final pulled = world.list.tailEvents.firstWhere(
                (told) =>
                    told.chatId == chatId &&
                    switch (told.event) {
                      TailItems(:final pulledIds) => pulledIds.isNotEmpty,
                      _ => false,
                    },
              );
              await appendLines(path, [
                claudePopAll('See [the chart]($chart)', at(9, 3)),
              ]);
              await pulled;

              expect(world.list.rowOf(chatId)!.hasArtifacts, isFalse);
            },
          );
        },
      );

      group(
        'Given a busy outside Claude session whose agent published an artifact, brought in while busy, its row read before it came in,',
        () {
          const session = '32000000-0000-4000-8000-000000000113';
          late ChatWorld world;
          late OutsideHomes homes;
          late OutsideProcess outside;
          late String path;
          late int chatId;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            final cwd = await homes.folder('busy-artifact');
            path = await homes.claudeSession(session, cwd: cwd);
            await appendLines(
              path,
              claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: '/work/demo/charts/sync.html',
                seq: 1,
                at: at(9, 5),
              ),
            );
            outside = await OutsideProcess.start();
            await homes.record(
              outside.pid,
              sessionId: session,
              procStart: outside.procStart,
              status: 'busy',
            );
            world = await ChatWorld.start(
              builder,
              outside: homes.sessions,
              readsArtifacts: true,
              sessionPoll: const Duration(milliseconds: 20),
            );
            chatId = (await world.agents.beginBringIn(
              LaunchRequest(kind: AgentKind.claude, cwd: cwd, session: session),
            )).chatId;
            await until(
              () => world.list.rowOf(chatId)?.hasArtifacts == false,
              within: readBack,
            );
          });

          group('when its turn ends outside and it comes into its chat,', () {
            setUpAll(() async {
              await homes.record(
                outside.pid,
                sessionId: session,
                procStart: outside.procStart,
                status: 'idle',
              );
              await until(
                () =>
                    world.agents.rowOf(chatId)?.comingIn == null &&
                    world.list.rowOf(chatId)?.agentId != null,
              );
              await world.labelSession(
                world.list.rowOf(chatId)!.agentId!,
                sessionId: session,
                path: path,
                source: 'resume',
              );
              await until(
                () => world.list.rowOf(chatId)?.hasArtifacts == true,
              );
            });

            test('then its row says its record holds artifacts.', () {
              expect(world.list.rowOf(chatId)!.hasArtifacts, isTrue);
            });
          });
        },
      );

      group(
        'Given a finished Claude chat whose record holds no artifact, its row read so, and a live terminal of its session that hc tells late,',
        () {
          const session = '32000000-0000-4000-8000-000000000213';
          late ChatWorld world;
          late Chat chat;
          late String path;

          setUpAll(() async {
            final homes = await OutsideHomes.create();
            final cwd = await homes.folder('late-artifact');
            path = await homes.claudeSession(session, cwd: cwd);
            chat = await Chat.db.insertRow(
              builder.build(),
              withState(
                Chat(
                  agentKind: AgentKind.claude,
                  cwd: cwd,
                  createdAt: DateTime.utc(2026, 11, 8),
                  sessionId: session,
                ),
                AgentColumns(
                  endedAt: DateTime.utc(2026, 11, 8, 1),
                  hcAddress: 't1',
                ),
              ),
            );
            final labels = {
              'app': 'ruddr',
              'ruddr.agent': 'claude',
              'ruddr.chat': '${chat.id}',
              'ruddr.session': session,
              'ruddr.transcript': path,
              'ruddr.s.$session': jsonEncode({
                'path': path,
                'source': 'resume',
                'at': DateTime.utc(2026, 11, 8).millisecondsSinceEpoch,
              }),
            };
            world = await ChatWorld.start(
              builder,
              outside: homes.sessions,
              readsArtifacts: true,
              hcTerminals: [
                terminalRecord('t1', state: 'finished', labels: labels),
              ],
            );
            await until(
              () =>
                  world.list.rowOf(chat.id!)?.hasArtifacts == false &&
                  world.list.rowOf(chat.id!)?.latestMessage == 'Done.',
              within: readBack,
            );
            final terminal = terminalRecord(
              't2',
              labels: labels,
              status: {'state': 'working'},
            );
            world.terminals.records['t2'] = terminal;
            world.core.terminals = world.terminals.records.values.toList();
            world.terminals.push('t2', 'created', terminal);
            await until(() => world.agents.agents.containsKey('t2'));
          });

          group(
            'when its agent publishes an artifact before a bring-in adopts the terminal,',
            () {
              setUpAll(() async {
                await appendLines(
                  path,
                  claudePublish(
                    'toolu_chart',
                    url: chart,
                    title: 'Sync time by batch size',
                    path: '/work/demo/charts/sync.html',
                    seq: 1,
                    at: at(9, 5),
                  ),
                );
                await world.agents.bringIn(
                  LaunchRequest(
                    kind: AgentKind.claude,
                    cwd: chat.cwd,
                    session: session,
                  ),
                );
                await until(
                  () => world.list.rowOf(chat.id!)?.hasArtifacts == true,
                );
              });

              test('then its row says its record holds artifacts.', () {
                expect(world.list.rowOf(chat.id!)!.hasArtifacts, isTrue);
              });
            },
          );
        },
      );

      group(
        'Given a Claude chat whose record runs past a megabyte before its agent publishes an artifact,',
        () {
          late ChatWorld world;
          late int chatId;

          setUpAll(() async {
            world = await ChatWorld.start(builder);
            (chatId, _) = await chatWith(world, 'long', [
              claudeReply('long', 'x' * (1024 * 1024), at(9, 0), tokens: 30000),
              ...claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: '/work/demo/charts/sync.html',
                seq: 3,
                at: at(9, 5),
              ),
            ]);
          });

          test(
            'when its Pages lists its artifacts, '
            'then the artifact is listed with its title, file and version.',
            () async {
              final listed = await world.streams.links(chatId);

              expect(
                [
                  for (final artifact in listed.artifacts)
                    (
                      artifact.url,
                      artifact.title,
                      artifact.path,
                      artifact.version,
                    ),
                ],
                [
                  (
                    chart,
                    'Sync time by batch size',
                    '/work/demo/charts/sync.html',
                    3,
                  ),
                ],
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent published chart.html, yellow in the light and blue in the dark, as its artifact\'s v1, pictured by this machine\'s Chromium,',
        () {
          late ChatWorld world;
          late int chatId;

          setUpAll(() async {
            world = await ChatWorld.start(
              builder,
              pictures: chromiumPictures(),
              artifactPictures: (await scratchFolder()).path,
            );
            final work = (await scratchFolder()).path;
            await File(
              '$work/chart.html',
            ).writeAsString(pageIn(light: 'yellow', dark: 'blue'));
            (chatId, _) = await chatWith(world, 'chart', [
              ...claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: '$work/chart.html',
                seq: 1,
                at: at(10, 0),
              ),
            ]);
          });

          test(
            'when the app asks for its pictures, light and dark, '
            'then the light one is yellow, and the dark one blue.',
            () async {
              final light = await world.streams.artifactPicture(
                chatId,
                chart,
                dark: false,
              );
              final dark = await world.streams.artifactPicture(
                chatId,
                chart,
                dark: true,
              );

              expect(
                (colourOf(bytesOf(light!)), colourOf(bytesOf(dark!))),
                ('yellow', 'blue'),
              );
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent published chart.html, which links its own /styles.css, from its folder, setting its ground yellow, as its artifact\'s v1, pictured by this machine\'s Chromium,',
        () {
          late ChatWorld world;
          late int chatId;

          setUpAll(() async {
            world = await ChatWorld.start(
              builder,
              pictures: chromiumPictures(),
              artifactPictures: (await scratchFolder()).path,
            );
            final work = (await scratchFolder()).path;
            await File('$work/chart.html').writeAsString(
              '<!doctype html>\n<title>Chart</title>\n'
              '<link rel="stylesheet" href="/styles.css">\n',
            );
            await File(
              '$work/styles.css',
            ).writeAsString('html { background: yellow; }');
            (chatId, _) = await chatWith(world, 'chart', [
              ...claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: '$work/chart.html',
                seq: 1,
                at: at(10, 0),
              ),
            ]);
          });

          test(
            'when the app asks for its light picture, '
            'then it shows its own stylesheet\'s yellow, its folder served from the root.',
            () async {
              final light = await world.streams.artifactPicture(
                chatId,
                chart,
                dark: false,
              );

              expect(colourOf(bytesOf(light!)), 'yellow');
            },
          );
        },
      );

      group(
        'Given a Claude chat whose agent published chart.html, yellow in the light and blue in the dark, as its artifact\'s v1, pictured by this machine\'s Chromium once the app asked for it,',
        () {
          late ChatWorld world;
          late int chatId;
          late String file;
          late String record;

          setUp(() async {
            world = await ChatWorld.start(
              builder,
              pictures: chromiumPictures(),
              artifactPictures: (await scratchFolder()).path,
            );
            file = '${(await scratchFolder()).path}/chart.html';
            await File(
              file,
            ).writeAsString(pageIn(light: 'yellow', dark: 'blue'));
            (chatId, record) = await chatWith(world, 'chart', [
              ...claudePublish(
                'toolu_chart',
                url: chart,
                title: 'Sync time by batch size',
                path: file,
                seq: 1,
                at: at(10, 0),
              ),
            ]);
            await world.streams.artifactPicture(chatId, chart, dark: false);
          });

          /// The artifact's pictures, light and dark, by their colours.
          Future<(String, String)> colours() async {
            Future<String> colourIn({required bool dark}) async => colourOf(
              bytesOf(
                (await world.streams.artifactPicture(
                  chatId,
                  chart,
                  dark: dark,
                ))!,
              ),
            );
            return (await colourIn(dark: false), await colourIn(dark: true));
          }

          test(
            'when its file is made white in the light and black in the dark, unpublished, and the app asks again, '
            'then it gets the pictures kept, yellow and blue.',
            () async {
              await File(
                file,
              ).writeAsString(pageIn(light: 'white', dark: 'black'));

              expect(await colours(), ('yellow', 'blue'));
            },
          );

          test(
            'when its agent publishes it again as v2, white in the light and black in the dark, and the app asks again, '
            'then it gets v2 pictured, white and black.',
            () async {
              await File(
                file,
              ).writeAsString(pageIn(light: 'white', dark: 'black'));
              await appendLines(
                record,
                claudePublish(
                  'toolu_again',
                  url: chart,
                  title: 'Sync time by batch size',
                  path: file,
                  seq: 2,
                  at: at(10, 30),
                ),
              );

              expect(await colours(), ('white', 'black'));
            },
          );

          test(
            'when its file goes and the app asks again, '
            'then it gets none.',
            () async {
              await File(file).delete();

              final picture = await world.streams.artifactPicture(
                chatId,
                chart,
                dark: false,
              );

              expect(picture, isNull);
            },
          );
        },
      );

      group(
        'Given a project of two chats in one folder, the first whose agent published "Sync time by batch size" at 10:12 and "Backoff timings" at 09:40, the second whose agent published "Retry states" at 10:00, and a chat of another project whose agent published "Upload queue" at 10:20,',
        () {
          late ChatWorld world;
          late int first;
          late int second;
          late int projectId;

          setUpAll(() async {
            world = await ChatWorld.start(
              builder,
              projects: ProjectService(
                withSession: <T>(action) => action(builder.build()),
                environment: scratchGit,
              ),
            );
            final folder = (await scratchFolder()).path;
            (first, _) = await chatWith(world, 'sync', cwd: folder, [
              ...claudePublish(
                'toolu_backoff',
                url: 'https://claude.ai/code/artifact/backoff',
                title: 'Backoff timings',
                path: '$folder/backoff.html',
                seq: 1,
                at: at(9, 40),
              ),
              ...claudePublish(
                'toolu_sync',
                url: 'https://claude.ai/code/artifact/sync',
                title: 'Sync time by batch size',
                path: '$folder/sync.html',
                seq: 1,
                at: at(10, 12),
              ),
            ]);
            (second, _) = await chatWith(world, 'retry', cwd: folder, [
              ...claudePublish(
                'toolu_retry',
                url: 'https://claude.ai/code/artifact/retry',
                title: 'Retry states',
                path: '$folder/retry.html',
                seq: 1,
                at: at(10, 0),
              ),
            ]);
            final elsewhere = (await scratchFolder()).path;
            await chatWith(world, 'upload', cwd: elsewhere, [
              ...claudePublish(
                'toolu_upload',
                url: 'https://claude.ai/code/artifact/upload',
                title: 'Upload queue',
                path: '$elsewhere/upload.html',
                seq: 1,
                at: at(10, 20),
              ),
            ]);
            projectId = world.agents.chat(first)!.projectId!;
          });

          group('when the project\'s artifacts are listed,', () {
            late List<ArtifactLink> listed;

            setUpAll(() async {
              serving(world.list);
              listed = await endpoints.projects.artifacts(builder, projectId);
            });

            test(
              'then they are its two chats\', the newest first, each naming its chat.',
              () {
                expect(
                  [
                    for (final artifact in listed)
                      (artifact.title, artifact.chatId),
                  ],
                  [
                    ('Sync time by batch size', first),
                    ('Retry states', second),
                    ('Backoff timings', first),
                  ],
                );
              },
            );
          });
        },
      );

      group(
        'Given a project of two chats in one folder, the first whose agent published "Backoff timings" at 09:40, the second, paused, whose agent published "Retry states" at 10:00, its project\'s artifacts watched, and the second\'s record then taking "Upload queue" at 10:05, unread, as no tail follows it,',
        () {
          late ChatWorld world;
          late int first;
          late int second;
          late String firstPath;
          late ({List<ArtifactsEvent> told, Future<void> ended}) watch;

          setUpAll(() async {
            world = await ChatWorld.start(builder, projects: projectsOn());
            final folder = (await scratchFolder()).path;
            (first, firstPath) = await chatWith(
              world,
              's171-one',
              cwd: folder,
              [
                ...claudePublish(
                  'toolu_backoff',
                  url: 'https://claude.ai/code/artifact/backoff',
                  title: 'Backoff timings',
                  path: '$folder/backoff.html',
                  seq: 1,
                  at: at(9, 40),
                ),
              ],
            );
            final String secondPath;
            (second, secondPath) = await chatWith(
              world,
              's171-two',
              cwd: folder,
              [
                ...claudePublish(
                  'toolu_retry',
                  url: 'https://claude.ai/code/artifact/retry',
                  title: 'Retry states',
                  path: '$folder/retry.html',
                  seq: 1,
                  at: at(10, 0),
                ),
              ],
            );
            await world.pause(second, session: 's171-two');
            await until(() => world.agents.agentOf(second) == null);
            watch = await watching(
              world.list,
              world.agents.chat(first)!.projectId!,
            );
            await appendLines(
              secondPath,
              claudePublish(
                'toolu_upload',
                url: 'https://claude.ai/code/artifact/upload',
                title: 'Upload queue',
                path: '$folder/upload.html',
                seq: 1,
                at: at(10, 5),
              ),
            );
          });

          group(
            'when the first chat\'s agent publishes "Sync time by batch size" at 10:12, and the server stops once that\'s told,',
            () {
              setUpAll(() async {
                await appendLines(
                  firstPath,
                  claudePublish(
                    'toolu_sync',
                    url: 'https://claude.ai/code/artifact/sync',
                    title: 'Sync time by batch size',
                    path: '/work/demo/sync.html',
                    seq: 1,
                    at: at(10, 12),
                  ),
                );
                await until(
                  () => watch.told.length > 1,
                  within: readBack,
                );
                await world.close();
                await watch.ended;
              });

              test(
                'then the watch was told one change, the first chat\'s artifacts, the new one first, and nothing of the second\'s record, read no more.',
                () {
                  expect(changesIn(watch.told), [
                    [
                      ArtifactsEventKind.changed,
                      first,
                      ['Sync time by batch size', 'Backoff timings'],
                    ],
                  ]);
                },
              );
            },
          );

          test(
            'when its project\'s artifacts are watched, '
            'then the snapshot held the first chat\'s and the second\'s, as the record told them before its pause.',
            () {
              expect(heldBy(watch.told.take(1).toList()), {
                first: ['Backoff timings'],
                second: ['Retry states'],
              });
            },
          );
        },
      );

      group(
        'Given a project of one live chat whose agent published "Backoff timings" at 09:40, its project\'s artifacts watched,',
        () {
          late ChatWorld world;
          late int chatId;
          late String path;
          late ({List<ArtifactsEvent> told, Future<void> ended}) watch;

          setUpAll(() async {
            world = await ChatWorld.start(builder, projects: projectsOn());
            (chatId, path) = await chatWith(world, 's171-quiet', [
              ...claudePublish(
                'toolu_backoff',
                url: 'https://claude.ai/code/artifact/backoff',
                title: 'Backoff timings',
                path: '/work/demo/backoff.html',
                seq: 1,
                at: at(9, 40),
              ),
            ]);
            watch = await watching(
              world.list,
              world.agents.chat(chatId)!.projectId!,
            );
          });

          group(
            'when its agent writes "On it.", with no link, its row tells it, and the server stops,',
            () {
              setUpAll(() async {
                await appendLines(path, [
                  claudeReply('plan', 'On it.', at(9, 50), tokens: 30000),
                ]);
                await until(
                  () => world.list.rowOf(chatId)?.latestMessage == 'On it.',
                  within: readBack,
                );
                await world.close();
                await watch.ended;
              });

              test('then the watch was told nothing after its snapshot.', () {
                expect(changesIn(watch.told), isEmpty);
              });
            },
          );
        },
      );

      group(
        'Given a chat whose session s171-a published "Backoff timings", started fresh, its fresh session s171-a-fresh publishing "Retry states", each chat\'s record read as the server reads it, and its project\'s artifacts watched, holding both,',
        () {
          late PauseWorld world;
          late AgentView old;
          late ({List<ArtifactsEvent> told, Future<void> ended}) watch;

          setUpAll(() async {
            final projects = projectsOn();
            await projects.start();
            world = await PauseWorld.start(builder, projects: projects);
            world.list.readArtifacts();
            old = await claudeIn(
              world,
              session: 's171-a',
              state: 'idle',
              lines: claudePublish(
                'toolu_backoff',
                url: 'https://claude.ai/code/artifact/backoff',
                title: 'Backoff timings',
                path: '/work/demo/backoff.html',
                seq: 1,
                at: at(9, 40),
              ),
            );
            final fresh = await world.agents.startFresh(old.chatId);
            final path = '${(await scratchFolder()).path}/s171-a-fresh.jsonl';
            await writeLines(
              path,
              claudePublish(
                'toolu_retry',
                url: 'https://claude.ai/code/artifact/retry',
                title: 'Retry states',
                path: '/work/demo/retry.html',
                seq: 1,
                at: at(10, 0),
              ),
            );
            await world.labelSession(
              fresh.id,
              sessionId: 's171-a-fresh',
              path: path,
            );
            await world.status(fresh.id, 'idle');
            watch = await watching(
              world.list,
              world.agents.chat(old.chatId)!.projectId!,
            );
            await until(
              () => heldBy(watch.told)[old.chatId]?.length == 2,
              within: readBack,
            );
          });

          group('when its Start fresh is undone,', () {
            setUpAll(() async {
              await world.agents.undoFresh(old.chatId);
              await until(
                () => heldBy(watch.told)[old.chatId]?.length == 1,
                within: readBack,
              );
            });

            test(
              'then the watch holds its chat\'s "Backoff timings" alone: the fresh session\'s "Retry states" left with its record.',
              () {
                expect(heldBy(watch.told), {
                  old.chatId: ['Backoff timings'],
                });
              },
            );
          });
        },
      );

      group(
        'Given a project of two chats in one folder, the first whose agent published "Backoff timings", the second "Retry states", its project\'s artifacts watched,',
        () {
          late DecisionWorld world;
          late int first;
          late int second;
          late ({List<ArtifactsEvent> told, Future<void> ended}) watch;

          setUpAll(() async {
            world = await DecisionWorld.start(builder);
            final folder = (await scratchFolder()).path;
            (first, _) = await chatWith(world.chats, 's171-kept', cwd: folder, [
              ...claudePublish(
                'toolu_backoff',
                url: 'https://claude.ai/code/artifact/backoff',
                title: 'Backoff timings',
                path: '$folder/backoff.html',
                seq: 1,
                at: at(9, 40),
              ),
            ]);
            (second, _) = await chatWith(
              world.chats,
              's171-deleted',
              cwd: folder,
              [
                ...claudePublish(
                  'toolu_retry',
                  url: 'https://claude.ai/code/artifact/retry',
                  title: 'Retry states',
                  path: '$folder/retry.html',
                  seq: 1,
                  at: at(10, 0),
                ),
              ],
            );
            watch = await watching(
              world.chats.list,
              world.chats.agents.chat(first)!.projectId!,
            );
          });

          group('when the second chat is deleted,', () {
            setUpAll(() async {
              await ChatDeletes(
                agents: world.chats.agents,
                list: world.chats.list,
                transcripts: world.chats.transcripts,
                asks: world.chats.asks,
                decisions: world.decisions,
              ).delete(second);
              await until(() => watch.told.length > 1, within: readBack);
            });

            test(
              'then the watch was told the second chat holds none, the first\'s left as they were.',
              () {
                expect(changesIn(watch.told), [
                  [ArtifactsEventKind.changed, second, <String?>[]],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a coordinator in the repository "desk", its member "review" in the repository "sled", of the coordinator\'s project, whose agent published "Retry states", and both projects\' artifacts watched,',
        () {
          late ChatWorld world;
          late Teammate coordinator;
          late AgentView member;
          late ({List<ArtifactsEvent> told, Future<void> ended}) desk;
          late ({List<ArtifactsEvent> told, Future<void> ended}) sled;

          setUpAll(() async {
            final projects = projectsOn();
            world = await ChatWorld.start(builder, projects: projects);
            coordinator = await coordinatorIn(
              world,
              cwd: await gitRepository(name: 'desk'),
            );
            final repository = await gitRepository(name: 'sled');
            member = await world.agents.launchMember(
              LaunchRequest(kind: AgentKind.claude, cwd: repository),
              coordinatorChatId: coordinator.chatId,
              name: 'review',
              parent: coordinator.agent.id,
            );
            await until(() => world.agents.agents.containsKey(member.id));
            final path = '${(await scratchFolder()).path}/s171-review.jsonl';
            await writeLines(
              path,
              claudePublish(
                'toolu_retry',
                url: 'https://claude.ai/code/artifact/retry',
                title: 'Retry states',
                path: '$repository/retry.html',
                seq: 1,
                at: at(10, 0),
              ),
            );
            await world.labelSession(
              member.id,
              sessionId: 's171-review',
              path: path,
            );
            desk = await watching(
              world.list,
              world.agents.chat(coordinator.chatId)!.projectId!,
            );
            sled = await watching(
              world.list,
              await projects.projectFor(repository),
            );
          });

          group('when the coordinator detaches its member,', () {
            setUpAll(() async {
              await world.team.detach(coordinator.token, 'review');
              await until(
                () => desk.told.length > 1 && sled.told.length > 1,
                within: readBack,
              );
            });

            test(
              'then the coordinator\'s project was told the member holds none there.',
              () {
                expect(changesIn(desk.told), [
                  [ArtifactsEventKind.changed, member.chatId, <String?>[]],
                ]);
              },
            );

            test(
              'then the member\'s own project was told its "Retry states".',
              () {
                expect(changesIn(sled.told), [
                  [
                    ArtifactsEventKind.changed,
                    member.chatId,
                    ['Retry states'],
                  ],
                ]);
              },
            );
          });
        },
      );

      group(
        'Given a project of two chats in one folder, the first whose agent published "Backoff timings" at 09:40 and "Sync time by batch size" at 10:12, the second "Retry states" at 10:00, what their records told kept as the server keeps it, and the server stopped,',
        () {
          late ChatWorld first;
          late int one;
          late int two;
          late int projectId;
          late String kept;

          setUpAll(() async {
            kept = (await scratchFolder()).path;
            first = await ChatWorld.start(
              builder,
              projects: projectsOn(),
              links: ChatLinkReader(directory: kept),
            );
            final folder = (await scratchFolder()).path;
            (one, _) = await chatWith(first, 's171-before', cwd: folder, [
              ...claudePublish(
                'toolu_backoff',
                url: 'https://claude.ai/code/artifact/backoff',
                title: 'Backoff timings',
                path: '$folder/backoff.html',
                seq: 1,
                at: at(9, 40),
              ),
              ...claudePublish(
                'toolu_sync',
                url: 'https://claude.ai/code/artifact/sync',
                title: 'Sync time by batch size',
                path: '$folder/sync.html',
                seq: 1,
                at: at(10, 12),
              ),
            ]);
            (two, _) = await chatWith(first, 's171-also', cwd: folder, [
              ...claudePublish(
                'toolu_retry',
                url: 'https://claude.ai/code/artifact/retry',
                title: 'Retry states',
                path: '$folder/retry.html',
                seq: 1,
                at: at(10, 0),
              ),
            ]);
            projectId = first.agents.chat(one)!.projectId!;
            await first.list.artifacts.of(projectId);
            await first.close();
          });

          group(
            'when the server starts again on the same hc, rows and kept readings, and the project\'s artifacts are watched,',
            () {
              late ({List<ArtifactsEvent> told, Future<void> ended}) watch;

              setUpAll(() async {
                final world = await ChatWorld.start(
                  builder,
                  core: first.core,
                  terminals: first.terminals,
                  projects: projectsOn(),
                  links: ChatLinkReader(directory: kept),
                );
                watch = await watching(world.list, projectId);
              });

              test(
                'then its snapshot holds all three, each naming its chat, the newest first.',
                () {
                  expect(
                    [
                      for (final artifact in watch.told.first.artifacts!)
                        (artifact.title, artifact.chatId),
                    ],
                    [
                      ('Sync time by batch size', one),
                      ('Retry states', two),
                      ('Backoff timings', one),
                    ],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat in a folder of its own, whose record holds no artifact, its row read so, each chat\'s record read as the server reads it, and its project\'s artifacts watched,',
        () {
          late ChatWorld world;
          late HeldReads reads;
          late AgentView agent;
          late String path;
          late ({List<ArtifactsEvent> told, Future<void> ended}) watch;

          setUpAll(() async {
            path = '${(await scratchFolder()).path}/s171-exit.jsonl';
            await writeLines(path, []);
            reads = HeldReads(path);
            addTearDown(reads.release);
            world = await reads.run(
              () => ChatWorld.start(
                builder,
                projects: projectsOn(),
                readsArtifacts: true,
              ),
            );
            agent = await world.launch();
            await world.labelSession(
              agent.id,
              sessionId: 's171-exit',
              path: path,
            );
            await until(
              () => world.list.rowOf(agent.chatId)?.hasArtifacts == false,
              within: readBack,
            );
            watch = await watching(
              world.list,
              world.agents.chat(agent.chatId)!.projectId!,
            );
          });

          group(
            'when its agent publishes "Last artifact", and its terminal exits before the rail\'s tail reads it,',
            () {
              setUpAll(() async {
                reads.hold();
                await appendLines(
                  path,
                  claudePublish(
                    'toolu_last',
                    url: 'https://claude.ai/code/artifact/last',
                    title: 'Last artifact',
                    path: '/work/demo/last.html',
                    seq: 1,
                    at: at(10, 30),
                  ),
                );
                await untilDone(reads.held, 'the rail\'s tail to reach it');
                world.terminals.exit(agent.id, exitCode: 0);
                await until(
                  () => world.list.rowOf(agent.chatId)?.stopped != null,
                );
                reads.release();
                await until(() => watch.told.length > 1, within: readBack);
              });

              test(
                'then its project\'s watch is told its "Last artifact", read from its record as its agent ended.',
                () {
                  expect(changesIn(watch.told), [
                    [
                      ArtifactsEventKind.changed,
                      agent.chatId,
                      ['Last artifact'],
                    ],
                  ]);
                },
              );

              test('then its row says its record holds artifacts.', () {
                expect(world.list.rowOf(agent.chatId)!.hasArtifacts, isTrue);
              });
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
