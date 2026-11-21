import 'dart:math' as math;

import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/chat_screen.dart';
import 'package:ruddr_flutter/src/phone/emergency_screen.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';
import 'package:ruddr_flutter/src/theme/palette.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

/// A phone turned sideways, as wide as a Pixel 6 is tall: shorter than a
/// desktop's window, so it keeps the phone's frame (L122).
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

/// Where the composer rests with no keyboard up: on the gesture bar.
final restingFoot = sideways.height - bars.bottom;

void main() {
  testWidgets(
    'Given Search\'s chat at the thread\'s foot above a 200 px keyboard on a sideways phone, '
    'when the keyboard closes, '
    'then the reply keeps its place above the composer as it comes back to rest on the gesture bar.',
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

      expect(tester.getRect(composer).bottom, moreOrLessEquals(restingFoot));
      expect(tester.getRect(composer).top - foot, moreOrLessEquals(gap));
      expect(foot, greaterThan(raisedFoot));
      expect(foot, inInclusiveRange(thread.top, thread.bottom));
    },
  );

  testWidgets(
    'Given Search\'s chat on a sideways phone with its cutout on the right, '
    'when the keyboard comes up 200 px tall, '
    'then the chat stands on it while keeping clear of the cutout.',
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
      final chat = tester.getRect(find.byType(ChatScreen));
      final composer = tester.getRect(find.byType(Composer));

      expect(chat.top, moreOrLessEquals(24));
      expect(chat.right, moreOrLessEquals(sideways.width - 48));
      expect(composer.bottom, moreOrLessEquals(sideways.height - 200));
      expect(composer.right, lessThanOrEqualTo(chat.right));
    },
  );

  group(
    'Given a phone turned sideways, with its status bar 24 px tall, its gesture bar 20 px tall and its camera\'s cutout 48 px wide down its left,',
    () {
      testWidgets(
        'when the app starts, '
        "then Home lies between Android's bars, clear of the cutout, across the screen's whole width.",
        (tester) async {
          setSideways(tester);

          await pumpApp(tester, backend: FakeBackend(chats: ChatState.atRest));

          expect(
            tester.getRect(find.byType(Home)),
            rectMoreOrLessEquals(
              Rect.fromLTRB(48, 24, sideways.width, sideways.height - 20),
            ),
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
            of: find.byType(ChatScreen),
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

        final page = Palette.of(tester.element(find.byType(Home))).page;
        final ground = find.byWidgetPredicate(
          (widget) => widget is ColoredBox && widget.color == page,
        );
        expect(tester.getRect(ground.first), Offset.zero & sideways);
      });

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
            moreOrLessEquals(sideways.height - 200),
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
            expect(tester.getRect(composer).top - foot, moreOrLessEquals(gap));
          },
        );

        testWidgets(
          'when the keyboard rises past the gesture bar and goes back down, '
          'then the composer rides on it each frame once it reaches it, and comes back to rest on the gesture bar.',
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

            final feet = <double>[];
            for (final keyboard in [10.0, 100.0, 200.0, 100.0, 0.0]) {
              setKeyboard(tester, keyboard);
              await tester.pump();
              feet.add(tester.getRect(find.byType(Composer)).bottom);
            }

            expect(feet, [
              // Still within the gesture bar, it moves nothing.
              moreOrLessEquals(restingFoot),
              moreOrLessEquals(sideways.height - 100),
              moreOrLessEquals(sideways.height - 200),
              moreOrLessEquals(sideways.height - 100),
              moreOrLessEquals(restingFoot),
            ]);
          },
        );
      });

      group(
        'and Retry fix\'s agent\'s screen open over its chat, its keys taken,',
        () {
          testWidgets(
            'when the keyboard comes up 200 px tall, '
            'then where you type to the agent stands on it, with the room under it that it had over the gesture bar.',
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
              await tester.tap(find.text('Take the keys'));
              await settle(tester);
              final row = find.byType(ScreenTypeRow);
              final room = restingFoot - tester.getRect(row).bottom;

              setKeyboard(tester, 200);
              await tester.pump();

              expect(
                sideways.height - 200 - tester.getRect(row).bottom,
                moreOrLessEquals(room),
              );
            },
          );

          testWidgets(
            'and the keyboard up 200 px tall, '
            'when you tap Ctrl+C, '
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
              await tester.tap(find.text('Take the keys'));
              await settle(tester);
              setKeyboard(tester, 200);
              await tester.pump();

              await tester.tap(
                find.descendant(
                  of: find.byType(EmergencyScreen),
                  matching: find.text('Ctrl+C'),
                ),
              );
              await settle(tester);

              expect(
                tester.getRect(find.byType(AskCtrlC)).bottom,
                lessThanOrEqualTo(sideways.height - 200),
              );
            },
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
