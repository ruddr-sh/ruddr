import 'package:flutter/gestures.dart'
    show PointerDeviceKind, kDoubleTapTimeout;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/shell/live_terminal.dart' show TerminalScreen;
import 'package:ruddr_flutter/src/widgets/wheel_glide.dart';
import 'package:xterm2/xterm.dart';

/// The agent's live terminal drawn in [view], a screen view or the phone's
/// screen.
Finder terminalIn(Finder view) =>
    find.descendant(of: view, matching: find.byType(TerminalView));

/// What [view]'s live terminal shows, line by line from the first it
/// keeps, a line it wrapped at its edge read whole, each without the room
/// at its end, the empty lines at its foot left out.
String terminalText(WidgetTester tester, Finder view) {
  final lines = tester
      .widget<TerminalView>(terminalIn(view))
      .terminal
      .buffer
      .lines;
  final text = <String>[];
  for (var line = 0; line < lines.length; line++) {
    final shown = lines[line].getText();
    if (lines[line].isWrapped && text.isNotEmpty) {
      text.last = (text.last + shown).trimRight();
    } else {
      text.add(shown.trimRight());
    }
  }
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

/// Where in the window the middle of the cell [at] characters into [text]
/// is, on the first line of [view]'s live terminal that shows [text].
Offset terminalCellOf(
  WidgetTester tester,
  Finder view,
  String text, {
  int at = 0,
}) {
  final line = terminalLineOf(tester, view, text);
  final column = _linesOf(tester, view)[line].indexOf(text);
  return terminalCell(tester, view, line: line, column: column + at);
}

/// The first line of [view]'s live terminal that shows [text], counted
/// from its top, as a program moves its cursor there.
int terminalLineOf(WidgetTester tester, Finder view, String text) {
  final lines = _linesOf(tester, view);
  for (var line = 0; line < lines.length; line++) {
    if (lines[line].contains(text)) return line;
  }
  throw StateError('no line of the terminal shows $text');
}

/// The text of each line of [view]'s live terminal.
List<String> _linesOf(WidgetTester tester, Finder view) {
  final lines = tester
      .widget<TerminalView>(terminalIn(view))
      .terminal
      .buffer
      .lines;
  return [
    for (var line = 0; line < lines.length; line++) lines[line].getText(),
  ];
}

/// Where in the window [view]'s live terminal shows: the room it pans in,
/// which may be narrower than the terminal.
Rect terminalShows(WidgetTester tester, Finder view) => tester.getRect(
  find
      .ancestor(of: terminalIn(view), matching: find.byType(GlideScrollView))
      .first,
);

/// Clicks into [view]'s live terminal, in the middle of where it shows,
/// which takes the keys, with [kind]: a touch, or the mouse, as the desktop
/// clicks in a panel whose words you select, whose selection takes a
/// touch's tap where no line is.
Future<void> clickIntoTerminal(
  WidgetTester tester,
  Finder view, {
  PointerDeviceKind kind = PointerDeviceKind.touch,
}) async {
  await tester.tapAt(terminalShows(tester, view).center, kind: kind);
  // Past the terminal's wait for a second click.
  await tester.pump(kDoubleTapTimeout);
}

/// What each key the app presses types into an agent's terminal, as a
/// terminal sends it to a program in its default modes: an arrow in the
/// cursor's normal mode, and Esc and Ctrl+C with no kitty flags pushed.
const keyBytes = (
  esc: '\x1b',
  enter: '\r',
  tab: '\t',
  backspace: '\x7f',
  ctrlC: '\x03',
  up: '\x1b[A',
  down: '\x1b[B',
  right: '\x1b[C',
  left: '\x1b[D',
);

/// What a terminal reports to its program as it takes the focus, once the
/// program asked for it (mode 1004), as Claude's login screen does: no key
/// of yours.
const focusInReport = '\x1b[I';

/// The size of one cell of [view]'s live terminal, as it draws it.
Size terminalCellSize(WidgetTester tester, Finder view) =>
    tester.state<TerminalViewState>(terminalIn(view)).renderTerminal.cellSize;

/// The room [view]'s live terminal keeps inside its ground, around its
/// cells.
EdgeInsets terminalPadding(WidgetTester tester, Finder view) => tester
    .widget<TerminalScreen>(
      find.descendant(of: view, matching: find.byType(TerminalScreen)),
    )
    .padding;

/// hc 0.1.18's paint of a terminal 30 by 6 whose program pushed kitty's
/// keyboard flags, `CSI > 1 u`, on its main screen and printed ready, as a
/// sized watch's first output brought it from a scratch core: its modes
/// reset, kitty's flags among them (`CSI = 0 ; 1 u`), then its screen,
/// then the flags it holds set again (`CSI = 1 ; 1 u`).
const hcPaintKittyPushed =
    '\x18\x1b[!p\x1b[?2026l\x1b[?9l\x1b[?1000l\x1b[?1001l\x1b[?1002l'
    '\x1b[?1003l\x1b[?1004l\x1b[?1005l\x1b[?1006l\x1b[?1015l\x1b[?1016l'
    '\x1b[?2004l\x1b[?1l\x1b[?66l\x1b[?2031l\x1b[?2048l\x1b[=0;1u'
    '\x1b[?1049l\x1b[?1047l\x1b[?47l\x1b[H\x1b[2J\x1b[3g\x1b[9G\x1bH'
    '\x1b[17G\x1bH\x1b[25G\x1bH\x1b[Hready\x1b[2;1H\x1b[0m\x1b[=1;1u'
    '\x1b[?9001l';

/// hc 0.1.18's paint, as [hcPaintKittyPushed], of a program that pushed
/// kitty's keyboard flags on its main screen, then went to the alternate
/// one and pushed them there too, and printed ready there: kitty's flags
/// reset on the main screen, and those of the alternate one, the screen in
/// force, set after it.
const hcPaintKittyPushedOnAlternate =
    '\x18\x1b[!p\x1b[?2026l\x1b[?9l\x1b[?1000l\x1b[?1001l\x1b[?1002l'
    '\x1b[?1003l\x1b[?1004l\x1b[?1005l\x1b[?1006l\x1b[?1015l\x1b[?1016l'
    '\x1b[?2004l\x1b[?1l\x1b[?66l\x1b[?2031l\x1b[?2048l\x1b[=0;1u'
    '\x1b[?1049l\x1b[?1047l\x1b[?47l\x1b[H\x1b[2J\x1b[?1049h\x1b[3g\x1b[9G'
    '\x1bH\x1b[17G\x1bH\x1b[25G\x1bH\x1b[Hready\x1b[2;1H\x1b[0m'
    '\x1b[=1;1u\x1b[?9001l';

/// The sign-in address on [hcPaintClaudeLogin], whole: a made-up one, as
/// long as the one the probe's Claude showed.
const claudeLoginUrl =
    'https://claude.ai/oauth/authorize?z-ProbeLoginWrapsHere0'
    'OntoTheNextLineWhole123';

/// hc 0.1.18's paint of Claude Code 2.1.337's login screen, on a terminal 56
/// by 40, as a viewer attaching brought it from a scratch core (A252's
/// probe: Claude in a sandbox of no login, reaching neither the owner's
/// files nor Windows): its sign-in address, [claudeLoginUrl], broken by
/// Claude over two lines, the first filling its line, and marked as no
/// link, as hc's paint marks none.
const hcPaintClaudeLogin =
    '\x18\x1b[!p\x1b[?2026l\x1b[?9l\x1b[?1000l\x1b[?1001l\x1b[?1002l'
    '\x1b[?1003l\x1b[?1004l\x1b[?1005l\x1b[?1006l\x1b[?1015l\x1b[?1016l'
    '\x1b[?2004l\x1b[?1l\x1b[?66l\x1b[?2031l\x1b[?2048l\x1b[=0;1u\x1b[?1049l'
    '\x1b[?1047l\x1b[?47l\x1b[H\x1b[2J\x1b[?25l\x1b[?1004h\x1b[?2004h'
    '\x1b[?2031h\x1b[3g\x1b[9G\x1bH\x1b[17G\x1bH\x1b[25G\x1bH\x1b[33G\x1bH'
    '\x1b[41G\x1bH\x1b[49G\x1bH\x1b[H\x1b[0m\x1b[38;5;174mWelcome to Claude '
    'Code \x1b[0m\x1b[38;5;246mv2.1.337\x1b[0m\r\n'
    '........................................................\r\n'
    '..\r\n'
    '\r\n'
    '     *                                       █████▓▓░\r\n'
    '                                 *         ███▓░     ░░\r\n'
    '            ░░░░░░                        ███▓░\r\n'
    '    ░░░   ░░░░░░░░░░                      ███▓░\r\n'
    '   ░░░░░░░░░░░░░░░░░░░    \x1b[0m\x1b[1m*                \x1b[0m██▓░░'
    '      ▓\r\n'
    '                                             ░▓▓███▓▓░\r\n'
    '\x1b[0m\x1b[38;5;246m *                                 ░░░░\x1b[0m\r\n'
    '\x1b[0m\x1b[38;5;246m                                 ░░░░░░░░\x1b[0m'
    '\r\n'
    '\x1b[0m\x1b[38;5;246m                               ░░░░░░░░░░░░░░░░'
    '\x1b[0m\r\n'
    '      \x1b[0m\x1b[38;5;174m █████████\x1b[0m\r\n'
    '\x1b[0m\x1b[38;5;246m*\x1b[0m\r\n'
    '      \x1b[0m\x1b[38;5;174m██▄█████▄██                        \x1b[0m'
    '\x1b[1m*\x1b[0m\r\n'
    '      \x1b[0m\x1b[38;5;174m █████████      \x1b[0m*\r\n'
    '.......\x1b[0m\x1b[38;5;174m█ █   █ █\x1b[0m'
    '........................................\r\n'
    '..\r\n'
    '\r\n'
    ' Browser didn\'t open? Use the URL below to sign in \x1b[0m'
    '\x1b[38;5;246m(c to\x1b[0m\r\n'
    ' \x1b[0m\x1b[38;5;246mcopy)\x1b[0m\r\n'
    '\r\n'
    '\x1b[0m\x1b[38;5;246mhttps://claude.ai/oauth/authorize?'
    'z-ProbeLoginWrapsHere0\x1b[0m\r\n'
    '\x1b[0m\x1b[38;5;246mOntoTheNextLineWhole123\x1b[0m\r\n'
    '\r\n'
    ' \x1b[0m\x1b[38;5;246mHold Shift while selecting to use your terminal\'s'
    ' nativ\x1b[0m\r\n'
    '\x1b[0m\x1b[38;5;246me copy\x1b[0m\r\n'
    '\r\n'
    ' Paste code here if prompted\r\n'
    ' \x1b[0m\x1b[38;5;246m> \x1b[0m\x1b[7m \x1b[0m\r\n'
    '\r\n'
    ' \x1b[0m\x1b[38;5;246mEsc to go back\x1b[0m\x1b[>4;2m\x1b[31;4H\x1b[0m'
    '\x1b[=5;1u\x1b(B\x1b[?1004h';
