import 'package:ruddr_server/src/generated/protocol.dart';
import 'package:test/test.dart';

import '../hc/support/waits.dart';
import '../integration/test_tools/serverpod_test_tools.dart';
import '../team/support/team_support.dart';
import 'support/harbor_pulls.dart';
import 'support/pull_shapes.dart';

/// The card of an issue in the chat Start gave it to (A688; github.md,
/// *Issues*): from the server's records, as a review's is, so that a chat
/// started on an issue with no words of yours shows what it was started on.
/// GitHub is a stand-in signed in as sam, you, with a made-up issue of
/// harbor-dev/harbor.
void main() {
  withServerpod('An issue\'s card in its chat', (sessionBuilder, _) {
    const repository = HarborPulls.repository;

    /// Harbor's open issue #6 by tove, titled [title], its post last changed
    /// on December [updated].
    Map<String, Object?> hull({required String title, required int updated}) =>
        issueShape(
          repository: repository,
          number: 6,
          title: title,
          author: 'tove',
          association: 'CONTRIBUTOR',
          at: DateTime.utc(2026, 12, 3, 12),
          updated: DateTime.utc(2026, 12, updated, 12),
          body: 'Red below the waterline.',
        );

    /// The issues' cards in chat [chatId], as an app that opens it reads them.
    Future<List<ChatItem>> cardsIn(HarborPulls harbor, int chatId) async => [
      for (final line in await harbor.world.decisions.chatLinesOf(chatId))
        if (line.kind == ChatItemKind.issueCard) line,
    ];

    /// What each of [cards] says: its issue's project, repository, number and
    /// title.
    List<(int, String, int, String)> said(List<ChatItem> cards) => [
      for (final card in cards)
        if (card.issue case final issue?)
          (issue.projectId, issue.repository, issue.number, issue.title),
    ];

    group(
      'Given harbor\'s open issue #6 "Paint the hull", and harbor\'s coordinator,',
      () {
        late HarborPulls harbor;
        late Teammate coordinator;
        late List<IssuesEvent> events;

        setUp(() async {
          harbor = await harborPulls(sessionBuilder, typesNotes: true);
          harbor.putRepoIssue(hull(title: 'Paint the hull', updated: 3));
          coordinator = await harbor.world.coordinatorInRepository(
            harbor.checkout,
          );
          events = await harbor.watchIssues();
        });

        Future<void> give(String ask) => harbor.world.reviews.giveIssueTo(
          harbor.projectId,
          6,
          coordinator.chatId,
          ask,
        );

        group('when you give #6 to it,', () {
          late DateTime pressed;
          late DateTime answered;
          late List<({int chatId, ChatItem line})> told;

          setUp(() async {
            told = [];
            final telling = harbor.world.decisions.chatLines.listen(told.add);
            addTearDown(telling.cancel);
            pressed = DateTime.now().toUtc();
            await give('Work on #6.');
            answered = DateTime.now().toUtc();
          });

          test(
            'then its chat holds #6\'s card, by its title (A688).',
            () async {
              expect(said(await cardsIn(harbor, coordinator.chatId)), [
                (harbor.projectId, repository, 6, 'Paint the hull'),
              ]);
            },
          );

          test(
            'then the card stands from when you pressed Start (A688).',
            () async {
              final at = (await cardsIn(harbor, coordinator.chatId)).single.at;

              expect(
                (
                  before: at.isBefore(
                    pressed.subtract(const Duration(milliseconds: 1)),
                  ),
                  after: at.isAfter(answered),
                ),
                (before: false, after: false),
              );
            },
          );

          test('then a device on the chat is told of it (A688).', () async {
            await until(() => told.isNotEmpty, what: 'the card told');

            expect(told.single.chatId, coordinator.chatId);
            expect(said([told.single.line]), [
              (harbor.projectId, repository, 6, 'Paint the hull'),
            ]);
          });
        });

        test('when you give #6 to it, and the server starts again, '
            'then its card is as it was (A688).', () async {
          await give('Work on #6.');
          final before = (await cardsIn(harbor, coordinator.chatId)).single;
          await harbor.restart();

          final after = await cardsIn(harbor, coordinator.chatId);

          expect([for (final card in after) card.toJson()], [before.toJson()]);
        });

        test('when you give #6 to it twice, '
            'then its one card stands from the first (A688).', () async {
          await give('Work on #6.');
          final first = (await cardsIn(harbor, coordinator.chatId)).single;
          await give('The bow first.');

          final cards = await cardsIn(harbor, coordinator.chatId);

          expect(
            [for (final card in cards) (card.id, card.at)],
            [(first.id, first.at)],
          );
        });

        test(
          'when you give #6 to it, and undo, '
          'then the card leaves the chat, a device on it told (A688).',
          () async {
            final gone = <({int chatId, String id})>[];
            final telling = harbor.world.decisions.linesGone.listen(gone.add);
            addTearDown(telling.cancel);
            await give('Work on #6.');
            final card = (await cardsIn(harbor, coordinator.chatId)).single;

            await harbor.world.reviews.takeIssueBack(harbor.projectId, 6);
            await until(() => gone.isNotEmpty, what: 'the card told gone');

            expect(
              (gone.single, (await cardsIn(harbor, coordinator.chatId)).length),
              ((chatId: coordinator.chatId, id: card.id), 0),
            );
          },
        );

        test('when you give #6 to it, and tove titles it "Paint both hulls", '
            'then its card keeps the title it had at Start (A688).', () async {
          await give('Work on #6.');
          harbor.putRepoIssue(hull(title: 'Paint both hulls', updated: 5));
          await harbor.readIssuesAgain(events);

          final cards = await cardsIn(harbor, coordinator.chatId);

          expect(
            (
              listed: issueRowsHeld(events)[6]!.title,
              card: cards.single.issue!.title,
            ),
            (listed: 'Paint both hulls', card: 'Paint the hull'),
          );
        });

        test('when you gave #6 to it before the server kept its title, '
            'then its chat holds no card (A688).', () async {
          final session = sessionBuilder.build();
          await give('Work on #6.');
          final link = (await IssueChat.db.findFirstRow(
            session,
            where: (t) => t.chatId.equals(coordinator.chatId),
          ))!;
          await IssueChat.db.updateRow(session, link.copyWith(title: null));
          await harbor.restart();

          final cards = await cardsIn(harbor, coordinator.chatId);

          expect(
            [
              harbor.world.chats.list.rowOf(coordinator.chatId)!.issues,
              cards,
            ],
            [
              [6],
              isEmpty,
            ],
          );
        });

        test('when you start #6 on a new coordinator, '
            'then the new chat holds its card (A688).', () async {
          final started = await harbor.world.reviews.startIssueCoordinator(
            harbor.projectId,
            6,
            LaunchRequest(
              kind: AgentKind.claude,
              cwd: '',
              task: 'Work on #6.',
            ),
          );

          expect(said(await cardsIn(harbor, started.chatId)), [
            (harbor.projectId, repository, 6, 'Paint the hull'),
          ]);
        });
      },
    );
  }, rollbackDatabase: RollbackDatabase.disabled);
}
