import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/material.dart';

import '../support/captures.dart';

void main() {
  group('Given the token sheet,', () {
    testWidgets('when it is captured in the light theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.light,
          home: const TokenSheet(),
        ),
      );

      final size = await captureWindow(tester, 'tokens.light');

      expect(size, desktopDrawing);
    });

    testWidgets('when it is captured in the dark theme, '
        'then the capture is the size of a desktop drawing.', (tester) async {
      setDesktopDrawingSize(tester);
      await tester.pumpWidget(
        MaterialApp(
          debugShowCheckedModeBanner: false,
          theme: AppTheme.dark,
          home: const TokenSheet(),
        ),
      );

      final size = await captureWindow(tester, 'tokens.dark');

      expect(size, desktopDrawing);
    });
  });
}

/// The theme's tokens on one sheet, in the shell page's own words: the type of
/// a chat's header, a list's section, a row, a bubble, a command, a quote and
/// the screen text; then every colour in app.css's order; then the radii of a
/// control, a card and what floats, and the two shadows.
class TokenSheet extends StatelessWidget {
  const TokenSheet({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final mono = TextStyle(
      fontFamily: Fonts.mono,
      fontSize: FontSizes.s,
      color: palette.ink,
    );
    return ColoredBox(
      color: palette.page,
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  const Text(
                    'Search',
                    style: TextStyle(
                      fontSize: FontSizes.l,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Text(
                    'Larch',
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 16),
              Text(
                'NEEDS YOU',
                style: TextStyle(
                  fontSize: FontSizes.xs,
                  fontWeight: FontWeight.w600,
                  letterSpacing: .08 * FontSizes.xs,
                  color: palette.ink3,
                ),
              ),
              const SizedBox(height: 12),
              Text.rich(
                TextSpan(
                  text: 'Retry fix',
                  style: const TextStyle(fontWeight: FontWeight.w500),
                  children: [
                    TextSpan(
                      text: ' · pebble_sync',
                      style: TextStyle(
                        fontWeight: FontWeight.w400,
                        color: palette.ink3,
                      ),
                    ),
                  ],
                ),
              ),
              Text(
                'The push needs your OK, since it goes to a PR branch.',
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.surface,
                  borderRadius: const BorderRadius.only(
                    topLeft: Radius.circular(14),
                    topRight: Radius.circular(14),
                    bottomRight: Radius.circular(14),
                    bottomLeft: Radius.circular(4),
                  ),
                ),
                child: const Padding(
                  padding: EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                  child: Text(
                    'Two layouts are ready, captured at both widths in light and dark.',
                    style: TextStyle(height: 1.5),
                  ),
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'git push origin fix/sync-retry',
                style: mono.copyWith(fontWeight: FontWeight.w500),
              ),
              const SizedBox(height: 12),
              Text(
                '“Two layouts, phone and desktop widths, light and dark.”',
                style: TextStyle(
                  fontFamily: Fonts.read,
                  fontStyle: FontStyle.italic,
                  fontSize: FontSizes.s,
                  height: 1.3,
                  color: palette.ink3,
                ),
              ),
              const SizedBox(height: 16),
              DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.screenBg,
                  borderRadius: BorderRadius.circular(Radii.card),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 16,
                    vertical: 14,
                  ),
                  child: Text.rich(
                    TextSpan(
                      text: 'Do you want to proceed?\n  1. ',
                      children: [
                        TextSpan(
                          text: 'Yes',
                          style: TextStyle(color: palette.screenHi),
                        ),
                      ],
                    ),
                    style: mono.copyWith(color: palette.screenInk),
                  ),
                ),
              ),
              const SizedBox(height: 32),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  for (final colour in [
                    palette.page,
                    palette.surface,
                    palette.hover,
                    palette.hoverRaised,
                    palette.well,
                    palette.line,
                    palette.line2,
                    palette.ink,
                    palette.ink2,
                    palette.ink3,
                    palette.ink4,
                    palette.accent,
                    palette.onAccent,
                    palette.accentSoft,
                    palette.flash,
                    palette.negative,
                    palette.onNegative,
                    palette.negativeSoft,
                    palette.positive,
                    palette.positiveSoft,
                    palette.levelOk,
                    palette.levelWarn,
                    palette.levelBad,
                    palette.kind1,
                    palette.kind2,
                    palette.kind3,
                    palette.kind4,
                    palette.me,
                    palette.scrim,
                    palette.knob,
                    palette.screenBg,
                    palette.screenInk,
                    palette.screenDim,
                    palette.screenHi,
                    palette.screenSel,
                  ])
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: colour,
                        border: Border.all(color: palette.line2),
                        // The kit's --r-control, a 28-tall control's.
                        borderRadius: BorderRadius.circular(Radii.control(28)),
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 32),
              Row(
                children: [
                  for (final (radius, shadow) in [
                    (Radii.control(28), null),
                    (Radii.card, null),
                    (Radii.float, palette.shadow1),
                    (Radii.float, palette.shadow2),
                  ]) ...[
                    Container(
                      width: 96,
                      height: 56,
                      decoration: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(radius),
                        boxShadow: shadow,
                      ),
                    ),
                    const SizedBox(width: 32),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}
