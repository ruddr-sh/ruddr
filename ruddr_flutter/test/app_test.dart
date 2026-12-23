import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/sizes.dart';
import 'package:ruddr_flutter/src/theme/tokens.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/app.dart';
import 'support/captures.dart' show setDesktopDrawingSize;
import 'support/fixtures.dart';
import 'support/motion.dart';
import 'support/phone.dart' show setPhoneDrawingSize;
import 'support/system.dart';

/// The ground the window paints its content on.
Color groundOf(WidgetTester tester) => tester
    .widget<ColoredBox>(
      find
          .descendant(of: find.byType(Shell), matching: find.byType(ColoredBox))
          .first,
    )
    .color;

/// Opens [words] over the app's every screen, as Keys' sheet opens over the
/// window, with no style of their own.
Future<void> openOver(WidgetTester tester, String words) async {
  final over = OverlayEntry(builder: (_) => Center(child: Text(words)));
  addTearDown(
    () => over
      ..remove()
      ..dispose(),
  );
  tester
      .state<NavigatorState>(find.byType(Navigator).first)
      .overlay!
      .insert(over);
  await tester.pump();
}

/// The type [words] are drawn in.
({String? family, double? size, TextDecoration line}) typeOf(
  WidgetTester tester,
  String words,
) {
  final style = tester
      .renderObject<RenderParagraph>(find.text(words))
      .text
      .style!;
  return (
    family: style.fontFamily,
    size: style.fontSize,
    line: style.decoration ?? TextDecoration.none,
  );
}

void main() {
  testWidgets('Given the app open on the desktop, '
      'when words with no style of their own open over its screens, '
      "then they read in the desktop's type, with no line under them.", (
    tester,
  ) async {
    setDesktopDrawingSize(tester);
    await pumpApp(tester);

    await openOver(tester, 'Berth seven is free');

    expect(typeOf(tester, 'Berth seven is free'), (
      family: Fonts.ui,
      size: Sizes.desktop.base,
      line: TextDecoration.none,
    ));
  });

  testWidgets('Given the app open on the phone, '
      'when words with no style of their own open over its screens, '
      "then they read in the phone's type, with no line under them.", (
    tester,
  ) async {
    setPhoneDrawingSize(tester);
    await pumpApp(tester);

    await openOver(tester, 'Berth seven is free');

    expect(typeOf(tester, 'Berth seven is free'), (
      family: Fonts.ui,
      size: Sizes.phone.base,
      line: TextDecoration.none,
    ));
  });

  testWidgets('Given the system is light, '
      'when the app starts, '
      'then the window is on the light ground.', (tester) async {
    setSystemBrightness(tester, Brightness.light);

    await pumpApp(tester);

    expect(groundOf(tester), Palette.light.page);
  });

  testWidgets('Given the system is dark, '
      'when the app starts, '
      'then the window is on the dark ground.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);

    await pumpApp(tester);

    expect(groundOf(tester), Palette.dark.page);
  });

  group('Given the app open in the light theme,', () {
    testWidgets('when the system turns dark, '
        'then the colours start moving toward the dark theme.', (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester);

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      final moving = tester.hasRunningAnimations;
      await tester.pump(midMotion);

      expect(moving, isTrue);
      expect(
        groundOf(tester).computeLuminance(),
        inExclusiveRange(
          Palette.dark.page.computeLuminance(),
          Palette.light.page.computeLuminance(),
        ),
      );
    });

    testWidgets('when the system turns dark, '
        'then the dark theme holds within motion.md\'s limit.', (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester);

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(tester.hasRunningAnimations, isFalse);
      expect(groundOf(tester), Palette.dark.page);
    });
  });

  testWidgets(
    'Given the app open in the light theme, its rail listing chats at rest with their avatars, '
    'when the system turns dark, '
    "then the dark theme holds within motion.md's limit, the avatars' rings too.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      setSystemBrightness(tester, Brightness.dark);
      await tester.pump();
      final moved = await settle(tester);

      expect(moved, lessThanOrEqualTo(motionLimit));
      expect(tester.hasRunningAnimations, isFalse);
    },
  );

  testWidgets('Given reduced motion and the app open in the light theme, '
      'when the system turns dark, '
      'then one frame reaches the dark theme and nothing moves.', (
    tester,
  ) async {
    setReducedMotion(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(tester);

    setSystemBrightness(tester, Brightness.dark);
    await tester.pump();

    expect(tester.hasRunningAnimations, isFalse);
    expect(groundOf(tester), Palette.dark.page);
  });
}
