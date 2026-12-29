import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/item_left.dart';
import '../support/state_strip.dart';

// An item's history you have open on your phone stays as you read the item,
// done, on your PC (A626; state.md, *One list*).

void main() {
  group('Given S25 under way, its history open on your phone,', () {
    late FakeBackend backend;

    setUp(() => backend = s25UnderWay());

    Future<void> openIt(WidgetTester tester) async {
      await showRound2OnPhone(tester, backend);
      await openState(tester);
      await clickS25(tester);
    }

    testWidgets('when its agent finishes it and you read it on your PC, '
        'then its row and its history stay on your phone.', (tester) async {
      await openIt(tester);

      await agentFinishesS25(tester, backend);
      await otherDeviceReadsS25(tester, backend);

      expect(s25Shows(), (row: 1, history: 1));
    });

    testWidgets(
      'when you read it done on your PC, then close its history on your phone, '
      'then it has left the list.',
      (tester) async {
        await openIt(tester);
        await agentFinishesS25(tester, backend);
        await otherDeviceReadsS25(tester, backend);

        await clickS25(tester);

        expect(s25Shows(), (row: 0, history: 0));
      },
    );
  });
}
