import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/model/found.dart';

import '../support/app.dart';
import '../support/bring_in.dart';
import '../support/captures.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Design page 17's states for coming in (A89b): first and bringing on the
// desktop, and pbring on the phone, each in both themes, beside the page's
// drawings. Its add, +'s menu, went with the menu (navigation.md, *One +
// per page*).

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

/// Design pages in on the desktop, brought in by a mouse that is still where
/// it clicked (L616).
Future<void> showOneIn(WidgetTester tester) async {
  final backend = BringInPage.backend();
  await showBringInPage(tester, backend);
  final at = tester.getCenter(
    inFoundRow('Design pages', find.text('Bring in')),
  );
  final mouse = await mouseIn(tester);
  await mouse.moveTo(at);
  await tester.pump();
  await mouse.down(at);
  await mouse.up();
  await letBringInCome(tester);
  backend.comeIn(const ChatId(1));
  await settle(tester);
}

/// Bring in on the desktop with [found] and none of it running (L616).
Future<void> showNoneRunning(
  WidgetTester tester,
  List<FoundRepository> found,
) async {
  await showBringInPage(
    tester,
    BringInPage.backend(chats: ChatState.atRest, found: found),
  );
  await tester.tap(railBringIn);
  await letBringInCome(tester);
}

/// The same on the phone, with [more] unfolded.
Future<void> showPhoneNoneRunning(
  WidgetTester tester,
  List<FoundRepository> found, {
  String? more,
}) async {
  await showBringInPageOnPhone(
    tester,
    BringInPage.backend(chats: ChatState.atRest, found: found),
  );
  await tester.tap(railBringIn);
  await letBringInCome(tester);
  if (more != null) {
    await tester.tap(find.text(more));
    await letBringInCome(tester);
  }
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

  testWidgets('Given one brought in alone in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showOneIn(tester);

    final size = await captureWindow(tester, 'agents-bringing-one.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given one brought in alone in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showOneIn(tester);

    final size = await captureWindow(tester, 'agents-bringing-one.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    'Given Bring in with two at rest and none running, in the light theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneNoneRunning(tester, [
        BringInPage.kestrelAtRest(2),
      ], more: '2 more');

      final size = await captureWindow(tester, 'agents-pbring-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given Bring in with two at rest and none running, in the dark theme, '
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneNoneRunning(tester, [
        BringInPage.kestrelAtRest(2),
      ], more: '2 more');

      final size = await captureWindow(tester, 'agents-pbring-rest.dark');

      expect(size, phoneDrawing);
    },
  );

  testWidgets('Given Bring in with no session found, in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneNoneRunning(tester, const []);

    final size = await captureWindow(tester, 'agents-pbring-none.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given Bring in with no session found, in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneNoneRunning(tester, const []);

    final size = await captureWindow(tester, 'agents-pbring-none.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    'Given Bring in on the desktop with two at rest and none running in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNoneRunning(tester, [BringInPage.kestrelAtRest(2)]);

      final size = await captureWindow(tester, 'agents-first-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Bring in on the desktop with no session found in the light theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showNoneRunning(tester, const []);

      final size = await captureWindow(tester, 'agents-first-none.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Bring in on the desktop with two at rest and none running in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNoneRunning(tester, [BringInPage.kestrelAtRest(2)]);

      final size = await captureWindow(tester, 'agents-first-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given Bring in on the desktop with no session found in the dark theme, '
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showNoneRunning(tester, const []);

      final size = await captureWindow(tester, 'agents-first-none.dark');

      expect(size, desktopDrawing);
    },
  );
}
