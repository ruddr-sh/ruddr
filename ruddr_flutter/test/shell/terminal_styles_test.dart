import 'package:flutter_test/flutter_test.dart';
import 'package:ruddr_flutter/src/backend/fake_backend.dart';
import 'package:xterm2/xterm.dart';

import '../support/fixtures.dart';
import '../support/motion.dart' show motionLimit, settle;
import '../support/terminal.dart';
import 'live_terminal_test.dart'
    show
        letItDraw,
        narrowLine,
        openRetryFixScreen,
        retryFixShowing,
        screenView,
        watchFromAnotherView;
import 'screen_view_test.dart' show clickIntoScreen, keysNote;

// The agent's terminal draws only the underlines its agent asks for (L295;
// terminal.md): a sequence with a private prefix, as `ESC [ > 4 ; 2 m`,
// which sets the keyboard's modifyOtherKeys as a TUI starts, is never read
// as SGR's underline, and a colon's sub-parameters stay with their
// parameter, `4:3` an underline and never a background. And its two notes
// stand one under the other at its top right, the narrow line first.

/// How the last line of the screen view's terminal holding [text] draws
/// it, a mark a letter: `U` underlined, in any of its styles, curly as
/// `4:3` asks too (L297), `.` not.
String underlinesOf(WidgetTester tester, String text) {
  final (line, from) = _whereIs(tester, text);
  return [
    for (var at = from; at < from + text.length; at++)
      line.getAttributes(at) & CellAttr.underlineMask != 0 ? 'U' : '.',
  ].join();
}

/// Whether the last line of the screen view's terminal holding [text]
/// draws it on the terminal's own ground, no colour behind any letter.
bool onItsGround(WidgetTester tester, String text) {
  final (line, from) = _whereIs(tester, text);
  return [
    for (var at = from; at < from + text.length; at++) line.getBackground(at),
  ].every((ground) => ground & CellColor.typeMask == CellColor.normal);
}

/// The last line of the screen view's terminal holding [text], and the
/// column it starts at.
(BufferLine, int) _whereIs(WidgetTester tester, String text) {
  final lines = tester
      .widget<TerminalView>(terminalIn(screenView))
      .terminal
      .buffer
      .lines;
  for (var at = lines.length - 1; at >= 0; at--) {
    final from = lines[at].getText().indexOf(text);
    if (from >= 0) return (lines[at], from);
  }
  throw StateError('No line of the terminal holds "$text".');
}

void main() {
  group("Given Retry fix's screen open,", () {
    late FakeBackend backend;

    setUp(() => backend = retryFixShowing(FailedState.screen));

    testWidgets(
      'when its agent sets the keys\' modifyOtherKeys, ESC [ > 4 ; 2 m, and then prints plain words, '
      'then no letter of them is underlined.',
      (tester) async {
        await openRetryFixScreen(tester, backend);

        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\r\n\x1b[>4;2mplain words',
        );
        await letItDraw(tester);

        expect(underlinesOf(tester, 'plain words'), '...........');
      },
    );

    testWidgets(
      'when its agent prints "curly" after ESC [ 4 : 3 m, then " after" after ESC [ 4 : 0 m, '
      'then "curly" alone is underlined.',
      (tester) async {
        await openRetryFixScreen(tester, backend);

        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\r\n\x1b[4:3mcurly\x1b[4:0m after',
        );
        await letItDraw(tester);

        expect(underlinesOf(tester, 'curly after'), 'UUUUU......');
      },
    );

    testWidgets(
      'when its agent prints "curly" after ESC [ 4 : 3 m, then " after" after ESC [ 4 : 0 m, '
      "then both stand on the terminal's own ground.",
      (tester) async {
        await openRetryFixScreen(tester, backend);

        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\r\n\x1b[4:3mcurly\x1b[4:0m after',
        );
        await letItDraw(tester);

        expect(onItsGround(tester, 'curly after'), isTrue);
      },
    );

    testWidgets(
      'when its agent prints "before ", then "between" after ESC [ 4 m, then " after" after ESC [ 24 m, '
      'then "between" alone is underlined.',
      (tester) async {
        await openRetryFixScreen(tester, backend);

        backend.printOnTerminal(
          ChatState.retryFix.id,
          '\r\nbefore \x1b[4mbetween\x1b[24m after',
        );
        await letItDraw(tester);

        expect(
          underlinesOf(tester, 'before between after'),
          '.......UUUUUUU......',
        );
      },
    );

    testWidgets(
      "when a phone's view 56 columns wide watches its terminal too, and you click into it, "
      'then the narrow line stands above the keys note, apart from it.',
      (tester) async {
        await openRetryFixScreen(tester, backend);

        watchFromAnotherView(backend, cols: 56, rows: 40);
        await letItDraw(tester);
        await tester.pump(motionLimit);
        await clickIntoScreen(tester);
        await settle(tester);

        expect(
          tester.getRect(narrowLine).bottom <= tester.getRect(keysNote).top,
          isTrue,
        );
      },
    );
  });
}
