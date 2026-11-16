import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/projects/project_service.dart';
import 'package:ruddr_server/src/transcripts/chat_links.dart';
import 'package:ruddr_server/src/transcripts/chat_tail.dart';
import 'package:test/test.dart';

import '../agents/support/outside_homes.dart';
import '../decisions/support/decision_world.dart' show chromiumPictures;
import '../hc/support/fake_core.dart' show terminalRecord;
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../pages/support/picture_colours.dart';
import '../transcripts/support/fixtures.dart';
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudeEnqueue, claudePopAll, claudePrompt, claudeReply, claudeTurnEnd;
import 'support/link_lines.dart';

/// A chat's artifacts for its Pages door, pictured, and gathered by project
/// (S113; pages/p2 A, page 15's round 2): a chat's row says whether its
/// record holds an artifact, from what its Pages read and kept of it (S103),
/// each record read once after a start and then as its first artifact goes
/// by; an artifact is its file pictured as a page's version is, light and
/// dark, kept per version, none once its file has gone; and a project's
/// artifacts are every one of its chats', each naming its chat, the newest
/// first. The transcripts and the artifacts are made up.
void main() {
  withServerpod(
    'A chat\'s artifacts for its Pages door',
    (builder, _) {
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
            await until(
              () =>
                  world.list.rowOf(chatId)?.hasArtifacts == false &&
                  world.list.rowOf(chatId)?.lastTurnEndedAt == at(9, 2),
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
            world = await ChatWorld.start(builder, readsArtifacts: true);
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
                    world.agents.chat(chatId)?.comingIn == null &&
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
              Chat(
                agentKind: AgentKind.claude,
                cwd: cwd,
                createdAt: DateTime.utc(2026, 11, 8),
                endedAt: DateTime.utc(2026, 11, 8, 1),
                hcAddress: 't1',
                sessionId: session,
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
              listed = await world.streams.projectArtifacts(projectId);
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
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
