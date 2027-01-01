part of 'page_field.dart';

// What a finger does in the page you type in (docs.md, *You type into the page*;
// design page 151; A762): a tap puts the caret where you touch, or takes a picture or
// a drawing whole (A760), a second one or a hold takes the word there, and a drag
// scrolls the page. The handles under the caret and at the ends of what's selected, but
// for one thing taken whole, which has its ring, the lens over a moving one and the menu
// are the system's own, as in a field of the app's ([SelectionOverlay]); what each
// takes is what a click takes ([_PageFieldState._takeAt]).

/// Whether [kind] touches the page, as a finger or a pen does.
bool _touches(PointerDeviceKind? kind) => switch (kind) {
  PointerDeviceKind.touch ||
  PointerDeviceKind.stylus ||
  PointerDeviceKind.invertedStylus => true,
  _ => false,
};

/// Where the handles stand in a row: the caret's or that of the first letter
/// selected, and that of the last.
typedef _HandlesIn = ({Offset? start, Offset? end});

class _Fingers {
  _Fingers(this._field);

  final _PageFieldState _field;
  PageTyping get _typing => _field._typing;

  /// What the handles hang from, in the rows they're in ([_Row]); and the page's
  /// corner, which the menu keeps to.
  final start = LayerLink();
  final end = LayerLink();
  final page = LayerLink();

  /// Whether the handles stand: from what a finger took on, until you type, or a key
  /// or a mouse moves the caret.
  final holds = ValueNotifier(false);

  SelectionOverlay? _over;
  final _startShows = ValueNotifier(true);
  final _endShows = ValueNotifier(true);

  /// Whether what changes now is a finger's own doing.
  var _acts = false;

  void _act(VoidCallback does) {
    final was = _acts;
    _acts = true;
    does();
    _acts = was;
  }

  void dispose() {
    _over?.dispose();
    holds.dispose();
    _startShows.dispose();
    _endShows.dispose();
  }

  // What a finger does.

  /// Whether a touch did what it does wherever it lands: nothing, where it's
  /// another's, or back to typing, from your changes.
  bool _isTaken() {
    if (_field.widget.ignores?.call() ?? false) return true;
    if (!_field._leaveChanges()) return false;
    _field._asksKeys();
    return true;
  }

  void tap(Offset global) {
    if (_isTaken()) return;
    if (_field._tickedAt(global) case final row?) {
      _field._do(() => _typing.tick(row), follows: false);
      return;
    }
    final had = _field.widget.focus.hasFocus;
    final PageTyped(base: wasBase, extent: wasExtent) = _typing.value;
    var takes = false;
    _act(() => takes = _field._takeAt(global, clicks: 1, extend: false));
    if (!takes) return _field._asksKeys();
    final PageTyped(:base, :extent) = _typing.value;
    final wasThere = had && base == wasBase && extent == wasExtent;
    _field._asksKeys();
    _stand();
    if (wasThere) _togglesMenu();
  }

  /// A second tap where the first one was, or a third.
  void tapAgain(Offset global, int taps) {
    if (!_field.widget.focus.hasFocus) return;
    var takes = false;
    _act(() => takes = _field._takeAt(global, clicks: taps, extend: false));
    if (!takes) return;
    _stand();
    _opensMenu();
  }

  /// A finger held takes the word it's on, and, as it moves, all the words up to
  /// where it goes.
  void held(Offset global) {
    if (_isTaken()) return;
    final taken = _field._rangeAt(global, 2);
    if (taken == null) return;
    unawaited(Feedback.forLongPress(_field.context));
    _drags = null;
    _acts = true;
    _typing.select(taken.from, taken.to);
    _field
      .._asksKeys()
      .._begins(taken, clicks: 2, at: global);
    _stand();
    _closesMenu();
    _over?.showMagnifier(_lensAt(global));
  }

  void heldMoves(Offset global) {
    if (!_acts) return;
    _field._dragTo(global);
    _over?.updateMagnifier(_lensAt(global));
  }

  void lifts() {
    if (!_acts) return;
    _acts = false;
    _drags = null;
    _lift = Offset.zero;
    _field._up();
    _over?.hideMagnifier();
    _stand();
    _opensMenu();
  }

  // The handles.

  /// The handle a finger drags: the end that stays, and whether the one it drags is
  /// the first; none that stays, for the caret's own. Null while it drags none.
  ({PagePlace? stays, bool isStart})? _drags;

  /// Whether that's the caret's own.
  bool get dragsCaret => switch (_drags) {
    (:final stays, isStart: _) => stays == null,
    null => false,
  };

  /// How far over the finger the letters are that its handle hangs from.
  var _lift = Offset.zero;

  void _takesHandle(DragStartDetails details, {required bool isStart}) {
    final (:from, :to) = _typing.selected;
    final selects = _typing.selects;
    final global = details.globalPosition;
    final caret = _field._caretAt(isStart ? from : to, ends: !isStart);
    final view = _field._viewBox;
    if (caret == null || view == null) return;
    _lift = Offset(0, view.localToGlobal(caret.center).dy - global.dy);
    final stays = selects ? (isStart ? to : from) : null;
    _drags = (stays: stays, isStart: isStart);
    _acts = true;
    _closesMenu();
    final held = stays ?? from;
    _field._begins((from: held, to: held, ends: false), clicks: 1, at: global);
    _over?.showMagnifier(_lensAt(global + _lift));
  }

  void _movesHandle(DragUpdateDetails details) {
    if (_drags == null) return;
    final at = details.globalPosition + _lift;
    _field._dragTo(at);
    _over?.updateMagnifier(_lensAt(at));
  }

  /// Whether what a drag came to, [to], is its handle's to take: the caret goes there;
  /// and no end of what's selected goes past the other.
  bool reaches(({PagePlace from, PagePlace to, bool ends}) to) {
    final drags = _drags;
    if (drags == null) return false;
    final (:stays, :isStart) = drags;
    if (stays == null) {
      if (to.from != _typing.value.extent || to.ends != _typing.value.ends) {
        _typing.moveTo(to.from, ends: to.ends);
      }
      return true;
    }
    final by = to.from.compareTo(stays);
    return isStart ? by >= 0 : by <= 0;
  }

  // Where they stand.

  /// Where the handles are in the row [name], in its own pixels.
  _HandlesIn standsIn(Object name) {
    if (!holds.value || _typing.taken != null) return (start: null, end: null);
    Offset? at(PagePlace place, {required bool ends}) {
      final caret = _typing.caretAt(place);
      if (_field._places[name] != caret.at) return null;
      return _field._wordsOf(caret)?.caretAt((
        letter: caret.letter,
        ends: ends,
      )).bottomLeft;
    }

    if (!_typing.selects) {
      return (
        start: at(_typing.value.extent, ends: _typing.value.ends),
        end: null,
      );
    }
    final (:from, :to) = _typing.selected;
    return (start: at(from, ends: false), end: at(to, ends: true));
  }

  /// Where a caret stands at each end of what's selected, in the list's view: the
  /// same twice for the caret alone, and for one thing taken whole, where it's drawn.
  /// None where its row isn't laid out.
  ({Rect? start, Rect? end}) get _ends {
    if (_typing.taken != null) {
      final thing = _field._takenInView;
      return (start: thing, end: thing);
    }
    if (!_typing.selects) {
      final caret = _field._caretInView;
      return (start: caret, end: caret);
    }
    final (:from, :to) = _typing.selected;
    return (start: _field._caretAt(from), end: _field._caretAt(to, ends: true));
  }

  /// Has the handles stand where the caret is, or at the ends of what's selected.
  void _stand() {
    if (_over == null) {
      _over = _make();
      _over!.showHandles();
    }
    holds.value = true;
    _follows();
  }

  /// Has them follow what's selected once it's laid out.
  void _follows() {
    if (_isFollowing) return;
    _isFollowing = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _isFollowing = false;
      if (_field.mounted) _settle();
    }, debugLabel: 'PageField.handles');
    SchedulerBinding.instance.scheduleFrame();
  }

  var _isFollowing = false;

  void _settle() {
    final over = _over;
    final view = _field._viewBox;
    if (over == null || view == null || !holds.value) return;
    final (:start, :end) = _ends;
    bool isInSight(Rect? caret) =>
        caret != null &&
        caret.bottom > 0 &&
        caret.bottom <= view.size.height + _past;
    final stand = _typing.taken == null;
    _startShows.value = stand && isInSight(start);
    _endShows.value = stand && isInSight(end);
    final selects = _typing.selects;
    over
      ..startHandleType = selects
          ? TextSelectionHandleType.left
          : TextSelectionHandleType.collapsed
      ..endHandleType = selects
          ? TextSelectionHandleType.right
          : TextSelectionHandleType.collapsed
      ..lineHeightAtStart = start?.height ?? over.lineHeightAtStart
      ..lineHeightAtEnd = end?.height ?? over.lineHeightAtEnd
      ..selectionEndpoints = _points(start, end);
  }

  /// How far under the view's foot a line may end, by its rounding, and be in it.
  static const _past = 1.0;

  /// What's selected as Flutter's handles and menu have it: the foot of each end, in
  /// the field's own box.
  List<TextSelectionPoint> _points(Rect? start, Rect? end) {
    final view = _field._viewBox;
    final own = _field.context.findRenderObject();
    if (view == null || own is! RenderBox) return const [];
    final inOwn = view.getTransformTo(own);
    TextSelectionPoint point(Rect? at, Offset beyond) => TextSelectionPoint(
      MatrixUtils.transformPoint(inOwn, at?.bottomLeft ?? beyond),
      TextDirection.ltr,
    );
    return [
      point(start, Offset.zero),
      if (_typing.selects) point(end, view.size.bottomRight(Offset.zero)),
    ];
  }

  SelectionOverlay _make() => SelectionOverlay(
    context: _field.context,
    debugRequiredFor: _field.widget,
    startHandleType: TextSelectionHandleType.collapsed,
    lineHeightAtStart: 0,
    startHandlesVisible: _startShows,
    onStartHandleDragStart: (details) => _takesHandle(details, isStart: true),
    onStartHandleDragUpdate: _movesHandle,
    onStartHandleDragEnd: (_) => lifts(),
    endHandleType: TextSelectionHandleType.collapsed,
    lineHeightAtEnd: 0,
    endHandlesVisible: _endShows,
    onEndHandleDragStart: (details) => _takesHandle(details, isStart: false),
    onEndHandleDragUpdate: _movesHandle,
    onEndHandleDragEnd: (_) => lifts(),
    selectionEndpoints: const [],
    selectionControls: switch (defaultTargetPlatform) {
      TargetPlatform.iOS => cupertinoTextSelectionHandleControls,
      _ => materialTextSelectionHandleControls,
    },
    // Its menu is the app's own ([_opensMenu]).
    // ignore: deprecated_member_use
    selectionDelegate: null,
    clipboardStatus: null,
    startHandleLayerLink: start,
    endHandleLayerLink: end,
    toolbarLayerLink: page,
    onSelectionHandleTapped: _togglesMenu,
    magnifierConfiguration: phoneReadingLens,
  );

  /// What the lens shows as the finger is at [global]: the line of the end it moves.
  MagnifierInfo _lensAt(Offset global) {
    final view = _field._viewBox;
    final own = _field.context.findRenderObject();
    final caret = _field._caretInView;
    if (view == null ||
        own is! RenderBox ||
        caret == null ||
        _typing.takenAlone != null) {
      return MagnifierInfo.empty;
    }
    // As the lens has a selection area's ([phoneReadingLens]).
    Rect told(Rect rect) => MatrixUtils.transformRect(
      view.getTransformTo(own),
      rect,
    ).shift(own.localToGlobal(Offset.zero));
    final words = _field._words.rect;
    final row = _field._where.placeOf(_typing.names[_field._caret.at])!;
    return MagnifierInfo(
      globalGesturePosition: global,
      caretRect: told(caret),
      fieldBounds: told(Offset.zero & view.size),
      currentLineBoundaries: told(
        Rect.fromLTRB(
          row.left + words.left,
          caret.top,
          row.left + words.right,
          caret.bottom,
        ),
      ),
    );
  }

  // What takes them away.

  /// What's typed, or where the caret is, changed: they follow a finger's own doing,
  /// and what's still selected; else they go.
  void changed() {
    if (!holds.value) return;
    if (!_acts && !_typing.selects) return letGo();
    _closesMenu();
    _follows();
  }

  void letGo() {
    _asks = null;
    _isMenuBack = false;
    if (_over == null) return;
    _over!.dispose();
    _over = null;
    if (!_acts) _drags = null;
    holds.value = false;
  }

  /// The page scrolls under them: the menu is out of the way until it rests.
  bool scrolls(ScrollNotification scroll) {
    if (!holds.value || scroll.depth != 0) return false;
    switch (scroll) {
      case ScrollStartNotification():
        if (_over?.toolbarIsVisible ?? false) {
          _closesMenu();
          _isMenuBack = true;
        }
      case ScrollEndNotification():
        if (_isMenuBack) _opensMenu();
      default:
    }
    _follows();
    return false;
  }

  // The menu.

  /// Whether it comes back as the page rests.
  var _isMenuBack = false;
  Object? _asks;

  /// All of the page is selected from it: it offers what to do with that.
  void offersAgain() {
    if (holds.value) _opensMenu();
  }

  void _togglesMenu() {
    (_over?.toolbarIsVisible ?? false) ? _closesMenu() : _opensMenu();
  }

  void _closesMenu() {
    _asks = null;
    _isMenuBack = false;
    _over?.hideToolbar();
  }

  void _opensMenu() => unawaited(_open());

  Future<void> _open() async {
    _isMenuBack = false;
    final ask = _asks = Object();
    final pastes = await Clipboard.hasStrings();
    // Where the page is laid out with what's selected in it.
    await SchedulerBinding.instance.endOfFrame;
    if (!_field.mounted || !identical(ask, _asks)) return;
    final (:start, :end) = _ends;
    final view = _field._viewBox;
    // Of what's in sight of it.
    if (start == null ||
        end == null ||
        view == null ||
        start.top >= view.size.height ||
        end.bottom <= 0) {
      return;
    }
    _over?.showToolbar(
      context: _field.context,
      contextMenuBuilder: (context) => MenuFrom(
        place: _field.context,
        child: phoneWordsToolbar(
          context,
          source: _field.context,
          endpoints: _points(start, end),
          startGlyphHeight: start.height,
          endGlyphHeight: end.height,
          items: _field._offers(pastes: pastes, closes: _closesMenu),
        ),
      ),
    );
  }
}
