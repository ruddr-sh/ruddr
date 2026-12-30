import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart' show WidgetRef;

import '../model/files.dart' show FilesFile;
import 'code_layout.dart';
import 'code_left.dart';
import 'files_state.dart';
import 'menu_toast.dart';
import 'review_code.dart';
import 'review_left.dart';
import 'review_state.dart' show linesMoved;

/// Where the line of a spot stands in the text its file has now: [line], none
/// while its lines are on their way, and whether that's its [last] word, or
/// something still read may say better.
typedef StandsNow = ({CodeLines? line, bool last});

/// Keeps the place you read a file's code at, in a review and in Files, on the
/// desktop and on the phone (A641): you come back to the line you were
/// reading, whichever way you left ([comes], [leaves]; [CodeStands]), and it
/// stays where it stands as another text of the file comes under you
/// ([textComes]), or goes with it where the code is on its way there ([go]).
/// What shows the code says what a spot of it is, and where one stands now.
class FileStands<S extends CodeSpot> {
  FileStands(
    this._layout,
    this._scroll, {
    required this._left,
    required this._kept,
    required this._spotAt,
    required this._now,
    required this._under,
    this._drawn,
    this._stood,
  });

  final CodeLayout _layout;
  final ScrollController _scroll;

  /// Where you left the code, whichever view showed it.
  final CodeLeft<S> _left;

  /// Where you left it, if nothing took it elsewhere since.
  final S? Function() _kept;

  /// The spot of a line read in the text the code shows, and how far down
  /// the view it stands; none where the file is no longer among what's shown.
  final S? Function(({CodeLines line, double at}) read) _spotAt;

  /// Where a spot's line stands in the text the code shows; null once its
  /// file is gone.
  final StandsNow? Function(S spot) _now;

  /// How far down the view what covers its top reaches.
  final double Function() _under;

  /// The spot of a file that shows as its page now, once it does; null while
  /// it shows its lines.
  final ({S? spot})? Function()? _drawn;

  /// Told once the code stands where you left it.
  final VoidCallback? _stood;

  /// Where the code stands again, until its file's lines and its text are
  /// here, or it goes elsewhere; and what holds it there meanwhile.
  S? _back;
  CodeRowHold? _held;
  Completer<void>? _until;

  /// The hold let go last, which its row still has until the rows have stood
  /// once more ([holdCodeRow]).
  CodeRowHold? _ended;

  /// Whether [_back] is where you left the code, taken as its view builds,
  /// ahead of its coming ([comesTo]).
  bool _took = false;

  /// Where the code stood as its view left the screen ([leaves]).
  S? _leftAt;

  /// Where the code is to stand again; null once it does.
  S? get back => _back;

  /// Whether a row is held for it.
  bool get holds => _held?.held ?? false;

  /// The row a go takes the code to, until it's there ([go]); and its line as
  /// the text it was in had it, once another came.
  _Go? _going;
  S? _goesOn;

  /// The last go to a line that may be of another text than the one shown,
  /// until that one comes or proves the same.
  _Went? _went;

  /// Whether it's done with ([dispose]).
  bool _gone = false;

  /// The code comes on screen: where you left it, if you did, its view just
  /// made or kept. The place told last wins, whichever view told it, over
  /// where this one last showed the code.
  void comes() {
    if (_gone) return;
    if (!_took) {
      if (_kept() case final spot?) _standsAt(spot);
    }
    _took = false;
    stands();
    _left.tell(here);
  }

  /// The code is to come back to [spot], where you left it, which it isn't
  /// laid out for yet.
  void comesTo(S spot) {
    _standsAt(spot);
    _took = true;
  }

  void _standsAt(S spot) {
    letGo();
    _back = spot;
  }

  /// Whether another view told where the code stands since this one left the
  /// screen.
  bool get toldSince => !identical(_left.now, _leftAt);

  /// The code goes off screen, still laid out: where it stands is where you
  /// left it, and is given; none for code with no line, or a page not shown
  /// yet, where it was left then standing.
  S? leaves() {
    _left.forget(here);
    final spot = here();
    if (spot == null) return null;
    letGo();
    return _leftAt = _left.spot = spot;
  }

  /// Where the code stands now, or is to stand again, for the next window to
  /// open to (L630); none while it shows no line.
  S? here() {
    if (_gone) return null;
    if (_drawn?.call() case (:final spot)) return spot;
    if (_back case final spot? when _held?.held ?? true) return spot;
    return switch (_reads()) {
      final read? => _spotAt(read),
      null => null,
    };
  }

  /// The line you read, and how far down the view it stands.
  ({CodeLines line, double at})? _reads() {
    if (!_scroll.hasClients) return null;
    final position = _scroll.position;
    if (!position.hasPixels || !position.hasViewportDimension) return null;
    return codeLineRead(
      _layout,
      position.pixels,
      tall: position.viewportDimension,
      under: _under(),
    );
  }

  /// The code stands where it's to come back to, or went elsewhere.
  void letGo() {
    _back = null;
    _took = false;
    _ended = _held ?? _ended;
    _held = null;
    _until?.complete();
    _until = null;
  }

  /// Its view goes for good, or shows something else.
  void dispose() {
    _gone = true;
    _left.forget(here);
    _going = _goesOn = null;
    _went = null;
    _held?.release();
    letGo();
  }

  /// Takes the code to the row [key] names, through the one path to a row
  /// ([goToCodeRow]; A164), on to where another text that comes meanwhile
  /// has its line. It goes there, not where you left it.
  Future<void> go(
    CodeRowKey key, {
    double alignment = 1 / 3,
    double offset = 0,
    double? Function(int index)? lands,
    Duration glide = Duration.zero,
  }) async {
    letGo();
    _left.spot = null;
    _goesOn = null;
    final going = _going = _Go(key);
    await goToCodeRow(
      _layout,
      _scroll,
      CodeRowGoing(() => going.to),
      alignment: alignment,
      offset: offset,
      lands: lands,
      glide: glide,
    );
    if (identical(_going, going)) _going = _goesOn = null;
  }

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
    _went = null;
    void may(_Went went) {
      if (again == null) return;
      _went = went;
      unawaited(
        again.then((read) {
          went.waits = false;
          if (read == null || !identical(_went, went)) return;
          final gone =
              read.file.lines.length < line &&
              (!went.lands || read.file.text != null);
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
    unawaited(go(CodeRowOf(id)).then((_) => there?.call(id)));
    // Held there already, for the frame that lays it out.
    final held = _layout.held;
    if (held != null) may(_Went(line, lands: true, row: id, at: held.at));
  }

  /// Another text of the file is about to be laid out: the line you read is
  /// to stand where it stands ([stands]), by what it says, wherever that text
  /// has it. Not at the code's top with nothing resting on a line, which
  /// stays there, nor while something else holds a row, nor [unless] what its
  /// spot says of. A go to a line of the text shown takes it wherever it now
  /// stands (A617); one to a line of that number in the text its read brings,
  /// as what found it read it, stays there until you scroll, or goes there
  /// now if it couldn't.
  void textComes({bool Function(S spot)? unless}) {
    final went = _went;
    if (_going case final going? when went == null) {
      if (_lineOf(going) case final line? when _goesOn == null) {
        final spot = _spotAt((line: line, at: 0));
        if (spot != null && !(unless?.call(spot) ?? false)) _goesOn = spot;
      }
      return;
    }
    _went = null;
    if (!_scroll.hasClients) return;
    final pixels = _scroll.position.pixels;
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
      return;
    }
    // The text read again may come in the frame after the code came back,
    // while its row is still held.
    final heldElsewhere = _layout.held != null && !(_ended?.held ?? false);
    if (_back != null || heldElsewhere || _layout.readAt(pixels) == null) {
      return;
    }
    final spot = switch (_reads()) {
      final read? => _spotAt(read),
      null => null,
    };
    if (spot != null && !(unless?.call(spot) ?? false)) _back = spot;
  }

  /// The line of the row [going] goes to; none for one its own name finds in
  /// any text, as a change's or a file's.
  CodeLines? _lineOf(_Go going) {
    if (going.to is! CodeRowOf && going.to is! CodeLineAt) return null;
    final index = going.to.indexIn(_layout);
    return index == null ? null : codeLineOf(_layout.rows[index]);
  }

  /// Stands the code where it's to come back to ([back]), the line you read as
  /// far down the view as it stood, wherever the text shown has it, from the
  /// first frame it's laid out in (motion.md: what comes back moves nothing);
  /// again each time its rows are laid out or its text comes, unless the view
  /// went elsewhere meanwhile, by your scroll or a pick.
  void stands() {
    if (_goesOn case final spot?) {
      final now = _now(spot);
      if (now?.line case final line?) {
        final index = codeRowShowing(_layout.rows, line);
        if (index != null) {
          _going?.to = codeRowKeyOf(_layout.rows, index, line: line);
        }
      }
      if (now?.last ?? true) _goesOn = null;
    }
    final spot = _back;
    if (spot == null) return;
    if (!(_held?.held ?? true)) return letGo();
    final now = _now(spot);
    if (now == null) return letGo();
    final line = now.line;
    if (line == null) return _holdsAsItIs(spot.down);
    final index = codeRowShowing(_layout.rows, line);
    if (index == null) return letGo();
    final key = codeRowKeyOf(_layout.rows, index, line: line);
    _hold(key, at: spot.down);
    // In a view kept built, it may stand where that view was last read.
    if (_scroll.hasClients &&
        (_layout.inView(index, _scroll.position.pixels) - spot.down).abs() >
            .5) {
      _layout.layAgain();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!identical(_back, spot)) return;
      if (!holds) return letGo();
      // Its first frame laid out, a scroll of yours lets it go from here on.
      if (_scroll.hasClients) _hold(key, at: spot.down);
      if (now.last) letGo();
      _stood?.call();
    });
  }

  /// Holds the code as it is until the lines of the file you read come, by
  /// what stands [at] down its view, so that a scroll of yours meanwhile
  /// goes where it takes it, not back to that line ([stands]).
  void _holdsAsItIs(double at) {
    if (_held != null || !_scroll.hasClients) return;
    final pixels = _scroll.position.pixels;
    final index = _layout.rowInView(at, pixels);
    if (index == null) return;
    _hold(
      _layout.keyOf(_layout.rows, index),
      at: _layout.inView(index, pixels),
    );
  }

  void _hold(CodeRowKey key, {required double at}) {
    _held?.release();
    _held = holdCodeRow(
      _layout,
      _scroll,
      key,
      at: at,
      until: (_until ??= Completer()).future,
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
}

/// A go on its way to the row [to] names, as the text shown has it.
class _Go {
  _Go(this.to);

  CodeRowKey to;
}

/// Where the line of [spot] stands in [file], as Files read it last, wherever
/// an edit since moved it; by its number where the text it was read in isn't
/// here (L630).
StandsNow? fileSpotNow(FilesSpot spot, FilesFile? file) =>
    switch ((file, spot.reads)) {
      (null, _) => (line: null, last: false),
      (_, null) => null,
      (final file?, final line?) => (
        line: linesMoved(
          line,
          from: spot.text,
          to: file.hash == spot.hash ? null : file.lines,
        ),
        last: true,
      ),
    };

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
