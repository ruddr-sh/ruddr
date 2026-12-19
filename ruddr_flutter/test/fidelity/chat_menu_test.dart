import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/agents_page_fixtures.dart';
import '../support/app.dart';
import '../support/captures.dart';
import '../support/chat_menu.dart';
import '../support/fixtures.dart';
import '../support/motion.dart';
import '../support/phone.dart';
import '../support/semantics.dart';
import '../support/system.dart';

// Design page 17's states for a chat's menu and leaving (A89a): menu,
// fresh, archived, parchived and delete on the desktop, and pmenu on the
// phone, each in both themes, beside the page's drawings.

/// The menu drawing: Design pages open, Triage's row right-clicked, its
/// menu under the pointer.
Future<void> showMenu(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    AgentsPage.backend(),
    chat: ChatState.designPages.id,
  );
  await rightClick(tester, railRowOf('Triage'), at: const Offset(200, 20));
  await settle(tester);
}

/// The fresh drawing: Triage open, started fresh from its header's menu,
/// its line in the thread and its toast at the window's foot.
Future<void> showFresh(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    AgentsPage.backend(),
    chat: AgentsPage.triage.id,
  );
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem('Start fresh'));
  await settle(tester);
}

/// Triage open, its agent's shells running, started fresh from its
/// header's menu: the toast that says it starts fresh once they end
/// (L445), at the window's foot.
Future<void> showFreshAtRest(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    AgentsPage.backend()..shellsRunning.add(AgentsPage.triage.id),
    chat: AgentsPage.triage.id,
  );
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem('Start fresh'));
  await settle(tester);
}

/// Triage open on the phone, its agent's shells running, started fresh
/// from its ⋮: the toast that says it starts fresh once they end (L445).
Future<void> showPhoneFreshAtRest(WidgetTester tester) async {
  await showAgentsPageOnPhone(
    tester,
    AgentsPage.backend()..shellsRunning.add(AgentsPage.triage.id),
    chat: AgentsPage.triage.id,
  );
  await tester.tap(headerMenu);
  await settle(tester);
  await tester.tap(menuItem('Start fresh'));
  await settle(tester);
}

/// The archived drawing: Retry backoff open, Reopen at its foot, the
/// archived open at the list's foot.
Future<void> showArchived(WidgetTester tester) async {
  await showAgentsPage(
    tester,
    AgentsPage.backend(),
    chat: AgentsPage.retryBackoff.id,
  );
  await tester.tap(archivedFoot);
  await settle(tester);
}

/// The parchived drawing: kestrel's Overview, its archived open under it
/// (polish.md, *14*), Probe Claude's resume's menu open.
Future<void> showProjectArchived(WidgetTester tester) async {
  await showAgentsPage(tester, AgentsPage.backend());
  await showProject(tester, Projects.kestrel.id);
  await tester.tap(overviewArchivedFoot);
  await settle(tester);
  await tester.tap(overviewMenuOf("Probe Claude's resume"));
  await settle(tester);
}

/// kestrel open in Projects, the archived at the foot of its chats open
/// (L143).
Future<void> showProjectsArchived(WidgetTester tester) async {
  await showAgentsPage(tester, AgentsPage.backend());
  await showProject(tester, Projects.kestrel.id, page: null);
  await tester.tap(archivedFoot);
  await settle(tester);
}

/// kestrel open in Projects on the phone, the archived at the foot of its
/// chats open (L143).
Future<void> showPhoneProjectsArchived(WidgetTester tester) async {
  await showAgentsPageOnPhone(tester, AgentsPage.backend());
  await showProject(tester, Projects.kestrel.id, page: null);
  await tester.tap(archivedFoot);
  await settle(tester);
}

/// The delete drawing: Design pages open, Triage's Delete sheet over the
/// window from its row's menu.
Future<void> showDelete(WidgetTester tester) async {
  await showMenu(tester);
  await tester.tap(menuItem('Delete…'));
  await settle(tester);
}

/// The pmenu drawing: Triage open on the phone, its ⋮'s sheet up.
Future<void> showPhoneMenu(WidgetTester tester) async {
  await showAgentsPageOnPhone(
    tester,
    AgentsPage.backend(),
    chat: AgentsPage.triage.id,
  );
  await tester.tap(headerMenu);
  await settle(tester);
}

void main() {
  readsSemantics();

  testWidgets('Given the menu drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showMenu(tester);

    final size = await captureWindow(tester, 'agents-menu.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the menu drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showMenu(tester);

    final size = await captureWindow(tester, 'agents-menu.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the fresh drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showFresh(tester);

    final size = await captureWindow(tester, 'agents-fresh.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the fresh drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showFresh(tester);

    final size = await captureWindow(tester, 'agents-fresh.dark');

    expect(size, desktopDrawing);
  });

  testWidgets(
    "Given Triage started fresh while its agent's shells run, in the light theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFreshAtRest(tester);

      final size = await captureWindow(tester, 'agents-fresh-at-rest.light');

      expect(size, desktopDrawing);
    },
  );

  testWidgets(
    "Given Triage started fresh while its agent's shells run, in the dark theme, "
    'when the window is captured, '
    'then the capture is the size of a desktop drawing.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFreshAtRest(tester);

      final size = await captureWindow(tester, 'agents-fresh-at-rest.dark');

      expect(size, desktopDrawing);
    },
  );

  testWidgets('Given the archived drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showArchived(tester);

    final size = await captureWindow(tester, 'agents-archived.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the archived drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showArchived(tester);

    final size = await captureWindow(tester, 'agents-archived.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the parchived drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showProjectArchived(tester);

    final size = await captureWindow(tester, 'agents-parchived.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the parchived drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showProjectArchived(tester);

    final size = await captureWindow(tester, 'agents-parchived.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the Projects archived state in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showProjectsArchived(tester);

    final size = await captureWindow(tester, 'agents-projects-archived.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the Projects archived state in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showProjectsArchived(tester);

    final size = await captureWindow(tester, 'agents-projects-archived.dark');

    expect(size, desktopDrawing);
  });

  testWidgets("Given the phone's Projects archived state in the light theme, "
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneProjectsArchived(tester);

    final size = await captureWindow(
      tester,
      'agents-phone-projects-archived.light',
    );

    expect(size, phoneDrawing);
  });

  testWidgets("Given the phone's Projects archived state in the dark theme, "
      'when the window is captured, '
      'then the capture is the size of a phone drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneProjectsArchived(tester);

    final size = await captureWindow(
      tester,
      'agents-phone-projects-archived.dark',
    );

    expect(size, phoneDrawing);
  });

  testWidgets('Given the delete drawing in the light theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showDelete(tester);

    final size = await captureWindow(tester, 'agents-delete.light');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the delete drawing in the dark theme, '
      'when the window is captured, '
      'then the capture is the size of a desktop drawing.', (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showDelete(tester);

    final size = await captureWindow(tester, 'agents-delete.dark');

    expect(size, desktopDrawing);
  });

  testWidgets('Given the pmenu drawing in the light theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.light);
    await showPhoneMenu(tester);

    final size = await captureWindow(tester, 'agents-pmenu.light');

    expect(size, phoneDrawing);
  });

  testWidgets('Given the pmenu drawing in the dark theme, '
      'when the screen is captured, '
      "then the capture is the size of the phone's drawing.", (tester) async {
    setSystemBrightness(tester, Brightness.dark);
    await showPhoneMenu(tester);

    final size = await captureWindow(tester, 'agents-pmenu.dark');

    expect(size, phoneDrawing);
  });

  testWidgets(
    "Given Triage started fresh on the phone while its agent's shells run, in the light theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showPhoneFreshAtRest(tester);

      final size = await captureWindow(tester, 'agents-pfresh-at-rest.light');

      expect(size, phoneDrawing);
    },
  );

  testWidgets(
    "Given Triage started fresh on the phone while its agent's shells run, in the dark theme, "
    'when the screen is captured, '
    "then the capture is the size of the phone's drawing.",
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showPhoneFreshAtRest(tester);

      final size = await captureWindow(tester, 'agents-pfresh-at-rest.dark');

      expect(size, phoneDrawing);
    },
  );
}
