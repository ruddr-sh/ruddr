import 'dart:convert';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/adapter.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart' show Teammate;
import '../transcripts/support/fixtures.dart' show appendLines, lineOf;
import 'support/compaction_world.dart'
    show
        claudePrompt,
        claudeReply,
        claudeTurnEnd,
        claudeWork,
        codexCommandCall,
        codexCommandOutput,
        codexReply;
import 'support/holding_app.dart';
import 'support/model_world.dart';
import 'support/question_turns.dart';

/// A chat that only grew before its server restarted isn't sent whole after
/// it (S824): its newest page begins where its record alone says, so the one
/// the server kept as the chat grew, which an app's mark is of, is the one
/// the next start reads. The chats and their words are made up.
void main() {
  withServerpod(
    'A chat that grew before its server restarted',
    (sessionBuilder, _) {
      /// Pages of fifty items, as the server's are, in windows of 4 KB, so
      /// that a made-up record is longer than one.
      TranscriptPager pages(TranscriptAdapter adapter) => TranscriptPager(
        adapter: adapter,
        window: 4096,
        firstWindow: 4096,
      );

      /// An app that looks at chat [chatId] on [server], and goes.
      Future<void> looksAt(
        HoldingApp phone,
        ModelWorld server,
        int chatId,
      ) async {
        phone.opens(server);
        await phone.caughtUp();
        await server.chats.transcripts.keptWhole(chatId);
        await phone.leaves();
      }

      /// An app that looks at [chat] on [server], and goes.
      Future<void> looks(HoldingApp phone, ModelWorld server, Teammate chat) =>
          looksAt(phone, server, chat.chatId);

      /// Writes [lines], which draw nothing new, to chat [chatId]'s record,
      /// and waits for the server to read them.
      Future<void> writesUnseen(
        ModelWorld server,
        int chatId,
        List<String> lines,
      ) async {
        final rows = await server.chats.transcripts.transcriptsOf(chatId);
        await appendLines(rows.last.path, lines);
        // A view of its tail comes once it read to its record's end.
        final view = await server.chats.transcripts.tailOf(chatId);
        await view!.close();
      }

      /// Writes [lines] to [chat]'s record, and waits for its row to read
      /// [last].
      Future<void> writes(
        ModelWorld server,
        Teammate chat,
        List<String> lines, {
        required String last,
      }) async {
        final rows = await server.chats.transcripts.transcriptsOf(chat.chatId);
        await appendLines(rows.last.path, lines);
        await until(
          () => server.chats.list.rowOf(chat.chatId)?.latestMessage == last,
          what: 'the row to read "$last"',
        );
      }

      group(
        'Given a phone that holds atlas, whose sixty turns are more than a page, its server keeping its page since,',
        () {
          late ModelWorld server;
          late Teammate atlas;
          late HoldingApp phone;

          setUp(() async {
            server = await ModelWorld.start(
              sessionBuilder,
              pager: pages,
              keepsViews: true,
            );
            atlas = await server.chatWith(
              'atlas',
              turnsOfYours(1, 60),
              last: 'Answer 60.',
            );
            phone = HoldingApp(view: viewOf('phone', height: 90));
            await looks(phone, server, atlas);
          });

          /// The phone looks at atlas as it stands, its server restarts, and
          /// it comes back. Returns the new server.
          Future<ModelWorld> comesBackAfterRestart() async {
            await looks(phone, server, atlas);
            await server.close();
            final again = await ModelWorld.start(
              sessionBuilder,
              after: server,
              pager: pages,
              keepsViews: true,
            );
            phone.opens(again);
            await phone.caughtUp();
            return again;
          }

          test(
            'when atlas grows by one message, and its server restarts, '
            'then atlas is as the phone holds it, which is as an app that opens anew reads it.',
            () async {
              await writes(server, atlas, [
                claudeReply(
                  'more',
                  'One more.',
                  DateTime.utc(2026, 12, 23, 11),
                  tokens: 1000,
                ),
              ], last: 'One more.');

              final again = await comesBackAfterRestart();
              final anew = await phone.heldAnew(again);

              expect(
                phone.answerFor(atlas.chatId).kind,
                ChatModelEventKind.held,
              );
              expect(phone.everything, anew);
            },
          );

          test(
            'when atlas grows by 49 messages, and its server restarts, '
            'then atlas is as the phone holds it, which is as an app that opens anew reads it.',
            () async {
              await writes(server, atlas, [
                ...turnsOfYours(61, 84),
                claudeReply(
                  'more',
                  'One more.',
                  DateTime.utc(2026, 12, 23, 11),
                  tokens: 1000,
                ),
              ], last: 'One more.');

              final again = await comesBackAfterRestart();
              final anew = await phone.heldAnew(again);

              expect(
                phone.answerFor(atlas.chatId).kind,
                ChatModelEventKind.held,
              );
              expect(phone.everything, anew);
            },
          );

          test(
            'when atlas grows by 51 messages, and its server restarts, '
            'then atlas is as the phone holds it, which is as an app that opens anew reads it.',
            () async {
              await writes(server, atlas, [
                ...turnsOfYours(61, 85),
                claudeReply(
                  'more',
                  'One more.',
                  DateTime.utc(2026, 12, 23, 11),
                  tokens: 1000,
                ),
              ], last: 'One more.');

              final again = await comesBackAfterRestart();
              final anew = await phone.heldAnew(again);

              expect(
                phone.answerFor(atlas.chatId).kind,
                ChatModelEventKind.held,
              );
              expect(phone.everything, anew);
            },
          );
        },
      );

      group(
        'Given a phone that holds harbor, its agent at work on a turn whose forty calls are more than a page, its server keeping its page since,',
        () {
          late ModelWorld server;
          late Teammate harbor;
          late HoldingApp phone;

          setUp(() async {
            server = await ModelWorld.start(
              sessionBuilder,
              pager: pages,
              keepsViews: true,
            );
            harbor = await server.chatWith(
              'harbor',
              [
                ...turnsOfYours(1, 10),
                claudePrompt(
                  'work',
                  'Dredge the channel.',
                  DateTime.utc(2026, 12, 23, 10),
                ),
                for (var call = 1; call <= 40; call++) ...[
                  ...claudeWork(
                    'call-$call',
                    DateTime.utc(2026, 12, 23, 10, call),
                    size: 100,
                  ),
                  claudeReply(
                    'note-$call',
                    'Metre $call.',
                    DateTime.utc(2026, 12, 23, 10, call, 30),
                    tokens: 1000,
                  ),
                ],
              ],
              last: 'Metre 40.',
            );
            phone = HoldingApp(view: viewOf('phone', height: 90));
            await looks(phone, server, harbor);
          });

          test(
            'when its turn ends and your next one begins, and its server restarts, '
            'then harbor is as the phone holds it, which is as an app that opens anew reads it.',
            () async {
              await writes(server, harbor, [
                claudeReply(
                  'dredged',
                  'The channel is clear.',
                  DateTime.utc(2026, 12, 23, 11),
                  tokens: 1000,
                ),
                claudeTurnEnd('end', DateTime.utc(2026, 12, 23, 11, 0, 1)),
                claudePrompt(
                  'next',
                  'Now the buoys.',
                  DateTime.utc(2026, 12, 23, 11, 1),
                ),
                ...claudeWork(
                  'buoy',
                  DateTime.utc(2026, 12, 23, 11, 2),
                  size: 100,
                ),
                claudeReply(
                  'buoyed',
                  'The first is out.',
                  DateTime.utc(2026, 12, 23, 11, 3),
                  tokens: 1000,
                ),
              ], last: 'The first is out.');
              await looks(phone, server, harbor);
              await server.close();
              final again = await ModelWorld.start(
                sessionBuilder,
                after: server,
                pager: pages,
                keepsViews: true,
              );
              phone.opens(again);
              await phone.caughtUp();
              final anew = await phone.heldAnew(again);

              expect(
                phone.answerFor(harbor.chatId).kind,
                ChatModelEventKind.held,
              );
              expect(phone.everything, anew);
            },
          );
        },
      );

      group(
        'Given a phone that holds tide, a Codex chat on pages of five items, whose last 4 KB hold four replies and a command still running, its server keeping its page since,',
        () {
          late ModelWorld server;
          late AgentView tide;
          late HoldingApp phone;

          TranscriptPager pagesOfFive(TranscriptAdapter adapter) =>
              TranscriptPager(
                adapter: adapter,
                minItems: 5,
                window: 4096,
                firstWindow: 4096,
              );

          setUp(() async {
            server = await ModelWorld.start(
              sessionBuilder,
              pager: pagesOfFive,
              keepsViews: true,
            );
            tide = await server.chats.launch(kind: AgentKind.codex);
            String reply(int n, {required int bytes}) => lineOf(
              bytes,
              (text) => codexReply(
                'r$n',
                'Reply $n. $text',
                DateTime.utc(2026, 12, 23, 9, n),
              ),
            );
            await server.chats.recordFor(tide, [
              for (var n = 1; n <= 8; n++) reply(n, bytes: 1024),
              for (var n = 9; n <= 12; n++) reply(n, bytes: 800),
              codexCommandCall(
                'soundings',
                'cat soundings.txt',
                DateTime.utc(2026, 12, 23, 10),
              ),
            ], session: 'tide-session');
            await until(
              () =>
                  server.chats.list
                      .rowOf(tide.chatId)
                      ?.latestMessage
                      ?.startsWith('Reply 12.') ??
                  false,
              what: 'the row to read the last reply',
            );
            phone = HoldingApp(view: viewOf('phone', height: 90));
            await looksAt(phone, server, tide.chatId);
          });

          test(
            'when that command ends, which takes its line off the thread, and its server restarts, '
            'then tide is as the phone holds it, which is as an app that opens anew reads it.',
            () async {
              await writesUnseen(server, tide.chatId, [
                codexCommandOutput(
                  'soundings',
                  'Four metres.',
                  DateTime.utc(2026, 12, 23, 10, 1),
                ),
              ]);
              await looksAt(phone, server, tide.chatId);
              await server.close();
              final again = await ModelWorld.start(
                sessionBuilder,
                after: server,
                pager: pagesOfFive,
                keepsViews: true,
              );
              phone.opens(again);
              await phone.caughtUp();
              final anew = await phone.heldAnew(again);

              expect(
                phone.answerFor(tide.chatId).kind,
                ChatModelEventKind.held,
              );
              expect(phone.everything, anew);
            },
          );
        },
      );

      group(
        'Given a phone that holds buoys, whose replies are of 2 KB each, on pages that end once they read 16 KB, its server keeping its page since,',
        () {
          late ModelWorld server;
          late Teammate buoys;
          late HoldingApp phone;

          TranscriptPager pagesOf16K(TranscriptAdapter adapter) =>
              TranscriptPager(
                adapter: adapter,
                window: 4096,
                firstWindow: 4096,
                maxScan: 16 * 1024,
              );

          setUp(() async {
            server = await ModelWorld.start(
              sessionBuilder,
              pager: pagesOf16K,
              keepsViews: true,
            );
            buoys = await server.chatWith('buoys', [
              for (var n = 1; n <= 15; n++)
                lineOf(
                  2048,
                  (text) => claudeReply(
                    'r$n',
                    'Buoy $n. $text',
                    DateTime.utc(2026, 12, 23, 9, n),
                    tokens: 1000,
                  ),
                ),
              claudeReply(
                'out',
                'All are out.',
                DateTime.utc(2026, 12, 23, 10),
                tokens: 1000,
              ),
            ], last: 'All are out.');
            phone = HoldingApp(view: viewOf('phone', height: 90));
            await looks(phone, server, buoys);
          });

          test(
            'when its agent writes 10 KB of progress that draws nothing, and its server restarts, '
            'then buoys is as the phone holds it, which is as an app that opens anew reads it.',
            () async {
              await writesUnseen(server, buoys.chatId, [
                for (var n = 1; n <= 5; n++)
                  lineOf(
                    2048,
                    (text) => jsonEncode({
                      'type': 'progress',
                      'uuid': 'unseen-$n',
                      'text': text,
                    }),
                  ),
              ]);
              await looks(phone, server, buoys);
              await server.close();
              final again = await ModelWorld.start(
                sessionBuilder,
                after: server,
                pager: pagesOf16K,
                keepsViews: true,
              );
              phone.opens(again);
              await phone.caughtUp();
              final anew = await phone.heldAnew(again);

              expect(
                phone.answerFor(buoys.chatId).kind,
                ChatModelEventKind.held,
              );
              expect(phone.everything, anew);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
