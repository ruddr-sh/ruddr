import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show WidgetRef;

import '../model/review.dart' show CodeSide;
import 'code_layout.dart';
import 'files_state.dart';
import 'menu_toast.dart';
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

  /// The last go to a line that may be of another text than the one shown,
  /// until that one comes or proves the same.
  _Went? _went;

  /// The line of the text shown that the last go took the code to ([goTo]),
  /// and the row held for it, until its rows are laid out there: from then on
  /// it's a line you read, as any.
  ({int line, CodeHeld held})? _landing;

  /// Takes the code to [line], as a found line's go does, a third down,
  /// through the one path to a row ([goToCodeRow]; A164), by its row's id.
  /// [there] is told the row, by its id, as the code is there, and [absent]
  /// once the file is known not to have the line. With no [again], it's a line
  /// of the text shown: another text takes it wherever it stands in that one,
  /// as any line you read. Else [again], the read that says which line it is
  /// ([FilesShowing.readFor]), may bring another text, which has it by its
  /// number: past the end of the one shown, as a line written since that was
  /// read, it goes there then ([textComes]; A625).
  void goTo(
    int line, {
    ValueChanged<Object>? there,
    VoidCallback? absent,
    Future<FilesAgain?>? again,
  }) {
    if (!_scroll.hasClients) return;
    _landing = null;
    _went = null;
    void may(_Went went) {
      if (again == null) return;
      _went = went;
      unawaited(
        again.then((read) {
          went.waits = false;
          if (read == null || !identical(_went, went)) return;
          final gone = !went.lands && read.file.lines.length < line;
          // It was a line of the text shown all along, or there's none.
          if (gone || went.lands && !read.another) _went = null;
          if (gone) absent?.call();
        }),
      );
    }

    final rows = _layout.rows;
    final at = _rowOf(line);
    if (at < 0) {
      if (again == null) return absent?.call();
      final pixels = _scroll.position.pixels;
      final first = _layout.rowInView(_layout.metrics.top, pixels);
      may(
        _Went(
          line,
          lands: false,
          row: first == null ? null : rows[first].id,
          at: first == null ? 0 : _layout.inView(first, pixels),
          there: there,
          absent: absent,
          again: again,
        ),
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
    if (held == null) return;
    _landing = again == null ? (line: line, held: held) : null;
    may(_Went(line, lands: true, row: id, at: held.at));
  }

  /// Another text of the file at [path] comes: the line that keeps its place
  /// by what it says, wherever the text has it now ([stand]), and how far down
  /// the view it stands: the one you read, from [under] what covers the code's
  /// top. None at that top with nothing resting on a line, which stays there;
  /// nor where a go went until you scroll, whose line is the one of that
  /// number in the text that its read brings, as what found it read it: it
  /// goes there now if it couldn't. One on its way to a line of the text shown
  /// keeps that line (A617).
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
      // One read before the go's own came first: that one says where it is.
      if (went.waits) _went = went;
      if (!went.lands) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (_rowOf(went.line) < 0) return;
          goTo(
            went.line,
            there: went.there,
            absent: went.absent,
            again: went.waits ? went.again : null,
          );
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

  /// The place among the rows of the one that shows [line]; -1 for none.
  int _rowOf(int line) => _layout.rows.indexWhere(
    (row) => row is CodeLine && row.line.newLine == line,
  );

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

/// Where a go took the code to [line] ([FileStands.goTo]), and what tells that
/// you haven't scrolled since: [row], none in a file with none, and how far
/// down the view it stood, [at]. [lands] is whether the text shown holds the
/// line, [row] its own; else [row] is the first in view, and [there] or
/// [absent] is still to be told, once [again] is done. It [waits] until then.
class _Went {
  _Went(
    this.line, {
    required this.lands,
    required this.row,
    required this.at,
    this.there,
    this.absent,
    this.again,
  });

  final int line;
  final bool lands;
  final Object? row;
  final double at;
  final ValueChanged<Object>? there;
  final VoidCallback? absent;
  final Future<FilesAgain?>? again;
  var waits = true;
}

/// Says that the file at [path] has no [line], as a go to it finds, once it's
/// known (A625): on both devices, in the toast at the window's foot.
void sayNoLine(WidgetRef ref, String path, int line) => ref
    .read(menuToastProvider.notifier)
    .show("Line $line isn't in ${path.split('/').last}");
