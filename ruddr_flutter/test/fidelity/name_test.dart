import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_name.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/system.dart';

/// Opens [chat] and clicks its name, [name], as you rename it, and types
/// [typed].
Future<void> rename(
  WidgetTester tester,
  ChatId chat, {
  required String name,
  required String typed,
}) async {
  openChat(tester, chat);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
  await tester.tap(
    find.descendant(of: find.byType(ChatName), matching: find.text(name)),
  );
  await tester.pump();
  await tester.enterText(
    find.descendant(
      of: find.byType(ChatName),
      matching: find.byType(EditableText),
    ),
    typed,
  );
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets('Given Search being renamed in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await rename(
      tester,
      ChatState.search.id,
      name: 'Search',
      typed: 'Search empty state',
    );

    final size = await captureWindow(tester, 'rename.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given Search being renamed in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: ChatState.chats,
        threads: {ChatState.search.id: ChatState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await rename(
      tester,
      ChatState.search.id,
      name: 'Search',
      typed: 'Search empty state',
    );

    final size = await captureWindow(tester, 'rename.dark');

    expect(size, desktopDrawing);
  });
}
