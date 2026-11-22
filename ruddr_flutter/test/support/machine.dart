import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:ruddr_flutter/src/model/machine.dart';
import 'package:ruddr_flutter/src/phone/machine_foot.dart';
import 'package:ruddr_flutter/src/shell/machine_panel.dart';
import 'package:ruddr_flutter/src/shell/status_bar.dart';
import 'package:ruddr_flutter/src/widgets/chips.dart' show TabMark;
import 'package:ruddr_flutter/src/widgets/glyph.dart';
import 'package:ruddr_flutter/src/widgets/hold_button.dart';

import 'app.dart';
import 'captures.dart';
import 'decision_panel.dart' show wordsIn;
import 'machine_fixtures.dart';
import 'motion.dart';
import 'phone.dart';

// The status bar, the Machine panel and the phone's foot, as their tests
// open them and read them.

/// Starts the app on [backend] in a desktop window the size of the shell
/// page's, or [window], at the time its figures were read, and lets the
/// machine's first reading reach the status bar.
Future<void> showDesktop(
  WidgetTester tester,
  FakeBackend backend, {
  Size? window,
}) async {
  setDesktopDrawingSize(tester);
  if (window != null) tester.view.physicalSize = window;
  await pumpApp(
    tester,
    backend: backend,
    frame: FakeFrame(),
    clock: drawingClock(MachinePage.readAt),
  );
  await deliver(tester);
}

/// Starts the app on [backend] at the phone drawing's size, at the time
/// the shell page's figures were read, and lets the machine's first reading
/// reach Home's foot.
Future<void> showPhone(WidgetTester tester, FakeBackend backend) async {
  setPhoneDrawingSize(tester);
  await pumpApp(
    tester,
    backend: backend,
    clock: drawingClock(MachinePage.readAt),
  );
  await deliver(tester);
}

/// Tells [backend]'s watches of the machine its new reading [machine], as
/// the server does at each change, and lets it reach the window.
Future<void> tellMachine(
  WidgetTester tester,
  FakeBackend backend,
  Machine machine,
) async {
  backend.machine = machine;
  await deliver(tester);
}

/// The status bar at the window's foot.
final statusBar = find.byType(StatusBar);

/// What [finder] finds in the status bar, or in the Machine panel over it.
Finder onBar(Finder finder) => find.descendant(of: statusBar, matching: finder);

/// The Machine panel, over the status bar or in the phone's sheet.
final machinePanel = find.byType(MachinePanel);

/// What [finder] finds in the Machine panel.
Finder inMachinePanel(Finder finder) =>
    find.descendant(of: machinePanel, matching: finder);

/// The machine's line at Home's foot.
final machineFoot = find.byType(MachineFoot);

/// What [finder] finds in Home's foot.
Finder onFoot(Finder finder) =>
    find.descendant(of: machineFoot, matching: finder);

/// The words the status bar reads of the machine, in order from its left
/// end, while the Machine panel is closed: Pause all's, at its end, left
/// out.
List<String> barWords(WidgetTester tester) => _machineWords(tester, statusBar);

/// The words the Machine panel reads, in reading order, from its head.
List<String> panelWords(WidgetTester tester) => wordsIn(tester, machinePanel);

/// The words Home's foot reads of the machine, in order from its left end,
/// while the Machine panel is closed: Pause all's, at its end, left out.
List<String> footWords(WidgetTester tester) =>
    _machineWords(tester, machineFoot);

/// The words drawn in what [finder] finds, as [wordsIn] reads them, but for
/// those of Pause all's or Resume all's hold.
List<String> _machineWords(WidgetTester tester, Finder finder) => [
  for (final element
      in find
          .descendant(of: finder, matching: find.byType(RichText))
          .evaluate())
    if (element.findAncestorWidgetOfExactType<HoldButton>() == null)
      if ((element.widget as RichText).text.toPlainText() case final words
          when words.isNotEmpty)
        words,
];

/// Clicks [finder] in the status bar, and lets the Machine panel it opens
/// grow to its end.
Future<void> openMachinePanel(WidgetTester tester, Finder finder) async {
  await tester.tap(onBar(finder));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// [glyph]'s figure in the status bar itself, outside the Machine panel
/// over it, whose tiles draw the same marks.
Finder barFigure(GlyphData glyph) => find.byElementPredicate(
  (element) =>
      element.widget is Glyph &&
      (element.widget as Glyph).data == glyph &&
      element.findAncestorWidgetOfExactType<StatusBar>() != null &&
      element.findAncestorWidgetOfExactType<MachinePanel>() == null,
);

/// Taps Home's foot, and lets the Machine panel's sheet it opens rise to
/// its end.
Future<void> openMachineSheet(WidgetTester tester) async {
  await tester.tap(machineFoot);
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The name of the tile Machine shows picked, the one its raised ground
/// lies under, or null with none.
String? pickedTile(WidgetTester tester) {
  final mark = tester.getRect(inMachinePanel(find.byType(TabMark)));
  return [
    for (final name in ['CPU', 'Memory', 'Disk'])
      if (mark.contains(tester.getCenter(inMachinePanel(find.text(name)))))
        name,
  ].firstOrNull;
}

/// Taps what [finder] finds in the Machine panel, a tile, a row or a
/// button, and lets what it opens come to its end.
Future<void> tapInMachine(WidgetTester tester, Finder finder) async {
  await tester.tap(inMachinePanel(finder));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// The words the Machine panel reads from [from] up to, not with, [to].
List<String> machineWordsBetween(WidgetTester tester, String from, String to) {
  final words = panelWords(tester);
  return words.sublist(words.indexOf(from), words.indexOf(to));
}
