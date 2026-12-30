/// The words of a line of a check's log (S970, A750; design page 149): the one
/// reading of what a program wrote for a terminal, by which the app draws a line
/// and the server finds words in it. Apart from the client's main library, as it
/// holds no protocol.
library;

/// What a terminal reads in a line, and never shows: a colour, its numbers the
/// first group (`ESC[1;31m`), which no other has; any other order (`ESC[2K`,
/// `ESC[?25l`); a link or a title (`ESC]…`); and a short one, of a character or
/// two, as `ESC(B`, which `tput sgr0` ends a colour with, and `ESC7`.
final terminalOrders = RegExp(
  '\x1b(?:'
  r'\[([0-9;:]*)m'
  '|'
  r'\[[0-?]*[ -/]*[@-~]'
  '|'
  r'\][^\x07\x1b]*(?:\x07|\x1b\\)?'
  '|'
  r'[ -/]*[0-Z\\^-~]'
  ')',
);

/// What of [raw], a line as it was written, stands once it's written whole: past
/// its last return to its start, but for one that ends it. So a line written over
/// itself, as a download's progress is, is what it said last.
String lastWrittenIn(String raw) {
  final line = raw.endsWith('\r') ? raw.substring(0, raw.length - 1) : raw;
  return line.substring(line.lastIndexOf('\r') + 1);
}

/// The words of [raw], a line as it was written, as they're drawn.
String logWordsOf(String raw) =>
    lastWrittenIn(raw).replaceAll(terminalOrders, '');
