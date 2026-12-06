import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:ruddr_server/src/transcripts/pager.dart';
import 'package:test/test.dart';

import '../chats/support/chat_world.dart';
import '../chats/support/compaction_world.dart'
    show codexPrompt, codexReply, codexSessionMeta, codexTurnEnd;
import '../hc/support/waits.dart' show until;
import '../integration/test_tools/serverpod_test_tools.dart';
import 'support/counted_reads.dart';
import 'support/fixtures.dart';

/// A page reads the record of the commands its agent left running only of
/// the transcripts its read reaches (S336, S347): a chat's turn costs what
/// its page reads, never every transcript the chat has.
void main() {
  /// One Codex session of [id] whose turn, your message [prompt] at
  /// 09:[minute] and its reply [reply] a minute later, has ended.
  List<String> sessionOf(String id, String prompt, String reply, int minute) {
    DateTime at(int plus) => DateTime.utc(2026, 12, 6, 9, minute + plus);
    return [
      codexSessionMeta(id, at(0)),
      codexPrompt('$id-p', prompt, at(0)),
      codexReply('$id-r', reply, at(1)),
      codexTurnEnd(at(1)),
    ];
  }

  withServerpod('A page\'s records of commands', (builder, _) {
    group(
      'Given a Codex chat of three transcripts, "Plan the docs." and "Drafted." in its oldest, '
      'and "Plan the parser." and "Planned." in the next, '
      'and "Plan the tests." and "Tested." in its newest, '
      'and its pages of two items, '
      'and its oldest grown since,',
      () {
        late ChatWorld world;
        late AgentView agent;
        late String oldest;

        setUpAll(() async {
          world = await ChatWorld.start(
            builder,
            pager: (adapter) => TranscriptPager(adapter: adapter, minItems: 2),
          );
          agent = await world.launch(kind: AgentKind.codex);
          final folder = (await scratchFolder()).path;
          oldest = '$folder/oldest.jsonl';
          final sessions = [
            (
              id: 'oldest',
              at: 1796547600000,
              lines: sessionOf('oldest', 'Plan the docs.', 'Drafted.', 0),
            ),
            (
              id: 'next',
              at: 1796547720000,
              lines: sessionOf('next', 'Plan the parser.', 'Planned.', 2),
            ),
            (
              id: 'newest',
              at: 1796547840000,
              lines: sessionOf('newest', 'Plan the tests.', 'Tested.', 4),
            ),
          ];
          for (final session in sessions) {
            final path = '$folder/${session.id}.jsonl';
            await writeLines(path, session.lines);
            await world.labelSession(
              agent.id,
              sessionId: session.id,
              path: path,
              at: session.at,
            );
          }
          await until(
            () => world.list.rowOf(agent.chatId)?.latestMessage == 'Tested.',
            what: 'the row to read "Tested."',
          );
          // Grown, so that a record of it read before reads on.
          await appendLines(
            oldest,
            sessionOf('oldest', 'Plan the docs again.', 'Drafted again.', 10),
          );
        });

        group('when its turn is read,', () {
          late List<String?> texts;
          late int read;

          setUpAll(() async {
            final reads = CountedReads(only: (path) => path == oldest);
            final turn = await reads.run(
              () => world.transcripts.turn(agent.chatId),
            );
            texts = [for (final item in turn.turn.items) item.text];
            read = reads.bytes;
          });

          test(
            'then the turn holds "Plan the tests." and "Tested.".',
            () {
              expect(texts, ['Plan the tests.', 'Tested.']);
            },
          );

          test('then it reads no byte of the oldest.', () {
            expect(read, 0);
          });
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
