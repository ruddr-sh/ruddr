import 'package:ruddr_server/src/agents/chat_rows.dart';
import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

/// The chats' rows keep each team's members beside them (S711), by their
/// coordinator's chat and by their names, moved with each write of a row.
void main() {
  /// Chat [id], [name] in the team chat [team] coordinates, in none with
  /// neither.
  Chat chat(int id, {int? team, String? name}) => Chat(
    id: id,
    agentKind: AgentKind.claude,
    cwd: '/work/app',
    createdAt: DateTime.utc(2026, 12, 1, 9, id),
    coordinatorChatId: team,
    memberName: name,
  );

  group(
    'Given chat 1, which coordinates chats 2 and 4, both named builder, and chat 3, named reviewer, and chat 5, which coordinates chat 6, named builder,',
    () {
      late ChatRows rows;

      /// The ids of team 1's members named builder, those named reviewer,
      /// and all of team 1's.
      (List<int?>, List<int?>, List<int?>) teamOne() => (
        [for (final chat in rows.membersNamed(1, 'builder')) chat.id],
        [for (final chat in rows.membersNamed(1, 'reviewer')) chat.id],
        [for (final chat in rows.membersOf(1)) chat.id],
      );

      setUp(() {
        rows = ChatRows();
        addTearDown(rows.close);
        rows.addAll({
          1: chat(1),
          2: chat(2, team: 1, name: 'builder'),
          3: chat(3, team: 1, name: 'reviewer'),
          4: chat(4, team: 1, name: 'builder'),
          5: chat(5),
          6: chat(6, team: 5, name: 'builder'),
        });
      });

      test(
        'when team 1\'s builders are asked for, '
        'then they\'re chats 2 and 4, in the rows\' order, without team 5\'s.',
        () {
          final builders = rows.membersNamed(1, 'builder');

          expect([for (final chat in builders) chat.id], [2, 4]);
        },
      );

      test(
        'when chat 2 is renamed reviewer, '
        'then it\'s among team 1\'s reviewers, before chat 3, and no builder.',
        () {
          rows[2] = chat(2, team: 1, name: 'reviewer');

          final (builders, reviewers, all) = teamOne();
          expect(
            [builders, reviewers, all],
            [
              [4],
              [2, 3],
              [2, 3, 4],
            ],
          );
        },
      );

      test(
        'when chat 4 leaves its team, '
        'then team 1 has chats 2 and 3.',
        () {
          rows[4] = chat(4);

          final (builders, reviewers, all) = teamOne();
          expect(
            [builders, reviewers, all],
            [
              [2],
              [3],
              [2, 3],
            ],
          );
        },
      );

      test(
        'when chat 2\'s row goes, '
        'then team 1 has chats 3 and 4.',
        () {
          rows.remove(2);

          final (builders, reviewers, all) = teamOne();
          expect(
            [builders, reviewers, all],
            [
              [4],
              [3],
              [3, 4],
            ],
          );
        },
      );
    },
  );
}
