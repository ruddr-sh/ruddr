import 'package:flutter/foundation.dart' show TargetPlatform;
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/phone_decision.dart' show tapAndSettle;
import '../support/semantics.dart';
import '../support/way_back.dart';
import 'phone_line_test.dart'
    show startOnTwoThatNameEachOther, tapItsMention, whereItWasAsked;
import 'quick_backs_test.dart' show quick;
import 'way_back_test.dart' show pickInKestrel;

// Quick taps on ← on an iPhone (A563), which has no Back of its own. By
// itself: the app keeps the platform it first drew on.

void main() {
  readsSemantics();

  testWidgets(
    'Given Retry fix open from Search on an iPhone, Search from Home, '
    'when ← is tapped twice, 120 ms apart, '
    'then Home shows.',
    (tester) async {
      await startOnTwoThatNameEachOther(tester);
      await showChat(tester, ChatState.search.id);
      await tapItsMention(tester);

      await arrowsInARow(tester, 2, apart: quick);

      expect(phoneShows(tester), 'Home');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );

  testWidgets(
    "Given P8 open from kestrel's Decisions on an iPhone, and its chat over it, "
    'when ← is tapped three times, 120 ms apart, '
    'then Home shows.',
    (tester) async {
      await pickInKestrel(tester, DecisionsPage.backend(), 'P8');
      await tapAndSettle(tester, whereItWasAsked);

      await arrowsInARow(tester, 3, apart: quick);

      expect(phoneShows(tester), 'Home');
    },
    variant: TargetPlatformVariant.only(TargetPlatform.iOS),
  );
}
