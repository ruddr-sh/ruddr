import 'package:clock/clock.dart';
import 'package:command_flutter/src/app.dart';
import 'package:command_flutter/src/backend/backend.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell.dart';
import 'package:command_flutter/src/shell/new_chat.dart';
import 'package:command_flutter/src/shell/open_chat.dart';
import 'package:command_flutter/src/shell/time.dart';
import 'package:command_flutter/src/shell/window_frame.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fixtures.dart';

/// Starts the app on [backend], in a desktop window when it has a [frame],
/// telling the time by [clock], or by the page's when none is given, and
/// drawing new avatars from [seeds] when given.
Future<void> pumpApp(
  WidgetTester tester, {
  Backend? backend,
  WindowFrame? frame,
  Clock? clock,
  String Function()? seeds,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend ?? FakeBackend()),
        windowFrameProvider.overrideWithValue(frame),
        clockProvider.overrideWithValue(clock ?? drawingClock()),
        if (seeds != null) seedProvider.overrideWithValue(seeds),
      ],
      child: const CommandApp(),
    ),
  );
  // The backend's first list arrives after the first frame.
  await tester.pump();
}

/// A clock that reads the time the page's rows were drawn at when the test
/// starts, and moves on with the test's own time.
Clock drawingClock() {
  final start = clock.now();
  return Clock(() => ChatState.drawnAt.add(clock.now().difference(start)));
}

/// Lets what the backend just reported reach the window: its stream delivers
/// it in one frame, and the window builds with it in the next.
Future<void> deliver(WidgetTester tester) async {
  await tester.pump();
  await tester.pump();
}

/// Opens [chat] in the window.
void openChat(WidgetTester tester, ChatId chat) {
  ProviderScope.containerOf(
    tester.element(find.byType(Shell)),
  ).read(openChatIdProvider.notifier).open(chat);
}

/// Taps + above the list, and lets the frame after it come, in which the
/// new chat's composer takes the focus.
Future<void> tapPlus(WidgetTester tester) async {
  await tester.tap(findGlyph(Glyphs.plus));
  await tester.pump();
  await tester.pump();
}

/// Finds where [data] is drawn.
Finder findGlyph(GlyphData data) =>
    find.byWidgetPredicate((widget) => widget is Glyph && widget.data == data);

/// What the title bar can ask of the window.
enum FrameCall { startDragging, minimize, toggleMaximized, close }

/// A desktop window frame that records what the title bar asked of it.
class FakeFrame implements WindowFrame {
  final calls = <FrameCall>[];

  @override
  void startDragging() => calls.add(FrameCall.startDragging);

  @override
  void minimize() => calls.add(FrameCall.minimize);

  @override
  Future<void> toggleMaximized() async => calls.add(FrameCall.toggleMaximized);

  @override
  void close() => calls.add(FrameCall.close);
}
