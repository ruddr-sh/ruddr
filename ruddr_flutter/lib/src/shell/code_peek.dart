import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/keyed_reads.dart';
import '../model/code_blame.dart';
import '../model/code_grammar.dart' show linesRead;
import '../model/code_symbols.dart' show CodePlace;
import '../model/highlight.dart';
import '../model/review.dart'
    show CodeSide, CodeUse, CodeUses, ReviewDefinition, placeInRepository;
import '../theme/highlight.dart' show CodeLinkShown;
import '../theme/motion.dart';
import '../widgets/floating.dart' show FloatSide;
import '../widgets/hover_rest.dart';
import 'code_blame.dart' show CodeBlameEnd;
import 'code_cursor.dart';
import 'code_layout.dart';
import 'on_its_way.dart' show ViewFailed;
import 'review_code.dart';
import 'time.dart' show clockProvider;
import 'vs_code.dart' show openInVsCode;

// The code's popups, as a pane of code holds them, Files' and the review's
// alike (A102; lifted from the review's pane for Files' code, A118; one
// state since A133, the review's speed page's causes 11 and 12): the name
// Ctrl+hover shows as a link, the tip a name the pointer rests on shows,
// and a definition's peek, asked for on a name by Ctrl+click or F12, which
// grows open under the name's line and folds back there as it closes
// (motion.md, *The review*), the code gliding to show it whole. One shows
// at a time: a definition takes the tip's place, and no tip opens while it
// stands.

/// A definition's peek under the line that names it, by that line's row
/// ([under]), the name it was asked on as the code spells it ([name]),
/// what it was asked over ([at]), which the pane reads to keep it or let
/// it go as the code changes under it, and what it reads, none while it's
/// on its way; once that comes, the height it glides from, [from], for one
/// that opened before it came; and, once its reading failed, what failed
/// and why, which reads it again ([failed], loading.md); once it read
/// none, that it found nothing ([none]; A251). While it reads [name]'s
/// usages or implementations, rather than its definition, what it finds
/// ([finding]; A136).
typedef CodePeekHeld<A> = ({
  Object under,
  String name,
  A at,
  CodePeekRead? read,
  double? from,
  ViewFailed? failed,
  bool none,
  CodeUses? finding,
});

/// A definition's peek as [ReviewCode] draws it: as [CodePeekHeld], with
/// its growth and, once its read came, its settling into it.
typedef CodePeekDrawn = ({
  Object under,
  String name,
  CodePeekRead? read,
  Animation<double> growth,
  Animation<double> settle,
  double? from,
  ViewFailed? failed,
  bool none,
  CodeUses? finding,
});

/// The tip on a name of a line, by its row's id, the name as the code
/// spells it, and what its language says of it, none while that's on its
/// way; once its reading failed, what failed and why, which reads it again
/// ([failed], loading.md).
typedef CodeTip = ({
  Object row,
  CodeToken name,
  String spelled,
  String? text,
  ViewFailed? failed,
});

/// A name on a line, by its row's id.
typedef CodeName = ({Object row, CodeToken name});

/// How many lines a definition's peek shows above its definition's, and
/// under it, as page 4 draws it.
const peekAbove = 4;
const peekBelow = 6;

/// One reading of what a peek shows (A136): whether it is still the one
/// asked for, and what it tells the peek as it learns what it finds, so
/// that the line of what's on its way says it.
class PeekAsk {
  PeekAsk(this._still, [this._finds]);

  final bool Function() _still;
  final void Function(CodeUses kind)? _finds;

  /// Whether it is still the reading asked for, its pane still there.
  bool get still => _still();

  /// It finds [kind], rather than a definition, as the name it was asked
  /// on is declared where it was asked.
  void finds(CodeUses kind) {
    if (still) _finds?.call(kind);
  }
}

/// What a read of [CodePopups]' is for ([CodePopups._reads]).
enum _Popup { peek, tip }

/// [name] as [row]'s line spells it.
String spelledIn(CodeLine row, CodeToken name) {
  final text = row.line.text;
  final start = name.start.clamp(0, text.length);
  return text.substring(start, name.end.clamp(start, text.length));
}

/// The code's popups, one at a time (A133): the name shown as a link while
/// Ctrl is held over it, which tells its own listeners; the tip on the name
/// the pointer rests on, which does too; and a definition's peek, which
/// tells [definitionMoved]'s, as its pane lays its rows out with it.
class CodePopups<A> extends ChangeNotifier {
  /// Popups whose peek's reads are asked under the pane's view as
  /// [viewNow] says it, and land only while it's still at that; each move
  /// of the peek, its opening, closing, following a name or going back,
  /// changes what the pane shows, and tells [showsAnew] first.
  CodePopups(TickerProvider vsync, {this._viewNow, this._showsAnew})
    : growth = AnimationController(vsync: vsync),
      settle = AnimationController(vsync: vsync, value: 1),
      tipGrowth = AnimationController(vsync: vsync),
      linkShowing = AnimationController(vsync: vsync, value: 1) {
    _growing = Motion.curved(growth);
    _settling = Motion.curved(settle);
    tipGrowing = Motion.curved(tipGrowth);
    linkShown = Motion.curved(linkShowing);
  }

  var _gone = false;

  final Object? Function()? _viewNow;
  final VoidCallback? _showsAnew;

  /// What its peek and its tip read, by which (SPEC §12.5): the peek's,
  /// what it was asked for or followed to, lands only as the newest, while
  /// the pane's view is the one it was asked under, and closing it or going
  /// back drops it; the tip's, only for the tip it was read for, not one
  /// opened again on the same name since.
  late final _reads = KeyedReads<_Popup>(
    (popup) => switch (popup) {
      _Popup.peek => _viewNow?.call(),
      _Popup.tip => _tip,
    },
  );

  /// Paces them as [motion] says.
  void pace(Motion motion) {
    growth.duration = motion.medium;
    settle.duration = motion.medium;
    tipGrowth.duration = motion.short;
    linkShowing.duration = motion.short;
  }

  // ---- The definition.

  /// The peek held, while one is.
  CodePeekHeld<A>? get held => _held;
  CodePeekHeld<A>? _held;

  /// How far it has grown open, and settled into what it read.
  final AnimationController growth;
  final AnimationController settle;
  late final CurvedAnimation _growing;
  late final CurvedAnimation _settling;

  /// Tells its pane the peek came, went or read what it shows.
  final definitionMoved = _Told();

  /// Whether the peek waits for a read that no longer lands, asked under a
  /// view the pane has left since: it goes ([drop]). One closing, its read
  /// dropped, folds back first ([close]). One whose read came, and found
  /// none, waits for nothing: it stays, as one showing what it read does
  /// (A251).
  bool get lapsed {
    final held = _held;
    return held != null &&
        held.read == null &&
        !held.none &&
        growth.status != AnimationStatus.reverse &&
        !_reads.reading(_Popup.peek);
  }

  /// The peek read ahead, by what it was read for, as Ctrl+hover showed its
  /// name as a link (A129).
  _Ahead? _ahead;

  /// The name the pointer rests on in the code, which F12 takes to its
  /// definition.
  ({CodeLine row, CodeToken name})? restName;

  /// Reads the peek for [key], a name on its line, ahead with [read], as
  /// Ctrl+hover shows it as a link, so that the click on it opens it at
  /// once ([ask]); one read ahead already for it is kept, while it hasn't
  /// failed. What it learns it finds, as it reads, is kept for the peek that
  /// takes it.
  void readAhead(Object key, Future<CodePeekRead?> Function(PeekAsk ask) read) {
    if (_ahead?.key == key) return;
    final ahead = _Ahead(key);
    _ahead = ahead;
    ahead.read = read(PeekAsk(() => !_gone, ahead.finds));
    ahead.read.then<void>(
      (came) {
        ahead
          ..came = came
          ..done = true;
      },
      // A read that fails is let go, so that the next asks again.
      onError: (Object _) {
        if (identical(_ahead, ahead)) _ahead = null;
      },
    );
  }

  /// Asks for the peek of [name], as it's spelled, under [row]'s line, over
  /// [at]: what was read
  /// ahead for [key], at once once it came; else it opens at once, at a
  /// definition's room, as what [read] reads comes, given whether this ask
  /// is still the last, the code still there, as it does too once what was
  /// read ahead failed. None says in it that [name] has none ([peekNoneOf];
  /// A251), as what was read ahead does at once; a reading that fails says
  /// so in it, and why, the line reading it again (loading.md).
  /// It takes the tip's place: the tip goes at once. [onShown] runs once
  /// it's laid out, and again once what it read is, as the code glides to
  /// it.
  Future<void> ask(
    CodeLine row,
    String name,
    A at,
    Future<CodePeekRead?> Function(PeekAsk ask) read, {
    required VoidCallback onShown,
    Object? key,
  }) async {
    _showsAnew?.call();
    final ask = _reads.begin(_Popup.peek);
    bool asked() => !_gone && ask.lands;
    _rests.cancel();
    _dropTip();
    final under = row.id;
    final spelled = name;
    final ahead = key != null && _ahead?.key == key ? _ahead : null;
    void shown() =>
        WidgetsBinding.instance.addPostFrameCallback((_) => onShown());
    if (ahead != null && ahead.done) {
      final came = ahead.came;
      final finding = came == null ? ahead.finding : null;
      _back.clear();
      _open((
        under: under,
        name: spelled,
        at: at,
        read: came,
        from: null,
        failed: null,
        none: came == null,
        finding: finding,
      ));
      return shown();
    }
    _open((
      under: under,
      name: spelled,
      at: at,
      read: null,
      from: null,
      failed: null,
      none: false,
      finding: ahead?.finding,
    ));
    shown();
    _back.clear();
    final reading = PeekAsk(asked, (kind) => _finds(kind, asked));
    ahead?.taken = (kind) => _finds(kind, asked);
    await _fill(
      (under: under, name: spelled, at: at),
      ahead == null
          ? () => read(reading)
          : () => _again(ahead.read, read, reading),
      again: () => read(reading),
      asked: asked,
      shown: shown,
    );
  }

  /// The peek on its way, while it's [asked] for, finds [kind] rather than
  /// a definition: the line of what's on its way says so.
  void _finds(CodeUses kind, bool Function() asked) {
    final held = _held;
    if (!asked() || held == null || held.read != null) return;
    if (held.finding == kind) return;
    _held = (
      under: held.under,
      name: held.name,
      at: held.at,
      read: null,
      from: held.from,
      failed: held.failed,
      none: held.none,
      finding: kind,
    );
    definitionMoved.tell();
  }

  /// Fills the peek standing open for [peek] with what [reading] reads,
  /// while it's [asked] for, as what it finds as it reads ([_finds]) says:
  /// none says in it that its name has none ([peekNoneOf]; A251); a failure
  /// stands in it, saying why, its line reading it again with [again], at
  /// once, as the line of what's on its way.
  Future<void> _fill(
    ({Object under, String name, A at}) peek,
    Future<CodePeekRead?> Function() reading, {
    required Future<CodePeekRead?> Function() again,
    required bool Function() asked,
    required VoidCallback shown,
  }) async {
    final (:under, :name, :at) = peek;
    final CodePeekRead? came;
    try {
      came = await reading();
    } catch (error) {
      if (!asked()) return;
      final finding = _held?.finding;
      _held = (
        under: under,
        name: name,
        at: at,
        read: null,
        from: null,
        finding: finding,
        none: false,
        failed: ViewFailed.of(
          switch (finding) {
            null => "Couldn't read $name's definition",
            CodeUses.usages => "Couldn't find $name's usages",
            CodeUses.implementations => "Couldn't find $name's implementations",
          },
          error,
          again: () {
            if (!asked()) return;
            _held = (
              under: under,
              name: name,
              at: at,
              read: null,
              from: null,
              failed: null,
              none: false,
              finding: finding,
            );
            definitionMoved.tell();
            unawaited(
              _fill(peek, again, again: again, asked: asked, shown: shown),
            );
          },
        ),
      );
      definitionMoved.tell();
      return;
    }
    if (!asked()) return;
    if (came == null) {
      final finding = _held?.finding;
      _held = (
        under: under,
        name: name,
        at: at,
        read: null,
        from: null,
        failed: null,
        none: true,
        finding: finding,
      );
      definitionMoved.tell();
      return shown();
    }
    _reads.drop(_Popup.peek);
    _held = (
      under: under,
      name: name,
      at: at,
      read: came,
      from: _heightNow(),
      failed: null,
      none: false,
      finding: _held?.finding,
    );
    unawaited(settle.forward(from: 0));
    definitionMoved.tell();
    shown();
  }

  /// What [ahead] reads, else, once it failed, what [read] reads for
  /// [reading], while it's still asked for.
  Future<CodePeekRead?> _again(
    Future<CodePeekRead?> ahead,
    Future<CodePeekRead?> Function(PeekAsk ask) read,
    PeekAsk reading,
  ) async {
    try {
      return await ahead;
    } catch (_) {
      return reading.still ? read(reading) : null;
    }
  }

  /// What the peek showed before what it shows now, the last first: Back
  /// returns to it (A136).
  final _back = <CodePeekHeld<A>>[];

  /// Whether Back returns to what the peek showed before.
  bool get canGoBack => _back.isNotEmpty;

  /// How tall the peek stands now, in rows of one line each, as it glides.
  double _heightNow() {
    final held = _held;
    if (held == null) return peekRoom;
    final to = switch (held.read) {
      final read? => peekHeightOf(read),
      null => peekRoom,
    };
    final from = held.from;
    return from == null ? to : from + (to - from) * _settling.value;
  }

  /// Follows from what the peek shows to what [read] reads, [name]'s
  /// definition, or its usages or implementations as [finding] says, or as
  /// it learns as it reads: it reads at once, the line of what's on its way
  /// standing in it while it does, and glides to what it read; Back returns
  /// to what it showed (A136). None says in it that [name] has none, Back
  /// returning to what it showed (A251).
  Future<void> follow(
    String name,
    Future<CodePeekRead?> Function(PeekAsk ask) read, {
    required VoidCallback onShown,
    CodeUses? finding,
  }) async {
    final held = _held;
    if (_gone || held == null) return;
    _showsAnew?.call();
    final ask = _reads.begin(_Popup.peek);
    bool asked() => !_gone && ask.lands;
    void shown() =>
        WidgetsBinding.instance.addPostFrameCallback((_) => onShown());
    _back.add(held);
    _held = (
      under: held.under,
      name: name,
      at: held.at,
      read: null,
      from: _heightNow(),
      failed: null,
      none: false,
      finding: finding,
    );
    unawaited(settle.forward(from: 0));
    definitionMoved.tell();
    final reading = PeekAsk(asked, (kind) => _finds(kind, asked));
    await _fill(
      (under: held.under, name: name, at: held.at),
      () => read(reading),
      again: () => read(reading),
      asked: asked,
      shown: shown,
    );
  }

  /// Back to what the peek showed before, gliding to it.
  void back() {
    if (_gone || _back.isEmpty) return;
    _showsAnew?.call();
    _reads.drop(_Popup.peek);
    final was = _back.removeLast();
    final from = _heightNow();
    _held = (
      under: was.under,
      name: was.name,
      at: was.at,
      read: was.read,
      from: from,
      failed: was.failed,
      none: was.none,
      finding: was.finding,
    );
    unawaited(settle.forward(from: 0));
    definitionMoved.tell();
  }

  /// Another text takes the place of the one the peek stands in, as its file
  /// is written (A625): it stays under its line, by the row [now] says that
  /// line has; it goes with a line that changed or went ([drop]). Its code is
  /// about to be drawn with that text.
  void textComes(({Object row, bool same}) Function(Object row) now) {
    final held = _held;
    if (held == null) return;
    final (:row, :same) = now(held.under);
    if (!same) return drop();
    CodePeekHeld<A> under(CodePeekHeld<A> held) => (
      under: row,
      name: held.name,
      at: held.at,
      read: held.read,
      from: held.from,
      failed: held.failed,
      none: held.none,
      finding: held.finding,
    );
    _held = under(held);
    _back.setAll(0, [for (final before in _back) under(before)]);
  }

  void _open(CodePeekHeld<A> held) {
    _held = held;
    settle.value = 1;
    unawaited(growth.forward(from: 0));
    definitionMoved.tell();
  }

  /// Folds the peek back under its line, then takes it away once it has
  /// folded back whole, unless another was asked for meanwhile; a
  /// definition still on its way opens none. Whatever closes a peek that
  /// stands, Close, Escape or a click outside it, changes what the pane
  /// shows ([showsAnew]); one already folding back folds on as it was.
  void close() {
    _reads.drop(_Popup.peek);
    _back.clear();
    final closing = _held;
    if (closing == null || growth.status == AnimationStatus.reverse) return;
    _showsAnew?.call();
    growth.reverse().whenCompleteOrCancel(() {
      if (_gone ||
          !identical(_held, closing) ||
          growth.status != AnimationStatus.dismissed) {
        return;
      }
      _held = null;
      definitionMoved.tell();
    });
    definitionMoved.tell();
  }

  /// Takes the peek away at once, after this frame, as the code no longer
  /// shows what it was asked over; one on its way opens none.
  void drop() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_gone || _held == null) return;
      _reads.drop(_Popup.peek);
      _back.clear();
      growth.value = 0;
      _held = null;
      definitionMoved.tell();
    });
  }

  /// Whether Escape closes the peek: one standing, not already closing,
  /// that [rows] draw.
  bool closes(List<CodeRow> rows) =>
      _held != null &&
      growth.status != AnimationStatus.reverse &&
      rows.any((row) => row is CodePeek);

  /// [held] as the code draws it, growing and settling as it goes.
  CodePeekDrawn? growingOf(CodePeekHeld<A>? held) => held == null
      ? null
      : (
          under: held.under,
          name: held.name,
          read: held.read,
          growth: _growing,
          settle: _settling,
          from: held.from,
          failed: held.failed,
          none: held.none,
          finding: held.finding,
        );

  /// [held] as the code rests once it has grown and settled, where a glide
  /// aims; none while it closes.
  CodePeekDrawn? settledOf(CodePeekHeld<A>? held) =>
      held == null || growth.status == AnimationStatus.reverse
      ? null
      : (
          under: held.under,
          name: held.name,
          read: held.read,
          growth: kAlwaysCompleteAnimation,
          settle: kAlwaysCompleteAnimation,
          from: null,
          failed: held.failed,
          none: held.none,
          finding: held.finding,
        );

  /// Glides [scroll] over [glide] so that the peek stands whole in sight
  /// as [layout]'s rows come to rest, its line staying in sight above it,
  /// as it grows open: through the one path to a row ([goToCodeRow]), its
  /// line anchored where it stands once the code has glided, the whole way.
  void reveal(CodeLayout layout, ScrollController scroll, Duration glide) {
    final held = _held;
    if (_gone || held == null || !scroll.hasClients) return;
    final settled = layout.settled;
    final at = settled.indexWhere(
      (row) => row is CodePeek && row.under == held.under,
    );
    if (at < 1) return;
    final position = scroll.position;
    final line = layout.settledOffsetOf(at - 1);
    final foot = layout.settledOffsetOf(at) + layout.restOf(settled[at]);
    // Where the view's top stands down the code ([CodeLayout.inView]).
    final top = position.pixels - layout.startsAt;
    if (foot <= top + position.viewportDimension) return;
    final double to = math.min(
      foot - position.viewportDimension + codeLineHeight,
      line - codeLineHeight,
    );
    if (to <= top) return;
    unawaited(
      goToCodeRow(
        layout,
        scroll,
        CodeRowOf(held.under),
        alignment: 0,
        offset: line - to,
        glide: glide,
        jumpsFrom: double.infinity,
      ),
    );
  }

  /// F12 opens the definition of the name the pointer rests on, as
  /// Ctrl+click on it does, through [open]: whether [event] was it.
  bool keyed(KeyEvent event, void Function(CodeLine row, CodeToken name) open) {
    if (event is! KeyDownEvent || event.logicalKey != LogicalKeyboardKey.f12) {
      return false;
    }
    final rest = restName;
    if (rest == null) return false;
    open(rest.row, rest.name);
    return true;
  }

  // ---- The tip.

  /// The name the pointer is on, by its row's id, which holds as rows come
  /// and go; the tip, once the pointer has rested on it, by the one rule of
  /// what a hover opens ([HoverRest]), which puts it away too once the
  /// pointer has left both the name and it (A102; A259); and what the last
  /// move over the code asks of a tip that opens.
  CodeName? _restingOn;
  CodeTip? get tip => _tip;
  CodeTip? _tip;
  late final _rests = HoverRest<CodeName>(onRest: _rested, onLeave: putTipAway);
  ({
    Object owner,
    CodeLine row,
    Future<String?> Function(CodeLine row, CodeToken name) read,
    bool Function(Object row) shown,
  })?
  _asked;

  /// The code that rested on the tip's name, which shows it, as two stand
  /// while one pick cross-fades into the next; and how far it has grown.
  Object? get tipOwner => _tipOwner;
  Object? _tipOwner;
  final AnimationController tipGrowth;
  late final CurvedAnimation tipGrowing;

  /// The side of its name the tip took as it opened (L714).
  FloatSide get tipSide => _tipSide;
  FloatSide _tipSide = FloatSide();

  /// The pointer moves over the code, at [at] in the window, on [on], a
  /// name of [row]'s line, or off every name: once it has rested on the
  /// name ([HoverRest]), but while no definition stands, the tip opens
  /// at it, with what [read] says of it once that comes, and a tip on
  /// another name goes; off it, the tip goes once the pointer hasn't
  /// crossed into it. A name its language says nothing of, or one [shown]
  /// no longer shows, folds it back; a reading that fails says so in it,
  /// and why, its line reading it again (loading.md). What a read says is
  /// for the tip it was read for alone, not one opened again on the same
  /// name since.
  void restOn(
    CodeName? on, {
    required Offset at,
    required Object owner,
    CodeLine? row,
    Future<String?> Function(CodeLine row, CodeToken name)? read,
    required bool Function(Object row) shown,
  }) {
    restName = on == null || row == null ? null : (row: row, name: on.name);
    if (on == null) {
      _restingOn = null;
      return _rests.leave();
    }
    final tip = _tip;
    final onTip = tip != null && tip.row == on.row && tip.name == on.name;
    if (on != _restingOn) {
      _restingOn = on;
      // Back on the name the tip is on, it stays, as it was; another's goes.
      if (onTip) {
        keepTip();
      } else if (tip != null) {
        putTipAway();
      }
    }
    if (read == null || row == null) return;
    _asked = (owner: owner, row: row, read: read, shown: shown);
    // The tip on it stands, with no wait.
    if (onTip) return _rests.stay();
    _rests.move(at, on);
  }

  /// The pointer rested on [on]: its tip opens, while it's still the name
  /// under the pointer, no definition stands and its line still shows.
  void _rested(CodeName on) {
    final asked = _asked;
    if (_gone ||
        asked == null ||
        _restingOn != on ||
        _held != null ||
        !asked.shown(on.row)) {
      return;
    }
    _tipOwner = asked.owner;
    _tipSide = FloatSide();
    unawaited(tipGrowth.forward(from: 0));
    unawaited(
      _readTip(
        on,
        spelledIn(asked.row, on.name),
        () => asked.read(asked.row, on.name),
        asked.shown,
      ),
    );
  }

  /// Opens the tip on [on], spelled [spelled], on its way, and fills it
  /// with what [read] says, while it's still the tip it opened.
  Future<void> _readTip(
    CodeName on,
    String spelled,
    Future<String?> Function() read,
    bool Function(Object row) shown,
  ) async {
    final CodeTip opened = (
      row: on.row,
      name: on.name,
      spelled: spelled,
      text: null,
      failed: null,
    );
    _tip = opened;
    final reading = _reads.begin(_Popup.tip);
    notifyListeners();
    final String? said;
    try {
      said = await read();
    } catch (error) {
      if (_gone || !reading.lands) return;
      _tip = (
        row: on.row,
        name: on.name,
        spelled: spelled,
        text: null,
        failed: ViewFailed.of(
          "Couldn't read $spelled",
          error,
          again: () {
            if (_gone || _tip?.failed == null || _tip?.row != on.row) return;
            unawaited(_readTip(on, spelled, read, shown));
          },
        ),
      );
      notifyListeners();
      return;
    }
    if (_gone || !reading.lands) return;
    if (said == null || said.trim().isEmpty || !shown(on.row)) {
      return putTipAway();
    }
    _tip = (
      row: on.row,
      name: on.name,
      spelled: spelled,
      text: said,
      failed: null,
    );
    notifyListeners();
  }

  /// The pointer came back to the tip or to its name before it went: it
  /// stays, growing back whole if it was folding away.
  void keepTip() {
    _rests.stay();
    if (_tip == null) return;
    if (tipGrowth.status == AnimationStatus.reverse) {
      unawaited(tipGrowth.forward());
    }
  }

  /// The pointer left the tip, for its name or elsewhere: the tip goes
  /// after a moment, unless the pointer comes back ([HoverRest.leaveAfter]).
  void leftTip() => _rests.leave();

  /// Takes the tip away at once, as a definition takes its place.
  void _dropTip() {
    _rests.closed();
    if (_tip == null) return;
    tipGrowth.value = 0;
    _tip = null;
    notifyListeners();
  }

  /// Folds the tip back into its name, as what floats does (motion.md),
  /// then takes it away, unless it came again meanwhile. A wait on another
  /// name goes on.
  void putTipAway() {
    _rests.closed();
    if (_tip == null || tipGrowth.status == AnimationStatus.reverse) return;
    tipGrowth.reverse().whenCompleteOrCancel(() {
      if (_gone || tipGrowth.status != AnimationStatus.dismissed) return;
      _tip = null;
      notifyListeners();
    });
  }

  /// The code moved under the pointer: no name rests under it, and the tip
  /// folds away.
  void moved() {
    if (_restingOn == null && _tip == null) return;
    _restingOn = null;
    restName = null;
    _rests.cancel();
    putTipAway();
  }

  // ---- The link.

  /// The name shown as a link while Ctrl is held over it (A129); how far
  /// it was shown as it became the link, which it comes on from; the names
  /// shown as links before it, each fading back from as far as it was
  /// shown then; and how far the motion between has gone, their colours
  /// turning over Motion.short (motion.md: what changes moves from where it
  /// was).
  CodeName? get link => _link;
  CodeName? _link;
  double _linkFrom = 0;
  List<({CodeName link, double from})> _linksFading = const [];
  final AnimationController linkShowing;
  late final CurvedAnimation linkShown;

  /// Whether [a] and [b] are the same name on the same row, of whatever
  /// kind each reads it as.
  static bool sameName(CodeName? a, CodeName? b) =>
      a?.row == b?.row &&
      a?.name.start == b?.name.start &&
      a?.name.length == b?.name.length;

  /// How far [link] is shown as a link now: [link] coming on, one fading
  /// back, else none.
  double shownOf(CodeName? link) {
    if (link == null) return 0;
    final moved = linkShown.value;
    if (sameName(link, _link)) return _linkFrom + (1 - _linkFrom) * moved;
    for (final fading in _linksFading) {
      if (sameName(link, fading.link)) return fading.from * (1 - moved);
    }
    return 0;
  }

  /// [link] shows as the link from now on, coming on from as far as it's
  /// shown, as the one before it, and those still fading, fade back from
  /// where they are.
  /// Its listeners hear of it, unless not to [tell].
  void showLink(CodeName? link, {bool tell = true}) {
    if (sameName(link, _link)) {
      // The same name, read as another kind: it stays as far as it's shown.
      _link = link;
      return;
    }
    final from = shownOf(link);
    final fading = [
      for (final was in [?_link, for (final each in _linksFading) each.link])
        if (!sameName(was, link) && shownOf(was) > 0)
          (link: was, from: shownOf(was)),
    ];
    _link = link;
    _linkFrom = from;
    _linksFading = fading;
    unawaited(linkShowing.forward(from: 0));
    if (tell) notifyListeners();
  }

  /// The links row [row] shows, each as far as it's shown now.
  List<CodeLinkShown> linksOf(Object row) => [
    if (_link case final link? when link.row == row)
      (name: link.name, shown: shownOf(link)),
    for (final fading in _linksFading)
      if (fading.link.row == row)
        (name: fading.link.name, shown: shownOf(fading.link)),
  ];

  /// Whether row [row] shows a link, or one fading.
  bool linksOn(Object row) =>
      _link?.row == row || _linksFading.any((each) => each.link.row == row);

  @override
  void dispose() {
    _gone = true;
    _rests.dispose();
    _growing.dispose();
    _settling.dispose();
    growth.dispose();
    settle.dispose();
    tipGrowing.dispose();
    tipGrowth.dispose();
    linkShown.dispose();
    linkShowing.dispose();
    definitionMoved.dispose();
    super.dispose();
  }
}

/// A definition read ahead, by what it was read for, and what it read
/// once that came.
class _Ahead {
  _Ahead(this.key);

  final Object key;
  late final Future<CodePeekRead?> read;
  CodePeekRead? came;
  var done = false;

  /// What it learned it finds as it read, rather than a definition; and
  /// the peek that took it while it read, which hears of it from then.
  CodeUses? finding;
  void Function(CodeUses kind)? taken;

  void finds(CodeUses kind) {
    finding = kind;
    taken?.call(kind);
  }
}

class _Told extends ChangeNotifier {
  void tell() => notifyListeners();
}

/// A pane of code's popups ([CodePopups]), the pane building again only as
/// its definition comes, goes or reads what it shows, never for a frame of
/// one's motion; and the cursor that reads its code (A152), with the places
/// of the name it's on and the blame its line ends with (A153). Files' code
/// and the review's are read by this alone (A672): each says how it reads a
/// file, and where what it reads leads.
mixin CodePeeks<W extends ConsumerStatefulWidget, A>
    on ConsumerState<W>, TickerProvider {
  /// The code's popups, which its code draws.
  late final CodePopups<A> popups = CodePopups<A>(
    this,
    viewNow: () => peekView,
    showsAnew: peekShowsAnew,
  )..definitionMoved.addListener(_definitionMoved);

  void _definitionMoved() {
    if (mounted) setState(() {});
  }

  /// The peek held, while one is.
  CodePeekHeld<A>? get peekHeld => popups.held;

  /// Paces them as [context]'s motion says, from its dependencies.
  void pacePeek() => popups.pace(Motion.of(context));

  /// Lets them go, and the cursor, as the pane goes.
  void disposePeek() {
    popups.dispose();
    cursor.dispose();
  }

  /// What the pane does as its peek opens, closes, follows a name or goes
  /// back in it, which changes what it shows: the review's view counts it
  /// (A136, the owner's ruling on round 3); Files' none.
  void peekShowsAnew() {}

  /// What the pane's view is at, which a peek's read is asked under and
  /// lands only while it still is: the review's view count; Files' none.
  Object? get peekView => null;

  /// [CodePopups.ask], the view changing ([peekShowsAnew]).
  Future<void> askPeek(
    CodeLine row,
    String name,
    A at,
    Future<CodePeekRead?> Function(PeekAsk ask) read, {
    required VoidCallback onShown,
    Object? key,
  }) {
    return popups.ask(row, name, at, read, onShown: onShown, key: key);
  }

  /// [CodePopups.readAhead].
  void readPeekAhead(
    Object key,
    Future<CodePeekRead?> Function(PeekAsk ask) read,
  ) => popups.readAhead(key, read);

  /// [CodePopups.close], the view changing ([peekShowsAnew]).
  void closePeek() => popups.close();

  /// [CodePopups.follow], the code gliding to the peek once it read, the
  /// view changing ([peekShowsAnew]).
  Future<void> followPeek(
    String name,
    Future<CodePeekRead?> Function(PeekAsk ask) read, {
    required VoidCallback onShown,
    CodeUses? finding,
  }) {
    return popups.follow(name, read, onShown: onShown, finding: finding);
  }

  /// [CodePopups.back], the view changing ([peekShowsAnew]), while it has
  /// somewhere to go back to; none else.
  VoidCallback? get peekBack => popups.canGoBack ? popups.back : null;

  /// [CodePopups.drop].
  void dropPeek() => popups.drop();

  /// [CodePopups.closes].
  bool peekCloses(List<CodeRow> rows) => popups.closes(rows);

  /// [CodePopups.growingOf].
  CodePeekDrawn? peekGrowing(CodePeekHeld<A>? held) => popups.growingOf(held);

  /// [CodePopups.settledOf].
  CodePeekDrawn? peekSettled(CodePeekHeld<A>? held) => popups.settledOf(held);

  /// [CodePopups.reveal], at [context]'s pace.
  void revealPeek(CodeLayout layout, ScrollController scroll) {
    if (!mounted) return;
    popups.reveal(layout, scroll, Motion.of(context).medium);
  }

  /// [CodePopups.keyed].
  bool peekKey(
    KeyEvent event,
    void Function(CodeLine row, CodeToken name) open,
  ) => popups.keyed(event, open);

  // ---- How the pane reads its files, its own (A672).

  /// What the file at [path] stands at as the pane holds it, as its text's
  /// hash, or the base and head it's read at: what's read of it lands, and
  /// shows, only while it still stands there (SPEC §12.5). Null while the pane
  /// holds none.
  Object? codeStandsAt(String path);

  /// What the pane reads its code's names by, as its grammar and its
  /// language's server do.
  CodeLanguage get codeLanguage;

  /// Whether the cursor reads anything: not on the phone, where its line's
  /// edges alone show.
  bool get cursorReads => true;

  /// Whether the places of a name on [row]'s line can be read: not where the
  /// language's server has none.
  bool placesReadOn(CodeLine row);

  /// The places of the name at [start] of line [line] of the file at [path],
  /// at [side], as its language's server marks them.
  Future<List<CodePlace>> codePlacesAt(
    String path,
    CodeSide side,
    int line,
    int start,
  );

  /// The blame of the file at [path] where it stands now; none for one of
  /// another text or head, which is read again.
  Future<CodeBlame?> codeBlameOf(String path);

  /// Opens [commit], which wrote [row]'s line, in History; none where no
  /// History of the pane's lists it.
  VoidCallback? codeHistoryOf(CodeLine row, CodeBlameCommit commit);

  /// What the language's server says of the name at [start] of line [line] of
  /// the file at [path], at [side].
  Future<String?> codeHoverAt(String path, CodeSide side, int line, int start);

  /// Lines [from] to [to] of the file of [place], a definition in the pane's
  /// repository, coloured, none past its end.
  Future<CodePeekLines> codeLinesAt(ReviewDefinition place, int from, int to);

  /// Whether [place]'s file is one the pane opens, and whether its line is
  /// among the changes it shows.
  ({bool inReview, bool inDiff}) codeHolds(ReviewDefinition place);

  /// VS Code's link to [place]; none where it can't open it.
  Uri? codeLinkOf(ReviewDefinition place);

  /// Opens the file the peek shows in the pane, closing the peek.
  void openPeekFile();

  /// What [row]'s peek is asked over, by which the pane keeps it.
  A peekAskedOn(CodeLine row);

  // ---- The cursor, the places of its name and its line's blame.

  /// The cursor that reads the code (A152), and the places of the symbol at
  /// it, read as it comes onto a name, only the newest landing.
  late final cursor = CodeCursor()..addListener(cursorMoved);
  CodePlaces? cursorPlaces;
  Object? _placesFor;

  /// The places' read, one at a time, by its file's path.
  late final _placesRead = KeyedReads<String>(codeStandsAt);

  /// Each file's blame the cursor came onto (A153), by its path, where the file
  /// stood as it was read; and their reads.
  final _blames = <String, ({Object at, CodeBlame blame})>{};
  late final _blameReads = KeyedReads<String>(codeStandsAt);

  /// The cursor moved, or the text it's in: its file's blame is read, and the
  /// places of the name it's on, as its language's server marks them; those of
  /// a name it left go.
  void cursorMoved() {
    if (!cursorReads) return;
    final at = cursor.at;
    final index = at == null ? null : peekLayout.indexOf(at.row);
    final row = index == null ? null : peekLayout.rows[index];
    if (at == null || row is! CodeLine) return _placesGone();
    final stands = codeStandsAt(row.file.path);
    if (stands == null) return _placesGone();
    _readBlame(row.file.path, stands);
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    final name = peekLayout.lines
        .tokensOf(codeLanguage, row)
        .where(
          (token) =>
              token.kind.isName &&
              token.start <= at.offset &&
              at.offset <= token.end,
        )
        .firstOrNull;
    if (number == null || name == null || !placesReadOn(row)) {
      return _placesGone();
    }
    final path = pathAt(row.file, side);
    // In its file as it stands: another text, or a new commit, asks again.
    final asked = (path, side, number, name.start, stands);
    if (asked == _placesFor) return;
    _placesFor = asked;
    if (cursorPlaces != null) setState(() => cursorPlaces = null);
    _placesRead.dropAll();
    final read = _placesRead.begin(row.file.path);
    unawaited(
      codePlacesAt(path, side, number, name.start).then((places) {
        if (!mounted || !read.lands) return;
        read.end();
        setState(() => cursorPlaces = (path: path, side: side, places: places));
      }, onError: (Object _) => read.end()),
    );
  }

  /// The cursor is on no name: no places show, and none read lands.
  void _placesGone() {
    _placesFor = null;
    _placesRead.dropAll();
    if (cursorPlaces != null && mounted) setState(() => cursorPlaces = null);
  }

  /// The blame of the file at [path], which [stands] there, read once for each
  /// text of it as the cursor comes onto it (S199).
  void _readBlame(String path, Object stands) {
    if (_blames[path]?.at == stands || _blameReads.reading(path)) return;
    final read = _blameReads.begin(path);
    unawaited(
      codeBlameOf(path).then((blame) {
        if (!mounted || !read.lands) return;
        read.end();
        if (blame == null) return;
        setState(() => _blames[path] = (at: stands, blame: blame));
      }, onError: (Object _) => read.end()),
    );
  }

  /// The blame [row], the cursor's line, ends with (round 4's *Blame on the
  /// cursor's line*): its commit's, as its file's blame at the head names it,
  /// its card's button opening it in History ([codeHistoryOf]). None for a
  /// removed line, which the head doesn't hold, nor before its blame is read.
  /// Its room is its words' at [scaler].
  CodeCursorEnd? cursorEndOf(CodeLine row, TextScaler scaler) {
    final number = row.line.newLine;
    final kept = _blames[row.file.path];
    if (number == null ||
        kept == null ||
        kept.at != codeStandsAt(row.file.path)) {
      return null;
    }
    final commit = kept.blame.on(number);
    if (commit == null) return null;
    final (:room, :lead) = CodeBlameEnd.roomOf(
      commit,
      ref.read(clockProvider).now(),
      scaler,
    );
    return (
      end: CodeBlameEnd(commit: commit, onHistory: codeHistoryOf(row, commit)),
      room: room,
      lead: lead,
    );
  }

  /// How many lines the code's pane shows, less one: what the page keys move
  /// the cursor by.
  int get cursorPage => !peekScroll.hasClients
      ? 1
      : math.max(
          1,
          (peekScroll.position.viewportDimension / codeLineHeight).floor() - 1,
        );

  // ---- A name's definition, asked on its line.

  /// Opens the definition of [name], on [row]'s line, in a peek under the
  /// line, as its language's server says where it is (A102): its lines around
  /// it, its own marked, or, for one outside the pane's repository, as the
  /// SDK's are, its one line; at once when Ctrl+hover read it ahead (A129). One
  /// for a name with no definition says so (A251).
  Future<void> openPeek(CodeLine row, CodeToken name) => askPeek(
    row,
    spelledIn(row, name),
    peekAskedOn(row),
    (ask) => _peekOf(row, name, ask),
    key: _peekKeyOf(row, name),
    onShown: _revealHere,
  );

  /// Reads [name]'s peek ahead, as Ctrl+hover shows it as a link (A129).
  void linkPeek(CodeLine row, CodeToken name) =>
      readPeekAhead(_peekKeyOf(row, name), (ask) => _peekOf(row, name, ask));

  /// What [name]'s peek on [row]'s line is read for: where the name stands on
  /// its line, whatever kind it reads as, in its file as it stands, over what
  /// the pane shows, so that one read ahead of another text, or over another
  /// lens, is read again.
  Object _peekKeyOf(CodeLine row, CodeToken name) => (
    row.id,
    name.start,
    name.length,
    codeStandsAt(row.file.path),
    peekAskedOn(row),
  );

  /// What the peek shows of [name], on [row]'s line ([peekReadAt]).
  Future<CodePeekRead?> _peekOf(CodeLine row, CodeToken name, PeekAsk ask) {
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return Future.value();
    return peekReadAt(
      pathAt(row.file, side),
      side,
      number,
      name.start,
      spelledIn(row, name),
      ask,
    );
  }

  /// What the language's server says of [name], on [row]'s line, as the
  /// pointer rests on it.
  Future<String?> hoverOf(CodeLine row, CodeToken name) {
    final side = sideOf(row.line);
    final number = numberAt(row.line, side);
    if (number == null) return Future.value();
    return codeHoverAt(pathAt(row.file, side), side, number, name.start);
  }

  /// The definition at [place] as the peek shows it, its lines around it as
  /// the pane reads its file; one outside its repository, as the SDK's are, its
  /// one line. None while the pane holds no code, or once it's gone.
  Future<CodePeekRead?> definitionRead(ReviewDefinition place) async {
    if (codeStandsAt(place.path) == null) return null;
    final CodePeekLines shown = placeInRepository(place)
        ? await codeLinesAt(
            place,
            place.line - peekAbove,
            place.line + peekBelow,
          )
        : (
            first: place.line,
            lines: [place.text],
            tokens: await linesRead(place.path, place.line, [place.text]),
          );
    if (!mounted) return null;
    final (:inReview, :inDiff) = codeHolds(place);
    return (
      place: place,
      first: shown.first,
      lines: shown.lines,
      tokens: shown.tokens,
      inReview: inReview,
      inDiff: inDiff,
      uses: null,
    );
  }

  /// [definitionRead], none once [ask] says no longer.
  Future<CodePeekRead?> peekDefinitionOf(
    ReviewDefinition place,
    PeekAsk ask,
  ) async => ask.still ? definitionRead(place) : null;

  /// What reads the lines of [read]'s file as its peek scrolls (L382): a
  /// definition's in the pane's repository; none for a list's, or one with no
  /// file behind it, as the SDK's.
  Future<CodePeekLines> Function(int from, int to)? peekLinesOf(
    CodePeekRead? read,
  ) {
    if (read == null || read.uses != null) return null;
    final place = read.place;
    if (!placeInRepository(place)) return null;
    return (from, to) => codeLinesAt(place, from, to);
  }

  /// [peek] as the code draws it under its line, laid out in [layout], with
  /// what it leads to; [onGoTo] takes the code to a definition among the
  /// changes it shows.
  Widget peekDrawn(CodePeek peek, CodeLayout layout, {VoidCallback? onGoTo}) {
    final read = peek.read;
    // Open in VS Code, for a definition alone (A136).
    final link = read == null || read.uses != null
        ? null
        : codeLinkOf(read.place);
    return ReviewPeek(
      read,
      name: peek.name,
      settle: peek.settle,
      failed: peek.failed,
      none: peek.none,
      finding: peek.finding,
      onClose: closePeek,
      onOpenFile: read?.inReview ?? false ? openPeekFile : null,
      onGoTo: read?.inDiff ?? false ? onGoTo : null,
      onVsCode: link == null ? null : () => openInVsCode(ref, link),
      onImplementations: peekImplementations(read),
      onBack: peekBack,
      onName: followPeekName,
      onUse: goToPeekUse,
      rows: layout.peekRowsOf(peek),
      rowsOf: layout.peekLineRowsOf,
      readLines: peekLinesOf(read),
      wraps: layout.wrap.wraps,
    );
  }

  // ---- What the peek reads and where it goes, the pane's own (A136).

  /// The definitions of the name at [start] of line [line] of the file at
  /// [path], at [side], as the pane's language's server says where they
  /// are.
  Future<List<ReviewDefinition>> peekDefinitionsAt(
    String path,
    CodeSide side,
    int line,
    int start,
  );

  /// The places that use the name declared at [at], or implement it, as
  /// [kind] says, as the pane's language's server finds them.
  Future<List<CodeUse>> peekUsesOf(CodeUses kind, ReviewDefinition at);

  /// Takes the pane to [use], a place its peek lists, closing the peek, as
  /// it opens its own places: whether it holds it.
  bool peekGoesTo(CodeUse use);

  /// The code's rows as laid out, and what scrolls it, which the peek
  /// glides into sight in ([goToCodeRow]).
  CodeLayout get peekLayout;
  ScrollController get peekScroll;

  void _revealHere() => revealPeek(peekLayout, peekScroll);

  /// What the peek shows of [name], at [start] of line [line] of the file at
  /// [path], at [side]: its definition, or, where it's declared, its usages, as
  /// the review's first design does, the line of what's on its way saying so as
  /// soon as it's known; none for no definition, or once [ask] says no longer.
  Future<CodePeekRead?> peekReadAt(
    String path,
    CodeSide side,
    int line,
    int start,
    String name,
    PeekAsk ask,
  ) async {
    final places = await peekDefinitionsAt(path, side, line, start);
    final place = places.firstOrNull;
    if (place == null || !ask.still) return null;
    final declared =
        place.path == path &&
        place.side == side &&
        place.line == line &&
        place.start == start;
    if (!declared) return peekDefinitionOf(place, ask);
    ask.finds(CodeUses.usages);
    return _usesRead(CodeUses.usages, place, name, ask);
  }

  /// The places that use the name declared at [at], or implement it, as
  /// [kind] says, as the peek lists them, each line coloured by its file's
  /// grammar; none for none of them, which the peek says it has (A251), or
  /// once [ask] says no longer.
  Future<CodePeekRead?> _usesRead(
    CodeUses kind,
    ReviewDefinition at,
    String name,
    PeekAsk ask,
  ) async {
    final places = await peekUsesOf(kind, at);
    if (!ask.still || places.isEmpty) return null;
    final lines = [for (final use in places) use.place.text.trim()];
    return (
      place: at,
      first: 1,
      lines: lines,
      tokens: {
        for (final (index, use) in places.indexed)
          index + 1: ?(await linesRead(use.place.path, 1, [lines[index]]))[1],
      },
      inReview: false,
      inDiff: false,
      uses: (kind: kind, name: name, places: places),
    );
  }

  /// Follows the name [token] of the peek's line [number]: its definition,
  /// or, where it's declared, its usages; Back returns.
  void followPeekName(int number, CodeToken token) {
    final read = peekHeld?.read;
    if (read == null || !placeInRepository(read.place)) return;
    final at = number - read.first;
    if (at < 0 || at >= read.lines.length) return;
    final text = read.lines[at];
    final start = token.start.clamp(0, text.length);
    final name = text.substring(start, token.end.clamp(start, text.length));
    unawaited(
      followPeek(
        name,
        (ask) => peekReadAt(
          read.place.path,
          read.place.side,
          number,
          token.start,
          name,
          ask,
        ),
        onShown: _revealHere,
      ),
    );
  }

  /// Implementations, on a class's or a method's definition the peek shows
  /// in the pane's repository; none else.
  VoidCallback? peekImplementations(CodePeekRead? read) {
    if (read == null || read.uses != null) return null;
    final place = read.place;
    if (!placeInRepository(place) || !implementable(read)) return null;
    final text = place.text;
    final start = place.start.clamp(0, text.length);
    final name = text.substring(
      start,
      (place.start + place.length).clamp(start, text.length),
    );
    return () => unawaited(
      followPeek(
        name,
        (ask) => _usesRead(CodeUses.implementations, place, name, ask),
        finding: CodeUses.implementations,
        onShown: _revealHere,
      ),
    );
  }

  /// Goes to [use], a place the peek lists: where the pane holds it, as it
  /// opens its own places ([peekGoesTo]); else into the peek, as a
  /// definition, Back returning.
  void goToPeekUse(CodeUse use) {
    if (peekGoesTo(use)) return;
    unawaited(
      followPeek(
        peekHeld?.read?.uses?.name ?? peekHeld?.name ?? '',
        (ask) => peekDefinitionOf(use.place, ask),
        onShown: _revealHere,
      ),
    );
  }
}
