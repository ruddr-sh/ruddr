import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/long_rail.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/system.dart';

// Captures of design page 40's section 14, In place (polish.md, *14*;
// L250): the desktop's rail with Archived the list's last row, closed and
// open in the list's scroll; the phone's Home with it open, as it was; and
// kestrel's Overview, its Archived folded and open.

void main() {
  testWidgets(
    "Given design page 17's chats, Design pages open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );

      final size = await captureWindow(tester, 'archived-closed.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats, Design pages open, in the light theme, "
    'when you click the archived foot and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        AgentsPage.backend(),
        chat: ChatState.designPages.id,
      );
      await tester.tap(archivedFoot);
      await settle(tester);

      final size = await captureWindow(tester, 'archived-inplace.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets("Given design page 17's chats on the phone, in the light theme, "
      'when you tap the archived foot and the window is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showAgentsPageOnPhone(tester, AgentsPage.backend());
    await tester.tap(archivedFoot);
    await settle(tester);

    final size = await captureWindow(tester, 'phone-archived-inplace.light');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given design page 17's chats, kestrel's Overview open, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(tester, AgentsPage.backend());
      await showProject(tester, Projects.kestrel.id);

      final size = await captureWindow(
        tester,
        'overview-archived-folded.light',
      );

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats, kestrel's Overview open, in the light theme, "
    'when you click its Archived and the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(tester, AgentsPage.backend());
      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);

      final size = await captureWindow(tester, 'overview-archived-open.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given design page 17's chats with Ruddr Coordinator's team in kestrel too, kestrel's Overview open in a window 960 by 500 px, in the light theme, "
    'when you click its Archived and the window is captured, '
    'then the capture is the size of the window (L362).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        AgentsPage.backend(
          chats: [...AgentsPage.chats, ...MachineDetail.chats],
        ),
        window: const Size(960, 500),
      );
      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);

      final size = await captureWindow(
        tester,
        'l362/overview-archived-960.light',
      );

      expect(size, const Size(960, 500));
    },
  );

  testWidgets(
    "Given design page 17's chats with Ruddr Coordinator's team in kestrel too, kestrel's Overview open in a window 960 by 500 px, in the dark theme, "
    'when you click its Archived and the window is captured, '
    'then the capture is the size of the window (L362).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPage(
        tester,
        AgentsPage.backend(
          chats: [...AgentsPage.chats, ...MachineDetail.chats],
        ),
        window: const Size(960, 500),
      );
      await showProject(tester, Projects.kestrel.id);
      await tester.tap(overviewArchivedFoot);
      await settle(tester);

      final size = await captureWindow(
        tester,
        'l362/overview-archived-960.dark',
      );

      expect(size, const Size(960, 500));
    },
  );

  testWidgets(
    'Given 40 chats and 40 archived on the desktop, the list at its foot, in the light theme, '
    'when you click Archived and the window is captured, '
    'then the capture is the size of a desktop drawing (L641).',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPage(
        tester,
        FakeBackend(
          chats: [...LongRail.tasks(1, 40), ...LongRail.archived(40)],
        ),
      );
      await tester.drag(railList, const Offset(0, -5000));
      await settle(tester);
      await tester.tap(archivedFoot);
      await settle(tester);

      final size = await captureWindow(tester, 'l641/archived-long.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given 40 chats and 40 archived on the desktop, the list at its foot, in the dark theme, '
    'when you click Archived and the window is captured, '
    'then the capture is the size of a desktop drawing (L641).',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPage(
        tester,
        FakeBackend(
          chats: [...LongRail.tasks(1, 40), ...LongRail.archived(40)],
        ),
      );
      await tester.drag(railList, const Offset(0, -5000));
      await settle(tester);
      await tester.tap(archivedFoot);
      await settle(tester);

      final size = await captureWindow(tester, 'l641/archived-long.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    'Given 40 chats and 3 archived on the phone, the list at its foot, in the light theme, '
    'when you tap Archived and the window is captured, '
    "then the capture is the size of the phone's drawing (L641).",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showAgentsPageOnPhone(
        tester,
        FakeBackend(chats: [...LongRail.tasks(1, 40), ...LongRail.archived(3)]),
      );
      await tester.drag(homeList, const Offset(0, -5000));
      await settle(tester);
      await tester.tap(archivedFoot);
      await settle(tester);

      final size = await captureWindow(
        tester,
        'l641/phone-archived-foot.light',
      );

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    'Given 40 chats and 3 archived on the phone, the list at its foot, in the dark theme, '
    'when you tap Archived and the window is captured, '
    "then the capture is the size of the phone's drawing (L641).",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showAgentsPageOnPhone(
        tester,
        FakeBackend(chats: [...LongRail.tasks(1, 40), ...LongRail.archived(3)]),
      );
      await tester.drag(homeList, const Offset(0, -5000));
      await settle(tester);
      await tester.tap(archivedFoot);
      await settle(tester);

      final size = await captureWindow(tester, 'l641/phone-archived-foot.dark');

      expect(size, phoneDrawing);
    },
  );
}
