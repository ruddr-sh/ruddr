import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/item_left.dart';
import '../support/state_strip.dart';

// An item's history you have open on your PC stays as you read the item, done,
// on your phone, which takes it out of the list (A626; state.md, *One list*:
// one a click or a tap opened stays while its history shows, and leaves as it
// closes or the panel does).

void main() {
  group("Given S25 under way, its history open on your PC,", () {
    late FakeBackend backend;

    setUp(() => backend = s25UnderWay());

    Future<void> openIt(WidgetTester tester) async {
      await showRound2(tester, backend);
      await openState(tester);
      await clickS25(tester);
    }

    testWidgets('when its agent finishes it and you read it on your phone, '
        'then its row and its history stay on your PC.', (tester) async {
      await openIt(tester);

      await agentFinishesS25(tester, backend);
      await otherDeviceReadsS25(tester, backend);

      expect(s25Shows(), (row: 1, history: 1));
    });

    testWidgets('when its agent finishes it and you read it on your phone, '
        'then it says how it ended.', (tester) async {
      await openIt(tester);

      await agentFinishesS25(tester, backend);
      await otherDeviceReadsS25(tester, backend);

      expect(
        inState(find.textContaining('Landed with its notes.')),
        findsWidgets,
      );
    });

    testWidgets(
      'when you read it done on your phone, then close its history on your PC, '
      'then it has left the list.',
      (tester) async {
        await openIt(tester);
        await agentFinishesS25(tester, backend);
        await otherDeviceReadsS25(tester, backend);

        await clickS25(tester);

        expect(s25Shows(), (row: 0, history: 0));
      },
    );

    testWidgets(
      'when you read it done on your phone, then close the state on your PC and open it again, '
      'then it has left the list.',
      (tester) async {
        await openIt(tester);
        await agentFinishesS25(tester, backend);
        await otherDeviceReadsS25(tester, backend);

        await openState(tester);
        await openState(tester);

        expect(s25Shows(), (row: 0, history: 0));
      },
    );

    testWidgets(
      'when it was finished and read on your phone while your PC was away, and your PC is back, '
      'then its row and its history stay on your PC.',
      (tester) async {
        await openIt(tester);

        await comesBackWithoutS25(tester, backend);

        expect(s25Shows(), (row: 1, history: 1));
      },
    );
  });

  testWidgets(
    'Given S25 under way, its history opened and closed on your PC, then finished by its agent, '
    'when you click its row again, '
    'then it says how it ended, though the click read it and it left the list.',
    (tester) async {
      final backend = s25UnderWay();
      await showRound2(tester, backend);
      await openState(tester);
      await clickS25(tester);
      await clickS25(tester);
      await agentFinishesS25(tester, backend);

      await clickS25(tester);

      expect(
        inState(find.textContaining('Landed with its notes.')),
        findsWidgets,
      );
    },
  );
}
