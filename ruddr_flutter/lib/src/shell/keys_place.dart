import 'dart:async';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart' show ChatId;
import '../model/live_terminal.dart' show TerminalOf;
import '../theme/form_factor.dart' show onPhoneProvider;
import '../widgets/key_stops.dart' show KeyStopNode, KeysTaken;
import '../widgets/lent_keys.dart';
import '../widgets/popover.dart' show Popover;
import 'bring_in.dart' show bringInProvider;
import 'margin.dart' show CardGround;
import 'new_chat.dart' show newChatProvider;
import 'on_show.dart';
import 'open_chat.dart' show TypeIn, openChatIdProvider, typeInProvider;
import 'rail_state.dart' show openPageProvider;
import 'roles_view.dart' show rolesViewProvider;
import 'window_keys.dart' show boxHasCursor;

/// Who has the keys as things open, close and change size (A543), decided
/// here for the whole window, on the desktop at any width:
///
/// - The box you write in keeps them, and your cursor, as the window takes
///   the other frame, which draws it anew ([KeysPlace.windowChanges]). No
///   other box takes them by that.
/// - What had them gone, as a box you sent from or closed, they go to what
///   shows now: its code, or its box ([KeysPlace._give]).
/// - What had them in a chat has them again as the chat comes back from
///   under a project's view, or whatever else stood in its place, a terminal
///   too, though it's drawn anew ([useChatsKeys]).
/// - A code that opens, a review's or a file's, has them, unless you're
///   writing.
/// - What opens over the window, as a menu, a sheet or a dialog, borrows
///   them, and gives them back as it closes to what had them ([LentKeys]),
///   the press that opened it included.
///
/// A click away from a box or a terminal leaves them where you clicked. On
/// the phone nothing takes them by itself, as that would raise the keyboard.
final keysPlaceProvider = Provider<KeysPlace>((ref) {
  final place = KeysPlace(gives: !ref.watch(onPhoneProvider));
  ref.onDispose(place.dispose);
  return place;
});

/// A place the keys can stand: a message box, by its [draft], a terminal,
/// by which it is, or a view's code, which has neither.
class KeysStand {
  KeysStand({required this.focus, this.draft, this.words});

  final FocusNode focus;

  /// What the box's words are kept by, the same in either frame, or the
  /// terminal it is: the same place, though it's drawn anew.
  final Object? draft;

  /// The box's field, whose cursor goes with the keys.
  final TextEditingController? words;

  bool get _isBox => words != null;

  bool get _isCode => draft == null && !_isBox;

  /// Whether it's a terminal, which has the keys as you click in it, or as
  /// it has them back, never by itself.
  bool get _isTerminal => draft != null && !_isBox;

  /// Whether it can take the keys: it's on show, nothing covers it, and it's
  /// no box of a card you're not in, as of another thread's.
  bool get _takes {
    final context = focus.context;
    if (context == null || !context.mounted) return false;
    if (!_mayFocus(focus) || !OnShow.now(context)) return false;
    return context.findAncestorWidgetOfExactType<CardGround>()?.focused ?? true;
  }
}

/// Whether [node] can have the keys, a terminal's as something gives them to
/// it.
bool _mayFocus(FocusNode node) =>
    node is TakenFocusNode ? node.mayTake : node.canRequestFocus;

class KeysPlace {
  KeysPlace({required this.gives}) {
    if (!gives) return;
    _manager.addListener(_moved);
    GestureBinding.instance.pointerRouter.addGlobalRoute(_pressed);
    HardwareKeyboard.instance.addHandler(_typed);
    LentKeys.lenderGone.addListener(closed);
  }

  /// Whether it gives the keys by itself: the desktop's, never the phone's.
  final bool gives;

  final _manager = FocusManager.instance;

  /// Where they can stand, in the order they came.
  final _stands = <KeysStand>[];

  /// What had them last, while something in the window did.
  FocusNode? _had;

  /// The code they were given to by itself last ([_give]), which leaves the
  /// box you were in waiting for them ([_carried]).
  FocusNode? _given;

  /// The box you were in as the window changed, and your cursor in it, until
  /// it has them again, or you put them elsewhere.
  ({Object? draft, TextSelection cursor})? _carried;

  /// The frames left in which what the change drew anew takes nothing.
  var _changing = 0;

  /// Whether what had them went, with nothing on show to take them yet.
  var _waits = false;

  var _looking = false;

  void dispose() {
    if (!gives) return;
    _manager.removeListener(_moved);
    GestureBinding.instance.pointerRouter.removeGlobalRoute(_pressed);
    HardwareKeyboard.instance.removeHandler(_typed);
    LentKeys.lenderGone.removeListener(closed);
  }

  /// Whether the window changed as you wrote in the box whose words are kept
  /// by [draft], which waits for the keys until it's drawn there: what holds
  /// it comes up open on it.
  bool waitsFor(Object draft) => _carried != null && _carried!.draft == draft;

  /// Whether you tapped in the box whose words are kept by [draft], on the
  /// phone, where nothing gives a box the keys but your tap.
  bool tappedIn(Object draft) =>
      !gives &&
      _stands.any((stand) => stand.draft == draft && stand.focus.hasFocus);

  /// [stand] came: it takes the keys back if it's the box they were in, and
  /// if nothing has them, as a code does. Returns what takes it away.
  VoidCallback joins(KeysStand stand) {
    _stands.add(stand);
    if (gives && (_waits || stand._isCode || _carried?.draft == stand.draft)) {
      _look(opens: stand._isCode ? stand : null);
    }
    return () {
      _stands.remove(stand);
      if (gives && !stand._isTerminal && identical(_had, stand.focus)) _look();
    };
  }

  /// The window is about to take the other frame, or another width: the box
  /// you're in, with your cursor, is the one to have the keys after it.
  void windowChanges() {
    if (!gives) return;
    if (_boxAt(_now) case final box?) {
      _carried = (draft: box.draft, cursor: box.words!.selection);
    }
    if (_changing == 0) _countDown();
    _changing = 2;
  }

  /// A view closed, as the side panel did: with nobody having the keys, what
  /// shows now takes them.
  void closed() {
    if (gives) _look(closes: true);
  }

  /// What had the keys in [_left]'s chat as something came in its place.
  _Left? _left;

  /// [_left] as its chat came back, until it's looked who has them, and what
  /// had them until then.
  ({_Left left, FocusNode? now})? _back;

  /// Something comes in the place of [chat]'s view, as a project's view does:
  /// what has the keys in it, its panel's or its terminal's too, has them
  /// again as the chat [comesBack].
  void goes(ChatId? chat) {
    _left = null;
    if (!gives || chat == null) return;
    final had = LentKeys.holder;
    // Nothing had them, or it's gone already, as the item you chose in a
    // menu, which opened the view. The chat's own may take none by now.
    if (had == null || !(had.context?.mounted ?? false)) return;
    if (_borrows(had) || _onlyReads(had)) return;
    final stand = _standAt(had);
    _left = (
      chat: chat,
      focus: had,
      draft: stand?.draft,
      cursor: stand?.words?.selection ?? _noCursor,
    );
  }

  /// [chat]'s view shows again: what had the keys in it as it went ([goes])
  /// has them, though it's drawn anew, unless you [opened] it, which puts
  /// you in its box.
  void comesBack(ChatId? chat, {required bool opened}) {
    final left = _left;
    _left = null;
    if (left == null || left.chat != chat || opened) return;
    _back = (left: left, now: LentKeys.holder);
    _look();
  }

  void _countDown() => WidgetsBinding.instance.addPostFrameCallback((_) {
    _changing--;
    if (_changing > 0) {
      _countDown();
      WidgetsBinding.instance.scheduleFrame();
    } else if (_boxAt(_now)?.draft == _carried?.draft) {
      // It never lost them, as in a window still wide enough for its frame.
      _carried = null;
    }
  });

  /// What has the keys now, a place of its own; while the app itself hasn't
  /// them, what had them.
  FocusNode? get _now {
    final now = _manager.primaryFocus;
    if (now != null && now is! FocusScopeNode) return now;
    return _inFront ? null : _had;
  }

  bool get _inFront => switch (WidgetsBinding.instance.lifecycleState) {
    null || AppLifecycleState.resumed => true,
    _ => false,
  };

  KeysStand? _boxAt(FocusNode? node) => node == null
      ? null
      : _stands
            .where((each) => each._isBox && identical(each.focus, node))
            .lastOrNull;

  /// The box or the terminal [node] is of, if any.
  KeysStand? _standAt(FocusNode? node) => node == null
      ? null
      : _stands
            .where((each) => !each._isCode && identical(each.focus, node))
            .lastOrNull;

  bool _gone(FocusNode node) {
    final context = node.context;
    return context == null ||
        !context.mounted ||
        !_mayFocus(node) ||
        !OnShow.now(context);
  }

  /// Whether [node] is of what opened over the window, a popover's panel or
  /// a dialog: which lent it the keys has them back from it as it closes
  /// ([LentKeys]), so it never counts as what had them.
  static bool _borrows(FocusNode node) {
    final context = node.context;
    if (context == null || !context.mounted) return false;
    return Popover.holds(context) || LentKeys.holds(node);
  }

  /// Whether [node] is text you read, a chat's or a page's, which you select
  /// in and never type to: what Flutter gives the keys back to by itself, as
  /// what had them goes, where you had clicked before it. A terminal and a
  /// list have them only as something gives them, and a message the keyboard
  /// is on only by your key ([KeyStopNode]).
  bool _onlyReads(FocusNode node) =>
      node is! KeyStopNode &&
      !_stands.any((each) => identical(each.focus, node)) &&
      !boxHasCursor() &&
      node.context?.findAncestorStateOfType<SelectableRegionState>() != null;

  void _moved() {
    final now = _manager.primaryFocus;
    if (now == null || now is FocusScopeNode) {
      if (_had case final had? when _inFront && _gone(had)) _look();
      return;
    }
    final box = _boxAt(now);
    if (_changing > 0 && box != null && box.draft != _carried?.draft) {
      // Drawn anew by the change, it asked for them by itself.
      now.unfocus();
      return;
    }
    if (_borrows(now)) return;
    if (_had case final had?
        when !identical(had, now) && _gone(had) && _onlyReads(now)) {
      return _look();
    }
    _had = now;
    _waits = false;
    if (_carried case final carried?) {
      if (_standAt(now) case final stand? when stand.draft == carried.draft) {
        // It may have asked for them by itself, its cursor then at its end.
        _carried = null;
        _putCursor(stand, carried.cursor);
      } else if (_changing == 0 && !identical(now, _given)) {
        _carried = null;
      }
    }
  }

  /// What the press under way gave the keys back to as it closed what had
  /// borrowed them, and where it is.
  ({FocusNode to, Offset at})? _closing;

  void _pressed(PointerEvent event) {
    if (_closing case (:final to, :final at)? when event is PointerUpEvent) {
      _closing = null;
      // A drag selected what it went over, which keeps the keys to copy it.
      if ((event.position - at).distance > computePanSlop(event.kind, null)) {
        return;
      }
      // Once the click did what it does where it landed.
      scheduleMicrotask(() {
        _manager.applyFocusChangesIfNeeded();
        final now = _now;
        if (now == null || _onlyReads(now)) LentKeys.closedByPress(to);
      });
    }
    if (event is! PointerDownEvent) return;
    // Before what the press took them from lets go of them.
    final back = LentKeys.pressed();
    _closing = back == null ? null : (to: back, at: event.position);
    _waits = false;
    if (_changing == 0) _carried = null;
  }

  bool _typed(KeyEvent event) {
    if (event is KeyDownEvent) LentKeys.typed();
    return false;
  }

  KeysStand? _opened;
  var _closes = false;

  /// Whether it was asked to look as the window changed: what had the keys
  /// went by that, though the change is over by the time it looks.
  var _byChange = false;

  /// Looks who has the keys once the frame that changes it is drawn, and what
  /// asked for them as it was drawn has them, as a chat's box does that its
  /// row opens.
  void _look({KeysStand? opens, bool closes = false}) {
    _opened = opens ?? _opened;
    _closes |= closes;
    _byChange |= _changing > 0;
    if (_looking) return;
    _looking = true;
    WidgetsBinding.instance
      ..addPostFrameCallback((_) => scheduleMicrotask(_see))
      ..scheduleFrame();
  }

  void _see() {
    _looking = false;
    final opened = _opened;
    final closes = _closes;
    final byChange = _byChange;
    final back = _back;
    _opened = _back = null;
    _closes = _byChange = false;
    if (!_inFront) return;
    _manager.applyFocusChangesIfNeeded();
    final now = _now;
    if (now != null && _borrows(now)) return;
    // But what had them meanwhile, and still shows, as a review does that has
    // the whole window, keeps them.
    if (back != null &&
        (now == null || !identical(now, back.now) || _gone(now))) {
      if (back.left case (:final draft?, :final cursor, chat: _, focus: _)) {
        _carried = (draft: draft, cursor: cursor);
      } else if (!_gone(back.left.focus)) {
        LentKeys.give(back.left.focus);
        return;
      }
    }
    if (_carried case final carried?
        when _standAt(now)?.draft != carried.draft) {
      final stand = _stands
          .where((each) => !each._isCode && each.draft == carried.draft)
          .where((each) => each._takes)
          .lastOrNull;
      if (stand != null) {
        LentKeys.give(stand.focus);
        return;
      }
    }
    if (boxHasCursor() && (now == null || !_gone(now))) return;
    if (opened != null && opened._takes && _reaches(opened)) {
      return _giveCode(opened);
    }
    if (now != null && _stands.any((each) => identical(each.focus, now))) {
      if (!_gone(now)) return;
    }
    final had = _had;
    if (closes && now == null || had != null && _gone(had)) {
      _give(byChange: byChange);
    }
  }

  void _putCursor(KeysStand box, TextSelection cursor) {
    final words = box.words;
    if (words != null && cursor.isValid && cursor.end <= words.text.length) {
      words.selection = cursor;
    }
  }

  void _giveCode(KeysStand code) {
    _given = code.focus;
    code.focus.requestFocus();
  }

  /// Gives the keys to what shows now: the last to come, its code before a
  /// box in it. With none on show yet, the next that comes has them. What a
  /// change of the window took them from, [byChange], leaves them to code
  /// alone, whatever it was, a terminal too: a change puts you in no box.
  void _give({required bool byChange}) {
    final can = _stands
        .where((each) => !each._isTerminal)
        .where((each) => each._takes && _reaches(each))
        .toList();
    final code = can.where((each) => each._isCode).lastOrNull;
    if (byChange) {
      _had = null;
      if (code != null) _giveCode(code);
      return;
    }
    if (code != null) return _giveCode(code);
    final box = can.lastOrNull;
    _waits = box == null;
    if (box != null) LentKeys.give(box.focus);
  }

  /// Whether nothing that opened over the window has the keys from [stand],
  /// as a dialog or a menu does.
  bool _reaches(KeysStand stand) {
    final now = _manager.primaryFocus;
    final scope = now is FocusScopeNode ? now : now?.enclosingScope;
    return scope == null || stand.focus.ancestors.contains(scope);
  }
}

/// What had the keys in [chat] as something came in its place ([KeysPlace.goes]):
/// a box or a terminal by its [draft], with your [cursor] in it, anything
/// else by its [focus] alone.
typedef _Left = ({
  ChatId chat,
  FocusNode focus,
  Object? draft,
  TextSelection cursor,
});

const _noCursor = TextSelection.collapsed(offset: -1);

/// The open chat, and whether something stands [over] it in the chat area:
/// a new chat, a project's view, Roles and teams or Bring in.
final _chatStandsProvider = Provider<({ChatId? chat, bool over})>(
  (ref) => (
    chat: ref.watch(openChatIdProvider),
    over:
        ref.watch(newChatProvider) != null ||
        ref.watch(openPageProvider) != null ||
        ref.watch(rolesViewProvider) != null ||
        ref.watch(bringInProvider) != null,
  ),
);

/// Has the open chat keep what had the keys in it while something stands in
/// its place, for the wide window's body, which builds all of it
/// ([KeysPlace.goes], [KeysPlace.comesBack]).
void useChatsKeys(WidgetRef ref) {
  final place = ref.watch(keysPlaceProvider);
  final asked = useRef<TypeIn?>(null);
  ref.listen(_chatStandsProvider, (was, now) {
    final ask = ref.read(typeInProvider);
    if (now.over) {
      if (was?.over ?? false) return;
      asked.value = ask;
      place.goes(now.chat);
    } else {
      place.comesBack(now.chat, opened: !identical(ask, asked.value));
    }
  });
}

/// Has a terminal, [terminal], in [focus], stand among the places the keys
/// can go back to ([KeysPlace]).
void useKeysTerminal(
  WidgetRef ref, {
  required TerminalOf terminal,
  required FocusNode focus,
}) {
  final place = ref.watch(keysPlaceProvider);
  useEffect(() => place.joins(KeysStand(focus: focus, draft: terminal)), [
    place,
    terminal,
    focus,
  ]);
}

/// Has the message box whose words are kept by [draft], in [focus] and
/// [words], stand among the places the keys can go to ([KeysPlace]).
void useKeysBox(
  WidgetRef ref, {
  required Object? draft,
  required FocusNode focus,
  required TextEditingController words,
}) {
  final place = ref.watch(keysPlaceProvider);
  useEffect(
    () => place.joins(KeysStand(focus: focus, draft: draft, words: words)),
    [place, draft, focus, words],
  );
}

/// The focus of a view's code, a review's or a file's, which has the keys as
/// it opens, unless you're writing ([KeysPlace]).
class KeysCode extends HookConsumerWidget {
  const KeysCode({
    super.key,
    required this.focusNode,
    required this.onKeyEvent,
    required this.child,
  });

  final FocusNode focusNode;
  final FocusOnKeyEventCallback onKeyEvent;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final place = ref.watch(keysPlaceProvider);
    useEffect(() => place.joins(KeysStand(focus: focusNode)), [
      place,
      focusNode,
    ]);
    return KeysTaken(
      focusNode: focusNode,
      onKeyEvent: onKeyEvent,
      child: child,
    );
  }
}
