import 'package:ruddr_server/src/decisions/decision_service.dart';
import 'package:ruddr_server/src/decisions/topic_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The decisions held by their project, their topic and their chat (S859):
/// what's asked of one is found among its own, as each write leaves them.
void main() {
  group(
    'Given shell/p1 and shell/p2 in chat 4, shell/p1 of another project in chat 4 too, and state/p1 in chat 5,',
    () {
      late TopicRows<Decision> rows;

      setUp(() {
        rows = DecisionService.rowsByTopic();
        for (final row in [
          _decision(1, 'shell', 'p1', chatId: 4),
          _decision(2, 'state', 'p1', chatId: 5),
          _decision(3, 'shell', 'p1', chatId: 4, projectId: 8),
          _decision(4, 'shell', 'p2', chatId: 4),
        ]) {
          rows[row.id!] = row;
        }
      });

      test('when the project\'s decisions on shell are asked for, '
          'then its own come, in the order they were opened.', () {
        expect(rows.on(7, 'shell').map((row) => row.id), [1, 4]);
      });

      test('when the project\'s decisions are asked for, '
          'then none of the other project\'s comes.', () {
        expect(rows.inProject(7).map((row) => row.id), [1, 2, 4]);
      });

      test('when a topic nothing was asked on is asked for, '
          'then none comes.', () {
        expect(rows.on(7, 'look'), isEmpty);
      });

      group('when shell/p1 goes to chat 5,', () {
        setUp(() => rows[1] = rows[1]!.copyWith(chatId: 5));

        test('then chat 5 holds it, before the later state/p1.', () {
          expect(rows.inChat(5).map((row) => row.id), [1, 2]);
        });

        test('then chat 4 holds it no more.', () {
          expect(rows.inChat(4).map((row) => row.id), [3, 4]);
        });

        test('then its topic gives it as it is now.', () {
          expect(rows.on(7, 'shell').map((row) => row.chatId), [5, 4]);
        });
      });

      group('when shell/p1 is forgotten,', () {
        setUp(() => rows.remove(1));

        test('then its topic holds shell/p2 alone.', () {
          expect(rows.on(7, 'shell').map((row) => row.id), [4]);
        });

        test('then its project holds the others.', () {
          expect(rows.inProject(7).map((row) => row.id), [2, 4]);
        });

        test('then its chat holds the others.', () {
          expect(rows.inChat(4).map((row) => row.id), [3, 4]);
        });
      });

      group('when they\'re cleared, and state/p1 is kept again,', () {
        setUp(() {
          final again = rows[2]!;
          rows.clear();
          rows[2] = again;
        });

        test('then shell has none.', () {
          expect(rows.on(7, 'shell'), isEmpty);
        });

        test('then chat 5 holds state/p1.', () {
          expect(rows.inChat(5).map((row) => row.id), [2]);
        });
      });
    },
  );
}

/// Decision [id], [topic]/[code] of project [projectId], in chat [chatId],
/// waiting for you.
Decision _decision(
  int id,
  String topic,
  String code, {
  required int chatId,
  int projectId = 7,
}) => Decision(
  id: id,
  projectId: projectId,
  topic: topic,
  code: code,
  chatId: chatId,
  state: DecisionState.waiting,
  kind: DecisionKind.one,
  latestVersion: 1,
  folder: 'decisions/$projectId/$topic/$code',
);
