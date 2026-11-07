import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/shell/chat_area.dart';
import 'package:command_flutter/src/shell/composer.dart';
import 'package:command_flutter/src/shell/rail.dart';
import 'package:command_flutter/src/theme/palette.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// A phone turned sideways, as wide as a Pixel 6 is tall: past the phone's
/// width, so it gets the desktop's frame.
const sideways = Size(914, 411);

/// Android's bars and the camera's cutout on a phone turned sideways: the
/// status bar 24 px tall over the top, the gesture bar 20 px tall under the
/// foot, and the cutout 48 px wide down the left.
const bars = FakeViewPadding(left: 48, top: 24, bottom: 20);

/// Turns the test's phone sideways, with [bars], until the test ends.
void setSideways(WidgetTester tester) {
  setWindowSize(tester, sideways);
  tester.view.padding = bars;
  tester.view.viewPadding = bars;
}

void main() {
  group(
    'Given a phone turned sideways, with its status bar 24 px tall, its gesture bar 20 px tall and its camera\'s cutout 48 px wide down its left,',
    () {
      testWidgets(
        'when the app starts, '
        'then the rail and the chat area lie between the bars, clear of the cutout.',
        (tester) async {
          setSideways(tester);

          await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

          final rail = tester.getRect(find.byType(Rail));
          expect(rail.topLeft, const Offset(48, 24));
          expect(rail.bottom, sideways.height - 20);
          expect(
            tester.getRect(find.byType(ChatArea)),
            Rect.fromLTRB(rail.right, 24, sideways.width, sideways.height - 20),
          );
        },
      );

      testWidgets(
        'when Search\'s chat opens, '
        'then its name lies below the status bar and its composer above the gesture bar.',
        (tester) async {
          setSideways(tester);
          await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

          openChat(tester, ChatState.search.id);
          await settle(tester);

          final name = find.descendant(
            of: find.byType(ChatArea),
            matching: find.text('Search'),
          );
          expect(tester.getRect(name).top, greaterThanOrEqualTo(24));
          expect(
            tester.getRect(find.byType(Composer)).bottom,
            lessThanOrEqualTo(sideways.height - 20),
          );
        },
      );

      testWidgets('when the app starts, '
          'then the page\'s ground runs under the bars and the cutout.', (
        tester,
      ) async {
        setSideways(tester);

        await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

        final page = Palette.of(tester.element(find.byType(Rail))).page;
        final ground = find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == page,
        );
        expect(tester.getRect(ground.first), Offset.zero & sideways);
      });

      testWidgets(
        'when the app starts, '
        'then what the frame holds still knows the bars\' room, for a menu to keep clear of them.',
        (tester) async {
          setSideways(tester);

          await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

          expect(
            MediaQuery.paddingOf(tester.element(find.byType(ChatArea))),
            const EdgeInsets.fromLTRB(48, 24, 0, 20),
          );
        },
      );
    },
  );

  testWidgets(
    'Given a phone turned sideways in the light theme, with Android\'s bars last drawing light icons, '
    'when the app starts, '
    'then the bars draw their icons dark, over the page\'s ground.',
    (tester) async {
      setSideways(tester);
      setSystemBrightness(tester, Brightness.light);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarIconBrightness: Brightness.light,
          systemNavigationBarIconBrightness: Brightness.light,
        ),
      );
      await tester.pump();

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      final style = SystemChrome.latestStyle!;
      expect(
        (
          style.statusBarIconBrightness,
          style.systemNavigationBarIconBrightness,
        ),
        (Brightness.dark, Brightness.dark),
      );
      expect(style.statusBarColor, const Color(0x00000000));
      expect(style.systemNavigationBarColor, Palette.light.page);
    },
  );

  testWidgets(
    'Given a phone turned sideways in the dark theme, with Android\'s bars last drawing dark icons, '
    'when the app starts, '
    'then the bars draw their icons light, over the page\'s ground.',
    (tester) async {
      setSideways(tester);
      setSystemBrightness(tester, Brightness.dark);
      SystemChrome.setSystemUIOverlayStyle(
        const SystemUiOverlayStyle(
          statusBarIconBrightness: Brightness.dark,
          systemNavigationBarIconBrightness: Brightness.dark,
        ),
      );
      await tester.pump();

      await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

      final style = SystemChrome.latestStyle!;
      expect(
        (
          style.statusBarIconBrightness,
          style.systemNavigationBarIconBrightness,
        ),
        (Brightness.light, Brightness.light),
      );
      expect(style.statusBarColor, const Color(0x00000000));
      expect(style.systemNavigationBarColor, Palette.dark.page);
    },
  );

  testWidgets('Given a phone turned sideways in the dark theme, '
      'when the system turns to the light theme, '
      'then Android\'s bars switch to dark icons.', (tester) async {
    setSideways(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

    tester.platformDispatcher.platformBrightnessTestValue = Brightness.light;
    await tester.pumpAndSettle();

    final style = SystemChrome.latestStyle!;
    expect(
      (style.statusBarIconBrightness, style.systemNavigationBarIconBrightness),
      (Brightness.dark, Brightness.dark),
    );
  });
}
