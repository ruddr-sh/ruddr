import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/grok/grok_sdk.dart';
import 'package:ruddr_server/src/grok/grok_sessions.dart';
import 'package:ruddr_server/src/transcripts/transcript_mirrors.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../grok/support/grok_kit.dart' show grokNodeAlone;
import '../grok/support/sdk_registry.dart';
import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/scratch_files.dart' show newScratch, writeFiles;
import 'support/brought_in.dart';
import 'support/outside_homes.dart';

/// A session at rest shows its history with no agent started for it (S944;
/// agents.md, *Bring in*), however late that can be read: once Cursor's SDK
/// is here, for a transcript the server writes itself (S575), and once a
/// server is back that stopped before it read any.
void main() {
  withServerpod(
    'The history of a session brought in at rest',
    (sessionBuilder, _) {
      group(
        'Given Grok\'s session, where you asked "Count the files.", running nowhere, and a server with no SDK of Cursor\'s to read it by, the registry holding its answer (S575),',
        () {
          var sessions = 0;
          late GrokSdk sdk;
          late void Function({int? refused}) letGo;
          late ChatWorld world;
          late LaunchRequest request;

          setUp(() async {
            final homes = await OutsideHomes.create();
            final folder = await homes.folder('grok-history');
            final session =
                '5e55e944-0000-4a1a-8a1c-${'${++sessions}'.padLeft(12, '0')}';
            await homes.grokSession(session, cwd: folder);
            await storesTurns(grokSessionsFolder(homes.grok), session, [
              (
                asked: 'Count the files.',
                at: DateTime.utc(2026, 12, 21, 9),
                reply: 'There are two.',
              ),
            ]);
            await Link(
              '${homes.grok}/runtime/test/node/bin/node',
            ).create(grokNodeAlone(), recursive: true);

            final package = packedSdk();
            final registry = await SdkRegistry.start()
              ..gives('@cursor/sdk', package);
            letGo = registry.holdsOnce('@cursor/sdk');
            addTearDown(letGo);
            final root = await newScratch('history-no-sdk');
            await writeFiles(root, {
              'grok/package-lock.json': registry.locks({
                '@cursor/sdk': package,
              }),
            });
            sdk = GrokSdk(
              lock: '$root/grok/package-lock.json',
              folder: '$root/sdk',
              // None of its own tries again while a test waits.
              pause: (_) => const Duration(days: 1),
              log: printOnFailure,
            );
            addTearDown(sdk.close);
            final before = GrokSdk.here;
            GrokSdk.here = sdk;
            addTearDown(() => GrokSdk.here = before);

            // The server's own transcripts, as `run` has them.
            world = await ChatWorld.start(
              sessionBuilder,
              outside: sessionsOf(homes),
            );
            final mirrors = TranscriptMirrors(
              gateway: world.agents.gateway,
              folder: await homes.folder('mirrors'),
              homes: {AgentKind.grok: homes.grok},
              log: printOnFailure,
            )..start();
            addTearDown(mirrors.close);
            world.agents.mirrorComingIn = mirrors.comingIn;
            world.list.catchUp = mirrors.catchUp;
            final came = sdk.came.listen(
              (_) => unawaited(world.list.readMirrored()),
            );
            addTearDown(came.cancel);
            request = LaunchRequest(
              kind: AgentKind.grok,
              cwd: folder,
              session: session,
            );
          });

          /// Waits until chat [chatId]'s row tells what was said in it
          /// (mechanics only).
          Future<void> tells(int chatId) => until(
            () => world.list.rowOf(chatId)?.latestMessage != null,
            what: 'chat $chatId\'s row read of its history',
          );

          group(
            'when you bring it in, read its chat with nothing in it, and the SDK comes,',
            () {
              late List<String?> before;
              late int chatId;

              setUp(() async {
                chatId = (await world.agents.beginBringIn(request)).chatId;
                before = await saidIn(world, chatId);
                letGo();
                await tells(chatId);
              });

              test('then its chat shows "Count the files.".', () async {
                expect(
                  [before, await saidIn(world, chatId)],
                  [
                    isEmpty,
                    ['Count the files.'],
                  ],
                );
              });

              test('then it\'s at rest still, no agent started for it.', () {
                expect(
                  (world.agents.asleep(chatId), world.runsOf(chatId).length),
                  (true, 0),
                );
              });
            },
          );

          test(
            'when you bring it in, the registry answers 503, and you open its chat, '
            'then its chat shows "Count the files.", no agent started for it.',
            () async {
              final chatId = (await world.agents.beginBringIn(request)).chatId;
              letGo(refused: 503);
              await until(() => sdk.failure != null, what: 'the try to fail');
              await world.list.seen(chatId, shows: true);
              await tells(chatId);

              expect(
                [await saidIn(world, chatId), world.runsOf(chatId).length],
                [
                  ['Count the files.'],
                  0,
                ],
              );
            },
          );

          test(
            'when the SDK comes, and you bring it in, '
            'then its chat shows "Count the files." at once, no agent started for it.',
            () async {
              letGo();
              await untilDone(sdk.get(), 'the SDK to come');
              final chatId = (await world.agents.beginBringIn(request)).chatId;
              final said = await saidIn(world, chatId);

              expect(
                [said, world.runsOf(chatId).length],
                [
                  ['Count the files.'],
                  0,
                ],
              );
            },
          );
        },
      );

      group(
        'Given Claude\'s session "Check the build" on claude-opus-5-5 at xhigh, brought in at rest, its server stopped before it read any of it,',
        () {
          late OutsideHomes homes;
          late ChatWorld stopped;
          late int chatId;

          setUpAll(() async {
            homes = await OutsideHomes.create();
            final folder = await homes.folder('stopped-first');
            const session = '5e55e944-0000-4a1a-8a1d-000000000001';
            await homes.claudeSession(
              session,
              cwd: folder,
              firstMessage: 'Check the build',
              model: 'claude-opus-5-5',
              requestedModel: 'claude-opus-5-5',
              effort: 'xhigh',
            );
            stopped = await ChatWorld.start(
              sessionBuilder,
              outside: sessionsOf(homes),
            );
            // What it reads first of the session's history: nothing of it is
            // on the chat's row then, as where a stop comes there.
            stopped.agents.chatTranscripts = (_) =>
                throw StateError('the server stops here');
            chatId = (await stopped.agents.beginBringIn(
              LaunchRequest(
                kind: AgentKind.claude,
                cwd: folder,
                session: session,
              ),
            )).chatId;
            await stopped.close();
          });

          group('when the server starts again,', () {
            late ChatWorld world;
            late ChatListRow row;

            setUpAll(() async {
              world = await ChatWorld.start(
                sessionBuilder,
                outside: sessionsOf(homes),
                core: stopped.core,
                terminals: stopped.terminals,
              );
              await until(
                () => world.list.rowOf(chatId)?.latestMessage != null,
                what: 'its row read of its history',
              );
              row = world.list.rowOf(chatId)!;
            });

            test('then its chat shows its history.', () async {
              expect(await saidIn(world, chatId), ['Check the build']);
            });

            test('then its row has its model and its effort.', () {
              expect(
                (row.runsOn?.id, row.runsOn?.effort),
                ('claude-opus-5-5', 'xhigh'),
              );
            });

            test('then it\'s at rest, no agent started for it.', () {
              expect(
                (row.asleep, world.runsOf(chatId).length),
                (true, 0),
              );
            });
          });
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
