import 'dart:async';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/house_world.dart';

/// [at] as `chat ls` prints it, in the server's local time.
String _timeOf(DateTime at) {
  final local = at.toLocal();
  String two(int n) => n.toString().padLeft(2, '0');
  return '${local.year}-${two(local.month)}-${two(local.day)} '
      '${two(local.hour)}:${two(local.minute)}';
}

/// `ruddr chat ls`, for your housekeeping on your ask (S358; SPEC §20): the
/// chats the app's list holds, archived ones too, a line each with its
/// number, name, project, state and when it last had something for you,
/// those not archived first. Its own file, as its world's database holds
/// no other file's chats; a later Given reads its own chat's line alone.
void main() {
  withServerpod(
    'Your housekeeping: the chats\' list',
    (builder, _) {
      group(
        'Given a coordinator named Payments in project payments, idle, its member implementer at work, '
        'and a chat named Old work, archived,',
        () {
          late HouseWorld world;
          late AgentView lead;
          late AgentView implementer;
          late AgentView old;

          setUpAll(() async {
            world = await HouseWorld.start(builder, project: 'payments');
            final chats = world.rename.chats;
            lead = await world.coordinator('s358-lead');
            await chats.agents.rename(lead.chatId, 'Payments');
            implementer = await world.member(
              lead,
              role: 'implementer',
              session: 's358-member',
            );
            await chats.status(implementer.id, 'working');
            old = await world.coordinator('s358-old');
            await chats.agents.rename(old.chatId, 'Old work');
            await chats.pauses.archive(old.chatId);
            await until(
              () => chats.list.rowOf(old.chatId)?.archivedAt != null,
              what: 'Old work archived on the list',
            );
          });

          group('when the coordinator lists the chats,', () {
            late List<String> lines;
            late Map<int, ChatListRow> rows;

            setUpAll(() async {
              lines = (await world.house.chats(
                world.tokenOf(lead),
              )).split('\n');
              rows = {
                for (final chat in [lead, implementer, old])
                  chat.chatId: world.rename.chats.list.rowOf(chat.chatId)!,
              };
            });

            String lineOf(int chatId, String name, String state) => [
              'chat $chatId',
              name,
              'payments',
              state,
              _timeOf(rows[chatId]!.newsAt ?? rows[chatId]!.createdAt),
            ].join(' · ');

            test(
              'then the chats not archived come first, a line each with its number, name, project, state and when it last had something for you.',
              () {
                expect(
                  lines.take(2),
                  unorderedEquals([
                    lineOf(lead.chatId, 'Payments', 'idle'),
                    lineOf(
                      implementer.chatId,
                      rows[implementer.chatId]!.name ?? '(no name)',
                      'working',
                    ),
                  ]),
                );
              },
            );

            test('then the archived chat comes last, archived.', () {
              expect(lines.skip(2), [
                lineOf(old.chatId, 'Old work', 'archived'),
              ]);
            });
          });
        },
      );

      group(
        'Given a coordinator named Refunds in project refunds, idle, and its member implementer at work, its pause waiting for its turn\'s end,',
        () {
          late HouseWorld world;
          late AgentView lead;
          late AgentView implementer;

          setUpAll(() async {
            world = await HouseWorld.start(builder, project: 'refunds');
            final chats = world.rename.chats;
            lead = await world.coordinator('s358-refunds');
            await chats.agents.rename(lead.chatId, 'Refunds');
            implementer = await world.member(
              lead,
              role: 'implementer',
              session: 's358-pausing',
            );
            await chats.status(implementer.id, 'working');
            unawaited(
              chats.pauses.pause(implementer.chatId).catchError((_) {}),
            );
            await until(
              () => chats.list.rowOf(implementer.chatId)?.pausing ?? false,
              what: 'the implementer pausing on the list',
            );
          });

          test(
            'when the coordinator lists the chats, '
            'then the implementer\'s line says it pauses, as the app\'s list does.',
            () async {
              final lines = (await world.house.chats(
                world.tokenOf(lead),
              )).split('\n');
              final row = world.rename.chats.list.rowOf(implementer.chatId)!;

              expect(
                lines.where(
                  (line) => line.startsWith('chat ${implementer.chatId} · '),
                ),
                [
                  [
                    'chat ${implementer.chatId}',
                    row.name ?? '(no name)',
                    'refunds',
                    'pausing',
                    _timeOf(row.newsAt ?? row.createdAt),
                  ].join(' · '),
                ],
              );
            },
          );
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
