import 'dart:async';

import 'package:flutter/widgets.dart';

import 'code_layout.dart';
import 'review_code.dart';
import 'review_left.dart';
import 'review_state.dart' show linesMoved;

/// Where a file's code stands in Files, on the desktop and on the phone, as
/// another text of it takes the place of the one it shows (L630; A575): the
/// one kept from before giving way to what's read again as you come back.
class FileStands {
  FileStands(this._layout, this._scroll);

  final CodeLayout _layout;
  final ScrollController _scroll;

  /// The line the last go took the code to, until another text comes, and
  /// what tells that you haven't scrolled since: a row, none in a file with
  /// none, and how far down the view it stood. [lands] is whether the text
  /// shown holds the line, the row its own; else the first in view. [there]
  /// is still to be told that the code is there.
  ({int line, bool lands, Object? row, double at, ValueChanged<Object>? there})?
  _went;

  /// Takes the code to [line], as a found line's go does, a third down,
  /// through the one path to a row ([goToCodeRow]; A164), by its row's id.
  /// Past the end of the text it shows, as a line written since that was
  /// read, it goes there once another comes ([textComes]). [there] is told
  /// the line's row, by its id, as the code is there.
  void goTo(int line, {ValueChanged<Object>? there}) {
    if (!_scroll.hasClients) return;
    final rows = _layout.rows;
    final at = rows.indexWhere(
      (row) => row is CodeLine && row.line.newLine == line,
    );
    if (at < 0) {
      final pixels = _scroll.position.pixels;
      final first = _layout.rowInView(_layout.metrics.top, pixels);
      _went = (
        line: line,
        lands: false,
        row: first == null ? null : rows[first].id,
        at: first == null ? 0 : _layout.inView(first, pixels),
        there: there,
      );
      return;
    }
    final id = rows[at].id;
    unawaited(
      goToCodeRow(
        _layout,
        _scroll,
        CodeRowOf(id),
        glide: Duration.zero,
      ).then((_) => there?.call(id)),
    );
    // Held there already, for the frame that lays it out.
    _went = switch (_layout.held) {
      final held? => (
        line: line,
        lands: true,
        row: id,
        at: held.at,
        there: null,
      ),
      null => null,
    };
  }

  /// Another text comes: whether the line you read keeps its place by what
  /// it says, wherever the text has it now ([stand]). Not at the code's top
  /// with nothing resting on a line, which stays there; nor where a go went
  /// until you scroll, whose line is the one of that number in the text that
  /// comes, as what found it read it: it goes there now if it couldn't.
  bool textComes() {
    final went = _went;
    _went = null;
    if (!_scroll.hasClients) return false;
    final pixels = _scroll.position.pixels;
    if (went != null && _stillAt(went.row, went.at, pixels)) {
      if (!went.lands) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          goTo(went.line, there: went.there);
          _went = null;
        });
      }
      return false;
    }
    return _layout.readAt(pixels) != null;
  }

  /// Whether [row] still stands [at] down the view, its top [pixels] down
  /// its scroll; so too with no row.
  bool _stillAt(Object? row, double at, double pixels) {
    if (row == null) return true;
    final index = _layout.indexOf(row);
    return index != null && (_layout.inView(index, pixels) - at).abs() < .5;
  }

  /// Stands [line], as the text [from] had it, [at] down the view as its
  /// rows are laid out next, wherever [to], their text now, has it; by its
  /// number without the two.
  void stand(
    CodeLines line, {
    required double at,
    List<String>? from,
    List<String>? to,
  }) {
    final rows = _layout.rows;
    final index = codeRowShowing(rows, linesMoved(line, from: from, to: to));
    if (index == null) return;
    holdCodeRow(
      _layout,
      _scroll,
      codeRowKeyOf(rows, index),
      at: at,
      until: Future<void>.value(),
    );
  }
}
