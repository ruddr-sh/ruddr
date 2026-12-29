import 'dart:async';

import 'package:ruddr_server/src/agents/agent_machine.dart' show AgentColumns;
import 'package:ruddr_server/src/chats/beside_chats.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:serverpod/serverpod.dart' show Session;
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../support/agent_state.dart';

/// What the server keeps beside its chats, written in one statement (S811),
/// which looks itself which chats stand: nothing is decided on a row that
/// changed since it was read.
void main() {
  DateTime at(int minute) => DateTime.utc(2026, 12, 27, 9, minute);

  withServerpod(
    'What\'s kept beside the chats',
    (builder, _) {
      late Session session;

      setUp(() => session = builder.build());

      /// A new chat's row: its id.
      Future<int> chat() async => (await Chat.db.insertRow(
        session,
        withState(
          Chat(
            agentKind: AgentKind.claude,
            cwd: '/scratch/harbor',
            createdAt: at(0),
          ),
          const AgentColumns(),
        ),
      )).id!;

      /// What chat [chatId]'s row last read, [title] its agent's.
      ChatRowRead read(int chatId, {required String title}) => ChatRowRead(
        chatId: chatId,
        readFrom: [],
        title: title,
        at: at(1),
      );

      /// The titles kept of [chats], each by its chat.
      Future<Map<int, String?>> titlesOf(Set<int> chats) async => {
        for (final row in await ChatRowRead.db.find(
          session,
          where: (t) => t.chatId.inSet(chats),
        ))
          row.chatId: row.title,
      };

      Future<void> keep(List<ChatRowRead> reads) => BesideChats.write(
        session,
        reads,
        chat: ChatRowRead.t.chatId,
        inPlaceOf: ChatRowRead.t.chatId,
      );

      test(
        'Given two chats, and the first\'s delete under way, '
        'when the reads of both are kept, asked for before the delete is in, '
        'then the second\'s alone is.',
        () async {
          final (first, second) = (await chat(), await chat());
          final deleting = Completer<void>();
          final keepAsked = Completer<void>();
          final deleted = session.db.transaction((transaction) async {
            final row = await Chat.db.findById(
              session,
              first,
              transaction: transaction,
            );
            deleting.complete();
            await untilDone(keepAsked.future, 'the keep asked for');
            await Chat.db.updateRow(
              session,
              row!.copyWith(deletedAt: at(2)),
              transaction: transaction,
            );
          });
          await untilDone(deleting.future, 'the delete under way');

          final kept = keep([
            read(first, title: 'Plan the harbor'),
            read(second, title: 'Chart the tide'),
          ]);
          keepAsked.complete();
          await Future.wait([deleted, kept]);

          expect(await titlesOf({first, second}), {second: 'Chart the tide'});
        },
      );

      test(
        'Given a chat whose read is kept, its title "Plan the harbor", '
        'when one with the title "Chart the tide" is kept, '
        'then it goes in its place.',
        () async {
          final chatId = await chat();
          await keep([read(chatId, title: 'Plan the harbor')]);

          await keep([read(chatId, title: 'Chart the tide')]);

          expect(await titlesOf({chatId}), {chatId: 'Chart the tide'});
        },
      );

      test(
        'Given a read with everything a row reads: its marks, its words, its running calls and its times, '
        'when it\'s kept and read back, '
        'then it\'s as it was.',
        () async {
          final whole = ChatRowRead(
            chatId: await chat(),
            readFrom: [
              TranscriptMark(path: '/srv/tide.jsonl', size: 1400, readTo: 1200),
            ],
            latestMessage: 'The tide\'s "high" at 9 — über alles 🌊',
            latestMessageAt: at(1),
            title: 'Chart the tide',
            contextTokens: 182000,
            contextAt: at(1),
            atRest: true,
            running: [],
            hasArtifacts: false,
            at: at(2),
          );

          await keep([whole]);

          final back = (await ChatRowRead.db.findFirstRow(
            session,
            where: (t) => t.chatId.equals(whole.chatId),
          ))!;
          expect(back.copyWith(id: null).toJson(), whole.toJson());
        },
      );
    },
    rollbackDatabase: RollbackDatabase.disabled,
  );
}
