import 'dart:async';

import 'package:flutter/widgets.dart';

import '../model/review.dart' show CodeSide;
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

  /// The line of the text shown that the last go took the code to ([goTo]),
  /// and the row held for it, until its rows are laid out there: from then on
  /// it's a line you read, as any.
  ({int line, CodeHeld held})? _landing;

  /// Takes the code to [line], as a found line's go does, a third down,
  /// through the one path to a row ([goToCodeRow]; A164), by its row's id.
  /// Past the end of the text it shows, as a line written since that was
  /// read, it goes there once another comes ([textComes]). [there] is told
  /// the line's row, by its id, as the code is there. [ofText] for a line that
  /// the text shown is known to have there, as a thread's (A617): another text
  /// takes it wherever it stands in that one, as any line you read.
  void goTo(int line, {ValueChanged<Object>? there, bool ofText = false}) {
    if (!_scroll.hasClients) return;
    _landing = null;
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
    final held = _layout.held;
    _landing = ofText && held != null ? (line: line, held: held) : null;
    _went = held == null || ofText
        ? null
        : (line: line, lands: true, row: id, at: held.at, there: null);
  }

  /// Another text of the file at [path] comes: the line that keeps its place
  /// by what it says, wherever the text has it now ([stand]), and how far down
  /// the view it stands: the one you read, from [under] what covers the code's
  /// top. None at that top with nothing resting on a line, which stays there;
  /// nor where a go went until you scroll, whose line is the one of that
  /// number in the text that comes, as what found it read it: it goes there
  /// now if it couldn't. One on its way to a line of the text shown keeps that
  /// line (A617).
  ({CodeLines line, double at})? textComes(
    String path, {
    required double under,
  }) {
    final went = _went;
    final landing = _landing;
    _went = null;
    _landing = null;
    if (!_scroll.hasClients) return null;
    final position = _scroll.position;
    final pixels = position.pixels;
    if (landing case (
      :final line,
      :final held,
    ) when identical(held, _layout.held)) {
      return (
        line: (file: path, first: line, last: line, side: CodeSide.head),
        at: held.at,
      );
    }
    if (went != null && _stillAt(went.row, went.at, pixels)) {
      if (!went.lands) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          goTo(went.line, there: went.there);
          _went = null;
        });
      }
      return null;
    }
    if (_layout.readAt(pixels) == null) return null;
    return codeLineRead(
      _layout,
      pixels,
      tall: position.viewportDimension,
      under: under,
    );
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
