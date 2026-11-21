import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';
import 'package:xterm/xterm.dart';

import 'motion.dart';

/// The agent's live terminal drawn in [view], a screen view or the phone's
/// screen.
Finder terminalIn(Finder view) =>
    find.descendant(of: view, matching: find.byType(TerminalView));

/// What [view]'s live terminal shows, line by line from the first it
/// keeps, each without the room at its end, the empty lines at its foot
/// left out.
String terminalText(WidgetTester tester, Finder view) {
  final lines = tester
      .widget<TerminalView>(terminalIn(view))
      .terminal
      .buffer
      .lines;
  final text = [
    for (var line = 0; line < lines.length; line++)
      lines[line].getText().trimRight(),
  ];
  while (text.isNotEmpty && text.last.isEmpty) {
    text.removeLast();
  }
  return text.join('\n');
}

/// The size [view]'s live terminal is drawn at, in cells.
({int cols, int rows}) terminalSize(WidgetTester tester, Finder view) {
  final terminal = tester.widget<TerminalView>(terminalIn(view)).terminal;
  return (cols: terminal.viewWidth, rows: terminal.viewHeight);
}

/// Where in the window the middle of the cell at [column] on [line] of
/// [view]'s live terminal is, each counted from 0 at the top left of what
/// it keeps.
Offset terminalCell(
  WidgetTester tester,
  Finder view, {
  required int line,
  required int column,
}) {
  final terminal = tester
      .state<TerminalViewState>(terminalIn(view))
      .renderTerminal;
  return terminal.localToGlobal(
    terminal.getOffset(CellOffset(column, line)) +
        terminal.cellSize.center(Offset.zero),
  );
}

/// Where in the window [view]'s live terminal shows: the room it pans in,
/// which may be narrower than the terminal.
Rect terminalShows(WidgetTester tester, Finder view) => tester.getRect(
  find
      .ancestor(of: terminalIn(view), matching: find.byType(GlideScrollView))
      .first,
);

/// Takes the keys of the agent's screen, as Take the keys at its foot does,
/// and lets where you type come in.
Future<void> takeTheKeys(WidgetTester tester) async {
  await tester.tap(find.text('Take the keys'));
  await tester.pump();
  await tester.pump(motionLimit);
  await tester.pump();
}

/// Clicks into [view]'s live terminal, which takes the keys once you took
/// them ([takeTheKeys]).
Future<void> clickIntoTerminal(WidgetTester tester, Finder view) async {
  await tester.tap(terminalIn(view));
  // Past the terminal's wait for a second click.
  await tester.pump(kDoubleTapTimeout);
}
