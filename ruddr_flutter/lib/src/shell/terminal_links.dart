import 'dart:async';

import 'package:flutter/services.dart';
import 'package:xterm2/xterm.dart' as xterm;

import '../model/thread.dart' show webAddressOf;

// The links in an agent's live terminal and what you select in it
// (terminal.md, *Ctrl+click opens a link* and *Ctrl+C copies what you
// selected*), read from its cells as its screen shows them: an address that
// runs past a line's end goes on at the next line's start, whether the
// terminal wrapped it there or the program broke it there itself, as
// Claude's login screen does, and as hc's paint of any screen does, its
// lines each written apart.

/// The web address a click on [cell] of [terminal] opens: the link its
/// program marked there (OSC 8), else the address written there, one that
/// runs past a line's end onto the next read whole; null for none.
Uri? terminalLinkAt(xterm.Terminal terminal, xterm.CellOffset cell) =>
    webAddressOf(terminal.hyperlinkAt(cell)) ??
    _addressAt(terminal, cell)?.address;

/// What [selection] holds of [terminal]'s screen, as the clipboard takes
/// it: as the terminal's own copy reads it ([xterm.Buffer.getText]), each
/// line without the room at its end and a line it wrapped joined to the one
/// before; and an address that runs past a line's end onto the next joined
/// too, as one line. A selection of room alone is that room. Null with
/// nothing selected.
String? terminalTextIn(
  xterm.Terminal terminal,
  xterm.TerminalController selection,
) {
  final buffer = terminal.buffer;
  final range = selection.selectionFor(buffer)?.normalized;
  if (range == null) return null;
  final parts = <xterm.BufferRange>[];
  if (range is xterm.BufferRangeBlock) {
    parts.add(range);
  } else {
    // Read apart at each line an address runs on from, and joined.
    var from = range.begin;
    for (var row = range.begin.y; row < range.end.y; row++) {
      if (row + 1 >= buffer.height || buffer.lines[row + 1].isWrapped) {
        continue;
      }
      if (!_runsOn(terminal, row)) continue;
      parts.add(
        xterm.BufferRangeLine(from, xterm.CellOffset(terminal.viewWidth, row)),
      );
      from = xterm.CellOffset(0, row + 1);
    }
    parts.add(xterm.BufferRangeLine(from, range.end));
  }
  final text = [for (final part in parts) buffer.getText(part, true)].join();
  return text.isEmpty ? buffer.getText(range) : text;
}

/// Puts what [selection] holds of [terminal]'s screen on the clipboard
/// ([terminalTextIn]), as Ctrl+C does with something selected; false, and
/// nothing copied, with nothing selected, when Ctrl+C goes to the program
/// (terminal.md, *Ctrl+C copies what you selected*).
bool copyTerminalSelection(
  xterm.Terminal terminal,
  xterm.TerminalController selection,
) {
  final text = terminalTextIn(terminal, selection);
  if (text == null) return false;
  unawaited(Clipboard.setData(ClipboardData(text: text)));
  return true;
}

/// Whether an address runs from the end of [row] of [terminal]'s screen
/// onto the start of the next.
bool _runsOn(xterm.Terminal terminal, int row) {
  if (row < 0) return false;
  final address = _addressAt(
    terminal,
    xterm.CellOffset(terminal.viewWidth - 1, row),
  );
  return address != null && address.last.y > row;
}

/// The address written at [cell] of [terminal]'s screen, and the last cell
/// it takes, as [_Run] reads it on through a line's end: one with a web
/// scheme, its end's punctuation left out, as a sentence's or a bracket's
/// around it; null where none is.
({Uri address, xterm.CellOffset last})? _addressAt(
  xterm.Terminal terminal,
  xterm.CellOffset cell,
) {
  final run = _Run.around(terminal, cell);
  if (run == null) return null;
  final text = run.text;
  // Each scheme starts an address, but one that is a value in the address
  // before it, after its `=`, as a sign-in's address to come back to is,
  // or a part of its path, after a `/`, as an archived page's is.
  final starts = [
    for (final match in _scheme.allMatches(text))
      if (match.start == 0 ||
          !_within.contains(text[match.start - 1]) ||
          !text.substring(0, match.start).contains(_scheme))
        match.start,
    text.length,
  ];
  for (var each = 0; each < starts.length - 1; each++) {
    final from = starts[each];
    final to = _endOf(text, from, starts[each + 1]);
    if (run.at < from || run.at >= to) continue;
    final address = webAddressOf(text.substring(from, to));
    if (address == null) return null;
    return (address: address, last: run.cells[to - 1]);
  }
  return null;
}

/// What comes just before a scheme that holds it in the address before it.
const _within = '=/';

final _scheme = RegExp('https?://', caseSensitive: false);

/// Where the address that starts at [from] in [text] ends, at [to] at the
/// furthest: before the punctuation that ends a sentence, a quote, a
/// closing bracket with no opening one in it, and an opening one that
/// opens what follows it, as `(` before a second address.
int _endOf(String text, int from, int to) {
  var end = to;
  while (end > from) {
    final last = text[end - 1];
    final address = text.substring(from, end);
    final closes = switch (last) {
      ')' => '('.allMatches(address).length < ')'.allMatches(address).length,
      ']' => '['.allMatches(address).length < ']'.allMatches(address).length,
      _ => '.,:;!?\'"(['.contains(last),
    };
    if (!closes) break;
    end--;
  }
  return end;
}

/// The characters an address may hold, one to a cell: printable ASCII but
/// a space and those that end one in a message, `<`, `>`, `"`, a backtick,
/// braces, `|`, `\` and `^`; and any other letter, digit or mark, as a
/// page named café's é, but no space, symbol or line, as a box drawn
/// around it.
bool _inAddress(int codePoint) => codePoint < 0x80
    ? codePoint > 0x20 &&
          codePoint < 0x7f &&
          !'<>"`{}|\\^'.contains(String.fromCharCode(codePoint))
    : _letter.hasMatch(String.fromCharCode(codePoint));

final _letter = RegExp(r'[\p{L}\p{N}\p{M}]', unicode: true);

/// The run of an address's characters around a cell of a terminal's
/// screen, [text], in [cells], the cell's own at [at]: on through a line's
/// end where its last cell and the next line's first both hold one, and
/// back through a line's start the same way.
final class _Run {
  _Run(this.text, this.cells, this.at);

  final String text;
  final List<xterm.CellOffset> cells;
  final int at;

  static _Run? around(xterm.Terminal terminal, xterm.CellOffset cell) {
    final lines = terminal.buffer.lines;
    final width = terminal.viewWidth;
    int codeAt(int x, int y) =>
        y >= 0 && y < lines.length && x < lines[y].length
        ? lines[y].getCodePoint(x)
        : 0;
    bool holds(int x, int y) => _inAddress(codeAt(x, y));
    if (!holds(cell.x, cell.y)) return null;
    // Back to its first cell.
    var (x, y) = (cell.x, cell.y);
    while (true) {
      if (x > 0 && holds(x - 1, y)) {
        x--;
      } else if (x == 0 && holds(width - 1, y - 1)) {
        (x, y) = (width - 1, y - 1);
      } else {
        break;
      }
    }
    // On to its last, each cell in turn.
    final cells = <xterm.CellOffset>[];
    final text = StringBuffer();
    var at = 0;
    while (true) {
      if (x == cell.x && y == cell.y) at = cells.length;
      cells.add(xterm.CellOffset(x, y));
      text.writeCharCode(codeAt(x, y));
      if (x < width - 1 && holds(x + 1, y)) {
        x++;
      } else if (x == width - 1 && holds(0, y + 1)) {
        (x, y) = (0, y + 1);
      } else {
        break;
      }
    }
    return _Run(text.toString(), cells, at);
  }
}
