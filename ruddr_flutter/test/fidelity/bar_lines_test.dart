import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/material.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../shell/machine_scroll_test.dart' show wheelOverRows;
import '../shell/mention_picker_test.dart' show showDesignPages, writeAndSettle;
import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/mention_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of design page 40's sections 8 and 13 (polish.md, *8* and *13*;
// L251): the rail's chats scrolled with the pointer on them and no thumb;
// Machine's rows under its bar, at their top with no line and scrolled
// with it; @'s list with its line at its foot; and the phone's Home
// scrolled under its app bar.

/// This PC as design page 24 draws it.
FakeBackend thisPc() => FakeBackend(
  chats: ChatState.atRest,
  projects: Projects.all,
  machine: MachineDrawn.pc,
  disk: MachineDrawn.pcDisk,
);

/// A window shorter than the drawing's, for the lists to scroll in it.
const short = Size(1280, 480);

void main() {
  testWidgets(
    "Given design page 17's chats in a window 1280 by 480, in the light theme, "
    "when you turn the wheel down over the rail's chats and the window is captured, "
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(tester, AgentsPage.backend(), window: short);
      await turnWheel(
        tester,
        tester.getCenter(railRowOf(ChatState.designPages.name)),
        200,
      );
      await settle(tester);

      final size = await captureWindow(tester, 'rail-scrolled.light');

      expect(size, short);
    },
  );

  testWidgets(
    'Given This PC on design page 24 in a window 1280 by 480, in the light theme, '
    'when you click RAM and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, thisPc(), window: short);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));

      final size = await captureWindow(tester, 'machine-rest.light');

      expect(size, short);
    },
  );

  testWidgets(
    'Given This PC on design page 24 in a window 1280 by 480, in the light theme, '
    'when you click RAM, turn the wheel down over its rows and the window is captured, '
    'then the capture is the size of the window.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showDesktop(tester, thisPc(), window: short);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await wheelOverRows(tester, first: find.text('AGENTS'), by: 100);
      await settle(tester);

      final size = await captureWindow(tester, 'machine-scrolled.light');

      expect(size, short);
    },
  );

  testWidgets('Given Design pages open, in the light theme, '
      'when @ is written in its composer and the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    setDesktopDrawingSize(tester);
    await showDesignPages(tester, MentionsPage.backend());
    await writeAndSettle(tester, '@');

    final size = await captureWindow(tester, 'mentions-foot.light');

    expect(size, desktopDrawing);
  });

  testWidgets("Given design page 17's chats on the phone, in the light theme, "
      "when you open Archived, drag Home's chats up and the window is captured, "
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAgentsPageOnPhone(tester, AgentsPage.backend());
    await tester.tap(archivedFoot);
    await settle(tester);
    // Through the middle of the screen, where Home's chats stand.
    await tester.dragFrom(
      tester.getCenter(find.byType(MaterialApp)),
      const Offset(0, -300),
    );
    await settle(tester);

    final size = await captureWindow(tester, 'phone-home-scrolled.light');

    expect(size, phoneDrawing);
  });
}
