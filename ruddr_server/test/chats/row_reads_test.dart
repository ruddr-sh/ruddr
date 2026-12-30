import 'dart:async';
import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/file_tail.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/counted_reads.dart';
import '../transcripts/support/fixtures.dart' show appendLines;
import 'support/chat_world.dart';
import 'support/compaction_world.dart'
    show claudePrompt, claudeReply, claudeTurnEnd;
import 'support/link_lines.dart' show claudeToolUse;

/// Each chat row's last read across a restart (S301; startup.md, *The
/// server keeps each chat row's last read*): kept as it changes, served at
/// once by the next start, which reads only what the transcripts gained
/// since, each from where the last read reached. A row whose read wasn't
/// kept shows what the database has of its chat, and its line as it's read:
/// the list waits for no transcript (S840).
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 2, 9, minute);

  /// The first snapshot [world]'s list serves, as the app's reconnect gets
  /// it: chat [chatId]'s row in it.
  Future<ChatListRow> firstRowOf(ChatWorld world, int chatId) async {
    final snapshot = await untilDone(
      world.list.watchList().first,
      'the list\'s first snapshot',
    );
    return snapshot.rows!.singleWhere((row) => row.chatId == chatId);
  }

  withServerpod(
    'A chat row\'s read across a restart',
    (builder, _) {
      /// Leaves chat [chatId]'s row's read as a server before S674 kept it,
      /// saying where none of its lines stands.
      Future<void> withNoPlaces(int chatId) => ChatRowRead.db.updateWhere(
        builder.build(),
        where: (t) => t.chatId.equals(chatId),
        columnValues: (t) => [
          t.lineIn(null),
          t.lastTurnEndedIn(null),
          t.lastTurnFailedIn(null),
        ],
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Ready.", then heard it write "Done with the parser." at 09:03, '
        'and the server stopped, its transcript gone since,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            final path = await before.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
            ], session: 'kept-row-told');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Ready.',
            );
            await appendLines(path, [
              claudePrompt('p2', 'Fix it.', at(2)),
              claudeReply('r2', 'Done with the parser.', at(3), tokens: 1000),
              claudeTurnEnd('e2', at(3)),
            ]);
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Done with the parser.',
            );
            await before.close();
            await File(path).delete();
          });

          group('when the server starts again,', () {
            late ChatListRow row;

            setUpAll(() async {
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsReads: true,
              );
              row = await firstRowOf(after, agent.chatId);
            });

            test(
              'then its row\'s first snapshot shows "Done with the parser." at 09:03, as it last read.',
              () {
                expect(
                  [row.latestMessage, row.latestMessageAt],
                  ['Done with the parser.', at(3)],
                );
              },
            );
          });
        },
      );

      group(
        'Given a Claude chat whose row read your "Plan the parser." and its agent\'s "Ready.", '
        'and the server stopped, its agent ended with it, after one more call written to its transcript,',
        () {
          late ChatWorld before;
          late String path;
          late int readTo;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            final agent = await before.launch();
            path = await before.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
            ], session: 'kept-row-gained');
            // Its read whole: when its session began, your "Plan the
            // parser." at 09:00, is read after "Ready." shows, and a server
            // stopped before then reads it again at its next start (S328).
            await rowRead(
              before.list,
              agent.chatId,
              (row) =>
                  row.latestMessage == 'Ready.' && row.sessionSince == at(0),
            );
            before.terminals.exit(agent.id);
            await until(
              () => !before.list.follows(agent.chatId),
              what: 'its tail gone with its agent',
            );
            await before.close();
            readTo = await File(path).length();
            await appendLines(path, [
              claudeToolUse('call-1', 'Read', {
                'file_path': 'README.md',
              }, at(3)),
            ]);
            // A server started again reads its files afresh.
            await FileTail.forget([path]);
          });

          group(
            'when the server starts again, and has read what was written while it was down,',
            () {
              late CountedReads reads;

              setUpAll(() async {
                reads = CountedReads(only: (read) => read == path);
                await reads.run(() async {
                  final after = await ChatWorld.start(
                    builder,
                    core: before.core,
                    terminals: before.terminals,
                    keepsReads: true,
                  );
                  await untilDone(after.list.summarized, 'the rows read');
                });
              });

              test(
                'then it read none of its transcript up to where its last read reached.',
                () {
                  expect([
                    for (final range in reads.ranges)
                      if (range.start < readTo) range,
                  ], isEmpty);
                },
              );

              test('then it read what was written after it.', () {
                expect(
                  reads.ranges.any((range) => range.end > readTo),
                  isTrue,
                );
              });
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Ready." at 09:01 on a server that kept no rows\' reads, and the server stopped,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder);
            agent = await before.launch();
            await before.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
            ], session: 'kept-row-upgrade');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Ready.',
            );
            await before.close();
          });

          group(
            'when the server starts again, its reads of the transcripts held till the list came, then let go,',
            () {
              late ChatListRow first;
              late ChatListRow read;

              setUpAll(() async {
                final letGo = Completer<void>();
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                  startPace: () => letGo.future,
                );
                first = await firstRowOf(after, agent.chatId);
                letGo.complete();
                await rowRead(
                  after.list,
                  agent.chatId,
                  (row) => row.latestMessage != null,
                );
                read = after.list.rowOf(agent.chatId)!;
              });

              test(
                'then the list came first with the chat\'s row and its agent, its line not read yet (S840).',
                () {
                  expect(
                    [first.agentId, first.latestMessage],
                    [agent.id, null],
                  );
                },
              );

              test(
                'then its row shows "Ready." at 09:01 as its transcript is read.',
                () {
                  expect(
                    [read.latestMessage, read.latestMessageAt],
                    ['Ready.', at(1)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given two live chats on a server that kept no rows\' reads, you wrote in the one made first after the other was made, and the server stopped,',
        () {
          late ChatWorld before;
          late AgentView wroteIn;
          late AgentView madeLast;

          setUpAll(() async {
            before = await ChatWorld.start(builder);
            wroteIn = await before.launch();
            madeLast = await before.launch();
            await before.agents.sendToChat(
              wroteIn.chatId,
              'Is the parser done?',
            );
            await before.close();
          });

          group(
            'when the server starts again, its reads of the transcripts held,',
            () {
              late List<int> listed;

              setUpAll(() async {
                final letGo = Completer<void>();
                addTearDown(letGo.complete);
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                  startPace: () => letGo.future,
                );
                await untilDone(after.list.ready, 'the list');
                listed = [for (final row in after.list.rows) row.chatId]
                  ..retainWhere([wroteIn.chatId, madeLast.chatId].contains);
              });

              test(
                'then the chat you wrote in stands before the one made after it, as the database tells it (S840).',
                () {
                  expect(listed, [wroteIn.chatId, madeLast.chatId]);
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Ready.", and the server stopped, and, while it was down, its agent wrote "Fixed it." at 09:03,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            final path = await before.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
            ], session: 'kept-row-new');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Ready.',
            );
            await before.close();
            await appendLines(path, [
              claudePrompt('p2', 'Fix it.', at(2)),
              claudeReply('r2', 'Fixed it.', at(3), tokens: 1000),
              claudeTurnEnd('e2', at(3)),
            ]);
          });

          group(
            'when the server starts again, and has read what was written while it was down,',
            () {
              late ChatListRow row;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                );
                await untilDone(after.list.summarized, 'the rows read');
                row = after.list.rowOf(agent.chatId)!;
              });

              test('then its row shows "Fixed it." at 09:03.', () {
                expect(
                  [row.latestMessage, row.latestMessageAt],
                  ['Fixed it.', at(3)],
                );
              });
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose row read its agent\'s "Ready.", as a server before S674 kept that read, with no places, and the server stopped, '
        'and, while it was down, its agent wrote "Fixed it." at 09:03,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            final path = await before.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
            ], session: 'kept-row-no-places');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Ready.',
            );
            await before.close();
            await withNoPlaces(agent.chatId);
            await appendLines(path, [
              claudePrompt('p2', 'Fix it.', at(2)),
              claudeReply('r2', 'Fixed it.', at(3), tokens: 1000),
              claudeTurnEnd('e2', at(3)),
            ]);
          });

          group(
            'when the server starts again, and has read what was written while it was down,',
            () {
              late ChatListRow row;

              setUpAll(() async {
                final after = await ChatWorld.start(
                  builder,
                  core: before.core,
                  terminals: before.terminals,
                  keepsReads: true,
                );
                await untilDone(after.list.summarized, 'the rows read');
                row = after.list.rowOf(agent.chatId)!;
              });

              test(
                'then its row shows "Fixed it." and its turn\'s end, both at 09:03.',
                () {
                  expect(
                    [
                      row.latestMessage,
                      row.latestMessageAt,
                      row.lastTurnEndedAt,
                    ],
                    ['Fixed it.', at(3), at(3)],
                  );
                },
              );
            },
          );
        },
      );

      group(
        'Given a live Claude chat whose agent began "Fix it." after its turn\'s end, its row\'s read kept as a server before S674 did, with no places, and the server stopped,',
        () {
          late ChatWorld before;
          late AgentView agent;

          setUpAll(() async {
            before = await ChatWorld.start(builder, keepsReads: true);
            agent = await before.launch();
            await before.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
              claudePrompt('p2', 'Fix it.', at(2)),
              claudeReply('r2', 'Reading it.', at(3), tokens: 1000),
            ], session: 'kept-row-under-way');
            await rowRead(
              before.list,
              agent.chatId,
              (row) => row.latestMessage == 'Reading it.',
            );
            await before.close();
            await withNoPlaces(agent.chatId);
          });

          group('when the server starts again, and has read its rows,', () {
            late bool underWay;

            setUpAll(() async {
              final after = await ChatWorld.start(
                builder,
                core: before.core,
                terminals: before.terminals,
                keepsReads: true,
              );
              await untilDone(after.list.summarized, 'the rows read');
              underWay = after.list.wroteSinceEnd(agent.chatId);
            });

            test('then its turn is known to be under way.', () {
              expect(underWay, isTrue);
            });
          });
        },
      );

      group(
        'Given a Claude chat whose row\'s read of its agent\'s "Ready." is kept,',
        () {
          late ChatWorld world;
          late AgentView agent;

          /// How many reads of the chat's row are kept.
          Future<int> kept() => ChatRowRead.db.count(
            builder.build(),
            where: (t) => t.chatId.equals(agent.chatId),
          );

          setUp(() async {
            world = await ChatWorld.start(builder, keepsReads: true);
            agent = await world.launch();
            await world.recordFor(agent, [
              claudePrompt('p1', 'Plan the parser.', at(0)),
              claudeReply('r1', 'Ready.', at(1), tokens: 1000),
              claudeTurnEnd('e1', at(1)),
            ], session: 'read-of-a-deleted-chat');
            await rowRead(
              world.list,
              agent.chatId,
              (row) => row.latestMessage == 'Ready.',
            );
            await until(
              () async => await kept() == 1,
              what: 'its row\'s read kept',
            );
          });

          test(
            'when the chat is deleted, '
            'then its row\'s read goes with it (S863).',
            () async {
              await world.agents.forget([agent.chatId], keepImages: const {});

              expect(await kept(), 0);
            },
          );

          test(
            'when the server starts on a database where a server before deleted the chat and left its row\'s read, '
            'then that read goes.',
            () async {
              await world.close();
              await Chat.db.updateWhere(
                builder.build(),
                where: (t) => t.id.equals(agent.chatId),
                columnValues: (t) => [t.deletedAt(at(2))],
              );
              final after = await ChatWorld.start(
                builder,
                core: world.core,
                terminals: world.terminals,
                keepsReads: true,
              );
              await untilDone(
                after.list.watchList().first,
                'the list\'s first snapshot',
              );

              expect(await kept(), 0);
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
