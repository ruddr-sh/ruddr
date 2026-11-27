import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding, Ticker;
import 'package:flutter/widgets.dart';

import '../model/review.dart' show ReviewLine;
import '../theme/motion.dart';
import 'code_wrap.dart';
import 'review_code.dart';

// The rows of a pane of code as they're laid out (A133; lifted from Files'
// rows worked out once, A118), for Files and the review alike: where each
// starts, how tall each stands as its lines wrap (A134), and which stands
// where, worked out once each time the rows, the wrap or the pane's width
// change, never for a frame. A row that moves, a fold growing open, a change
// folding into its divider, a definition's card growing or a thread opening
// inline, moves its own height alone, and the code follows it with no
// build. The code's one list, positioned_sliver_list's, takes its heights
// from here (review-speed/p4 B), as do its tip and its clicks, so that none
// of them is ever corrected; but for a thread's card, which is measured as
// it's laid out, the rows under it standing again once the frame is drawn.

/// The rows a pane of code shows and where they stand: those laid out with
/// [lay], their places worked out once, each line as many rows tall as its
/// pane wraps it ([wrapAt]); while some of them move, their heights as they
/// move, the code placed again on [moved] once for each frame of it,
/// however many move, with no build; once all have come to rest, the rows
/// at rest, told to its listeners.
/// What the cursor's line ends with past its text (A153's blame), in a
/// line's own pixels: its row's [id], the [room] it takes whole, and the
/// [lead] its first words take.
typedef CodeCursorRoom = ({Object id, double room, double lead});

/// The room what a line says at its end takes past its text, in a line's
/// own pixels (A150, S201): show diff's or hide diff's, [diff], and the
/// same change's count, `same change ×3`, [same] before its number, each
/// of whose digits takes [digit].
@immutable
final class CodeEnds {
  const CodeEnds({this.diff = 0, this.same = 0, this.digit = 0});

  static const none = CodeEnds();

  final double diff;
  final double same;
  final double digit;

  /// The room the same change's count takes, standing in [count] places.
  double sameOf(int count) => same + digit * '$count'.length;

  @override
  bool operator ==(Object other) =>
      other is CodeEnds &&
      other.diff == diff &&
      other.same == same &&
      other.digit == digit;

  @override
  int get hashCode => Object.hash(diff, same, digit);
}

class CodeLayout extends ChangeNotifier {
  List<CodeRow> _rows = const [];
  List<CodeRow> _settled = const [];

  /// The rows as they stand now: those moving while any moves, then those
  /// at rest.
  List<CodeRow> get rows => _rows;

  /// The rows as they come to rest, where a pick or a peek aims.
  List<CodeRow> get settled => _settled;

  /// How its lines stand across its pane: wrapped at its width or not.
  CodeWrap _wrap = CodeWrap.none;
  CodeWrap get wrap => _wrap;

  /// How tall its rows stand on the device it's drawn on, the desktop's
  /// real size or the phone's own ([wrapAt]).
  CodeMetrics _metrics = CodeMetrics.desktop;
  CodeMetrics get metrics => _metrics;

  /// How much room what a line says at its end takes past its text
  /// ([wrapAt]): show diff or hide diff, on the line that says it
  /// ([CodeLine.saysDiff]), and the same change's count, on its change's
  /// first line ([CodeLine.same]).
  CodeEnds _ends = CodeEnds.none;

  /// The room [row]'s ends take past its text as its rows wrap: show
  /// diff's on a line whose room moves with it ([CodeLine.endsRoom]), and
  /// the same change's.
  double _wrapRoomOf(CodeLine row) =>
      (row.endsRoom != null ? _ends.diff : 0) +
      _sameRoomOf(row) +
      _cursorLeadOf(row);

  /// The room the same change's count takes on [row] ([CodeLine.same]).
  double _sameRoomOf(CodeLine row) => switch (row.same) {
    final count? => _ends.sameOf(count),
    null => 0,
  };

  /// The cursor's line and what it ends with past its text ([endCursor]).
  CodeCursorRoom? _cursorEnd;

  /// The lines a row more of the cursor's end stands on, by their rows'
  /// ids: the cursor's, its row growing open as its motion goes, and those
  /// it left, their rows folding away; each with its end's first words'
  /// room, and how far its row stands, from 0 to 1.
  final _cursorRows = <Object, ({double lead, Animation<double> grown})>{};

  /// The room the cursor's end takes on [row] as its rows wrap: its first
  /// words' ([CodeCursorRoom.lead]), on a line its row more stands on.
  double _cursorLeadOf(CodeLine row) => _cursorRows[row.id]?.lead ?? 0;

  /// Whether the cursor's end, its first words taking [lead], takes [row]
  /// a row more: its line wrapped, its last row not holding them past
  /// what it ends with already ([withEndsRoom]).
  bool _rowMoreOf(CodeLine row, double lead) {
    if (!_wrap.wraps || lead <= 0) return false;
    final rows = rowsOf(row.line);
    final ends = (row.endsRoom != null ? _ends.diff : 0) + _sameRoomOf(row);
    return withEndsRoom(rows, row.line.text, _wrap, ends + lead).count >
        withEndsRoom(rows, row.line.text, _wrap, ends).count;
  }

  /// Each line's rows, as worked out for the wrap they were ([rowsOf]);
  /// and those of each line with show diff's room, from its line's rows and
  /// the room it took ([endsRowOf]).
  final _lineRows = Expando<(CodeWrap, CodeRows)>();
  final _endsRows = Expando<(CodeRows, double, CodeRows)>();

  /// How a definition's card wraps its lines, as its pane's do; and the
  /// rows of each card's lines, by its lines, as worked out for the wrap
  /// they were ([peekRowsOf]).
  CodeWrap _peekWrap = CodeWrap.none;
  final _peekRows = Expando<(CodeWrap, List<CodeRows>)>();

  /// Each of [rows]' own height at rest, a line's text's as its lines
  /// wrap; how tall show diff's row of its own stands, for a line whose
  /// room takes one ([endsRowOf]), which it takes as far as its room
  /// stands; and, for a line growing open with the lines around it, how
  /// tall those before it stand, and all of them together.
  Float64List _own = Float64List(0);
  Float64List? _endsRow;

  /// Each line whose row past its text the same change's count takes
  /// alone ([CodeLine.same]), which stands at rest, show diff's room or
  /// not (S201).
  Float64List? _sameRow;
  Float64List? _above;
  Float64List? _whole;

  /// How wide its widest line stands whole, in a line's own pixels, with
  /// what stands at its end: how far the code scrolls sideways, unwrapped.
  double _widest = 0;

  /// How wide its widest line stands whole ([_widest]), the cursor's line
  /// with what it ends with among them ([endCursor]).
  double get widest {
    final end = _cursorEnd;
    final at = end == null ? null : indexOf(end.id);
    final row = at == null ? null : _rows[at];
    if (end == null || row is! CodeLine) return _widest;
    return math.max(_widest, _widthOf(row, rowsOf(row.line)) + end.room);
  }

  /// Which of its heights stand: a new one each time they change, but for
  /// the frames of their motions, which [moved] tells.
  int _version = 0;
  int get version => _version;

  /// Down the code, where each of [rows] starts but for the heights of
  /// those that move, and, last, how tall the still ones are all together;
  /// those that move, by their indexes in order; and what they move by.
  List<double> _still = const [0];
  List<int> _moving = const [];
  Set<Animation<double>> _motions = const {};

  /// The rows that move now, by their indexes in order.
  List<int> get moving => _moving;

  /// How tall the moving rows are together, up to each of them in order,
  /// as they stand this frame: worked out once a frame, as the first place
  /// is asked after their motions moved, so that each place asked is a
  /// search, not a sum, however many rows move, as a large change's lines
  /// do as it folds into its divider.
  List<double>? _movedBy;

  /// Where each of [settled] starts, and, last, how tall they all are with
  /// the room at their foot, once asked; each row's index by its id, once
  /// asked.
  List<double>? _settledOffsets;
  Map<Object, int>? _ids;

  final _moved = _Ticks();

  /// Whether its rows moved since [moved] last ticked; and whether it's
  /// gone.
  bool _untold = false;
  bool _gone = false;

  /// Its lines' tokens and spans, kept with them as the rows change
  /// ([CodeLineCache]), for the desktop's code and the phone's.
  final lines = CodeLineCache();

  /// Ticks as the rows that move do, once a frame, for what follows their
  /// places, as the code's list and a margin's cards; and once their
  /// heights change with the wrap.
  Listenable get moved => _moved;

  /// [line]'s rows as its pane wraps it now, worked out once for each wrap.
  CodeRows rowsOf(ReviewLine line) {
    final kept = _lineRows[line];
    if (kept != null && (identical(kept.$1, _wrap) || kept.$1 == _wrap)) {
      return kept.$2;
    }
    final rows = lineRowsOf(line.text, _wrap);
    _lineRows[line] = (_wrap, rows);
    return rows;
  }

  /// How wide [row] stands unwrapped, its line's [rows] whole, with show
  /// diff at its end, past its text, on its check's line, and the same
  /// change's count before it: what the lines scroll sideways to take in
  /// ([widest]).
  double _widthOf(CodeLine row, CodeRows rows) =>
      rows.width + (row.saysDiff ? _ends.diff : 0) + _sameRoomOf(row);

  /// [row]'s rows as its pane draws it now: its line's ([rowsOf]), with
  /// the row of its own show diff takes past its text on the line that says
  /// it ([CodeLine.saysDiff]; [endsRowOf]).
  CodeRows rowsAt(CodeLine row) =>
      (row.saysDiff || row.same != null || _cursorLeadOf(row) > 0) &&
          endsRowOf(row)
      ? _withEnds(row)
      : rowsOf(row.line);

  /// Whether show diff's room past [row]'s text takes a row of its own, its
  /// text's last row not holding it ([withEndsRoom]), on a line that has
  /// that room ([CodeLine.endsRoom]); worked out once for each wrap.
  bool endsRowOf(CodeLine row) =>
      (row.endsRoom != null || row.same != null || _cursorLeadOf(row) > 0) &&
      _wrapRoomOf(row) > 0 &&
      _withEnds(row).count > rowsOf(row.line).count;

  CodeRows _withEnds(CodeLine row) {
    final rows = rowsOf(row.line);
    final ends = _wrapRoomOf(row);
    final kept = _endsRows[row.line];
    if (kept != null && identical(kept.$1, rows) && kept.$2 == ends) {
      return kept.$3;
    }
    final room = withEndsRoom(rows, row.line.text, _wrap, ends);
    _endsRows[row.line] = (rows, ends, room);
    return room;
  }

  /// The rows of [peek]'s lines as its card wraps them (L216; [peekWrapOf]),
  /// as the code's lines wrap, worked out once for each wrap; none while
  /// its definition is on its way.
  List<CodeRows>? peekRowsOf(CodePeek peek) {
    final lines = peek.read?.lines;
    if (lines == null) return null;
    // A list's places stand one row each, cut at the card's end (A136).
    if (peek.read?.uses != null) {
      return [for (final _ in lines) const CodeRows([], width: 0)];
    }
    final wrap = _peekWrap;
    final kept = _peekRows[lines];
    if (kept != null && (identical(kept.$1, wrap) || kept.$1 == wrap)) {
      return kept.$2;
    }
    final rows = [for (final line in lines) lineRowsOf(line, wrap)];
    _peekRows[lines] = (wrap, rows);
    return rows;
  }

  /// How tall [peek]'s card is drawn, its lines as it wraps them: as tall
  /// as it stands open while it glides shorter into what it read, and as
  /// tall as it settles at while it glides taller, cut at its foot as it
  /// grows, so that what it read stands whole in it all along.
  double cardOf(CodePeek peek) {
    final rows = peekRowsOf(peek);
    return math.max(peek.wholeIn(rows), peek.settledIn(rows));
  }

  /// How tall [row], not a line, stands now: a definition's card with its
  /// lines as it wraps them, where the device draws one; a thread inline as
  /// far as it has grown, its card as last measured.
  double _heightOf(CodeRow row) => switch (row) {
    final CodePeek peek when _metrics.drawsPeek => peek.heightIn(
      peekRowsOf(peek),
    ),
    final CodeThread thread when _metrics.drawsPeek => thread.heightIn(
      _cards[thread.id],
    ),
    _ => _metrics.heightOf(row),
  };

  /// How tall each thread inline stands open, its card with the room around
  /// it, by its row's id, as last measured ([measured]); and whether the
  /// rows stand again for one that changed, once the frame is drawn.
  final _cards = <Object, double>{};
  bool _measuring = false;

  /// The thread inline named [id] stands [whole] tall open, as its card was
  /// laid out ([CodeThreadBox]): it stands so at once, and, once the frame
  /// is drawn, the rows under it stand again where it leaves them, told to
  /// what follows their places, as its card grows, a reply coming in or a
  /// box growing a line.
  void measured(Object id, double whole) {
    if (_cards[id] == whole) return;
    _cards[id] = whole;
    if (_measuring) return;
    _measuring = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _measuring = false;
      if (_gone) return;
      _settledOffsets = null;
      _place(_rows);
      _moved.tick();
      notifyListeners();
    });
  }

  /// How tall [row] stands at rest, a line as many rows as it wraps into.
  double restOf(CodeRow row) => switch (row) {
    final CodeLine line => rowsAt(line).count * _metrics.line,
    CodeFolding(:final lines) =>
      lines.fold(0, (rows, line) => rows + rowsOf(line).count) * _metrics.line,
    _ => _heightOf(row),
  };

  /// Its lines wrap as [wrap] has it, as its pane is laid out at a width or
  /// its wrap is turned on or off: the rows stand again, each line as many
  /// rows tall as it takes, and, once the frame is drawn, what follows
  /// their places hears of it ([moved]). A line that says show diff, or
  /// the same change's count, takes the room [ends] has for it past its
  /// text. Whether any height changed.
  bool wrapAt(
    CodeWrap wrap, {
    CodeMetrics metrics = CodeMetrics.desktop,
    CodeEnds ends = CodeEnds.none,
  }) {
    if (wrap == _wrap && metrics == _metrics && ends == _ends) return false;
    _wrap = wrap;
    _peekWrap = peekWrapOf(wrap);
    _metrics = metrics;
    _ends = ends;
    _settledOffsets = null;
    _place(_rows);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_gone) _moved.tick();
    });
    return true;
  }

  /// The cursor's line, [end]'s row, ends with what takes its room past its
  /// text, its first words its lead; or no line does, for none. Unwrapped,
  /// the lines scroll sideways as far as it reaches ([widest]). Wrapped, a
  /// line whose last row doesn't hold its first words takes a row more,
  /// growing open as the motion [move] gives it goes, from 0 to 1, the code
  /// below gliding down; the line it leaves folds that row away as its own
  /// motion goes, from 1 to 0, the code gliding back up (motion.md: what
  /// opens grows from where it was asked, and folds back there). With no
  /// [move], at once. The rows stand again as such a row comes or goes,
  /// and, once the frame is drawn, what follows their places hears of it
  /// ([moved]). Whether any height changed.
  bool endCursor(
    CodeCursorRoom? end, {
    Animation<double> Function(Object id, {required bool opens})? move,
  }) {
    final was = _cursorEnd;
    _cursorEnd = end;
    final before = {..._cursorRows};
    if (was?.id == end?.id) {
      if (was?.lead == end?.lead) return false;
      // Its words read again, as its blame came: the same row, its room
      // as they take it now.
      final kept = end == null ? null : _cursorRows[end.id];
      if (end != null && kept != null) {
        _cursorRows[end.id] = (lead: end.lead, grown: kept.grown);
      }
    } else {
      // The line it left folds its row away; the one it's on grows one.
      if (was != null) {
        if (_cursorRows.remove(was.id) case final kept?) {
          _endMotion(
            was.id,
            kept.lead,
            move?.call(was.id, opens: false) ?? kAlwaysDismissedAnimation,
          );
        }
      }
      if (end != null) {
        final at = indexOf(end.id);
        final row = at == null ? null : _rows[at];
        if (row is CodeLine && _rowMoreOf(row, end.lead)) {
          _endMotion(
            end.id,
            end.lead,
            move?.call(end.id, opens: true) ?? kAlwaysCompleteAnimation,
          );
        }
      }
    }
    _dropFolded();
    // No line's rows changed, as along lines whose last rows hold it.
    if (mapEquals(before, _cursorRows)) return false;
    _settledOffsets = null;
    _place(_rows);
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (!_gone) _moved.tick();
    });
    return true;
  }

  /// [id]'s line stands its cursor's row more, its first words [lead], as
  /// far as [grown] goes, heard of as it moves.
  void _endMotion(Object id, double lead, Animation<double> grown) {
    _cursorRows[id] = (lead: lead, grown: grown);
    if (!grown.isAnimating) return;
    grown
      ..addListener(_endTicked)
      ..addStatusListener(_endRested);
  }

  void _endTicked() {
    _movedBy = null;
    _ticked();
  }

  /// A cursor's row more came to rest: once none moves, the rows stand
  /// again, those folded away gone.
  void _endRested(AnimationStatus status) {
    if (_gone || _cursorRows.values.any((each) => each.grown.isAnimating)) {
      return;
    }
    _dropFolded();
    _settledOffsets = null;
    _place(_rows);
    _untold = false;
    _moved.tick();
    notifyListeners();
  }

  /// The rows more of lines the cursor left, once folded away, and the
  /// motions of those at rest, no longer heard.
  void _dropFolded() {
    for (final MapEntry(key: id, value: (:grown, lead: _)) in [
      ..._cursorRows.entries,
    ]) {
      if (grown.isAnimating) continue;
      grown
        ..removeListener(_endTicked)
        ..removeStatusListener(_endRested);
      if (grown.value <= 0 && id != _cursorEnd?.id) _cursorRows.remove(id);
    }
  }

  /// Lays out [rows], those of them that move moving as their motions go
  /// ([CodeRow.motions]), and [settled], as they'll stand at rest, [rows]
  /// unless given: [rows] stand until none of their motions moves, then
  /// [settled] do. Its listeners hear of it once.
  void lay(List<CodeRow> rows, {List<CodeRow>? settled}) {
    for (final motion in _motions) {
      motion
        ..removeListener(_ticked)
        ..removeStatusListener(_rested);
    }
    _settled = settled ?? rows;
    _settledOffsets = null;
    _motions = {
      if (!identical(rows, _settled))
        for (final row in rows) ...row.motions,
    };
    if (_motions.any((motion) => motion.isAnimating)) {
      for (final motion in _motions) {
        motion
          ..addListener(_ticked)
          ..addStatusListener(_rested);
      }
      _place(rows);
    } else {
      _motions = const {};
      _place(_settled);
    }
    notifyListeners();
  }

  /// [rows] stand: each one's own height, where each still one starts, and
  /// which move.
  void _place(List<CodeRow> rows) {
    _rows = rows;
    _ids = null;
    _version++;
    final own = Float64List(rows.length);
    Float64List? endsRow, sameRow, above, whole;
    var widest = 0.0;
    // The lines growing open together, from the first of them, and how
    // tall those so far stand.
    var from = 0;
    var sum = 0.0;
    for (final (at, row) in rows.indexed) {
      // A change's removed lines folding together, as tall as their rows.
      if (row is CodeFolding) {
        own[at] = restOf(row);
        continue;
      }
      if (row is! CodeLine) {
        own[at] = _heightOf(row);
        continue;
      }
      final lineRows = rowsOf(row.line);
      own[at] = lineRows.count * _metrics.line;
      if (endsRowOf(row)) {
        (endsRow ??= Float64List(rows.length))[at] = 1;
        if (row.same != null &&
            withEndsRoom(
                  lineRows,
                  row.line.text,
                  _wrap,
                  _sameRoomOf(row),
                ).count >
                lineRows.count) {
          (sameRow ??= Float64List(rows.length))[at] = 1;
        }
      }
      // With show diff at its end, past its text, on its check's line, and
      // the same change's count before it.
      final width = _widthOf(row, lineRows);
      if (width > widest) widest = width;
      if (row.opens case final opens?) {
        above ??= Float64List(rows.length);
        whole ??= Float64List(rows.length);
        if (opens.at == 0) {
          from = at;
          sum = 0;
        }
        above[at] = sum;
        sum += own[at];
        if (opens.at == opens.count - 1) {
          for (var each = from; each <= at; each++) {
            whole[each] = sum;
          }
        }
      }
    }
    _own = own;
    _endsRow = endsRow;
    _sameRow = sameRow;
    _above = above;
    _whole = whole;
    _widest = widest;
    final still = List<double>.filled(rows.length + 1, 0);
    final moving = <int>[];
    var y = 0.0;
    for (final (at, row) in rows.indexed) {
      still[at] = y;
      // A line whose cursor's row more grows or folds moves with it.
      final ending = _cursorRows[row.id]?.grown.isAnimating ?? false;
      if ((row.motions.isEmpty || _motions.isEmpty) && !ending) {
        y += heightAt(at);
      } else {
        moving.add(at);
      }
    }
    still[rows.length] = y;
    _still = still;
    _moving = moving;
    _movedBy = null;
  }

  /// How tall row [index] of [rows] stands now: a line as many rows as it
  /// wraps into, with show diff's row as far as its room stands, as far as
  /// it has folded or grown open.
  double heightAt(int index) {
    final row = _rows[index];
    var own = _own[index];
    if (_endsRow?[index] case final rooms? when rooms > 0 && row is CodeLine) {
      // A row the same change's count takes alone stands at rest; one show
      // diff's room takes moves with it, and one the cursor's end takes
      // with its motion.
      final room = (_sameRow?[index] ?? 0) > 0
          ? 1.0
          : math.max(
              row.endsRoom?.value ?? 0,
              _cursorRows[row.id]?.grown.value ?? 0,
            );
      own += rooms * _metrics.line * room;
    }
    return switch (row) {
      CodeLine(opens: final opens?) => openedHeightIn(
        opens,
        own: own,
        above: _above![index],
        whole: _whole![index],
        fold: _metrics.fold,
      ),
      CodeLine(folding: null) => own,
      CodeLine(divider: true, :final folded) =>
        own + (_metrics.fold - own) * folded,
      CodeLine(:final folded) ||
      CodeFolding(:final folded) => own * (1 - folded),
      _ => _heightOf(row),
    };
  }

  /// The rows' motions moved: their places are worked out again as asked,
  /// and [moved] ticks once all of the frame's motions have. Flutter moves
  /// every animation of a frame first, then runs what they leave for the
  /// frame's microtasks, then builds and lays it out: [moved] ticks there,
  /// once, however many motions moved.
  void _ticked() {
    _movedBy = null;
    if (_untold) return;
    _untold = true;
    scheduleMicrotask(_tell);
  }

  void _tell() {
    if (!_untold || _gone) return;
    _untold = false;
    _moved.tick();
  }

  /// A motion ended: once none moves, the rows at rest stand.
  void _rested(AnimationStatus status) {
    if (status.isAnimating || _motions.any((motion) => motion.isAnimating)) {
      return;
    }
    for (final motion in _motions) {
      motion
        ..removeListener(_ticked)
        ..removeStatusListener(_rested);
    }
    _motions = const {};
    _place(_settled);
    _untold = false;
    _moved.tick();
    notifyListeners();
  }

  /// Where row [index] of [rows] starts down the code, its metrics' top in, as
  /// those above it stand now; at [index] past them, where their foot is.
  double offsetOf(int index) {
    final y = _metrics.top + _still[index];
    if (_moving.isEmpty) return y;
    final movedBy = _movedBy ??= _movingHeights();
    // How many of the moving rows stand above [index].
    var low = 0, high = _moving.length;
    while (low < high) {
      final middle = (low + high) ~/ 2;
      if (_moving[middle] < index) {
        low = middle + 1;
      } else {
        high = middle;
      }
    }
    return y + movedBy[low];
  }

  /// How tall the moving rows are together up to each of them, as they
  /// stand now: none before the first, all of them past the last.
  List<double> _movingHeights() {
    final heights = List<double>.filled(_moving.length + 1, 0);
    for (final (at, row) in _moving.indexed) {
      heights[at + 1] = heights[at] + heightAt(row);
    }
    return heights;
  }

  /// How tall the code is, with the room at its foot, as it stands now.
  double get extent => offsetOf(_rows.length) + _metrics.foot;

  /// Where each of [settled] starts, its metrics' top in, as its lines wrap, and,
  /// last, how tall they all are with the room at their foot.
  List<double> get settledOffsets => _settledOffsets ??= () {
    final offsets = <double>[];
    var y = _metrics.top;
    for (final row in _settled) {
      offsets.add(y);
      y += restOf(row);
    }
    return offsets..add(y + _metrics.foot);
  }();

  /// The index of the row named [id] among [rows]; none for one that
  /// isn't there.
  int? indexOf(Object id) =>
      (_ids ??= {for (final (at, row) in _rows.indexed) row.id: at})[id];

  /// The row [down] the code, past its top, as it stands now: the first
  /// above it, the last past them all; none for no rows.
  int? rowAt(double down) {
    if (_rows.isEmpty) return null;
    if (down < _metrics.top) return 0;
    var low = 0, high = _rows.length - 1;
    while (low < high) {
      final middle = (low + high + 1) ~/ 2;
      if (offsetOf(middle) <= down) {
        low = middle;
      } else {
        high = middle - 1;
      }
    }
    return low;
  }

  @override
  void dispose() {
    for (final motion in _motions) {
      motion
        ..removeListener(_ticked)
        ..removeStatusListener(_rested);
    }
    for (final (:grown, lead: _) in _cursorRows.values) {
      grown
        ..removeListener(_endTicked)
        ..removeStatusListener(_endRested);
    }
    _gone = true;
    _moved.dispose();
    super.dispose();
  }
}

/// How tall a pane of code's rows stand on the device it's drawn on: a
/// line's row, a divider, the room over the first row and under the last,
/// and a file's head. The desktop's are the review's real size, each row
/// as tall as it says ([CodeRow.height]); the phone draws its code at its
/// own size (L204), a divider and a generated file's alike, and no
/// definition's card.
@immutable
class CodeMetrics {
  const CodeMetrics._({
    required this.line,
    required this.fold,
    required this.top,
    required this.foot,
    this.head,
  });

  /// The desktop's, at the review's real size.
  static const desktop = CodeMetrics._(
    line: codeLineHeight,
    fold: codeFoldHeight,
    top: codeTop,
    foot: codeFoot,
  );

  /// The phone's, its file's head [head] tall, as its type lays it out.
  const CodeMetrics.phone({required double head})
    : this._(
        line: ReviewPhoneCode.lineHeight,
        fold: ReviewPhoneCode.foldHeight,
        top: ReviewPhoneCode.top,
        foot: ReviewPhoneCode.foot,
        head: head,
      );

  final double line;
  final double fold;
  final double top;
  final double foot;

  /// A file's head on the phone; none on the desktop, whose rows say.
  final double? head;

  /// Whether a definition's card stands in its code: on the desktop, not
  /// the phone.
  bool get drawsPeek => head == null;

  /// How tall [row], not a line, stands.
  double heightOf(CodeRow row) => switch ((head, row)) {
    (null, _) => row.height,
    (final head?, CodeHead()) => head,
    (_, CodePeek() || CodeThread()) => 0,
    _ => fold,
  };

  @override
  bool operator ==(Object other) =>
      other is CodeMetrics &&
      other.line == line &&
      other.fold == fold &&
      other.top == top &&
      other.foot == foot &&
      other.head == head;

  @override
  int get hashCode => Object.hash(line, fold, top, foot, head);
}

class _Ticks extends ChangeNotifier {
  void tick() => notifyListeners();
}

/// A row of a pane of code in its one list, named [id] in [layout], as
/// tall as [layout] has it now ([CodeLayout.heightAt]), its [child] laid
/// out at that height: laid out again for each tick of its
/// [CodeLayout.moved], with no build, as it grows or folds, so that what
/// the list measures of it is always what [layout] places, and the list's
/// estimates, [layout]'s heights too, are never corrected (review-speed/p4
/// B).
class CodeRowBox extends SingleChildRenderObjectWidget {
  const CodeRowBox({
    super.key,
    required this.layout,
    required this.id,
    required this.rest,
    required super.child,
  });

  final CodeLayout layout;
  final Object id;

  /// How tall it stands at rest ([CodeLayout.restOf]): laid out again once
  /// that changes, as its line wraps into more rows or fewer.
  final double rest;

  @override
  RenderCodeRowBox createRenderObject(BuildContext context) =>
      RenderCodeRowBox(layout, id, rest);

  @override
  void updateRenderObject(BuildContext context, RenderCodeRowBox renderObject) {
    renderObject
      ..codeLayout = layout
      ..id = id
      ..rest = rest;
  }
}

class RenderCodeRowBox extends RenderProxyBox {
  RenderCodeRowBox(this._layout, this._id, this._rest);

  double _rest;
  set rest(double value) {
    if (value == _rest) return;
    _rest = value;
    markNeedsLayout();
  }

  CodeLayout _layout;
  set codeLayout(CodeLayout value) {
    if (identical(value, _layout)) return;
    if (attached) {
      _layout.moved.removeListener(markNeedsLayout);
      value.moved.addListener(markNeedsLayout);
    }
    _layout = value;
    markNeedsLayout();
  }

  Object _id;
  set id(Object value) {
    if (value == _id) return;
    _id = value;
    markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    _layout.moved.addListener(markNeedsLayout);
  }

  @override
  void detach() {
    _layout.moved.removeListener(markNeedsLayout);
    super.detach();
  }

  @override
  void performLayout() {
    final at = _layout.indexOf(_id);
    final height = at == null ? 0.0 : _layout.heightAt(at);
    size = constraints.constrain(Size(constraints.maxWidth, height));
    child?.layout(BoxConstraints.tight(size));
  }

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    final at = _layout.indexOf(_id);
    return constraints.constrain(
      Size(constraints.maxWidth, at == null ? 0 : _layout.heightAt(at)),
    );
  }
}

/// A thread inline in a pane of code, named [id] in [layout] ([CodeThread]):
/// its [child], what it shows folded or open, laid out at the row's width
/// as tall as it takes, up to [room], and measured there ([CodeLayout.measured]);
/// itself as tall as the row has grown, its child cut at its foot. Laid out
/// again for each tick of the layout's motions, as its row's are.
class CodeThreadBox extends SingleChildRenderObjectWidget {
  const CodeThreadBox({
    super.key,
    required this.layout,
    required this.id,
    required this.room,
    required super.child,
  });

  final CodeLayout layout;
  final Object id;
  final double room;

  @override
  RenderCodeThreadBox createRenderObject(BuildContext context) =>
      RenderCodeThreadBox(layout, id, room);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderCodeThreadBox renderObject,
  ) {
    renderObject
      ..codeLayout = layout
      ..id = id
      ..room = room;
  }
}

class RenderCodeThreadBox extends RenderCodeRowBox {
  RenderCodeThreadBox(CodeLayout layout, Object id, this._room)
    : super(layout, id, 0);

  double _room;
  set room(double value) {
    if (value == _room) return;
    _room = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final width = constraints.maxWidth;
    final child = this.child;
    if (child != null) {
      child.layout(
        BoxConstraints(minWidth: width, maxWidth: width, maxHeight: _room),
        parentUsesSize: true,
      );
      _layout.measured(_id, child.size.height);
    }
    final at = _layout.indexOf(_id);
    size = constraints.constrain(
      Size(width, at == null ? 0 : _layout.heightAt(at)),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    if (child == null) return;
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      (Offset.zero & size).contains(position) &&
      super.hitTestChildren(result, position: position);

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// The code's one clock for its lines' motions (A133): each motion by its
/// key, from where it stood as it started, over its time, on the app's
/// curve, all on one ticker that ticks while any moves. What reads a motion
/// listens to it alone, with no build, so no line needs a clock of its own.
class CodeClock {
  CodeClock(TickerProvider vsync) {
    _ticker = vsync.createTicker(_ticked);
  }

  late final Ticker _ticker;
  Duration _now = Duration.zero;
  final _motions = <Object, CodeMotion>{};

  /// [key]'s motion to [to] over [duration], from where the one before it
  /// for [key] stands, else from [from]; one of no time stands at [to] at
  /// once.
  CodeMotion move(
    Object key, {
    required double from,
    required double to,
    required Duration duration,
  }) {
    final start = _motions.remove(key)?.value ?? from;
    final motion = CodeMotion._(this, start, to, _now, duration);
    if (duration == Duration.zero || start == to) {
      motion._end();
      return motion;
    }
    _motions[key] = motion;
    if (!_ticker.isActive) {
      _now = Duration.zero;
      motion._from = Duration.zero;
      unawaited(_ticker.start());
    }
    return motion;
  }

  /// [key]'s motion while it moves; none once it has come to rest.
  CodeMotion? of(Object key) => _motions[key];

  void _ticked(Duration elapsed) {
    _now = elapsed;
    for (final motion in [..._motions.values]) {
      motion._ticked(elapsed);
      if (!motion.isAnimating) {
        _motions.removeWhere((_, each) => identical(each, motion));
      }
    }
    if (_motions.isEmpty) _ticker.stop();
  }

  void dispose() {
    _motions.clear();
    _ticker.dispose();
  }
}

/// A motion of the code's clock ([CodeClock]): from [_start] to [_to] over
/// its time on the app's curve, moving forward until it comes to rest.
class CodeMotion extends Animation<double>
    with
        AnimationEagerListenerMixin,
        AnimationLocalListenersMixin,
        AnimationLocalStatusListenersMixin {
  CodeMotion._(this._clock, this._start, this._to, this._from, this._time)
    : _value = _start;

  final CodeClock _clock;
  final double _start;
  final double _to;
  Duration _from;
  final Duration _time;
  double _value;
  AnimationStatus _status = AnimationStatus.forward;

  @override
  double get value => _value;

  @override
  AnimationStatus get status => _status;

  void _ticked(Duration now) {
    if (_status != AnimationStatus.forward) return;
    final t = ((now - _from).inMicroseconds / _time.inMicroseconds).clamp(
      0.0,
      1.0,
    );
    _value = _start + (_to - _start) * Motion.curve.transform(t);
    notifyListeners();
    if (t >= 1) _end();
  }

  /// Comes to rest at its end, as told to its listeners.
  void _end() {
    if (_status == AnimationStatus.completed) return;
    _value = _to;
    _status = AnimationStatus.completed;
    notifyListeners();
    notifyStatusListeners(_status);
  }

  @override
  String toString() =>
      'CodeMotion(${_start.toStringAsFixed(2)} → '
      '${_to.toStringAsFixed(2)}, ${_value.toStringAsFixed(2)}, '
      '${_clock._motions.length} moving)';
}
