import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/model/pairing.dart';
import 'package:ruddr_flutter/src/phone/pair_with_pc.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/message_images.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:ruddr_flutter/src/theme/theme.dart';
import 'package:ruddr_flutter/src/widgets/popover.dart';
import 'package:ruddr_flutter/src/widgets/system_bars.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/images.dart';
import '../support/motion.dart';
import '../support/pair_with_pc.dart';
import '../support/phone.dart';
import '../support/system.dart';

final _phones = TargetPlatformVariant(const {
  TargetPlatform.android,
  TargetPlatform.iOS,
});

({Brightness? android, Brightness? ios}) get _statusIcons {
  final style = SystemChrome.latestStyle!;
  return (
    android: style.statusBarIconBrightness,
    ios: switch (style.statusBarBrightness) {
      Brightness.light => Brightness.dark,
      Brightness.dark => Brightness.light,
      null => null,
    },
  );
}

const _darkIcons = (android: Brightness.dark, ios: Brightness.dark);
const _lightIcons = (android: Brightness.light, ios: Brightness.light);

/// A phone with room for the time and battery at the top and gestures below.
void _withBars(WidgetTester tester) {
  setPhoneDrawingSize(tester);
  const bars = FakeViewPadding(top: 44, bottom: 30);
  tester.view.padding = bars;
  tester.view.viewPadding = bars;
}

Future<void> _showPairing(WidgetTester tester, Brightness theme) async {
  _withBars(tester);
  setSystemBrightness(tester, theme);
  await showPairingPhone(
    tester,
    FakeBackend()
      ..pairing.value = AppPairing.unpaired
      ..pairedToken = null,
    scanner: StillScanner(),
  );
}

void main() {
  testWidgets('Given Home open in the system’s light theme, '
      'when the system turns dark, '
      'then the time and battery turn light while the app stays open.', (
    tester,
  ) async {
    _withBars(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));
    final before = _statusIcons;

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.dark;
    await tester.pump();
    await tester.pump(motionLimit);

    expect((before, _statusIcons), (_darkIcons, _lightIcons));
  }, variant: _phones);

  testWidgets(
    'Given Pair with your PC in the light theme, '
    'when Scan the code opens and Back returns to pairing, '
    'then the time and battery turn light over Scan and dark again over pairing.',
    (tester) async {
      await _showPairing(tester, Brightness.light);
      final before = _statusIcons;

      await tapAndSlide(tester, find.text('Scan the code'));
      final scanning = _statusIcons;
      final scanShows = find.byType(ScanScreen).evaluate().length;
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(scanShows, 1);
      expect(find.byType(PairWithPcScreen).hitTestable(), findsOneWidget);
      expect(
        (before, scanning, _statusIcons),
        (_darkIcons, _lightIcons, _darkIcons),
      );
    },
    variant: _phones,
  );

  testWidgets('Given Pair with your PC in the dark theme, '
      'when Scan the code opens, '
      'then the time and battery stay light.', (tester) async {
    await _showPairing(tester, Brightness.dark);
    final before = _statusIcons;

    await tapAndSlide(tester, find.text('Scan the code'));

    expect(find.byType(ScanScreen).hitTestable(), findsOneWidget);
    expect((before, _statusIcons), (_lightIcons, _lightIcons));
  });

  testWidgets('Given the light theme, '
      'when a page paints its own dark ground under the status bar, '
      'then the time and battery are light.', (tester) async {
    _withBars(tester);

    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.light,
        builder: (context, child) => SystemBars(child: child!),
        home: const BetweenBars(ground: Colors.black, child: SizedBox.expand()),
      ),
    );

    expect(_statusIcons, _lightIcons);
  });

  testWidgets(
    'Given a light page and a sheet whose scrim darkens it enough for light icons, '
    'when the sheet opens and closes, '
    'then the time and battery turn light for the dimmed page and dark again after dismissal.',
    (tester) async {
      _withBars(tester);
      const control = ValueKey('Open sheet');
      const panel = ValueKey('Sheet');
      await tester.pumpWidget(
        MaterialApp(
          theme: AppTheme.light.copyWith(
            extensions: [
              Palette.light.copyWith(
                scrim: Colors.black.withValues(alpha: .75),
              ),
            ],
          ),
          builder: (context, child) => SystemBars(child: child!),
          home: BetweenBars(
            child: Center(
              child: Popover(
                anchor: (context, open) => GestureDetector(
                  key: control,
                  behavior: HitTestBehavior.opaque,
                  onTap: open,
                  child: const SizedBox.square(dimension: 48),
                ),
                panel: (context, close) => const MenuPanel(
                  key: panel,
                  children: [SizedBox(height: 64)],
                ),
              ),
            ),
          ),
        ),
      );
      final before = _statusIcons;

      await tester.tap(find.byKey(control));
      await settle(tester);
      final whileOpen = _statusIcons;
      final sheetShows = find.byKey(panel).evaluate().length;
      await tester.binding.handlePopRoute();
      await settle(tester);

      expect(sheetShows, 1);
      expect(find.byKey(panel), findsNothing);
      expect(
        (before, whileOpen, _statusIcons),
        (_darkIcons, _lightIcons, _darkIcons),
      );
    },
  );

  testWidgets(
    'Given a tall screenshot in a chat in the light theme, '
    'when the screenshot opens whole, '
    'then it fits between the bars over the light scrim with dark status icons (A590 round 1).',
    (tester) async {
      _withBars(tester);
      setSystemBrightness(tester, Brightness.light);
      final bytes = searchScreen(width: 320, height: 960);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThreadWithShot},
          images: {(ChatState.search.id, ChatState.searchShotId): bytes},
        ),
      );
      await tester.tap(find.widgetWithText(ChatRow, 'Search · Larch'));
      await settle(tester);
      final thumbnail = imageOf(bytes, within: find.byType(ThreadView));
      final from = tester.getRect(thumbnail);
      final before = _statusIcons;
      final picture = imageOf(bytes, within: find.byType(WholeImage));

      await tester.tap(thumbnail);
      await tester.pump();
      final start = tester.getRect(picture);
      await tester.pump(midMotion);
      final growing = tester.getRect(picture);
      await tester.pump(motionLimit);
      final whole = tester.getRect(picture);

      expect(start, rectMoreOrLessEquals(from));
      expect(growing.height, inExclusiveRange(from.height, whole.height));
      expect(whole.top, moreOrLessEquals(tester.view.viewPadding.top));
      expect(
        whole.bottom,
        moreOrLessEquals(
          tester.view.physicalSize.height - tester.view.viewPadding.bottom,
        ),
      );
      final scrim = tester
          .widget<AnimatedModalBarrier>(find.byType(AnimatedModalBarrier))
          .color
          .value;
      expect(scrim, Palette.light.scrim);
      expect((before, _statusIcons), (_darkIcons, _darkIcons));
    },
    variant: _phones,
  );
}
