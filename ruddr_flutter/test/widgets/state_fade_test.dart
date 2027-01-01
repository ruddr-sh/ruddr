import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/shell/margin.dart' show CardGround;
import 'package:ruddr_flutter/src/theme/motion.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/buttons.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/state_fade.dart';

import '../support/app.dart' show mouseIn;
import '../support/buttons.dart';
import '../support/motion.dart';
import '../support/system.dart';

// A control's small change of state, its hover or its choice, eases over a
// change of state's time on the one curve, and takes one frame under
// reduced motion (motion.md). It draws in the theme of each frame, and a
// finger's hold is followed at once (A316).

/// [child] amid the page, in the app's light theme, or its dark one while
/// the system's is, turning at once, in the app's provider scope, where a
/// tip reads whether it runs on the phone.
Widget onPage(Widget child) => ProviderScope(
  child: MaterialApp(
    theme: AppTheme.light,
    darkTheme: AppTheme.dark,
    themeAnimationDuration: Duration.zero,
    home: Scaffold(body: Center(child: child)),
  ),
);

/// The one icon button on the page.
Finder get ghost => find.byType(IconButtonGhost);

/// The ink of the icon button's icon.
Color? iconInkOf(WidgetTester tester) => tester
    .widget<Glyph>(find.descendant(of: ghost, matching: find.byType(Glyph)))
    .color;

/// A fade of [on] on the page, held [at] a part of the way by a finger
/// while given, drawn as how far on it stands: a box's opacity.
Widget fadeOf({required bool on, double? at}) => onPage(
  StateFade(
    on: on,
    at: at,
    builder: (context, t, _) =>
        Opacity(opacity: t, child: const SizedBox.square(dimension: 24)),
  ),
);

/// How far on the fade on the page stands.
double fadeOn(WidgetTester tester) => tester
    .widget<Opacity>(
      find.descendant(
        of: find.byType(StateFade),
        matching: find.byType(Opacity),
      ),
    )
    .opacity;

/// A card's ground on the page, [focused] and [raised] as given.
Widget cardOf({required bool focused, required bool raised}) => onPage(
  CardGround(
    focused: focused,
    raised: raised,
    child: const SizedBox.square(dimension: 48),
  ),
);

/// The ground the card on the page is drawn on.
BoxDecoration cardGroundOf(WidgetTester tester) =>
    tester
            .widget<Container>(
              find.descendant(
                of: find.byType(CardGround),
                matching: find.byType(Container),
              ),
            )
            .decoration!
        as BoxDecoration;

/// The colour of the card's line.
Color cardLineOf(WidgetTester tester) =>
    (cardGroundOf(tester).border! as Border).top.color;

/// How far the card's shadow has come in, from none to the raised card's
/// whole.
double cardShadowOf(WidgetTester tester) {
  final whole = paletteOf(tester, find.byType(CardGround)).shadow2.first;
  final shadow = cardGroundOf(tester).boxShadow!;
  return shadow.isEmpty ? 0 : shadow.first.blurRadius / whole.blurRadius;
}

void main() {
  testWidgets(
    'Given an icon button at rest, '
    'when the mouse comes onto it, '
    "then from the next frame its hover's ground comes in a step at each frame until it stands whole (motion.md).",
    (tester) async {
      await tester.pumpWidget(
        onPage(
          IconButtonGhost(glyph: Glyphs.pin, label: 'Pin', onPressed: () {}),
        ),
      );
      final mouse = await mouseIn(tester);

      await mouse.moveTo(tester.getCenter(ghost));
      await tester.pump();
      final onto = ghostGroundOf(tester, ghost);
      final frames = await eachFrame(
        tester,
        motionLimit,
        () => ghostGroundOf(tester, ghost),
      );

      expect([onto, ...frames], stepsEachFrameTo(1));
      expect(frames.last, 1);
    },
  );

  testWidgets('Given an icon button at rest under reduced motion, '
      'when the mouse comes onto it, '
      "then its hover's ground stands whole at the next frame (motion.md).", (
    tester,
  ) async {
    setReducedMotion(tester);
    await tester.pumpWidget(
      onPage(
        IconButtonGhost(glyph: Glyphs.pin, label: 'Pin', onPressed: () {}),
      ),
    );
    final mouse = await mouseIn(tester);

    await mouse.moveTo(tester.getCenter(ghost));
    await tester.pump();

    expect(ghostGroundOf(tester, ghost), 1);
  });

  testWidgets(
    'Given a fade off under reduced motion, '
    'when it turns on, '
    'then it stands on at the next frame, nothing of it running (motion.md).',
    (tester) async {
      setReducedMotion(tester);
      await tester.pumpWidget(fadeOf(on: false));

      await tester.pumpWidget(fadeOf(on: true));

      expect(fadeOn(tester), 1);
      expect(moving(tester), isFalse);
    },
  );

  testWidgets(
    "Given an icon button in the light theme, halfway through its hover's ground coming in, "
    'when the system turns dark, '
    "then at the next frame its ground is the dark theme's hover, as far in as it was, between none and whole.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await tester.pumpWidget(
        onPage(
          IconButtonGhost(glyph: Glyphs.pin, label: 'Pin', onPressed: () {}),
        ),
      );
      final mouse = await mouseIn(tester);
      await mouse.moveTo(tester.getCenter(ghost));
      await tester.pump();
      await tester.pump(midMotion);
      final halfway = ghostGroundOf(tester, ghost);

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();

      expect(
        ghostGroundColourOf(tester, ghost).withValues(alpha: 1),
        paletteOf(tester, ghost).hoverRaised.withValues(alpha: 1),
      );
      expect(
        ghostGroundOf(tester, ghost),
        allOf(
          closeTo(halfway, precisionErrorTolerance),
          greaterThan(0),
          lessThan(1),
        ),
      );
    },
  );

  testWidgets(
    'Given an icon button halfway through turning on, '
    "when the mouse comes onto it, and turning on's time runs out, "
    'then its icon, between its inks as the mouse came, stands in the on ink, turning on not started again by the hover.',
    (tester) async {
      final on = ValueNotifier(false);
      addTearDown(on.dispose);
      await tester.pumpWidget(
        onPage(
          ValueListenableBuilder(
            valueListenable: on,
            builder: (context, on, _) => IconButtonGhost(
              glyph: Glyphs.pin,
              label: 'Pin',
              on: on,
              onPressed: () {},
            ),
          ),
        ),
      );
      final mouse = await mouseIn(tester);
      on.value = true;
      await tester.pump();
      await tester.pump(midMotion);

      await mouse.moveTo(tester.getCenter(ghost));
      await tester.pump();
      final asTheMouseCame = iconInkOf(tester);
      await tester.pump(Motion.full.short - midMotion);

      final palette = paletteOf(tester, ghost);
      expect(asTheMouseCame, isNot(anyOf(palette.ink2, palette.ink)));
      expect(iconInkOf(tester), palette.ink);
    },
  );

  testWidgets(
    'Given a card halfway through its focus coming in, '
    "when it is raised, and its focus's time runs out, "
    'then its line, between its lines as it was raised, stands in the focused line, focus not started again by raising.',
    (tester) async {
      await tester.pumpWidget(cardOf(focused: false, raised: false));
      await tester.pumpWidget(cardOf(focused: true, raised: false));
      await tester.pump(midMotion);

      await tester.pumpWidget(cardOf(focused: true, raised: true));
      final asRaised = cardLineOf(tester);
      await tester.pump(Motion.full.short - midMotion);

      final palette = paletteOf(tester, find.byType(CardGround));
      expect(asRaised, isNot(anyOf(palette.line, palette.line2)));
      expect(cardLineOf(tester), palette.line2);
    },
  );

  testWidgets(
    'Given a card halfway through its focus going, '
    "when it is raised, and its focus's time runs out, "
    "then its line is the page's again while its shadow, eased over raising's own time, is between none and whole.",
    (tester) async {
      await tester.pumpWidget(cardOf(focused: true, raised: false));
      await tester.pumpWidget(cardOf(focused: false, raised: false));
      await tester.pump(midMotion);

      await tester.pumpWidget(cardOf(focused: false, raised: true));
      await tester.pump(Motion.full.short - midMotion);

      expect(
        cardLineOf(tester),
        paletteOf(tester, find.byType(CardGround)).line,
      );
      expect(cardShadowOf(tester), allOf(greaterThan(0), lessThan(1)));
    },
  );

  testWidgets('Given a fade off, '
      'when a finger holds it two fifths of the way, '
      'then it stands two fifths on at the next frame.', (tester) async {
    await tester.pumpWidget(fadeOf(on: false));

    await tester.pumpWidget(fadeOf(on: false, at: .4));

    expect(fadeOn(tester), .4);
  });

  testWidgets(
    'Given a fade on, held two fifths of the way by a finger, '
    'when the finger lets go, '
    'then from where the finger left it, it comes on a step at each frame until it stands on.',
    (tester) async {
      await tester.pumpWidget(fadeOf(on: true, at: .4));

      await tester.pumpWidget(fadeOf(on: true));
      final letGo = fadeOn(tester);
      final frames = await eachFrame(tester, motionLimit, () => fadeOn(tester));

      expect(letGo, .4);
      expect([letGo, ...frames], stepsEachFrameTo(1));
    },
  );
}
