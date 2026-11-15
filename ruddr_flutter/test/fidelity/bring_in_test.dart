import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 17's states for coming in (A89b): first, bringing and add on
// the desktop, and pbring on the phone, each in both themes, beside the
// page's drawings.

/// The first drawing: a first start, Bring in by itself, Design pages' name
/// a field as you click it.
Future<void> showFirst(WidgetTester tester) async {
  await showBringInPage(tester, BringInPage.backend());
  await tester.tap(inFoundRow('Design pages', find.text('Design pages')));
  await settle(tester);
}

/// The bringing drawing: Review the server's pages dropped onto Design
/// pages, Bring in all, Design pages and Why the pool test flakes in, the
/// member open in Orca, Sync v2 busy there.
Future<void> showBringing(WidgetTester tester) async {
  final backend = BringInPage.backend();
  await showBringInPage(tester, backend);
  await dragRowOnto(tester, "Review the server's pages", 'Design pages');
  await letBringInCome(tester);
  await tester.tap(bringInButton('Bring in all 4'));
  await letBringInCome(tester);
  // With no chat before, the sessions' chats are numbered as they came.
  for (final (index, (session, _, _)) in backend.bringIns.indexed) {
    if (session == 'design-pages' || session == 'pool-test') {
      backend.comeIn(ChatId(index + 1));
    }
  }
  await settle(tester);
}

/// The add drawing: Design pages open, + clicked, its menu under it.
Future<void> showAdd(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    AgentsPage.backend(),
    chat: ChatState.designPages.id,
  );
  await tester.tap(plusButton);
  await settle(tester);
}

/// The pbring drawing: a first start on the phone, Design pages brought in
/// and in.
Future<void> showPhoneBringIn(WidgetTester tester) async {
  final backend = BringInPage.backend();
  await showBringInPageOnPhone(tester, backend);
  await tester.tap(inFoundRow('Design pages', find.text('Bring in')));
  await letBringInCome(tester);
  backend.comeIn(const ChatId(1));
  await settle(tester);
}

void main() {
  testWidgets('Given the first drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showFirst(tester);

    final size = await captureWindow(tester, 'agents-first.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the first drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showFirst(tester);

    final size = await captureWindow(tester, 'agents-first.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the bringing drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showBringing(tester);

    final size = await captureWindow(tester, 'agents-bringing.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the bringing drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showBringing(tester);

    final size = await captureWindow(tester, 'agents-bringing.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the add drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAdd(tester);

    final size = await captureWindow(tester, 'agents-add.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the add drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showAdd(tester);

    final size = await captureWindow(tester, 'agents-add.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pbring drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneBringIn(tester);

    final size = await captureWindow(tester, 'agents-pbring.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the pbring drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneBringIn(tester);

    final size = await captureWindow(tester, 'agents-pbring.dark');

    expect(size, phoneDrawing);
  });
}
