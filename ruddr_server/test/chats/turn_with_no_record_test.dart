import 'dart:io';

import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import '../transcripts/support/fixtures.dart';
import 'support/compaction_world.dart' show claudePrompt, claudeReply;
import 'support/model_world.dart';

/// A chat whose newest session has no record, or lost it (S1023): with an app
/// open, its turn is read once and kept, as any chat's, not let go at each look
/// for a record that isn't there and read again, without an end.
void main() {
  withServerpod('A turn with no record', (sessionBuilder, _) {
    final november = DateTime.utc(2026, 11, 12, 20);

    /// Ends the agent of a new chat in [world] whose record holds [lines], the
    /// last of them [last], and gives the chat and where its record is.
    Future<({int chatId, String record})> endedChat(
      ModelWorld world,
      List<String> lines, {
      required String last,
    }) async {
      final chat = await world.chatWith('ada', lines, last: last);
      final chatId = chat.chatId;
      world.chats.terminals.exit(chat.agent.id);
      await until(
        () => world.chats.list.rowOf(chatId)?.stopped == AgentStop.exited,
        what: 'ada\'s agent to end',
      );
      final rows = await world.chats.transcripts.transcriptsOf(chatId);
      return (chatId: chatId, record: rows.single.path);
    }

    /// Gives chat [chatId] of [world] a session after its others that has no
    /// record.
    Future<void> sessionWithNoRecord(ModelWorld world, int chatId) =>
        world.chats.withSession(
          (session) => ChatTranscript.db.insertRow(
            session,
            ChatTranscript(
              chatId: chatId,
              sessionId: 'never-written',
              path: '',
              source: 'startup',
              at: DateTime.utc(2027),
            ),
          ),
        );

    /// A server whose pages stop at [minItems] items, read in windows of
    /// [window] bytes, on what [after] left when given, stopped.
    Future<ModelWorld> worldOf({
      int minItems = 50,
      int window = 64 * 1024,
      ModelWorld? after,
    }) => ModelWorld.start(
      sessionBuilder,
      after: after,
      pager: (adapter) => TranscriptPager(
        adapter: adapter,
        minItems: minItems,
        window: window,
        firstWindow: window,
      ),
    );

    /// The number of the kept turn that serves chat [chatId] in [world] at each
    /// of [looks] looks at it, one after another, once what each set off is
    /// over: another number for one read and kept anew, null for a turn served
    /// by none.
    Future<List<int?>> keptAt(
      ModelWorld world,
      int chatId, {
      required int looks,
    }) async {
      final transcripts = world.chats.transcripts;
      final each = <int?>[];
      for (var look = 0; look < looks; look++) {
        await transcripts.turn(chatId);
        await transcripts.keptWhole(chatId);
        await pumpEventQueue();
        each.add((await transcripts.turn(chatId)).serial);
      }
      return each;
    }

    List<String?> textsOf(ChatTurn turn) => [
      for (final item in turn.items) item.text,
    ];

    group(
      'Given an ended Claude chat, "Plan the parser." and "Planned." in its first session, whose second never had a record, and an app open that shows it,',
      () {
        late ModelWorld world;
        late int chatId;
        late int? kept;

        setUpAll(() async {
          final before = await worldOf();
          (:chatId, record: _) = await endedChat(before, [
            claudePrompt('p1', 'Plan the parser.', november),
            claudeReply('r1', 'Planned.', november, tokens: 1000),
          ], last: 'Planned.');
          await sessionWithNoRecord(before, chatId);
          await before.close();
          world = await worldOf(after: before);
          await world.wholeModelOf(world.watch(), chatId);
          [kept] = await keptAt(world, chatId, looks: 1);
        });

        test(
          'when its turn is looked at three times more, '
          'then the turn kept before them serves each.',
          () async {
            final each = await keptAt(world, chatId, looks: 3);

            expect([kept, ...each], [isNotNull, kept, kept, kept]);
          },
        );

        test(
          'when its turn is looked at once more, '
          'then it holds what its first session does.',
          () async {
            final (:turn, serial: _, told: _) = await world.chats.transcripts
                .turn(chatId);

            expect(textsOf(turn), ['Plan the parser.', 'Planned.']);
          },
        );
      },
    );

    group(
      'Given an ended Claude chat of four messages in its first session, whose second never had a record, its pages two messages long, and its turn kept,',
      () {
        late ModelWorld world;
        late int chatId;
        late int? kept;
        late String above;

        setUpAll(() async {
          final before = await worldOf();
          (:chatId, record: _) = await endedChat(before, [
            claudePrompt('p1', 'Plan the parser.', november),
            claudeReply('r1', 'Planned.', november, tokens: 1000),
            claudePrompt('p2', 'Write it.', november),
            claudeReply('r2', 'Written.', november, tokens: 1000),
          ], last: 'Written.');
          await sessionWithNoRecord(before, chatId);
          await before.close();
          world = await worldOf(minItems: 2, window: 512, after: before);
          above = (await world.chats.streams.page(chatId)).before!;
          [kept] = await keptAt(world, chatId, looks: 1);
        });

        test(
          'when the page above its newest is asked, and its turn is looked at, '
          'then that page comes, and the turn is still the one kept.',
          () async {
            final page = await world.chats.streams.page(chatId, before: above);
            final each = await keptAt(world, chatId, looks: 1);

            expect(
              [for (final item in page.items) item.text, kept, ...each],
              ['Plan the parser.', 'Planned.', isNotNull, kept],
            );
          },
        );
      },
    );

    group(
      'Given an ended Claude chat whose record holds "Plan the parser." and "Planned.", and an app open that shows it,',
      () {
        late ModelWorld world;
        late int chatId;
        late int? kept;
        late String record;

        setUpAll(() async {
          world = await worldOf();
          (:chatId, :record) = await endedChat(world, [
            claudePrompt('p1', 'Plan the parser.', november),
            claudeReply('r1', 'Planned.', november, tokens: 1000),
          ], last: 'Planned.');
          await world.wholeModelOf(world.watch(), chatId);
          [kept] = await keptAt(world, chatId, looks: 1);
        });

        test(
          'when its record goes, and its turn is looked at three times, '
          'then it is read again at the first look alone.',
          () async {
            await File(record).delete();
            final each = await keptAt(world, chatId, looks: 3);

            final anew = each.first;
            expect(anew, allOf(isNotNull, isNot(kept)));
            expect(each, [anew, anew, anew]);
          },
        );
      },
    );

    group(
      'Given a working Claude chat whose record holds "Plan the parser." and "Planned.", and an app open that shows it,',
      () {
        late ModelWorld world;
        late int chatId;
        late int? kept;
        late String record;

        setUpAll(() async {
          world = await worldOf();
          final chat = await world.chatWith('ada', [
            claudePrompt('p1', 'Plan the parser.', november),
            claudeReply('r1', 'Planned.', november, tokens: 1000),
          ], last: 'Planned.');
          chatId = chat.chatId;
          record = (await world.chats.transcripts.transcriptsOf(
            chatId,
          )).single.path;
          await world.wholeModelOf(world.watch(), chatId);
          [kept] = await keptAt(world, chatId, looks: 1);
        });

        test(
          'when its record goes under its agent, and its turn is looked at three times, '
          'then it is read again at the first look alone.',
          () async {
            await File(record).delete();
            final each = await keptAt(world, chatId, looks: 3);

            final anew = each.first;
            expect(anew, allOf(isNotNull, isNot(kept)));
            expect(each, [anew, anew, anew]);
          },
        );
      },
    );

    group(
      'Given an ended Claude chat whose record isn\'t there, and an app open that shows it empty,',
      () {
        late ModelWorld world;
        late int chatId;
        late int? kept;
        late String record;

        setUpAll(() async {
          final before = await worldOf();
          (:chatId, :record) = await endedChat(before, [
            claudePrompt('p1', 'Plan the parser.', november),
          ], last: 'Plan the parser.');
          await before.close();
          await File(record).delete();
          world = await worldOf(after: before);
          await world.wholeModelOf(world.watch(), chatId);
          [kept] = await keptAt(world, chatId, looks: 1);
        });

        test(
          'when its record comes with "Plan the parser." and "Planned.", and its turn is looked at three times, '
          'then it is read at the first look alone, and holds both.',
          () async {
            await writeLines(record, [
              claudePrompt('p1', 'Plan the parser.', november),
              claudeReply('r1', 'Planned.', november, tokens: 1000),
            ]);
            final each = await keptAt(world, chatId, looks: 3);
            final (:turn, serial: _, told: _) = await world.chats.transcripts
                .turn(chatId);

            final anew = each.first;
            expect(anew, allOf(isNotNull, isNot(kept)));
            expect(
              [textsOf(turn), ...each],
              [
                ['Plan the parser.', 'Planned.'],
                anew,
                anew,
                anew,
              ],
            );
          },
        );
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
