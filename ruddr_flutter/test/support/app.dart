import 'package:command_flutter/src/app.dart';
import 'package:command_flutter/src/backend/backend.dart';
import 'package:command_flutter/src/backend/fake_backend.dart';
import 'package:command_flutter/src/model/chat.dart';
import 'package:command_flutter/src/shell.dart';
import 'package:command_flutter/src/shell/open_chat.dart';
import 'package:command_flutter/src/shell/window_frame.dart';
import 'package:command_flutter/src/widgets/glyph.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Starts the app on [backend], in a desktop window when it has a [frame].
Future<void> pumpApp(
  WidgetTester tester, {
  Backend? backend,
  WindowFrame? frame,
}) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        backendProvider.overrideWithValue(backend ?? FakeBackend()),
        windowFrameProvider.overrideWithValue(frame),
      ],
      child: const CommandApp(),
    ),
  );
  // The backend's first list arrives after the first frame.
  await tester.pump();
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
