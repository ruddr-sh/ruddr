import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/state.dart';

import '../support/captures.dart';
import '../support/phone.dart';
import '../support/state_own_words.dart';
import '../support/state_page_fixtures.dart';
import '../support/state_strip.dart';
import '../support/system.dart';

// The strip of a team's chat with no headline yet (L608), with one part and
// with both, for the coordinator's look.

/// One unit under way.
final onePart = StateView(units: [unitAt('A1', UnitStatus.working)]);

/// One unit under way and two next.
final bothParts = StateView(
  units: [
    unitAt('A1', UnitStatus.working),
    unitAt('A2', UnitStatus.queued),
    unitAt('A3', UnitStatus.queued),
  ],
);

void main() {
  Future<Size> desktop(
    WidgetTester tester,
    StateView state,
    Brightness theme,
    String name,
  ) async {
    setSystemBrightness(tester, theme);
    await showStatePage(
      tester,
      StatePage.backend(state: state),
      StatePage.syncV2.id,
    );
    return captureWindow(tester, name);
  }

  Future<Size> phone(
    WidgetTester tester,
    StateView state,
    Brightness theme,
    String name,
  ) async {
    setSystemBrightness(tester, theme);
    await showStatePageOnPhone(
      tester,
      StatePage.backend(state: state),
      StatePage.syncV2.id,
    );
    return captureWindow(tester, name);
  }

  testWidgets(
    'Given a team\'s chat with no headline and one unit under way, in the light theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await desktop(
        tester,
        onePart,
        Brightness.light,
        'strip-own-words.desktop-one.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat with no headline and one unit under way, in the dark theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await desktop(
        tester,
        onePart,
        Brightness.dark,
        'strip-own-words.desktop-one.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat with no headline and one unit under way and two next, in the light theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await desktop(
        tester,
        bothParts,
        Brightness.light,
        'strip-own-words.desktop-both.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat with no headline and one unit under way and two next, in the dark theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await desktop(
        tester,
        bothParts,
        Brightness.dark,
        'strip-own-words.desktop-both.dark',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat on the phone with no headline and one unit under way, in the light theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await phone(
        tester,
        onePart,
        Brightness.light,
        'strip-own-words.phone-one.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat on the phone with no headline and one unit under way, in the dark theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await phone(
        tester,
        onePart,
        Brightness.dark,
        'strip-own-words.phone-one.dark',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat on the phone with no headline and one unit under way and two next, in the light theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await phone(
        tester,
        bothParts,
        Brightness.light,
        'strip-own-words.phone-both.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given a team\'s chat on the phone with no headline and one unit under way and two next, in the dark theme, '
    'when it is captured, '
    'then the capture is the size of its window.',
    (tester) async {
      final size = await phone(
        tester,
        bothParts,
        Brightness.dark,
        'strip-own-words.phone-both.dark',
      );

      expect(size, phoneDrawing);
    },
  );
}
