import 'dart:async';

import 'package:flutter/services.dart';
import 'package:xterm2/xterm.dart' as xterm;

import '../model/web_address.dart';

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
/// ([terminalTextIn]), as Ctrl+C does with something selected, and lets go
/// of it, so that the next Ctrl+C goes to the program, as in VS Code's own
/// terminal on Windows; false, and nothing copied, with nothing selected,
/// when Ctrl+C goes to the program (terminal.md, *Ctrl+C copies what you
/// selected*).
bool copyTerminalSelection(
  xterm.Terminal terminal,
  xterm.TerminalController selection,
) {
  final text = terminalTextIn(terminal, selection);
  if (text == null) return false;
  unawaited(Clipboard.setData(ClipboardData(text: text)));
  selection.clearSelection();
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
/// it takes, as [_Run] reads it on through a line's end and as every text's
/// is read ([webAddressesIn]); null where none is.
({Uri address, xterm.CellOffset last})? _addressAt(
  xterm.Terminal terminal,
  xterm.CellOffset cell,
) {
  final run = _Run.around(terminal, cell);
  if (run == null) return null;
  for (final (:start, :end, :address) in webAddressesIn(run.text)) {
    if (run.at < start || run.at >= end) continue;
    return (address: address, last: run.cells[end - 1]);
  }
  return null;
}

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
    bool holds(int x, int y) => inAddress(codeAt(x, y));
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
