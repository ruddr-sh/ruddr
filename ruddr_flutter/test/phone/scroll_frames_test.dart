import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/scroll_stretch.dart';
import 'package:ruddr_flutter/src/shell/scroll_frames.dart';
import 'package:ruddr_flutter/src/shell/thread_view.dart';

import '../shell/scrollbar_test.dart' show daysOfMessages;
import '../support/app.dart';
import '../support/back_swipe.dart';
import '../support/drawn_frames.dart';
import '../support/fixtures.dart';
import '../support/long_rail.dart';
import '../support/motion.dart';
import '../support/phone.dart';

// Each device counts the late frames of your scrolls, view by view, and tells
// the server (A746), so that we see where it's slow for you. What a page's
// scroll and a sheet's tell is in ./scroll_frames_sheet_test.dart, and the
// wheel's in ../shell/scroll_frames_test.dart.

/// Search's thread in the phone's chat.
final _thread = find.byType(ThreadView);

/// Where Search's thread stands.
ScrollPosition _position(WidgetTester tester) => tester
    .state<ScrollableState>(
      find.descendant(of: _thread, matching: find.byType(Scrollable)).first,
    )
    .position;

void main() {
  group(
    'Given Search open on a phone whose screen draws 60 times a second, twelve days of messages in it, and thirty chats more in Home,',
    () {
      late FakeBackend backend;
      late FakeFrames drawn;

      setUp(() {
        backend = FakeBackend(
          chats: [...ChatState.atRest, ...LongRail.tasks(1, 30)],
          threads: {ChatState.search.id: daysOfMessages(12)},
          clock: drawingClock(),
        );
        drawn = FakeFrames();
      });

      Future<void> show(WidgetTester tester) async {
        setPhoneDrawingSize(tester);
        setRefreshRate(tester, 60);
        await pumpApp(
          tester,
          backend: backend,
          overrides: [drawnFramesProvider.overrideWithValue(drawn)],
        );
        await showChat(tester, ChatState.search.id);
        await settle(tester);
      }

      testWidgets(
        'when a finger scrolls the thread over four frames, each in time, and a minute passes, '
        "then the server is told of one scroll of a chat's, its four frames, none late.",
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          drawn.tell();
          await letAMinutePass(tester);

          expect(scrollsTold(backend), [
            (view: ScrolledView.chat, sheet: null, frames: 4, late: 0),
          ]);
        },
      );

      testWidgets(
        'when a finger scrolls the thread over four frames, the third of them built in 40 ms, and a minute passes, '
        'then one of the four is late, the longest build 40 ms.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          drawn.tell([frameOf(3, build: 40)]);
          await letAMinutePass(tester);

          final told = backend.scrolled.single.stretches.single;
          expect(
            (frames: told.frames, late: told.late, build: told.longestBuild),
            (frames: 4, late: 1, build: const Duration(milliseconds: 40)),
          );
        },
      );

      testWidgets(
        'when a finger scrolls the thread over four frames, the app held for 30 ms before the second is built, and a minute passes, '
        'then one of the four is late, though none took long to build or to draw.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          drawn.tell([frameOf(2, held: 30)]);
          await letAMinutePass(tester);

          final told = backend.scrolled.single.stretches.single;
          expect(
            (
              late: told.late,
              build: told.longestBuild,
              raster: told.longestRaster,
              frame: told.longestFrame,
            ),
            (
              late: 1,
              build: const Duration(milliseconds: 4),
              raster: const Duration(milliseconds: 4),
              frame: const Duration(milliseconds: 38),
            ),
          );
        },
      );

      testWidgets(
        'when a finger scrolls the thread over four frames, ten more are drawn once it rests, two of them slow, and a minute passes, '
        'then those four are told, none late.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          await drawFrames(tester, 10);
          drawn.tell([frameOf(10, build: 40), frameOf(12, raster: 40)]);
          await letAMinutePass(tester);

          expect(scrollsTold(backend), [
            (view: ScrolledView.chat, sheet: null, frames: 4, late: 0),
          ]);
        },
      );

      testWidgets(
        'when a finger scrolls the thread over four frames, Back shows Home, a finger scrolls Home over three, and a minute passes, '
        'then the server is told of both in one call, each by its own name.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          drawn.tell();
          await tester.binding.handlePopRoute();
          await settle(tester);
          await dragOver(tester, homeList, frames: 3, by: -20);
          drawn.tell();
          await letAMinutePass(tester);

          expect(backend.scrolled, hasLength(1));
          expect(scrollsTold(backend), [
            (view: ScrolledView.chat, sheet: null, frames: 4, late: 0),
            (view: ScrolledView.home, sheet: null, frames: 3, late: 0),
          ]);
        },
      );

      testWidgets(
        'when a finger swipes the chat back over four frames, the second of them drawn in 40 ms, and lets go, and a minute passes, '
        'then the server is told of one swipe back, the frames it left in among them, one late (A789).',
        (tester) async {
          await show(tester);

          await holdBack(tester, left: true, across: .33);
          await letGoBack(tester);
          await settle(tester);
          drawn.tell([frameOf(2, raster: 40)]);
          await letAMinutePass(tester);

          final told = backend.scrolled.single.stretches.single;
          expect(
            (
              view: told.view,
              leavesToo: told.frames > 4,
              late: told.late,
              raster: told.longestRaster,
            ),
            (
              view: ScrolledView.swipeBack,
              leavesToo: true,
              late: 1,
              raster: const Duration(milliseconds: 40),
            ),
          );
        },
      );

      testWidgets(
        'when a finger swipes the chat back to the edge and lets go there, then swipes it so again at once, and a minute passes, '
        'then the server is told of two swipes back.',
        (tester) async {
          await show(tester);

          await holdBack(tester, left: true, across: .33);
          await goOnBack(tester, left: true, from: .33, to: 0);
          await letGoToStay(tester);
          await holdBack(tester, left: true, across: .33);
          await goOnBack(tester, left: true, from: .33, to: 0);
          await letGoToStay(tester);
          drawn.tell();
          await letAMinutePass(tester);

          expect(
            [for (final told in scrollsTold(backend)) told.view],
            [ScrolledView.swipeBack, ScrolledView.swipeBack],
          );
        },
      );

      testWidgets(
        'when a finger swipes the chat back, rests there for five seconds, goes on and lets go, and a minute passes, '
        'then the server is told of one swipe back.',
        (tester) async {
          await show(tester);

          await holdBack(tester, left: true, across: .2);
          drawn.tell();
          await tester.pump(const Duration(seconds: 5));
          await goOnBack(tester, left: true, from: .2, to: .33);
          await letGoBack(tester);
          await settle(tester);
          drawn.tell();
          await letAMinutePass(tester);

          expect(
            [for (final told in scrollsTold(backend)) told.view],
            [ScrolledView.swipeBack],
          );
        },
      );

      testWidgets('when it stands, '
          'then the app hears no frame.', (tester) async {
        await show(tester);

        expect(drawn.heard, isFalse);
      });

      testWidgets(
        'when a finger scrolls the thread, and its frames are told once it rests, '
        'then the app hears them until then, and none after.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          final resting = drawn.heard;
          drawn.tell();

          expect(
            (resting: resting, told: drawn.heard),
            (resting: true, told: false),
          );
        },
      );

      testWidgets(
        "when a finger scrolls the thread, and what its frames took never comes, "
        'then the app hears no frame five seconds later, and tells the server nothing.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          await tester.pump(const Duration(seconds: 5));
          final heard = drawn.heard;
          await letAMinutePass(tester);

          expect(
            (heard: heard, told: backend.scrolled.length),
            (heard: false, told: 0),
          );
        },
      );

      testWidgets("when Back shows Home in the midst of the thread's fling, "
          'then the app hears no frame five seconds later.', (tester) async {
        await show(tester);
        await tester.fling(_thread, const Offset(0, 300), 3000);
        await drawFrames(tester, 3);
        final flying = _position(tester).isScrollingNotifier.value;

        await tester.binding.handlePopRoute();
        await settle(tester);
        await tester.pump(const Duration(seconds: 5));

        expect(
          (flying: flying, heard: drawn.heard),
          (flying: true, heard: false),
        );
      });

      testWidgets('when the app glides the thread itself, '
          'then the app hears no frame, before nor after.', (tester) async {
        await show(tester);
        final position = _position(tester);

        final glided = position.animateTo(
          position.pixels + 200,
          duration: const Duration(milliseconds: 64),
          curve: Curves.linear,
        );
        await drawFrames(tester, 2);
        final gliding = (
          moves: position.isScrollingNotifier.value,
          heard: drawn.heard,
        );
        await drawFrames(tester, 4);
        await glided;

        expect(gliding, (moves: true, heard: false));
        expect(drawn.heard, isFalse);
      });

      testWidgets(
        'when the app glides the thread itself over five frames while a finger still scrolls it, after four of its own, and a minute passes, '
        "then the server is told of the finger's four alone.",
        (tester) async {
          await show(tester);

          final finger = await dragAndHold(tester, _thread, frames: 4, by: 20);
          final position = _position(tester);
          final glided = position.animateTo(
            position.pixels - 60,
            duration: const Duration(milliseconds: 64),
            curve: Curves.linear,
          );
          await drawFrames(tester, 6);
          await glided;
          await finger.up();
          drawn.tell();
          await letAMinutePass(tester);

          expect(scrollsTold(backend), [
            (view: ScrolledView.chat, sheet: null, frames: 4, late: 0),
          ]);
        },
      );

      testWidgets(
        "when a finger scrolls the thread, the server can't be reached as the minute passes, and is back for the next, "
        'then the server is never told of it.',
        (tester) async {
          await show(tester);

          await dragOver(tester, _thread, frames: 4, by: 20);
          drawn.tell();
          backend.loseServer(after: const Duration(minutes: 5));
          await letAMinutePass(tester);
          backend.reachServer();
          await letAMinutePass(tester);

          expect(backend.scrolled, isEmpty);
        },
      );
    },
  );
}
