import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/state.dart';
import 'package:ruddr_flutter/src/shell/state_panel.dart';

import '../support/captures.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// A team's chat with no units yet, its state open (A288; design page 47's
// panel, which draws no empty team), at the panel's width, for the
// coordinator's comparison with the page.

/// Sync v2's state with no units, its headline, Installed, Released and CI
/// on main.
final noUnits = StateView(
  blocks: [
    StatePage.headline,
    StatePage.installed,
    StatePage.released,
    StatePage.ci,
  ],
);

void main() {
  testWidgets(
    'Given Sync v2 coordinating its team with no units yet, its state open, in the light theme, '
    'when its panel is captured, '
    'then the capture is as wide as the panel.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showStatePage(
        tester,
        StatePage.backend(state: noUnits),
        StatePage.syncV2.id,
      );
      await openState(tester);

      final size = await captureElement(
        tester,
        find.byType(StatePanel),
        'state-team-empty.light',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(find.byType(StatePanel)).width *
              tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );

  testWidgets(
    'Given Sync v2 coordinating its team with no units yet, its state open, in the dark theme, '
    'when its panel is captured, '
    'then the capture is as wide as the panel.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showStatePage(
        tester,
        StatePage.backend(state: noUnits),
        StatePage.syncV2.id,
      );
      await openState(tester);

      final size = await captureElement(
        tester,
        find.byType(StatePanel),
        'state-team-empty.dark',
      );

      expect(
        size.width,
        closeTo(
          tester.getRect(find.byType(StatePanel)).width *
              tester.view.devicePixelRatio,
          1,
        ),
      );
    },
  );
}
