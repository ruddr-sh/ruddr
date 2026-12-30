import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/message_text.dart' show MessageLine;
import 'package:ruddr_flutter/src/shell/state_panel.dart';
import 'package:ruddr_flutter/src/shell/team.dart' show TeamAvatars;

import '../support/app.dart' show deliver;
import '../support/motion.dart';
import '../support/selection.dart' show paragraphOf;
import '../support/state_own_words.dart' show tellSyncV2;
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import 'state_today_test.dart' show openToday;

// A row of a chat's state keeps no room for what it hasn't got, and its time
// and its ✓ stay in their columns; the time over the plan stands whole, or
// not at all (state.md, *One list, for a chat with no team*, *Today and
// Next*; L743). On the phone it's in ../phone/state_today_test.dart.

/// Sync v2 with no team, its state [blocks].
FakeBackend aloneWith(List<StateBlock> blocks) => StatePage.backend(
  chats: StatePage.alone,
  state: StateView(
    blocks: [StatePage.headline, ...blocks],
    seenAt: StatePage.at(16, 30),
  ),
);

/// The item [title], done at 17:30 and new to you, with [members] on it.
StateBlock doneItem(String title, {List<Member> members = const []}) {
  final line = StatePage.line(
    1,
    17,
    30,
    'Merged to main once its two reviewers had passed it, with the '
    'migration it needs and a test that fails without it',
  );
  return StateBlock(
    id: title,
    title: title,
    members: members,
    lines: [line],
    changedAt: line.at,
    droppedAt: line.at,
    news: StateNews(finished: true, lines: [line]),
  );
}

final reviewer = Member(chat: StatePage.reviewer.id, name: 'reviewer');
final implementer = Member(chat: StatePage.implementer.id, name: 'implementer');

/// Where the time 17:30 stands on the row of the item titled [title].
Rect timeOf(WidgetTester tester, String title) => tester.getRect(
  find.descendant(of: blockRow(title), matching: find.text('17:30')),
);

/// Where the line of the item titled [title] ends on its row.
double lineEndOf(WidgetTester tester, String title) => tester
    .getRect(
      find.descendant(
        of: blockRow(title),
        matching: find.byWidgetPredicate(
          (widget) =>
              widget is MessageLine && widget.text.startsWith('Merged to main'),
        ),
      ),
    )
    .right;

/// How many faces the row of the item titled [title] shows.
int facesOn(WidgetTester tester, String title) => tester
    .widgetList<TeamAvatars>(
      find.descendant(of: blockRow(title), matching: find.byType(TeamAvatars)),
    )
    .fold(0, (count, faces) => count + faces.members.length);

void main() {
  group("Given Sync v2 coming back with its team's units at 18:51,", () {
    late FakeBackend backend;

    setUp(() => backend = StatePage.backend(state: StatePage.today));

    testWidgets('when its state opens in a window 1280 wide, '
        'then the time over its plan is now 18:51.', (tester) async {
      await openToday(tester, backend, window: const Size(1280, 800));

      expect(timeOverPlan(tester, '18:51'), 'now 18:51');
    });

    testWidgets('when its state opens in a window 840 wide, '
        'then the time over its plan is 18:51.', (tester) async {
      await openToday(tester, backend, window: const Size(840, 800));

      expect(timeOverPlan(tester, '18:51'), '18:51');
    });

    testWidgets('when its state opens in a window 700 wide, '
        'then no time shows over its plan.', (tester) async {
      await openToday(tester, backend, window: const Size(700, 800));

      expect(timeOverPlan(tester, '18:51'), isNull);
    });
  });

  testWidgets(
    "Given a chat 415 wide whose state has an item done, its name 24 letters long, with no one on it, "
    'when its state opens, '
    'then its name reads whole.',
    (tester) async {
      const title = 'Crash on an empty ledger';
      await showStatePage(
        tester,
        aloneWith([doneItem(title)]),
        StatePage.syncV2.id,
        window: const Size(755, 800),
      );

      await openState(tester);

      expect(
        (
          wide: tester.getSize(find.byType(StatePanel)).width.round(),
          letters: title.length,
          cut: paragraphOf(tester, inState(find.text(title))).didExceedMaxLines,
        ),
        (wide: 415, letters: 24, cut: false),
      );
    },
  );

  group(
    'Given a state with Retry backoff, two members on it, over Clock skew guard, with no one on it,',
    () {
      late FakeBackend backend;

      setUp(
        () => backend = aloneWith([
          doneItem('Retry backoff', members: [reviewer, implementer]),
          doneItem('Clock skew guard'),
        ]),
      );

      testWidgets('when it opens, '
          'then their times stand in one column.', (tester) async {
        await showStatePage(tester, backend, StatePage.syncV2.id);

        await openState(tester);

        final withFaces = timeOf(tester, 'Retry backoff');
        final without = timeOf(tester, 'Clock skew guard');
        expect(
          (left: without.left, right: without.right),
          (left: withFaces.left, right: withFaces.right),
        );
      });

      testWidgets(
        'when it opens, '
        "then Clock skew guard's line runs on over the room that Retry backoff's faces take.",
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);

          await openState(tester);

          expect(
            (
              faces: (
                facesOn(tester, 'Retry backoff'),
                facesOn(tester, 'Clock skew guard'),
              ),
              further:
                  lineEndOf(tester, 'Clock skew guard') >
                  tester
                      .getRect(
                        find.descendant(
                          of: blockRow('Retry backoff'),
                          matching: find.byType(TeamAvatars),
                        ),
                      )
                      .left,
            ),
            (faces: (2, 0), further: true),
          );
        },
      );

      testWidgets(
        'when both leave Retry backoff and half a motion passes, '
        "then its line is on its way over their room, neither short of it nor at its end.",
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);
          await openState(tester);
          final short = lineEndOf(tester, 'Retry backoff');
          final long = lineEndOf(tester, 'Clock skew guard');

          backend.tellState(
            StatePage.syncV2.id,
            aloneWith([
              doneItem('Retry backoff'),
              doneItem('Clock skew guard'),
            ]).stateOf(StatePage.syncV2.id),
          );
          await deliver(tester);
          await tester.pump(midMotion);

          expect(
            lineEndOf(tester, 'Retry backoff'),
            inExclusiveRange(short, long),
          );
        },
      );

      testWidgets(
        'when both leave Retry backoff, '
        "then its line ends where Clock skew guard's does within motion.md's limit.",
        (tester) async {
          await showStatePage(tester, backend, StatePage.syncV2.id);
          await openState(tester);

          await tellSyncV2(
            tester,
            backend,
            aloneWith([
              doneItem('Retry backoff'),
              doneItem('Clock skew guard'),
            ]).stateOf(StatePage.syncV2.id),
          );

          expect(
            lineEndOf(tester, 'Retry backoff'),
            lineEndOf(tester, 'Clock skew guard'),
          );
        },
      );
    },
  );
}
