import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat_on.dart';
import 'package:ruddr_flutter/src/phone/code_screen.dart';
import 'package:ruddr_flutter/src/shell/decisions_state.dart' show PanelKind;
import 'package:ruddr_flutter/src/shell/project_work.dart' show CodeShows;
import 'package:ruddr_flutter/src/widgets/chips.dart' show Tabs;

import '../shell/chat_doors_test.dart' show doorRead;
import '../support/chat_on.dart';
import '../support/pages.dart' show letPageSettle;
import '../support/phone.dart';
import '../support/semantics.dart';

// On the phone, a chat's Code door says how its chat's pull request goes, in the
// chat's second row, and a tap opens Code, with no list under it (A801; review.md,
// *The door says how its chat's pull request goes*).

void main() {
  readsSemantics();

  group(
    'Given Chart depths on the phone, on a draft with 31 of its 48 checks done,',
    () {
      late FakeBackend backend;

      setUp(() => backend = ChartDepths.backend());

      testWidgets("when it shows, "
          "then its Code door wears the draft's ring, and says how it goes.", (
        tester,
      ) async {
        await startOnChat(tester, backend, window: phoneDrawing);

        expect(ringOn(tester, theCodeDoor), (passed: 31, failed: 0, toGo: 17));
        expect(
          doorRead(tester, PanelKind.code).label,
          'Code. #490: Draft · 31 of 48 checks done',
        );
      });

      testWidgets('when its Code door is tapped, '
          "then the chat's Code comes over it.", (tester) async {
        await startOnChat(tester, backend, window: phoneDrawing);

        await tester.tap(theCodeDoor);
        await letPageSettle(tester);

        expect(find.byType(ChatCodeScreen), findsOneWidget);
      });

      testWidgets('when its Code door is held, '
          'then no list opens under it.', (tester) async {
        await startOnChat(tester, backend, window: phoneDrawing);

        await tester.longPress(theCodeDoor);
        await letPageSettle(tester);

        expect(onFrame, findsNothing);
      });

      testWidgets('when its draft merges, '
          'then the door has no ring, in the place it had.', (tester) async {
        await startOnChat(tester, backend, window: phoneDrawing);
        final stood = tester.getRect(theCodeDoor);

        backend.tellOn(ChartDepths.chat.id, ChatOn(issues: [ChartDepths.feet]));
        await letPageSettle(tester);

        expect(ringOn(tester, theCodeDoor), isNull);
        expect(tester.getRect(theCodeDoor), stood);
      });
    },
  );

  testWidgets(
    'Given a chat on an issue its agent opened, with no work, on the phone, '
    'when it shows, '
    'then its second row has the Code door, which says that issue.',
    (tester) async {
      await startOnChat(
        tester,
        ChartDepths.backend(on: ChatOn(issues: [ChartDepths.feet])),
        window: phoneDrawing,
      );

      expect(
        doorRead(tester, PanelKind.code).label,
        'Code. Issue #497: with Old charts',
      );
    },
  );

  testWidgets(
    "Given a chat in no project on the phone, on harbor's #498, which its agent opened, "
    'when its Code door is tapped, '
    'then its Code lists that issue, with no switch to files over it.',
    (tester) async {
      await startOnChat(
        tester,
        ChartDepths.backend(
          on: ChatOn.nothing,
          others: {
            ChartDepths.fares.id: ChatOn(
              issues: [
                ChartDepths.issue(
                  498,
                  'A fare is charged twice at the pier',
                  openedHere: true,
                ),
              ],
            ),
          },
        ),
        chat: ChartDepths.fares,
        window: phoneDrawing,
      );

      await tester.tap(theCodeDoor);
      await letPageSettle(tester);

      expect(
        (
          lists: find
              .descendant(
                of: find.byType(ChatCodeScreen),
                matching: find.textContaining(
                  'A fare is charged twice at the pier',
                  findRichText: true,
                ),
              )
              .evaluate()
              .length,
          switches: find.byType(Tabs<CodeShows>).evaluate().length,
        ),
        (lists: 1, switches: 0),
      );
    },
  );
}
