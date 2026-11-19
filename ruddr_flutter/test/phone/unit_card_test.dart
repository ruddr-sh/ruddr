import 'package:flutter_test/flutter_test.dart';

import '../shell/unit_card_test.dart'
    show cardsAround, lastWords, showsLastWords, withCardsAround;
import '../support/state_strip.dart';
import 'state_today_test.dart' show openTodayOnPhone;

// A unit's sheet on the phone (state.md, *A rest on a bar or a block*;
// L166): a tap on a unit's block opens its card as the phone's sheet, its
// title whole, as on the desktop.

void main() {
  testWidgets(
    "Given Sync v2 with A110 up next in the implementer's order, upright on the phone, its state open, "
    'when you tap its block, '
    'then its sheet shows its title whole, to its last words, "$lastWords".',
    (tester) async {
      await openTodayOnPhone(tester, withCardsAround());

      await tapAndLetEnd(tester, nextBlockOf(cardsAround.title));

      expect(showsLastWords(tester, cardsAround.title, lastWords), isTrue);
    },
  );
}
