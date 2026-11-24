import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import '../model/highlight.dart';
import '../theme/highlight.dart' show CodeLinkShown;
import '../theme/motion.dart';
import 'code_layout.dart';
import 'on_its_way.dart' show ViewFailed;
import 'review_code.dart';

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
/// and why, which reads it again ([failed], loading.md).
typedef CodePeekHeld<A> = ({
  Object under,
  String name,
  A at,
  CodePeekRead? read,
  double? from,
  ViewFailed? failed,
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
  CodePopups(TickerProvider vsync)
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

  /// How many times a peek was asked for or closed.
  var _asks = 0;

  /// The peek read ahead, by what it was read for, as Ctrl+hover showed its
  /// name as a link (A129).
  _Ahead? _ahead;

  /// The name the pointer rests on in the code, which F12 takes to its
  /// definition.
  ({CodeLine row, CodeToken name})? restName;

  /// Reads the peek for [key], a name on its line, ahead with [read], as
  /// Ctrl+hover shows it as a link, so that the click on it opens it at
  /// once ([ask]); one read ahead already for it is kept, while it hasn't
  /// failed.
  void readAhead(Object key, Future<CodePeekRead?> Function() read) {
    if (_ahead?.key == key) return;
    final ahead = _Ahead(key, read());
    _ahead = ahead;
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

  /// Asks for the peek of [name] on [row]'s line, over [at]: what was read
  /// ahead for [key], at once once it came; else it opens at once, at a
  /// definition's room, as what [read] reads comes, given whether this ask
  /// is still the last, the code still there, as it does too once what was
  /// read ahead failed. None folds it back as Close does; a reading that
  /// fails says so in it, and why, the line reading it again (loading.md).
  /// It takes the tip's place: the tip goes at once. [onShown] runs once
  /// it's laid out, and again once what it read is, as the code glides to
  /// it.
  Future<void> ask(
    CodeLine row,
    CodeToken name,
    A at,
    Future<CodePeekRead?> Function(bool Function() asked) read, {
    required VoidCallback onShown,
    Object? key,
  }) async {
    final ask = ++_asks;
    bool asked() => !_gone && ask == _asks;
    _resting?.cancel();
    _dropTip();
    final under = row.id;
    final spelled = spelledIn(row, name);
    final ahead = key != null && _ahead?.key == key ? _ahead : null;
    void shown() =>
        WidgetsBinding.instance.addPostFrameCallback((_) => onShown());
    if (ahead != null && ahead.done) {
      final came = ahead.came;
      if (came == null) return;
      _open((
        under: under,
        name: spelled,
        at: at,
        read: came,
        from: null,
        failed: null,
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
    ));
    shown();
    await _fill(
      (under: under, name: spelled, at: at),
      ahead == null ? () => read(asked) : () => _again(ahead.read, read, asked),
      again: () => read(asked),
      asked: asked,
      shown: shown,
    );
  }

  /// Fills the peek standing open for [peek] with what [reading] reads,
  /// while it's [asked] for: none folds it back; a failure stands in it,
  /// saying why, its line reading it again with [again], at once, as the
  /// line of what's on its way.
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
      _held = (
        under: under,
        name: name,
        at: at,
        read: null,
        from: null,
        failed: ViewFailed.of(
          "Couldn't read $name's definition",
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
    if (came == null) return close();
    _held = (
      under: under,
      name: name,
      at: at,
      read: came,
      from: peekRoom,
      failed: null,
    );
    unawaited(settle.forward(from: 0));
    definitionMoved.tell();
    shown();
  }

  /// What [ahead] reads, else, once it failed, what [read] reads, while
  /// [asked].
  Future<CodePeekRead?> _again(
    Future<CodePeekRead?> ahead,
    Future<CodePeekRead?> Function(bool Function() asked) read,
    bool Function() asked,
  ) async {
    try {
      return await ahead;
    } catch (_) {
      return asked() ? read(asked) : null;
    }
  }

  void _open(CodePeekHeld<A> held) {
    _held = held;
    settle.value = 1;
    unawaited(growth.forward(from: 0));
    definitionMoved.tell();
  }

  /// Folds the peek back under its line, then takes it away, unless
  /// another was asked for meanwhile; a definition still on its way opens
  /// none.
  void close() {
    final closing = ++_asks;
    if (_held == null) return;
    growth.reverse().whenCompleteOrCancel(() {
      if (_gone || closing != _asks) return;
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
      _asks++;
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
        );

  /// Glides [scroll] over [glide] so that the peek stands whole in sight
  /// as [layout]'s rows come to rest, its line staying in sight above it,
  /// as it grows open.
  void reveal(CodeLayout layout, ScrollController scroll, Duration glide) {
    final held = _held;
    if (_gone || held == null || !scroll.hasClients) return;
    final settled = layout.settled;
    final offsets = layout.settledOffsets;
    final at = settled.indexWhere(
      (row) => row is CodePeek && row.under == held.under,
    );
    if (at < 1 || at >= offsets.length) return;
    final position = scroll.position;
    final line = offsets[at - 1];
    final foot = offsets[at] + layout.restOf(settled[at]);
    final seen = position.pixels + position.viewportDimension;
    if (foot <= seen) return;
    final double to = math.min(
      foot - position.viewportDimension + codeLineHeight,
      line - codeLineHeight,
    );
    if (to <= position.pixels) return;
    if (glide == Duration.zero) return scroll.jumpTo(to);
    unawaited(scroll.animateTo(to, duration: glide, curve: Motion.curve));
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

  /// The name the pointer rests on, by its row's id, which holds as rows
  /// come and go; the tip, once the app's hover delay has passed on it;
  /// what waits that delay; and what puts the tip away once the pointer has
  /// left both the name and it (A102).
  CodeName? _restingOn;
  CodeTip? get tip => _tip;
  CodeTip? _tip;
  Timer? _resting;
  Timer? _leaving;

  /// The code that rested on the tip's name, which shows it, as two stand
  /// while one pick cross-fades into the next; and how far it has grown.
  Object? get tipOwner => _tipOwner;
  Object? _tipOwner;
  final AnimationController tipGrowth;
  late final CurvedAnimation tipGrowing;

  /// The pointer comes to rest on [on], a name of [row]'s line, or off
  /// every name: once the app's hover delay has passed on it, but while no
  /// definition stands, the tip opens under it, with what [read] says of it
  /// once that comes, and a tip on another name goes; off it, the tip goes
  /// once the pointer hasn't crossed into it. A name its language says
  /// nothing of, or one [shown] no longer shows, folds it back; a reading
  /// that fails says so in it, and why, its line reading it again
  /// (loading.md). What a read says is for the tip it was read for alone,
  /// not one opened again on the same name since.
  void restOn(
    CodeName? on, {
    required Object owner,
    CodeLine? row,
    Future<String?> Function(CodeLine row, CodeToken name)? read,
    required bool Function(Object row) shown,
  }) {
    if (on == _restingOn) return;
    _restingOn = on;
    _resting?.cancel();
    restName = on == null || row == null ? null : (row: row, name: on.name);
    if (on == null) return _leaveTip();
    if (_tip case final tip?) {
      // Back on the name the tip is on: it stays, as it was.
      if (tip.row == on.row && tip.name == on.name) return keepTip();
      putTipAway();
    }
    if (read == null || row == null) return;
    _resting = Timer(Motion.hoverDelay, () {
      if (_gone || _restingOn != on || _held != null || !shown(on.row)) return;
      _leaving?.cancel();
      _tipOwner = owner;
      unawaited(tipGrowth.forward(from: 0));
      unawaited(
        _readTip(on, spelledIn(row, on.name), () => read(row, on.name), shown),
      );
    });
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
    notifyListeners();
    final String? said;
    try {
      said = await read();
    } catch (error) {
      if (_gone || !identical(_tip, opened)) return;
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
    if (_gone || !identical(_tip, opened)) return;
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
    _leaving?.cancel();
    if (_tip == null) return;
    if (tipGrowth.status == AnimationStatus.reverse) {
      unawaited(tipGrowth.forward());
    }
  }

  /// The pointer left the name: the tip goes after a moment, unless the
  /// pointer crossed into it, as a tip's does.
  void _leaveTip() {
    _leaving?.cancel();
    if (_tip == null) return;
    _leaving = Timer(_leaveAfter, putTipAway);
  }

  /// The pointer left the tip, for its name or elsewhere.
  void leftTip() => _leaveTip();

  /// How long the tip waits once the pointer leaves it or its name, as a
  /// tip does ([Popover]'s), so that it can cross between them.
  static const _leaveAfter = Duration(milliseconds: 100);

  /// Takes the tip away at once, as a definition takes its place.
  void _dropTip() {
    _leaving?.cancel();
    if (_tip == null) return;
    tipGrowth.value = 0;
    _tip = null;
    notifyListeners();
  }

  /// Folds the tip back into its name, as what floats does (motion.md),
  /// then takes it away, unless it came again meanwhile.
  void putTipAway() {
    _leaving?.cancel();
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
    _resting?.cancel();
    restName = null;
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
    _resting?.cancel();
    _leaving?.cancel();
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
  _Ahead(this.key, this.read);

  final Object key;
  final Future<CodePeekRead?> read;
  CodePeekRead? came;
  var done = false;
}

class _Told extends ChangeNotifier {
  void tell() => notifyListeners();
}

/// A pane of code's popups ([CodePopups]), the pane building again only as
/// its definition comes, goes or reads what it shows, never for a frame of
/// one's motion.
mixin CodePeeks<W extends StatefulWidget, A> on State<W>, TickerProvider {
  /// The code's popups, which its code draws.
  late final CodePopups<A> popups = CodePopups<A>(this)
    ..definitionMoved.addListener(_definitionMoved);

  void _definitionMoved() {
    if (mounted) setState(() {});
  }

  /// The peek held, while one is.
  CodePeekHeld<A>? get peekHeld => popups.held;

  /// Paces them as [context]'s motion says, from its dependencies.
  void pacePeek() => popups.pace(Motion.of(context));

  /// Lets them go, as the pane goes.
  void disposePeek() => popups.dispose();

  /// [CodePopups.ask].
  Future<void> askPeek(
    CodeLine row,
    CodeToken name,
    A at,
    Future<CodePeekRead?> Function(bool Function() asked) read, {
    required VoidCallback onShown,
    Object? key,
  }) => popups.ask(row, name, at, read, onShown: onShown, key: key);

  /// [CodePopups.readAhead].
  void readPeekAhead(Object key, Future<CodePeekRead?> Function() read) =>
      popups.readAhead(key, read);

  /// [CodePopups.close].
  void closePeek() => popups.close();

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
}
