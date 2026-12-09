import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/fold.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../fidelity/providers_any_agent_test.dart' show usageBackend;
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart' show setWindowSize;

// The status bar's right end, from New note to Pause all, always stands
// whole at its right, and its left end takes the room before it: the
// agents that fit stand whole, in their order, and the rest fold away
// whole, the last first, Providers' button counting them after those that
// stay (L365; the owner, 2026-12-07, n40).

/// The fold Antigravity's figure stands in on the bar, as wide as it shows.
Finder get antigravityOnBar =>
    find.ancestor(of: barFigure(antigravityMark), matching: find.byType(Fold));

void main() {
  group(
    "Given design page 28's four agents with every window on the status bar, in a window 1280 by 800,",
    () {
      testWidgets('when it shows, '
          'then New note and Pause all stand whole inside the bar (L365).', (
        tester,
      ) async {
        await showDesktop(
          tester,
          usageBackend(UsageDrawn.withGemini),
          window: const Size(1280, 800),
        );
        await settle(tester);

        final note = tester.getRect(barFigure(Glyphs.note));
        final pause = tester.getRect(onBar(find.text('Pause all')));
        expect(
          (note: note.left >= 0, pause: pause.right <= 1280),
          (note: true, pause: true),
        );
      });

      testWidgets(
        'when it shows, '
        "then Antigravity's figure is folded, and Providers' button counts 2 agents before New note (L365).",
        (tester) async {
          await showDesktop(
            tester,
            usageBackend(UsageDrawn.withGemini),
            window: const Size(1280, 800),
          );
          await settle(tester);

          expect(
            (
              antigravity: barFigure(antigravityMark).evaluate().length,
              door: barText('2').evaluate().length,
              beforeNote:
                  tester.getRect(barText('2')).right <
                  tester.getRect(barFigure(Glyphs.note)).left,
            ),
            (antigravity: 0, door: 1, beforeNote: true),
          );
        },
      );
    },
  );

  testWidgets(
    "Given design page 28's four agents with every window on the status bar, in a window 1920 by 1080, "
    'when it shows, '
    "then Antigravity's figure stands, and Providers' button doesn't (L365).",
    (tester) async {
      await showDesktop(
        tester,
        usageBackend(UsageDrawn.withGemini),
        window: const Size(1920, 1080),
      );
      await settle(tester);

      expect(
        (
          antigravity: barFigure(antigravityMark).evaluate().length,
          door: barFigure(Glyphs.limit).evaluate().length,
        ),
        (antigravity: 1, door: 0),
      );
    },
  );

  testWidgets(
    "Given design page 28's four agents with every window on the status bar, in a window 1920 by 1080, "
    'when the window narrows to 1280 by 800, '
    "then Antigravity's figure starts folding away in place, narrower than it stood (L365).",
    (tester) async {
      await showDesktop(
        tester,
        usageBackend(UsageDrawn.withGemini),
        window: const Size(1920, 1080),
      );
      await settle(tester);
      final stood = tester.getSize(antigravityOnBar).width;

      setWindowSize(tester, const Size(1280, 800));
      await tester.pump();
      await tester.pump(midMotion);
      final folding = tester.getSize(antigravityOnBar).width;

      expect(folding, inExclusiveRange(0, stood));
    },
  );
}
