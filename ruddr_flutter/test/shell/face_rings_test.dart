import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/chat.dart';
import 'package:ruddr_flutter/src/shell/chat_list.dart';
import 'package:ruddr_flutter/src/shell/project_view.dart';
import 'package:ruddr_flutter/src/shell/team.dart';
import 'package:ruddr_flutter/src/theme/form_factor.dart';
import 'package:ruddr_flutter/src/widgets/glyph.dart';

import '../support/app.dart';
import '../support/avatars.dart';
import '../support/fixtures.dart';
import '../support/focus.dart';
import '../support/heavy_project.dart';
import '../support/machine.dart';
import '../support/machine_fixtures.dart';
import '../support/motion.dart';
import '../support/pause_all.dart';
import '../support/pause_all_fixtures.dart';

// With the window away, a face at work wears a ring in place of moving,
// which stands outside its square (Avatar.reach). A list whose faces stand
// on the edge of what cuts them cuts the ring too, once it scrolls (A482,
// L567): each list of the desktop's shell that shows a face at work is held
// here, from its first row to its last.

/// [chats], each agent at work, heard from as the page's rows were drawn.
List<Chat> atWork(Iterable<Chat> chats) => [
  for (final chat in chats)
    chat.copyWith(
      state: AgentState.working,
      word: 'working',
      latestAt: ChatState.drawnAt,
    ),
];

/// Eight chats, each at work, Observações among them, none with a team.
final eightAtWork = atWork([
  for (final chat in PauseAllPage.running)
    if (chat.coordinator == null) chat.copyWith(members: const []),
]);

/// A desktop window as short as one can be, near enough: too short for any
/// list here whole.
const shortWindow = Size(1280, FormFactor.desktopFromHeight + 10);

/// The scroll nearest around what [row] finds first.
Finder scrollAround(Finder row) =>
    find.ancestor(of: row.first, matching: find.byType(Scrollable)).first;

/// This PC's rows, which scroll under its bar.
final machineRows = scrollAround(inMachinePanel(find.text('AGENTS')));

/// This PC as page 24 draws it, its agents at work.
FakeBackend pcAtWork() => FakeBackend(
  chats: atWork(ChatState.atRest),
  projects: Projects.all,
  machine: MachineDrawn.pc,
  disk: MachineDrawn.pcDisk,
);

/// You leave the window that [frame] frames, and each face at work comes to
/// its ring.
Future<void> leaveWindow(WidgetTester tester, FakeFrame frame) async {
  frame.focused.value = false;
  await tester.pump();
  await tester.pump(motionLimit);
}

void main() {
  testWidgets(
    'Given eight chats at work in a window too short for their rows, and the window away, '
    'when the rail is scrolled from its top to its end, '
    'then the ring of each is whole.',
    (tester) async {
      final frame = FakeFrame();
      await showDesktop(
        tester,
        FakeBackend(chats: eightAtWork, projects: Projects.all),
        window: shortWindow,
        frame: frame,
      );
      await leaveWindow(tester, frame);

      final rings = await ringsThrough(
        tester,
        scrollAround(find.byType(ChatRow)),
      );

      expect((rings.scrolls, rings.worn), (true, 8));
      expect(rings.cut, isEmpty);
    },
  );

  testWidgets(
    'Given eight chats at work, Observações waiting on your answers, in a window too short for their rows, and the window away, '
    "when Chats' Focus lens, Needs you first, is scrolled from its top to its end, "
    'then the ring of each is whole.',
    (tester) async {
      final frame = FakeFrame();
      await showDesktop(
        tester,
        ObservacoesWaits.backend(chats: eightAtWork),
        window: shortWindow,
        frame: frame,
      );
      await lookThrough(tester, 'Focus');
      await leaveWindow(tester, frame);

      final first = focusLines(tester).take(2).toList();
      final rings = await ringsThrough(
        tester,
        scrollAround(find.byType(ChatRow)),
      );

      expect(first, [FocusPart.needsYou.label, 'Observações']);
      expect((rings.scrolls, rings.worn), (true, 8));
      expect(rings.cut, isEmpty);
    },
  );

  testWidgets("Given Search's team of three, each at work, "
      "when its team's strip is opened and you leave the window, "
      'then the ring of each of its faces is whole.', (tester) async {
    final frame = FakeFrame();
    await showDesktop(
      tester,
      FakeBackend(chats: atWork(TeamState.atRest), projects: Projects.all),
      window: shortWindow,
      frame: frame,
    );
    await showChat(tester, TeamState.search.id);

    await tester.tap(find.byType(TeamButton));
    await tester.pump();
    await tester.pump(motionLimit);
    await leaveWindow(tester, frame);

    final rings = ringsIn(
      tester,
      find.byType(TeamStrip),
      top: true,
      foot: true,
    );
    expect(rings.worn, hasLength(3));
    expect(rings.cut, isEmpty);
  });

  testWidgets(
    "Given atlas's twenty agents at work in a window too short for its Overview, and the window away, "
    'when its Overview is scrolled from its top to its end, '
    'then the ring of each is whole.',
    (tester) async {
      final frame = FakeFrame();
      await showDesktop(
        tester,
        FakeBackend(
          chats: atWork(HeavyProject.chats(20)),
          projects: const [
            HeavyProject.atlas,
            HeavyProject.harbor,
            HeavyProject.tide,
          ],
        ),
        window: shortWindow,
        frame: frame,
      );
      await showProject(tester, HeavyProject.atlas.id);
      await leaveWindow(tester, frame);

      final rings = await ringsThrough(
        tester,
        scrollAround(find.byType(TreeRow)),
      );

      expect((rings.scrolls, rings.worn), (true, 20));
      expect(rings.cut, isEmpty);
    },
  );

  testWidgets(
    'Given This PC open on Memory with its 2 more opened, its six agents at work, in a window too short for its rows, and the window away, '
    'when its rows are scrolled from their top to their end, '
    'then the ring of each is whole.',
    (tester) async {
      final frame = FakeFrame();
      await showDesktop(tester, pcAtWork(), window: shortWindow, frame: frame);
      await openMachinePanel(tester, findGlyph(Glyphs.ram));
      await tapInMachine(tester, find.text('2 more'));
      await leaveWindow(tester, frame);

      final rings = await ringsThrough(tester, machineRows);

      expect((rings.scrolls, rings.worn), (true, 6));
      expect(rings.cut, isEmpty);
    },
  );

  testWidgets(
    'Given This PC open on CPU with its 2 more opened, its six agents at work, in a window too short for its rows, and the window away, '
    'when its rows are scrolled from their top to their end, '
    'then the ring of each is whole.',
    (tester) async {
      final frame = FakeFrame();
      await showDesktop(tester, pcAtWork(), window: shortWindow, frame: frame);
      await openMachinePanel(tester, findGlyph(Glyphs.cpu));
      await tapInMachine(tester, find.text('2 more'));
      await leaveWindow(tester, frame);

      final rings = await ringsThrough(tester, machineRows);

      expect((rings.scrolls, rings.worn), (true, 6));
      expect(rings.cut, isEmpty);
    },
  );

  testWidgets(
    'Given eight chats at work in a window too short for them all, and the window away, '
    "when Pause all is held its whole second, and its sheet's list scrolled from its top to its end, "
    'then the ring of each is whole.',
    (tester) async {
      final frame = FakeFrame();
      await showDesktop(
        tester,
        FakeBackend(chats: eightAtWork, projects: Projects.all),
        window: shortWindow,
        frame: frame,
      );
      await pullHold(tester, holdButton('Pause all'));
      await leaveWindow(tester, frame);

      final rings = await ringsThrough(
        tester,
        find.descendant(of: pausingSheet, matching: find.byType(Scrollable)),
      );

      expect((rings.scrolls, rings.worn), (true, 8));
      expect(rings.cut, isEmpty);
    },
  );
}
