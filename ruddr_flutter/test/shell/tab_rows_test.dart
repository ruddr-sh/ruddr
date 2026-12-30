import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/live_terminal.dart' show ChatTerminal;
import 'package:ruddr_flutter/src/widgets/side_roll.dart';

import '../support/app.dart' show turnWheel;
import '../support/chat_terminals.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/review_tests_fixtures.dart';
import '../support/review_tests_view.dart';
import '../support/semantics.dart';
import '../widgets/quiet_scrollbar_test.dart' show bandOf;

// A row of tabs wider than its room (A773; wide/p1 A; scroll.md, *What's wider
// than its room*): it has no bar, a fade says there's more, and the wheel or a
// finger rolls it from its start.

/// How the row in [within] stands: whether it has a bar, which of its sides
/// fade, and how far it's rolled from its start.
({int bars, bool left, bool right, double rolled}) _rowIn(
  WidgetTester tester,
  Finder within,
) {
  final row = find.descendant(of: within, matching: find.byType(SideRoll));
  final fades = tester.widget<EdgeFades>(
    find.descendant(of: row, matching: find.byType(EdgeFades)),
  );
  return (
    bars: bandOf(row).evaluate().length,
    left: fades.left > 0,
    right: fades.right > 0,
    rolled: tester
        .state<ScrollableState>(
          find.descendant(of: row, matching: find.byType(Scrollable)),
        )
        .position
        .pixels,
  );
}

void main() {
  readsSemantics();

  group(
    'Given Search with eight terminals of yours on the desktop, their tabs wider than the side panel,',
    () {
      late FakeBackend backend;

      setUp(() {
        backend = FakeBackend(chats: ChatState.chats);
        for (var n = 1; n <= 8; n++) {
          backend.addChatTerminal(
            ChatTerminal(
              address: 't-$n',
              chat: ChatState.search.id,
              name: 'flutter run $n',
              startedAt: DateTime(2026, 12, 7, 13, 50 + n),
            ),
          );
        }
      });

      Future<void> open(WidgetTester tester) async {
        await startOnTerminals(tester, backend, chat: ChatState.search.id);
        await openTerminals(tester);
      }

      testWidgets(
        'when they open, '
        'then they stand at their start with no bar, fading on their right alone (wide/p1 A).',
        (tester) async {
          await open(tester);

          expect(_rowIn(tester, terminalTabs), (
            bars: 0,
            left: false,
            right: true,
            rolled: 0.0,
          ));
        },
      );

      testWidgets('when they open and the wheel turns down over them, '
          'then they roll to the left, fading there too (wide/p1 A).', (
        tester,
      ) async {
        await open(tester);

        await turnWheel(tester, tester.getCenter(terminalTabs), 60);
        await settle(tester);

        final row = _rowIn(tester, terminalTabs);
        expect(
          (rolled: row.rolled > 0, left: row.left),
          (rolled: true, left: true),
        );
      });
    },
  );

  group(
    'Given a review whose tests add six and reword one, on the phone, 412 wide, the filters of its Tests wider than it,',
    () {
      late FakeBackend backend;

      setUp(() => backend = TestsPage.backend());

      testWidgets(
        "when its list's Tests row is tapped, "
        'then the filters stand at their start with no bar, fading on their right alone (wide/p1 A).',
        (tester) async {
          await openTestsOnPhone(tester, backend);

          expect(_rowIn(tester, testsView), (
            bars: 0,
            left: false,
            right: true,
            rolled: 0.0,
          ));
        },
      );

      testWidgets(
        "when its list's Tests row is tapped, and a finger drags the filters to the left, "
        'then they roll with it (wide/p1 A).',
        (tester) async {
          await openTestsOnPhone(tester, backend);

          await tester.drag(
            find.descendant(of: testsView, matching: find.byType(SideRoll)),
            const Offset(-80, 0),
          );
          await settle(tester);

          expect(_rowIn(tester, testsView).rolled, greaterThan(0));
        },
      );
    },
  );
}
