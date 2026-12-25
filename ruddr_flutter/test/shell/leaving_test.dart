import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/team.dart';

import '../support/app.dart';
import '../support/chat_menu.dart' show archivedFoot, archivedRowOf;
import '../support/decision_panel.dart' show wordsIn;
import '../support/large_team.dart';
import '../support/motion.dart';
import '../support/open_chat.dart';

// A507: a row, a team's faces and a strip each read their own chat, and one
// that leaves stands as it stood until it has gone.

/// The list's row of [chat].
Finder rowOf(ChatId chat) => find.byWidgetPredicate(
  (widget) => widget is ChatRow && widget.chat.id == chat,
);

/// What [read] tells of [view] in each frame from the one that brings
/// [change] to its last, once it left for good.
Future<List<T>> asItGoes<T>(
  WidgetTester tester,
  Finder view, {
  required T Function() read,
  required Future<void> Function() change,
}) async {
  final told = <T>[];
  await change();
  for (var frame = 0; frame < 40 && view.evaluate().isNotEmpty; frame++) {
    told.add(read());
    await tester.pump(const Duration(milliseconds: 20));
  }
  return told;
}

void main() {
  testWidgets(
    'Given a chat in the list whose news came three hours ago, '
    'when it is archived, '
    'then its row says what it said, its time too, until it has folded away.',
    (tester) async {
      final backend = await openOn(tester, [
        chatAtRest(1, name: 'Search'),
        chatAtRest(2, name: 'Release notes'),
      ], open: const ChatId(1));
      final row = rowOf(const ChatId(2));
      String says() => wordsIn(tester, row).join(' · ');
      final before = says();

      final told = await asItGoes(
        tester,
        row,
        read: says,
        change: () => tellChat(
          tester,
          backend,
          const ChatId(2),
          (chat) => chat.copyWith(archivedAt: largeTeamAt, agentId: null),
        ),
      );

      expect(
        (folds: told.length > 1, says: told.toSet().join(' | ')),
        (folds: true, says: before),
      );
      expect(row, findsNothing);
    },
  );

  testWidgets(
    'Given two chats archived an hour ago, their rows open under Archived, '
    'when one is reopened, '
    'then its row there says when it was archived until it has folded away.',
    (tester) async {
      final archivedAt = largeTeamAt.subtract(const Duration(hours: 1));
      final backend = await openOn(tester, [
        chatAtRest(1, name: 'Search'),
        chatAtRest(2, name: 'Release notes', archivedAt: archivedAt),
        chatAtRest(3, name: 'Retry backoff', archivedAt: archivedAt),
      ], open: const ChatId(1));
      await tester.tap(archivedFoot);
      await tester.pump();
      await tester.pump(motionLimit);
      final row = archivedRowOf('Release notes');
      String says() => wordsIn(tester, row).join(' · ');
      final before = says();

      final told = await asItGoes(
        tester,
        row,
        read: says,
        change: () => tellChat(
          tester,
          backend,
          const ChatId(2),
          (chat) => chat.copyWith(archivedAt: null, agentId: 't2'),
        ),
      );

      expect(
        (folds: told.length > 1, says: told.toSet().join(' | ')),
        (folds: true, says: before),
      );
      expect(row, findsNothing);
    },
  );

  testWidgets(
    "Given a coordinator in the list with three members at work, another's chat open, "
    'when the coordinator and its team are deleted, '
    "then its row keeps its team's faces as wide as they stood until it has folded away.",
    (tester) async {
      final search = chatAtRest(100, name: 'Search');
      final backend = await openOn(tester, [
        ...largeTeam(atWork: 3, leadAtWork: true),
        search,
      ], open: search.id);
      double faces() => tester
          .getSize(
            find.descendant(
              of: rowOf(lead),
              matching: find.byType(TeamAvatars),
            ),
          )
          .width;
      final before = faces();

      final told = await asItGoes(
        tester,
        rowOf(lead),
        read: faces,
        change: () {
          backend.chats = [search];
          return deliver(tester);
        },
      );

      expect(
        (folds: told.length > 1, widths: told.toSet().join(' | ')),
        (folds: true, widths: '$before'),
      );
      expect(rowOf(lead), findsNothing);
    },
  );

  testWidgets('Given a coordinator open with the strip of its team of two, '
      'when both members go, '
      'then the strip folds away with both of their rows.', (tester) async {
    final backend = await openLargeTeam(tester, [
      largeTeamLead(atWork: false, members: const [0, 1]),
      largeTeamMember(0, atWork: false),
      largeTeamMember(1, atWork: false),
    ]);

    final told = await asItGoes(
      tester,
      find.byType(TeamStrip),
      read: () => find.byType(StripRow).evaluate().length,
      change: () {
        backend.chats = [largeTeamLead(atWork: false, members: const [])];
        return deliver(tester);
      },
    );

    expect(
      (folds: told.length > 1, rows: told.toSet().join(' | ')),
      (folds: true, rows: '2'),
    );
    expect(find.byType(TeamStrip), findsNothing);
  });
}
