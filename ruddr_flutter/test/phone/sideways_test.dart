import 'dart:math' as math;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/shell/chat_area.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show statusBar;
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

/// Brings Android's keyboard up [height] px tall over the screen's foot, or
/// puts it down with none. As Android tells it, the gesture bar under it
/// keeps only the room the keyboard leaves of it.
void setKeyboard(WidgetTester tester, double height) {
  tester.view.viewInsets = FakeViewPadding(bottom: height);
  tester.view.padding = FakeViewPadding(
    left: tester.view.viewPadding.left,
    top: tester.view.viewPadding.top,
    right: tester.view.viewPadding.right,
    bottom: math.max(0, tester.view.viewPadding.bottom - height),
  );
}

/// Search's agent's reply, which ends its thread.
final reply = messageOf(ChatState.searchReply);

void main() {
  testWidgets(
    'Given Search\'s chat at the thread\'s foot above a 200 px keyboard on a sideways phone, '
    'when the keyboard closes, '
    'then the reply keeps its place above the composer as the frame comes back to rest on the status bar.',
    (tester) async {
      setSideways(tester);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);
      setKeyboard(tester, 200);
      await tester.pump();
      final composer = find.byType(Composer);
      final raisedFoot = tester.getRect(reply).bottom;
      final gap = tester.getRect(composer).top - raisedFoot;

      setKeyboard(tester, 0);
      await tester.pump();
      final foot = tester.getRect(reply).bottom;
      final thread = tester.getRect(find.byType(ThreadView));

      final bar = tester.getRect(statusBar);
      expect(tester.getRect(composer).bottom, bar.top);
      expect(tester.getRect(find.byType(Rail)).bottom, bar.top);
      expect(tester.getRect(composer).top - foot, gap);
      expect(foot, greaterThan(raisedFoot));
      expect(foot, inInclusiveRange(thread.top, thread.bottom));
    },
  );

  testWidgets(
    'Given Search\'s chat on a sideways phone with its cutout on the right, '
    'when the keyboard comes up 200 px tall, '
    'then the chat and rail stand on it while keeping clear of the cutout.',
    (tester) async {
      setWindowSize(tester, sideways);
      const rightBars = FakeViewPadding(right: 48, top: 24, bottom: 20);
      tester.view.padding = rightBars;
      tester.view.viewPadding = rightBars;
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ChatState.atRest,
          threads: {ChatState.search.id: ChatState.searchThread},
        ),
      );
      openChat(tester, ChatState.search.id);
      await settle(tester);

      setKeyboard(tester, 200);
      await tester.pump();
      final rail = tester.getRect(find.byType(Rail));
      final chat = tester.getRect(find.byType(ChatArea));
      final composer = tester.getRect(find.byType(Composer));

      expect(rail.topLeft, Offset(0, rightBars.top));
      expect(rail.bottom, sideways.height - 200);
      expect(chat.right, sideways.width - rightBars.right);
      expect(composer.bottom, sideways.height - 200);
      expect(composer.right, lessThanOrEqualTo(chat.right));
      expect(
        MediaQuery.paddingOf(tester.element(find.byType(ChatArea))),
        EdgeInsets.only(top: rightBars.top, right: rightBars.right),
      );
    },
  );

  group(
    'Given a phone turned sideways, with its status bar 24 px tall, its gesture bar 20 px tall and its camera\'s cutout 48 px wide down its left,',
    () {
      testWidgets(
        'when the app starts, '
        "then the rail and the chat area lie between Android's status bar and the app's, clear of the cutout.",
        (tester) async {
          setSideways(tester);

          await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

          final rail = tester.getRect(find.byType(Rail));
          final bar = tester.getRect(statusBar);
          expect(rail.topLeft, const Offset(48, 24));
          expect(rail.bottom, bar.top);
          expect(
            tester.getRect(find.byType(ChatArea)),
            Rect.fromLTRB(rail.right, 24, sideways.width, bar.top),
          );
        },
      );

      testWidgets(
        'when the app starts, '
        "then the app's status bar stands on the gesture bar, clear of the cutout.",
        (tester) async {
          setSideways(tester);

          await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

          final bar = tester.getRect(statusBar);
          expect(
            (bar.left, bar.right, bar.bottom),
            (48.0, sideways.width, sideways.height - 20),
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

      group('and Search\'s chat open,', () {
        testWidgets('when the keyboard comes up 200 px tall, '
            'then the composer stands on it.', (tester) async {
          setSideways(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: ChatState.searchThread},
            ),
          );
          openChat(tester, ChatState.search.id);
          await settle(tester);

          setKeyboard(tester, 200);
          await tester.pump();

          expect(
            tester.getRect(find.byType(Composer)).bottom,
            sideways.height - 200,
          );
        });

        testWidgets(
          'when the keyboard comes up 200 px tall, '
          'then the thread\'s foot, its agent\'s reply, keeps its place on the composer, in view above the keyboard.',
          (tester) async {
            setSideways(tester);
            await pumpApp(
              tester,
              backend: FakeBackend(
                chats: ChatState.atRest,
                threads: {ChatState.search.id: ChatState.searchThread},
              ),
            );
            openChat(tester, ChatState.search.id);
            await settle(tester);
            final composer = find.byType(Composer);
            final gap =
                tester.getRect(composer).top - tester.getRect(reply).bottom;

            setKeyboard(tester, 200);
            await tester.pump();

            final foot = tester.getRect(reply).bottom;
            expect(foot, lessThanOrEqualTo(sideways.height - 200));
            expect(tester.getRect(composer).top - foot, gap);
          },
        );

        testWidgets(
          'when the keyboard rises past the gesture bar and goes back down, '
          'then the composer rides on it each frame once it reaches it, and comes back to rest on the status bar.',
          (tester) async {
            setSideways(tester);
            await pumpApp(
              tester,
              backend: FakeBackend(
                chats: ChatState.atRest,
                threads: {ChatState.search.id: ChatState.searchThread},
              ),
            );
            openChat(tester, ChatState.search.id);
            await settle(tester);
            final rest = tester.getRect(statusBar).top;

            final feet = <double>[];
            for (final keyboard in [10.0, 100.0, 200.0, 100.0, 0.0]) {
              setKeyboard(tester, keyboard);
              await tester.pump();
              feet.add(tester.getRect(find.byType(Composer)).bottom);
            }

            expect(feet, [
              // Still within the gesture bar, under the status bar, it
              // moves nothing.
              rest,
              sideways.height - 100,
              sideways.height - 200,
              sideways.height - 100,
              rest,
            ]);
          },
        );

        testWidgets(
          'when the keyboard rises 10 px, 30 px and 200 px tall in turn, '
          'then the status bar stays where it was, under it, each frame.',
          (tester) async {
            setSideways(tester);
            await pumpApp(
              tester,
              backend: FakeBackend(
                chats: ChatState.atRest,
                threads: {ChatState.search.id: ChatState.searchThread},
              ),
            );
            openChat(tester, ChatState.search.id);
            await settle(tester);
            final rest = tester.getRect(statusBar);

            final bars = <Rect>[];
            for (final keyboard in [10.0, 30.0, 200.0]) {
              setKeyboard(tester, keyboard);
              await tester.pump();
              bars.add(tester.getRect(statusBar));
            }

            expect(bars, [rest, rest, rest]);
          },
        );

        testWidgets('when the keyboard comes up 200 px tall, '
            'then the rail stands on it too.', (tester) async {
          setSideways(tester);
          await pumpApp(
            tester,
            backend: FakeBackend(
              chats: ChatState.atRest,
              threads: {ChatState.search.id: ChatState.searchThread},
            ),
          );
          openChat(tester, ChatState.search.id);
          await settle(tester);

          setKeyboard(tester, 200);
          await tester.pump();

          expect(
            tester.getRect(find.byType(Rail)).bottom,
            sideways.height - 200,
          );
        });
      });

      group('and Retry fix\'s agent\'s screen open in place of its chat,', () {
        testWidgets(
          'when the keyboard comes up 200 px tall, '
          'then where you type to the agent stands on it, with the room under it that it had over the status bar.',
          (tester) async {
            setSideways(tester);
            final backend = FakeBackend(
              chats: FailedState.atRest(FailedState.blocked),
              threads: {ChatState.retryFix.id: FailedState.thread},
            )..screens[ChatState.retryFix.id] = FailedState.screen;
            await pumpApp(tester, backend: backend);
            openChat(tester, ChatState.retryFix.id);
            await settle(tester);
            await tester.tap(find.text('Open screen'));
            await settle(tester);
            final row = find.byType(ScreenTypeRow);
            final room =
                tester.getRect(statusBar).top - tester.getRect(row).bottom;

            setKeyboard(tester, 200);
            await tester.pump();

            expect(sideways.height - 200 - tester.getRect(row).bottom, room);
          },
        );

        testWidgets(
          'and the keyboard up 200 px tall, '
          'when you press Ctrl+C in the screen, '
          'then its question, in the place where you type, lies above the keyboard.',
          (tester) async {
            setSideways(tester);
            final backend = FakeBackend(
              chats: FailedState.atRest(FailedState.blocked),
              threads: {ChatState.retryFix.id: FailedState.thread},
            )..screens[ChatState.retryFix.id] = FailedState.screen;
            await pumpApp(tester, backend: backend);
            openChat(tester, ChatState.retryFix.id);
            await settle(tester);
            await tester.tap(find.text('Open screen'));
            await settle(tester);
            setKeyboard(tester, 200);
            await tester.pump();

            await tester.tap(
              find.descendant(
                of: find.byType(ScreenView),
                matching: find.byWidgetPredicate(
                  (widget) =>
                      widget is SingleChildScrollView &&
                      widget.scrollDirection == Axis.vertical,
                ),
              ),
            );
            await tester.pump();
            await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
            await tester.sendKeyEvent(LogicalKeyboardKey.keyC);
            await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
            await settle(tester);

            expect(
              tester.getRect(find.byType(AskCtrlC)).bottom,
              lessThanOrEqualTo(sideways.height - 200),
            );
          },
        );
      });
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
