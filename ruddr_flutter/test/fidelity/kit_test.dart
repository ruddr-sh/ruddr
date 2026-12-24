import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/phone/home.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/chat_menu.dart';
import 'package:ruddr_flutter/src/shell/composer.dart';
import 'package:ruddr_flutter/src/shell/decision_card.dart';
import 'package:ruddr_flutter/src/shell/info_run.dart';
import 'package:ruddr_flutter/src/shell/live_line.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/shell/pause_all.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/rail.dart';
import 'package:ruddr_flutter/src/shell/screen_view.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/toast.dart';

import '../support/app.dart';
import '../support/captures.dart';
import '../support/decision_fixtures.dart';
import '../support/fixtures.dart';
import '../support/machine.dart' show openMachinePanel;
import '../support/machine_fixtures.dart';
import '../support/system.dart';
import 'calls_test.dart' show drawToastOnDesktop;
import 'chat_menu_test.dart' show showMenu;
import 'decisions_test.dart' show drawDecision;
import 'machine_test.dart' show showHomeWithMachine, showSearchWithMachine;
import 'pause_all_test.dart' show showPausing;
import 'projects_test.dart' show openFieldNotebook, openKestrelsNotes;
import 'shell_test.dart' show showEmergency, showFailed;
import 'team_test.dart' show openTeam;

/// The app's surfaces that design/kit draws in the kit's pieces (L305,
/// L306; pages.md, *A drawing stays true to the app*), each captured alone
/// from the drawing that holds it, light and dark, for the kit's drawings
/// to be shot against: `kit/<surface>.<theme>.png`, each with its record.
void main() {
  testWidgets('Given the team drawing in the light theme, '
      'when each of its kit surfaces is captured alone, '
      'then each capture is as big as its surface.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.light);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.chats,
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await openTeam(tester);

    final captured = await _captureSurfaces(tester, _teamSurfaces, 'light');

    expect(captured, _sizesOf(tester, _teamSurfaces));
  });

  testWidgets('Given the team drawing in the dark theme, '
      'when each of its kit surfaces is captured alone, '
      'then each capture is as big as its surface.', (tester) async {
    setDesktopDrawingSize(tester);
    setSystemBrightness(tester, Brightness.dark);
    await pumpApp(
      tester,
      backend: FakeBackend(
        chats: TeamState.chats,
        threads: {TeamState.search.id: TeamState.searchThread},
      ),
      frame: FakeFrame(),
    );
    await openTeam(tester);

    final captured = await _captureSurfaces(tester, _teamSurfaces, 'dark');

    expect(captured, _sizesOf(tester, _teamSurfaces));
  });

  testWidgets(
    "Given the card drawing, P8's card in Design pages' thread, in the light theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.light,
        backend: DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
          },
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );

      final captured = await _captureSurfaces(tester, _cardSurfaces, 'light');

      expect(captured, _sizesOf(tester, _cardSurfaces));
    },
  );

  testWidgets(
    "Given the card drawing, P8's card in Design pages' thread, in the dark theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      await drawDecision(
        tester,
        Brightness.dark,
        backend: DecisionsPage.backend(
          threads: {
            DecisionsPage.designPages.id: DecisionsPage.designPagesCardThread,
          },
        ),
        chat: DecisionsPage.designPages.id,
        decision: DecisionsPage.p8.id,
      );

      final captured = await _captureSurfaces(tester, _cardSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _cardSurfaces));
    },
  );

  testWidgets(
    "Given the failed drawing, Retry fix blocked at Claude's own dialog, in the light theme, "
    'when each of its kit surfaces is captured alone, '
    'then each capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showFailed(tester);

      final captured = await _captureSurfaces(tester, _failedSurfaces, 'light');

      expect(captured, _sizesOf(tester, _failedSurfaces));
    },
  );

  testWidgets(
    "Given the failed drawing, Retry fix blocked at Claude's own dialog, in the dark theme, "
    'when each of its kit surfaces is captured alone, '
    'then each capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showFailed(tester);

      final captured = await _captureSurfaces(tester, _failedSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _failedSurfaces));
    },
  );

  testWidgets(
    "Given the emergency drawing, the implementer's screen open, in the light theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showEmergency(tester);

      final captured = await _captureSurfaces(
        tester,
        _emergencySurfaces,
        'light',
      );

      expect(captured, _sizesOf(tester, _emergencySurfaces));
    },
  );

  testWidgets(
    "Given the emergency drawing, the implementer's screen open, in the dark theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showEmergency(tester);

      final captured = await _captureSurfaces(
        tester,
        _emergencySurfaces,
        'dark',
      );

      expect(captured, _sizesOf(tester, _emergencySurfaces));
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat in the light theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final captured = await _captureSurfaces(
        tester,
        _machineSurfaces,
        'light',
      );

      expect(captured, _sizesOf(tester, _machineSurfaces));
    },
  );

  testWidgets(
    "Given the Machine panel open over Search's chat in the dark theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showSearchWithMachine(tester, MachinePage.drawn);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));

      final captured = await _captureSurfaces(tester, _machineSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _machineSurfaces));
    },
  );

  testWidgets(
    "Given Observações's check in its toast over Search's chat in the light theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      await drawToastOnDesktop(tester, Brightness.light);

      final captured = await _captureSurfaces(tester, _toastSurfaces, 'light');

      expect(captured, _sizesOf(tester, _toastSurfaces));
    },
  );

  testWidgets(
    "Given Observações's check in its toast over Search's chat in the dark theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      await drawToastOnDesktop(tester, Brightness.dark);

      final captured = await _captureSurfaces(tester, _toastSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _toastSurfaces));
    },
  );

  testWidgets(
    "Given the menu drawing, Triage's row's menu open, in the light theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showMenu(tester);

      final captured = await _captureSurfaces(tester, _menuSurfaces, 'light');

      expect(captured, _sizesOf(tester, _menuSurfaces));
    },
  );

  testWidgets(
    "Given the menu drawing, Triage's row's menu open, in the dark theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showMenu(tester);

      final captured = await _captureSurfaces(tester, _menuSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _menuSurfaces));
    },
  );

  testWidgets(
    "Given the notes drawing, kestrel's Notes with its first open, in the light theme, "
    'when each of its kit surfaces is captured alone, '
    'then each capture is as big as its surface.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ProjectState.chats,
          projects: ProjectState.projects,
          notes: {NotesState.emulator.project: NotesState.notes},
        ),
        frame: FakeFrame(),
        clock: drawingClock(ProjectState.drawnAt),
      );
      await openKestrelsNotes(tester);

      final captured = await _captureSurfaces(tester, _notesSurfaces, 'light');

      expect(captured, _sizesOf(tester, _notesSurfaces));
    },
  );

  testWidgets(
    "Given the notes drawing, kestrel's Notes with its first open, in the dark theme, "
    'when each of its kit surfaces is captured alone, '
    'then each capture is as big as its surface.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ProjectState.chats,
          projects: ProjectState.projects,
          notes: {NotesState.emulator.project: NotesState.notes},
        ),
        frame: FakeFrame(),
        clock: drawingClock(ProjectState.drawnAt),
      );
      await openKestrelsNotes(tester);

      final captured = await _captureSurfaces(tester, _notesSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _notesSurfaces));
    },
  );

  testWidgets(
    "Given the project drawing, field_notebook's Overview, in the light theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ProjectState.chats,
          projects: ProjectState.projects,
        ),
        frame: FakeFrame(),
        clock: drawingClock(ProjectState.drawnAt),
      );
      await openFieldNotebook(tester);

      final captured = await _captureSurfaces(
        tester,
        _overviewSurfaces,
        'light',
      );

      expect(captured, _sizesOf(tester, _overviewSurfaces));
    },
  );

  testWidgets(
    "Given the project drawing, field_notebook's Overview, in the dark theme, "
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await pumpApp(
        tester,
        backend: FakeBackend(
          chats: ProjectState.chats,
          projects: ProjectState.projects,
        ),
        frame: FakeFrame(),
        clock: drawingClock(ProjectState.drawnAt),
      );
      await openFieldNotebook(tester);

      final captured = await _captureSurfaces(
        tester,
        _overviewSurfaces,
        'dark',
      );

      expect(captured, _sizesOf(tester, _overviewSurfaces));
    },
  );

  testWidgets(
    'Given the pausing drawing, five turns running as Pause all is held, in the light theme, '
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.light);
      await showPausing(tester);

      final captured = await _captureSurfaces(
        tester,
        _pausingSurfaces,
        'light',
      );

      expect(captured, _sizesOf(tester, _pausingSurfaces));
    },
  );

  testWidgets(
    'Given the pausing drawing, five turns running as Pause all is held, in the dark theme, '
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setDesktopDrawingSize(tester);
      setSystemBrightness(tester, Brightness.dark);
      await showPausing(tester);

      final captured = await _captureSurfaces(tester, _pausingSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _pausingSurfaces));
    },
  );

  testWidgets(
    'Given Home on the phone with the machine read, in the light theme, '
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.light);
      await showHomeWithMachine(tester, MachinePage.drawn);

      final captured = await _captureSurfaces(tester, _phoneSurfaces, 'light');

      expect(captured, _sizesOf(tester, _phoneSurfaces));
    },
  );

  testWidgets(
    'Given Home on the phone with the machine read, in the dark theme, '
    'when its kit surface is captured alone, '
    'then the capture is as big as its surface.',
    (tester) async {
      setSystemBrightness(tester, Brightness.dark);
      await showHomeWithMachine(tester, MachinePage.drawn);

      final captured = await _captureSurfaces(tester, _phoneSurfaces, 'dark');

      expect(captured, _sizesOf(tester, _phoneSurfaces));
    },
  );
}

/// The team drawing's surfaces, by the name of their capture.
Map<String, Finder> get _teamSurfaces => {
  'rail': find.byType(Rail),
  'head': find.byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == '_ChatHead',
  ),
  'rows': find.byType(ChatList),
  'strip': find.byType(TeamStrip),
  'bubble': find
      .ancestor(
        of: find.textContaining('Before I choose', findRichText: true),
        matching: find.byType(DecoratedBox),
      )
      .first,
  'lines': find
      .ancestor(
        of: find.textContaining('From prototyper', findRichText: true),
        matching: find.byType(InfoRun),
      )
      .first,
  'live': find.byType(LiveLine),
  'composer': find.byType(Composer),
  'bar': find.byType(StatusBar),
};

/// The card drawing's: the decision's card in the thread.
Map<String, Finder> get _cardSurfaces => {
  'card': find.byType(DecisionCardView),
};

/// The failed drawing's: the blocked agent's card with its screen, and the
/// buttons at its foot.
Map<String, Finder> get _failedSurfaces => {
  'attention': find.byWidgetPredicate(
    (widget) => widget.runtimeType.toString() == '_ScreenCard',
  ),
  'buttons': find
      .ancestor(of: find.text('Deny'), matching: find.byType(Row))
      .at(1),
};

/// The emergency drawing's: the agent's screen in the chat's place.
Map<String, Finder> get _emergencySurfaces => {
  'emergency': find.byType(ScreenView),
};

/// The Machine panel's.
Map<String, Finder> get _machineSurfaces => {
  'machine': find.byType(MachinePanel),
};

/// The toast's.
Map<String, Finder> get _toastSurfaces => {'toast': find.byType(ToastFrame)};

/// The menu drawing's: the row's menu.
Map<String, Finder> get _menuSurfaces => {'menu': find.byType(ChatMenuPanel)};

/// The notes drawing's: the notes, and the find field above them.
Map<String, Finder> get _notesSurfaces => {
  'notes': find.byType(ProjectNotes),
  'field': find.byType(NotesFind),
};

/// The project drawing's: the Overview's tree.
Map<String, Finder> get _overviewSurfaces => {
  'overview': find.byType(ProjectOverview),
};

/// The pausing drawing's: the sheet.
Map<String, Finder> get _pausingSurfaces => {
  'pausing': find.byType(PausingSheet),
};

/// The phone's Home.
Map<String, Finder> get _phoneSurfaces => {'phone': find.byType(Home)};

/// Captures each of [surfaces] as `kit/<its name>.<theme>`, and gives each
/// capture's size, in pixels.
Future<Map<String, Size>> _captureSurfaces(
  WidgetTester tester,
  Map<String, Finder> surfaces,
  String theme,
) async => {
  for (final MapEntry(key: name, value: finder) in surfaces.entries)
    name: await captureElement(tester, finder, 'kit/$name.$theme'),
};

/// Each of [surfaces]' sizes, out to whole pixels at one pixel a point,
/// an edge within a rounding error of a whole pixel kept on it.
Map<String, Size> _sizesOf(
  WidgetTester tester,
  Map<String, Finder> surfaces,
) => {
  for (final MapEntry(key: name, value: finder) in surfaces.entries)
    name: () {
      final rect = windowRectOf(tester, finder);
      return Size(
        (rect.right - 1e-6).ceilToDouble() - (rect.left + 1e-6).floorToDouble(),
        (rect.bottom - 1e-6).ceilToDouble() - (rect.top + 1e-6).floorToDouble(),
      );
    }(),
};
