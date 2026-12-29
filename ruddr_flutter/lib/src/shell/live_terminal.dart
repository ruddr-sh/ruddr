import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyEvent;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:xterm2/xterm.dart' as xterm;

import '../backend/backend.dart';
import '../backend/clock.dart' show clockProvider;
import '../model/chat.dart';
import '../model/live_terminal.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/click_beside.dart';
import '../widgets/primary_key.dart';
import '../widgets/wheel_glide.dart';
import 'message_text.dart' show openWebPage;
import 'terminal_links.dart';

// The agent's live terminal (S142, A124; shell.md, *The agent's live
// terminal*): hc's attach, streamed as it changes, drawn by a terminal
// emulator, xterm's, with its colours and its cursor, in place of a plain
// screen asked for again and again.

/// How many lines a live terminal keeps of what it streamed, its screen's
/// included, to scroll back through.
const terminalScrollback = 5000;

/// A live terminal's line height, a multiple of its font size: one that
/// joins a box's lines from row to row.
const terminalLineHeight = 1.2;

/// Each terminal while a view shows it ([LiveScreen]), a chat's agent's or
/// a terminal of yours ([TerminalOf]), the desktop's view or the phone's, so
/// that the one that takes the other's place as the window crosses the
/// phone's width shows it from its first frame, as it stood: nothing
/// blinks, and nothing is watched again.
final liveTerminalProvider = NotifierProvider.autoDispose
    .family<LiveTerminal, LiveScreen, TerminalOf>(LiveTerminal.new);

/// Whether [chat]'s agent has a live terminal to watch, as Terminal in its
/// menu and Ctrl+` ask (A124): one in hc, whose program hasn't exited, while
/// it isn't paused; or one that starts as it's opened, at rest with no
/// process ([Chat.asleep], [OpenScreen.open]). The server keeps an exited
/// agent's terminal id, and gives its last screen and its end alone.
bool hasLiveTerminal(Chat chat) =>
    chat.asleep ||
    chat.agentId != null && chat.stop != AgentStop.exited && !chat.paused;

/// A chat's live terminal as it stands: the emulator, which tells the view
/// that draws it as each output changes it, how many columns wide and rows
/// tall it is, and whether it's narrower than the agent's screen's readers
/// need.
@immutable
class LiveScreen {
  const LiveScreen({
    required this.terminal,
    this.cols = 0,
    this.rows = 0,
    this.narrow,
    this.away = false,
    this.end,
    this.over = false,
    this.refusal,
  });

  final xterm.Terminal terminal;

  /// Its width and height in cells, as its stream told them last; none
  /// before it did.
  final int cols;
  final int rows;

  /// Whether its stream says it's narrower than the agent's screen's
  /// readers need (S228; terminal.md, *Its size*), which the narrow line
  /// says; null until its stream told its size.
  final bool? narrow;

  /// Whether its watch dropped and its screen isn't drawn again yet: what
  /// shows is from before.
  final bool away;

  /// Its program's end, once its watch told it: when, and whether its PC's
  /// restart ended it ([TerminalEnded]).
  final ({DateTime at, bool restarted})? end;

  /// Whether its watch ended, as a sign-in's does once its subscription
  /// was kept (S411), or was refused ([refusal]).
  final bool over;

  /// What its watch was refused with, its end, as a sign-in that kept
  /// nothing ends; none while it runs, or once it ended done.
  final Object? refusal;

  /// Whether what you type in it reaches its program.
  bool get takesKeys => !away && end == null && !over;

  /// It with its screen drawn again: no longer [away].
  LiveScreen drawnAgain() => LiveScreen(
    terminal: terminal,
    cols: cols,
    rows: rows,
    narrow: narrow,
    end: end,
    over: over,
    refusal: refusal,
  );
}

/// [terminal], a chat's agent's or a terminal of yours, watched as soon as
/// a view asks for it and until none does ([Backend.terminal],
/// [Backend.chatTerminal]), from the view's size on
/// ([tellSize]): each output written into its emulator as it comes, a
/// character split between two kept whole, and how much of it was drawn
/// told back once a frame has drawn it. After a drop it is watched again by
/// the backend, in a terminal of its own from the new watch's first output,
/// which paints the screen whole, so what showed until then stays until it
/// does ([LiveScreen.away]). Its program's end ends it, and a refusal
/// leaves what it showed. A new agent in the chat, as when it resumes, is a
/// new terminal of the agent's.
///
/// What you type goes to it as bytes, as a terminal sends them, in the
/// program's modes ([press], [paste]; terminal.md, *Your keys reach the
/// program as bytes*): the emulator's own encoder makes them, and kitty's
/// key encodings, which it doesn't know, come from the flags the program
/// set ([KittyFlags]), each terminal's from its watch's paint on, as hc
/// paints them. It all goes in the order you typed it, a paste
/// whose text the clipboard hasn't given yet holding what you typed after
/// it; once the watch drops or ends, what still waits goes nowhere, and so
/// does what you type before its screen is drawn again: it would answer
/// what you haven't seen ([LiveScreen.takesKeys]; A627).
class LiveTerminal extends Notifier<LiveScreen> {
  LiveTerminal(this.of);

  final TerminalOf of;

  /// What tells the watch the view's size, how much of its output was
  /// drawn, and what you type.
  StreamController<TerminalViewEvent>? _view;

  /// The view's size as last told.
  TerminalViewSized? _sized;

  /// The kitty keyboard flags the program set, its terminal's.
  final _kitty = KittyFlags();

  /// Whether its output is being written, while what the emulator answers
  /// the program's own queries goes nowhere: hc's terminal answers them.
  var _writing = false;

  /// How many bytes of the watch's output were written, and whether a
  /// frame will tell them.
  var _written = 0;
  var _telling = false;

  /// Whether its watch dropped and has brought no output since: its next
  /// starts a terminal of its own, at the size the new watch told, if any.
  var _anew = false;
  TerminalSized? _anewAt;

  /// Whether its watch ever brought output: an agent's that ended before you
  /// opened it, as one at rest that starts as you do, has no end to say.
  var _seen = false;

  /// Told as you press a key in it, or paste ([presses]).
  final _presses = _Presses();

  /// What you typed behind a paste whose text hasn't come yet, in the order
  /// you typed it: each a [_Paste], or what you typed, as its bytes go.
  final _waiting = <Object>[];

  ByteConversionSink? _decoder;

  @override
  LiveScreen build() {
    final backend = ref.watch(backendProvider);
    if (of case AgentTerminal(:final chat)) {
      ref.watch(
        chatsProvider.select(
          (chats) => chats.value
              ?.where((each) => each.id == chat)
              .firstOrNull
              ?.agentId,
        ),
      );
    }
    _written = 0;
    _anew = false;
    _anewAt = null;
    _seen = false;
    _sized = null;
    final screen = LiveScreen(terminal: _terminal());
    final view = _view = StreamController<TerminalViewEvent>();
    final watch =
        switch (of) {
          AgentTerminal(:final chat) => backend.terminal(chat, view.stream),
          YourTerminal(:final address) => backend.chatTerminal(
            address,
            view.stream,
          ),
          SignInTerminal(:final agent) => backend.signInSubscription(
            agent,
            view.stream,
          ),
        }
        // A refusal ends it, and what it showed stays; its end says so.
        .listen(
          _heard,
          onError: (Object error) => _ended(error),
          onDone: () => _ended(null),
        );
    ref.onDispose(() {
      _view = null;
      _waiting.clear();
      unawaited(watch.cancel());
      unawaited(view.close());
    });
    return screen;
  }

  /// A terminal of its own, which has no kitty flags until its watch's
  /// paint sets them.
  xterm.Terminal _terminal() {
    _kitty.clear();
    final terminal =
        xterm.Terminal(
            maxLines: terminalScrollback,
            inputHandler: const xterm.CascadeInputHandler([
              _Arrows(),
              _AltPastAscii(xterm.defaultInputHandler),
            ]),
            mouseHandler: const xterm.CascadeMouseHandler([
              _WheelReports(),
              xterm.defaultMouseHandler,
            ]),
          )
          ..onOutput = (data) {
            if (!_writing) type(data);
          };
    _decoder = const Utf8Decoder(
      allowMalformed: true,
    ).startChunkedConversion(_Writes(terminal, this));
    return terminal;
  }

  /// Tells the watch the view's size, [cols] by [rows] in cells at its
  /// font: as it opens, which the watch waits for, and again as it
  /// changes. The terminal takes the narrowest open view's (S228).
  void tellSize(int cols, int rows) {
    final sized = TerminalViewSized(cols: cols, rows: rows);
    if (sized == _sized) return;
    _sized = sized;
    _view?.add(sized);
  }

  /// Told as you press a key in it, or paste, that it takes: what you
  /// selected in it goes then ([TerminalScreen]).
  Listenable get presses => _presses;

  /// Types [data] into the terminal, as its bytes, after any paste still
  /// waiting for its text; nowhere while it takes no keys.
  void type(String data) {
    if (data.isEmpty || !state.takesKeys) return;
    if (_waiting.isNotEmpty) {
      _waiting.add(data);
      return;
    }
    _view?.add(TerminalTyped(utf8.encode(data)));
  }

  /// Presses [name], as the phone's keys and Ctrl+C's answer name a key:
  /// a character, a key [_named] names, or either after `ctrl+`, `alt+` or
  /// `shift+`, as `ctrl+c` ([pressOf]).
  void press(String name) => pressKey(pressOf(name));

  /// Presses [key] in the terminal, its bytes as a terminal sends them in
  /// the program's modes (terminal.md, *Your keys reach the program as
  /// bytes*): through xterm's own encoders, kitty's once the program asked
  /// for its flags on the screen in force, as `CSI 49;4u` is Alt+Shift+1
  /// under flag 1, else xterm's, as Ctrl+A is 0x01, Alt+B Esc b and
  /// Ctrl+← `CSI 1;5D` (A356). A character none of them sends types itself,
  /// but with Ctrl held.
  void pressKey(TerminalPress key) {
    if (!state.takesKeys) return;
    _presses.tell();
    final terminal = state.terminal;
    final alternate = terminal.isUsingAltBuffer;
    final sent = terminal.inputHandler?.call(
      xterm.TerminalKeyboardEvent(
        key: key.key,
        ctrl: key.ctrl,
        alt: key.alt,
        shift: key.shift,
        state: _Flagged(terminal, _kitty.flags(alternate: alternate)),
        altBuffer: alternate,
        platform: terminal.platform,
        text: key.text,
      ),
    );
    // Through the terminal's own input, which sends nothing while the
    // program has locked the keyboard (KAM, `CSI 2h`), as its keyInput.
    if (sent != null) {
      terminal.textInput(sent);
    } else if (key.text case final text? when !key.ctrl) {
      terminal.textInput(text);
    }
  }

  /// Pastes [text], the clipboard's as it comes, in the agent's terminal,
  /// bracketed once the program asked for it, as a terminal pastes: before
  /// what you type after it, and nothing when it comes empty or fails.
  void paste(Future<String?> text) {
    if (!state.takesKeys) return;
    _presses.tell();
    final paste = _Paste();
    _waiting.add(paste);
    unawaited(
      text
          .then<void>((text) => paste.text = text, onError: (Object _) {})
          .whenComplete(() {
            paste.came = true;
            _release();
          }),
    );
  }

  /// Sends what waited, in order, up to the first paste whose text hasn't
  /// come.
  void _release() {
    final waiting = [..._waiting];
    _waiting.clear();
    for (final each in waiting) {
      switch (each) {
        case _Paste(came: true, :final text?) when text.isNotEmpty:
          state.terminal.paste(text);
        case _Paste(came: true):
          break;
        case _Paste():
          _waiting.add(each);
        case final String typed:
          type(typed);
      }
    }
  }

  void _heard(TerminalEvent event) {
    switch (event) {
      case TerminalDropped():
        // The watch again counts its own output, from 0.
        _written = 0;
        _anew = true;
        _anewAt = null;
        _waiting.clear();
        state = LiveScreen(
          terminal: state.terminal,
          cols: state.cols,
          rows: state.rows,
          narrow: state.narrow,
          away: true,
        );
      case TerminalSized() when _anew:
        _anewAt = event;
      case TerminalSized():
        _sizeAt(event, state.terminal);
      case TerminalOutput(:final bytes):
        // hc keeps no screen of one its PC's restart ended.
        if (bytes.isEmpty) return;
        _seen = true;
        if (_anew) {
          _anew = false;
          final terminal = _terminal();
          switch (_anewAt) {
            case final size?:
              _sizeAt(size, terminal);
            case null:
              state = LiveScreen(terminal: terminal, away: true);
          }
        }
        _decoder?.add(bytes);
        _written += bytes.length;
        _tellDrawn();
      case TerminalEnded(:final at, :final restarted):
        _decoder?.close();
        _decoder = null;
        if (of is AgentTerminal && !_seen) return;
        state = LiveScreen(
          terminal: state.terminal,
          cols: state.cols,
          rows: state.rows,
          narrow: state.narrow,
          end: (at: at ?? ref.read(clockProvider).now(), restarted: restarted),
        );
    }
  }

  /// Shows [terminal] at [size], as its watch told it.
  void _sizeAt(TerminalSized size, xterm.Terminal terminal) {
    terminal.resize(size.cols, size.rows);
    state = LiveScreen(
      terminal: terminal,
      cols: size.cols,
      rows: size.rows,
      narrow: size.narrow,
      away: state.away,
    );
  }

  /// Its watch ended, refused with [refusal] or done: what it showed stays.
  void _ended(Object? refusal) {
    if (state.over) return;
    state = LiveScreen(
      terminal: state.terminal,
      cols: state.cols,
      rows: state.rows,
      narrow: state.narrow,
      end: state.end,
      over: true,
      refusal: refusal,
    );
  }

  /// Tells the watch open how much of its output was drawn, once the frame
  /// that draws what came has: one telling a frame, however much came. After
  /// a drop, it takes your keys again from then on.
  void _tellDrawn() {
    if (_telling) return;
    _telling = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _telling = false;
        if (_view case final view? when !view.isClosed) {
          view.add(TerminalDrawn(_written));
          if (state.away && !_anew) state = state.drawnAgain();
        }
      })
      ..scheduleFrame();
  }
}

/// A key pressed in a terminal ([LiveTerminal.pressKey]), as xterm's
/// encoders take it: the [key] xterm knows it by, [xterm.TerminalKey.none]
/// for one it has none for, the modifiers held, and the [text] it types,
/// none for a key that types none.
typedef TerminalPress = ({
  xterm.TerminalKey key,
  bool ctrl,
  bool alt,
  bool shift,
  String? text,
});

/// The key [name] names ([LiveTerminal.press]): its modifiers, `ctrl+`,
/// `alt+` and `shift+` in that order, before a key [_named] names or a
/// character, which types itself, a capital with Shift.
TerminalPress pressOf(String name) {
  var base = name;
  bool held(String modifier) {
    if (base.length <= modifier.length || !base.startsWith(modifier)) {
      return false;
    }
    base = base.substring(modifier.length);
    return true;
  }

  final ctrl = held('ctrl+');
  final alt = held('alt+');
  final shift = held('shift+');
  if (_named[base] case final key?) {
    return (key: key, ctrl: ctrl, alt: alt, shift: shift, text: null);
  }
  final lower = base.toLowerCase();
  return (
    key: terminalKeyOf(lower) ?? xterm.TerminalKey.none,
    ctrl: ctrl,
    alt: alt,
    shift: shift || base != lower,
    text: base,
  );
}

/// xterm's key for the [character] a key types unshifted, a letter, a
/// digit or a mark, as `a` is the A key's; null for one with none.
xterm.TerminalKey? terminalKeyOf(String character) => _byCharacter[character];

final _byCharacter = {
  for (var at = 0; at < 26; at++)
    String.fromCharCode(0x61 + at):
        xterm.TerminalKey.values[xterm.TerminalKey.keyA.index + at],
  for (var at = 1; at <= 9; at++)
    '$at': xterm.TerminalKey.values[xterm.TerminalKey.digit1.index + at - 1],
  '0': xterm.TerminalKey.digit0,
  ' ': xterm.TerminalKey.space,
  '-': xterm.TerminalKey.minus,
  '=': xterm.TerminalKey.equal,
  '[': xterm.TerminalKey.bracketLeft,
  ']': xterm.TerminalKey.bracketRight,
  r'\': xterm.TerminalKey.backslash,
  ';': xterm.TerminalKey.semicolon,
  "'": xterm.TerminalKey.quote,
  '`': xterm.TerminalKey.backquote,
  ',': xterm.TerminalKey.comma,
  '.': xterm.TerminalKey.period,
  '/': xterm.TerminalKey.slash,
};

/// The keys a name names that type no character, as xterm's keys.
const _named = {
  'enter': xterm.TerminalKey.enter,
  'esc': xterm.TerminalKey.escape,
  'tab': xterm.TerminalKey.tab,
  'backspace': xterm.TerminalKey.backspace,
  'space': xterm.TerminalKey.space,
  'up': xterm.TerminalKey.arrowUp,
  'down': xterm.TerminalKey.arrowDown,
  'left': xterm.TerminalKey.arrowLeft,
  'right': xterm.TerminalKey.arrowRight,
  'home': xterm.TerminalKey.home,
  'end': xterm.TerminalKey.end,
  'pageup': xterm.TerminalKey.pageUp,
  'pagedown': xterm.TerminalKey.pageDown,
  'insert': xterm.TerminalKey.insert,
  'delete': xterm.TerminalKey.delete,
};

/// The terminal's state as its program set it, but kitty's keyboard
/// [kittyKeyboardMode], which [KittyFlags] keeps for the screen in force in
/// xterm's place (L297): what xterm's encoders read as they encode a key.
final class _Flagged implements xterm.TerminalState {
  _Flagged(this._of, this.kittyKeyboardMode);

  final xterm.TerminalState _of;

  @override
  final int kittyKeyboardMode;

  @override
  int get viewWidth => _of.viewWidth;
  @override
  int get viewHeight => _of.viewHeight;
  @override
  xterm.CursorStyle get cursor => _of.cursor;
  @override
  bool get reflowEnabled => _of.reflowEnabled;
  @override
  bool get reflowWithHiddenCursor => _of.reflowWithHiddenCursor;
  @override
  bool get preserveOrphanCombiningMarks => _of.preserveOrphanCombiningMarks;
  @override
  bool get windowsPtyMode => _of.windowsPtyMode;
  @override
  bool get insertMode => _of.insertMode;
  @override
  bool get lineFeedMode => _of.lineFeedMode;
  @override
  bool get cursorKeysMode => _of.cursorKeysMode;
  @override
  bool get reverseDisplayMode => _of.reverseDisplayMode;
  @override
  bool get originMode => _of.originMode;
  @override
  bool get autoWrapMode => _of.autoWrapMode;
  @override
  bool get reverseWrapMode => _of.reverseWrapMode;
  @override
  bool get reverseWrapExtendedMode => _of.reverseWrapExtendedMode;
  @override
  xterm.MouseMode get mouseMode => _of.mouseMode;
  @override
  xterm.MouseReportMode get mouseReportMode => _of.mouseReportMode;
  @override
  bool get cursorBlinkMode => _of.cursorBlinkMode;
  @override
  bool get cursorVisibleMode => _of.cursorVisibleMode;
  @override
  bool get appKeypadMode => _of.appKeypadMode;
  @override
  bool get ignoreKeypadWithNumLockMode => _of.ignoreKeypadWithNumLockMode;
  @override
  bool get backarrowKeyMode => _of.backarrowKeyMode;
  @override
  bool get reportFocusMode => _of.reportFocusMode;
  @override
  bool get mouseShiftCaptureMode => _of.mouseShiftCaptureMode;
  @override
  bool get altBufferMouseScrollMode => _of.altBufferMouseScrollMode;
  @override
  bool get altEscPrefixMode => _of.altEscPrefixMode;
  @override
  bool get altSendsEscapeMode => _of.altSendsEscapeMode;
  @override
  bool get bracketedPasteMode => _of.bracketedPasteMode;
  @override
  bool get inBandSizeReportMode => _of.inBandSizeReportMode;
  @override
  bool get reportColorSchemeMode => _of.reportColorSchemeMode;
  @override
  bool get graphemeClusterMode => _of.graphemeClusterMode;
  @override
  int get modifyOtherKeysMode => _of.modifyOtherKeysMode;
}

/// What tells that you pressed a key ([LiveTerminal.presses]).
final class _Presses extends ChangeNotifier {
  void tell() => notifyListeners();
}

/// A paste in a terminal, waiting for the clipboard's [text] until it
/// [came].
final class _Paste {
  String? text;
  var came = false;
}

/// Writes the text a decoder gives into [terminal], as it comes, [live]'s
/// kitty flags reading it too, each of their sequences once what came
/// before it is written, on the screen that then is in force. A sequence
/// xterm can't take, such as a colour missing its values, throws once
/// xterm has read it, as any program's output can hold one: the rest goes
/// on from there, as a terminal leaves out what it can't read.
class _Writes implements Sink<String> {
  _Writes(this.terminal, this.live);

  final xterm.Terminal terminal;
  final LiveTerminal live;

  @override
  void add(String data) {
    live._writing = true;
    try {
      live._kitty.read(
        data,
        write: _write,
        alternate: () => terminal.isUsingAltBuffer,
      );
    } finally {
      live._writing = false;
    }
  }

  void _write(String data) {
    if (data.isEmpty) return;
    var text = data;
    // Writing nothing goes on from where the throw left xterm. Each throw
    // has read at least its sequence, one of [data]'s or the one an earlier
    // write left unfinished, so this many writes reach [data]'s end.
    for (var writes = 0; writes < data.length + 2; writes++) {
      try {
        terminal.write(text);
        return;
      } on Object {
        text = '';
      }
    }
  }

  @override
  void close() {}
}

/// The arrows as a terminal sends them, in the program's cursor keys mode:
/// `CSI` in the normal mode, and `SS3` once the program turned on the
/// application mode (DECCKM). xterm 4.0.0's keytab reads that mode from the
/// keypad's (`input/handler.dart:119`), which a program sets apart. An
/// arrow with a modifier goes on to xterm's keytab.
final class _Arrows implements xterm.TerminalInputHandler {
  const _Arrows();

  @override
  String? call(xterm.TerminalKeyboardEvent event) {
    if (event.shift || event.ctrl || event.alt) return null;
    final last = switch (event.key) {
      xterm.TerminalKey.arrowUp => 'A',
      xterm.TerminalKey.arrowDown => 'B',
      xterm.TerminalKey.arrowRight => 'C',
      xterm.TerminalKey.arrowLeft => 'D',
      _ => null,
    };
    if (last == null) return null;
    return '\x1b${event.state.cursorKeysMode ? 'O' : '['}$last';
  }
}

/// Alt with a character past ASCII as Alt with any other character, Esc
/// and then the character, as Alt+Ç goes as Esc ç (A356). xterm2 1.1.0's
/// Alt handler sends such a character alone, dropping the Alt
/// (`input/handler.dart:367`); every other press goes as [_xterm] sends
/// it, kitty's and modifyOtherKeys' encodings too.
final class _AltPastAscii implements xterm.TerminalInputHandler {
  const _AltPastAscii(this._xterm);

  final xterm.TerminalInputHandler _xterm;

  @override
  String? call(xterm.TerminalKeyboardEvent event) {
    final sent = _xterm(event);
    if (!event.alt || event.ctrl || event.superKey || sent != event.text) {
      return sent;
    }
    if (sent case final character?
        when character.runes.length == 1 && character.runes.first > 0x7f) {
      return '\x1b$character';
    }
    return sent;
  }
}

/// The wheel as a terminal reports it to a program that asked for it, in
/// the encoding it asked for: up as 64, down as 65, and sideways as 66 and
/// 67. xterm 4.0.0 reports them as 68 to 71 (`mouse/button.dart:8`), which
/// a program reads as the wheel with Shift held. Every other button goes
/// on to xterm's own reports.
final class _WheelReports implements xterm.TerminalMouseHandler {
  const _WheelReports();

  @override
  String? call(xterm.TerminalMouseEvent event) {
    if (!event.state.mouseMode.reportScroll ||
        event.buttonState != xterm.TerminalMouseButtonState.down) {
      return null;
    }
    final code = switch (event.button) {
      xterm.TerminalMouseButton.wheelUp => 64,
      xterm.TerminalMouseButton.wheelDown => 65,
      xterm.TerminalMouseButton.wheelLeft => 66,
      xterm.TerminalMouseButton.wheelRight => 67,
      _ => null,
    };
    if (code == null) return null;
    // Cells are counted from 1.
    final x = event.position.x + 1;
    final y = event.position.y + 1;
    return switch (event.state.mouseReportMode) {
      xterm.MouseReportMode.sgr => '\x1b[<$code;$x;${y}M',
      xterm.MouseReportMode.urxvt => '\x1b[${32 + code};$x;${y}M',
      final mode =>
        '\x1b[M${String.fromCharCode(32 + code)}'
            '${_place(x, mode)}${_place(y, mode)}',
    };
  }

  /// A cell's place, [at], as the normal and UTF-8 encodings send it: past
  /// what each can say, a null.
  static String _place(int at, xterm.MouseReportMode mode) =>
      at > (mode == xterm.MouseReportMode.utf ? 2015 : 223)
      ? '\x00'
      : String.fromCharCode(32 + at);
}

/// The kitty keyboard protocol's flags a terminal's program set, read from
/// its output as it comes in xterm's place, in a stack for each screen, the
/// main one's and the alternate one's, as kitty keeps them: xterm2 keeps one
/// stack for both (L297), so its sequences never reach it, and its
/// encoders read these flags in its own's place ([LiveTerminal.pressKey]).
/// `CSI > flags u` pushes flags, `CSI < n u` pops the last n, one with
/// none, and `CSI = flags ; mode u` sets the last pushed's to exactly those
/// with mode 1 or none, turns those on with mode 2, or off with mode 3, a
/// stack with none taking them as its first. hc's paint sets them so, the
/// screen's own after a `CSI = 0 ; 1 u` near its start (hc 0.1.18). A
/// sequence split between two outputs is read whole.
final class KittyFlags {
  final _main = <int>[];
  final _alternate = <int>[];
  var _held = '';

  /// The flags in force on the main screen, or on the [alternate] one: the
  /// last its stack holds, none with none.
  int flags({required bool alternate}) =>
      (alternate ? _alternate : _main).lastOrNull ?? 0;

  /// Forgets every flag, as a new terminal has none.
  void clear() {
    _main.clear();
    _alternate.clear();
    _held = '';
  }

  static final _sequence = RegExp(r'\x1b\[([<>=])([0-9;]*)u');
  static final _unfinished = RegExp(r'\x1b(\[([<>=][0-9;]*)?)?$');

  /// Reads [output], the program's, as it comes: [write] writes it into the
  /// terminal up to each sequence, which then takes effect on the stack of
  /// the screen in force, the alternate one's while [alternate], and goes
  /// no further. What may be the start of one waits for the next output.
  void read(
    String output, {
    required void Function(String text) write,
    required bool Function() alternate,
  }) {
    final text = _held + output;
    var written = 0;
    for (final match in _sequence.allMatches(text)) {
      write(text.substring(written, match.start));
      written = match.end;
      final stack = alternate() ? _alternate : _main;
      final values = [
        for (final value in match.group(2)!.split(';'))
          int.tryParse(value) ?? 0,
      ];
      switch (match.group(1)) {
        case '>':
          stack.add(values.first);
        case '<':
          final pops = values.first == 0 ? 1 : values.first;
          for (var pop = 0; pop < pops && stack.isNotEmpty; pop++) {
            stack.removeLast();
          }
        case '=':
          final set = values.first;
          final mode = values.length > 1 && values[1] != 0 ? values[1] : 1;
          final now = stack.lastOrNull ?? 0;
          final flagged = switch (mode) {
            2 => now | set,
            3 => now & ~set,
            _ => set,
          };
          if (stack.isEmpty) {
            stack.add(flagged);
          } else {
            stack.last = flagged;
          }
      }
    }
    final rest = text.substring(written);
    _held = _unfinished.firstMatch(rest)?.group(0) ?? '';
    write(rest.substring(0, rest.length - _held.length));
  }
}

/// The terminal's own sixteen colours, as xterm's default theme has them,
/// on the chat's own ground, in its ink, with its cursor in that ink and
/// what you select in the screen's selection colour (terminal.md, *Filling
/// the chat*; the page's `.tw.edge`): the chat in another form.
xterm.TerminalTheme terminalThemeOf(Palette palette) =>
    _themeOn(palette, ground: palette.page, ink: palette.ink);

/// The terminal's own sixteen colours on the screen's dark ground, in its
/// ink, in either theme (app.css's `--screen-bg`; design page 38's `.tw`):
/// a terminal of yours, a screen of its own beside the chat.
xterm.TerminalTheme screenThemeOf(Palette palette) =>
    _themeOn(palette, ground: palette.screenBg, ink: palette.screenInk);

xterm.TerminalTheme _themeOn(
  Palette palette, {
  required Color ground,
  required Color ink,
}) {
  const own = xterm.TerminalThemes.defaultTheme;
  return xterm.TerminalTheme(
    cursor: ink,
    selection: palette.screenSel.withValues(alpha: .35),
    foreground: ink,
    background: ground,
    black: own.black,
    red: own.red,
    green: own.green,
    yellow: own.yellow,
    blue: own.blue,
    magenta: own.magenta,
    cyan: own.cyan,
    white: own.white,
    brightBlack: own.brightBlack,
    brightRed: own.brightRed,
    brightGreen: own.brightGreen,
    brightYellow: own.brightYellow,
    brightBlue: own.brightBlue,
    brightMagenta: own.brightMagenta,
    brightCyan: own.brightCyan,
    brightWhite: own.brightWhite,
    searchHitBackground: own.searchHitBackground,
    searchHitBackgroundCurrent: own.searchHitBackgroundCurrent,
    searchHitForeground: own.searchHitForeground,
  );
}

/// [terminal], a chat's agent's live terminal or a terminal of yours
/// ([liveTerminalProvider]), drawn by
/// xterm's own view at the terminal's own size, [fontSize] in the screen's
/// mono, in the chat's colours ([terminalThemeOf]), with its cursor,
/// [padding] inside its ground, filling its room edge to edge (terminal.md,
/// *Filling the chat*). It tells the terminal its room's size in cells
/// ([LiveTerminal.tellSize]), which the narrowest open view's wins, and a
/// wider room shows it at its own type size, with room to its right.
///
/// It draws down to the last row written, or the cursor's, at its foot: a
/// short session fits its content, with no blank rows to scroll through,
/// and an app on the alternate screen has the whole room (*Scrolling*). It
/// opens there, keeps to its foot as output comes while you're there, and
/// scrolls back through hc's history and what it streamed since, its wheel
/// gliding. A program that turned on mouse reporting takes the wheel as
/// its input instead, on either screen, as in any terminal, at the cell
/// under the pointer; on a touch screen a drag up or down is its wheel,
/// a turn for each row's height (terminal/p4 A). A turn sideways, or with
/// Shift held, and a drag across, pan it still. Where the terminal is
/// wider than its room it pans across from its left edge, its lines never
/// wrapping nor shrinking: a drag on a touch screen moves it both ways, and
/// on the desktop Shift with the wheel, or a trackpad's sideways scroll,
/// moves it across. It takes no key of its own: [focus], once it has the
/// focus, fills its cursor; with none, a tap takes no focus.
///
/// A link in it opens as the chat's links do ([openWebPage]; terminal.md,
/// *Ctrl+click opens a link*): with a click while the platform's primary
/// key is held, Ctrl, the pointer showing the hand over it meanwhile, and
/// with a tap on a touch screen; an address written over several lines
/// read whole, and one its program marked as a link (OSC 8) opening its
/// target ([terminalLinkAt]). Any other click or tap in it is [onClick]'s.
/// What you select in it, [controller]'s, is what its screen view copies,
/// until it's copied or you press a key in it ([LiveTerminal.presses]).
class TerminalScreen extends HookConsumerWidget {
  const TerminalScreen({
    super.key,
    required this.terminal,
    required this.fontSize,
    required this.padding,
    this.focus,
    this.onClick,
    required this.controller,
  });

  final TerminalOf terminal;
  final double fontSize;
  final EdgeInsets padding;
  final FocusNode? focus;

  /// What a click or a tap in it that opens no link does.
  final VoidCallback? onClick;

  /// What holds what you select in it ([useTerminalController]), which
  /// its screen's Ctrl+C copies.
  final xterm.TerminalController controller;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final screen = ref.watch(liveTerminalProvider(this.terminal));
    final live = ref.read(liveTerminalProvider(this.terminal).notifier);
    final terminal = screen.terminal;
    final across = useWheelGlideController();
    final down = useWheelGlideController(opensAtEnd: true);
    final none = useFocusNode(
      debugLabel: 'Terminal',
      canRequestFocus: false,
      skipTraversal: true,
    );
    final style = xterm.TerminalStyle(
      fontSize: fontSize,
      height: terminalLineHeight,
      fontFamily: Fonts.mono,
      fontFamilyFallback: Fonts.fallback,
      boxDrawingWeight: Fonts.monoRule,
    );
    final scaler = MediaQuery.textScalerOf(context);
    final cell = useMemoized(() => _cellOf(style, scaler), [fontSize, scaler]);
    // A terminal of yours is a screen of its own, on the screen's ground in
    // either theme, as the side panel and the phone's sheet draw it (design
    // page 38's `.tside .tw`, `.psheet5 .tw`), and so is a sign-in's (design
    // page 83's `.ga-term`); the agent's is the chat in another form.
    final ownScreen = this.terminal is! AgentTerminal;
    final theme = useMemoized(
      () => ownScreen ? screenThemeOf(palette) : terminalThemeOf(palette),
      [palette, ownScreen],
    );
    final changes = useMemoized(() => _Changes(terminal), [terminal]);
    // Whether the program takes the wheel, on either screen. xterm's own
    // view never reports it, nor a sideways turn, which pans the view: its
    // controller takes taps alone, as xterm 4.0.0's did (L297).
    final wheels = useListenableSelector(
      changes,
      () => terminal.mouseMode.reportScroll,
    );
    final pointer = controller;
    useEffect(() {
      live.presses.addListener(controller.clearSelection);
      return () => live.presses.removeListener(controller.clearSelection);
    }, [live, controller]);
    // The view, whose cells a click opens a link at.
    final shown = useMemoized(GlobalKey<xterm.TerminalViewState>.new);
    // Whether the mouse rests on a link with the primary key held, which
    // shows the hand, and where in the window it rests.
    final overLink = useState(false);
    final resting = useRef<Offset?>(null);
    void restAt(Offset? position) {
      resting.value = position;
      final cell = position == null
          ? null
          : _cellUnder(shown.currentState, position);
      overLink.value =
          cell != null &&
          primaryHeld() &&
          terminalLinkAt(terminal, cell) != null;
    }

    // Read again as the primary key goes down or up, as the program writes
    // over what it rests on, and as the view scrolls under it.
    useEffect(() {
      bool held(KeyEvent event) {
        if (isPrimary(event.logicalKey)) restAt(resting.value);
        return false;
      }

      void moved() => restAt(resting.value);
      HardwareKeyboard.instance.addHandler(held);
      final under = Listenable.merge([changes, down, across])
        ..addListener(moved);
      return () {
        HardwareKeyboard.instance.removeHandler(held);
        under.removeListener(moved);
      };
    }, [terminal, changes, down, across]);

    // A click with the primary key held, or a tap on a touch screen, opens
    // the link under it; any other is the view's.
    void clicked(PointerUpEvent up) {
      final link = up.kind == PointerDeviceKind.mouse && !primaryHeld()
          ? null
          : switch (_cellUnder(shown.currentState, up.position)) {
              final cell? => terminalLinkAt(terminal, cell),
              null => null,
            };
      if (link != null) {
        return openWebPage(context, ref, link, from: this.terminal.chat);
      }
      onClick?.call();
    }

    // The view, whose cells a touch's drag turns the wheel over.
    final viewKey = useMemoized(GlobalKey.new);
    // How far a touch's drag went down that turned no wheel yet.
    final dragged = useRef(0.0);
    // A touch's drag pans it both ways at once, as far as it goes either
    // way, and flings on; the two scrolls take no touch of their own, so
    // that neither holds a drag to its one way. A trackpad's scroll and the
    // wheel go to each as usual, Shift turning the wheel's across.
    final scrolls = ScrollConfiguration.of(context);
    void pan(Offset by) {
      for (final (controller, move) in [(across, by.dx), (down, by.dy)]) {
        if (!controller.hasClients) continue;
        final position = controller.position;
        position.jumpTo(
          (position.pixels - move).clamp(
            position.minScrollExtent,
            position.maxScrollExtent,
          ),
        );
      }
    }

    // While the program takes the wheel, a drag up or down turns it, a turn
    // for each row's height, at the cell under the finger: down turns it
    // up, as the view scrolls, and across still pans.
    void drag(DragUpdateDetails details) {
      if (!terminal.mouseMode.reportScroll) return pan(details.delta);
      pan(Offset(details.delta.dx, 0));
      dragged.value += details.delta.dy;
      final turns = (dragged.value / cell.height).truncate();
      if (turns == 0) return;
      dragged.value -= turns * cell.height;
      final box = viewKey.currentContext?.findRenderObject() as RenderBox?;
      if (box == null) return;
      _turn(
        terminal,
        up: turns > 0,
        turns: turns.abs(),
        at: _cellAt(
          terminal,
          box.globalToLocal(details.globalPosition),
          cell,
          padding,
          box.size.height,
        ),
      );
    }

    void fling(Velocity velocity) {
      var speed = velocity.pixelsPerSecond;
      if (terminal.mouseMode.reportScroll) speed = Offset(speed.dx, 0);
      for (final (controller, move) in [(across, speed.dx), (down, speed.dy)]) {
        if (!controller.hasClients) continue;
        final position = controller.position;
        if (position is ScrollPositionWithSingleContext) {
          position.goBallistic(-move);
        }
      }
    }

    final view = ScrollConfiguration(
      behavior: scrolls.copyWith(
        dragDevices: {...scrolls.dragDevices}..remove(PointerDeviceKind.touch),
      ),
      child: ClickBeside(
        onClick: clicked,
        // A touch's drag is its own as soon as it moves as far as a drag one
        // way takes, so that a drag up or down in it scrolls it rather than
        // the phone's sheet it stands in (A257).
        child: RawGestureDetector(
          gestures: {
            _TerminalPan: GestureRecognizerFactoryWithHandlers<_TerminalPan>(
              () => _TerminalPan(
                supportedDevices: const {PointerDeviceKind.touch},
              ),
              (recognizer) => recognizer
                // A touch stops a fling where it is, as a scroll's does.
                ..onDown = (_) {
                  dragged.value = 0;
                  pan(Offset.zero);
                }
                ..onUpdate = drag
                ..onEnd = (details) => fling(details.velocity),
            ),
          },
          child: LayoutBuilder(
            builder: (context, room) {
              // The room's size in cells, which sizes the terminal.
              final cols = ((room.maxWidth - padding.horizontal) / cell.width)
                  .floor();
              final rows = ((room.maxHeight - padding.vertical) / cell.height)
                  .floor();
              if (cols > 0 && rows > 0) live.tellSize(cols, rows);
              ({double under, double tall}) stands(double high) =>
                  _standsIn(high, terminal, cell, padding);
              Widget view = xterm.TerminalView(
                terminal,
                key: shown,
                controller: pointer,
                theme: theme,
                textStyle: style,
                padding: padding,
                scrollController: down,
                focusNode: focus ?? none,
                autoResize: false,
                readOnly: true,
                hardwareKeyboardOnly: true,
                simulateScroll: false,
                mouseCursor: overLink.value
                    ? SystemMouseCursors.click
                    : SystemMouseCursors.basic,
                onHover: (event, _) => restAt(event.position),
                onExit: (_) => restAt(null),
              );
              if (wheels) {
                view = Listener(
                  onPointerSignal: (event) {
                    // Only a turn up or down is the program's: one sideways,
                    // or with Shift held, pans the view, as a touch's drag
                    // across does.
                    if (event is! PointerScrollEvent ||
                        event.scrollDelta.dy == 0 ||
                        HardwareKeyboard.instance.isShiftPressed) {
                      return;
                    }
                    GestureBinding.instance.pointerSignalResolver.register(
                      event,
                      (event) => _wheel(
                        terminal,
                        event as PointerScrollEvent,
                        cell,
                        padding,
                        stands(room.maxHeight).tall,
                      ),
                    );
                  },
                  // Its own scroll takes no wheel while the program does.
                  child: ScrollConfiguration(
                    behavior: ScrollConfiguration.of(
                      context,
                    ).copyWith(physics: const NeverScrollableScrollPhysics()),
                    child: view,
                  ),
                );
              }
              return GlideScrollView(
                scrollbar: true,
                controller: across,
                scrollDirection: Axis.horizontal,
                child: SizedBox(
                  width: math.max(
                    room.maxWidth,
                    (screen.cols * cell.width + padding.horizontal)
                        .ceilToDouble(),
                  ),
                  height: room.maxHeight,
                  // A line that comes moves its place alone, while it still
                  // does, and paints the view alone (A623).
                  child: _Placed(
                    changes: changes,
                    stands: stands,
                    // The view sets the window's padding inside it, which
                    // the screen's own room already keeps.
                    child: MediaQuery.removePadding(
                      key: viewKey,
                      context: context,
                      removeLeft: true,
                      removeTop: true,
                      removeRight: true,
                      removeBottom: true,
                      child: RepaintBoundary(child: view),
                    ),
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
    // Its ground behind the rows it doesn't draw, above them.
    return ownScreen ? ColoredBox(color: theme.background, child: view) : view;
  }

  /// How [terminal]'s view stands in a room [high] high: the rows under the
  /// last it draws hang [under] the room's foot, cut there, and it's [tall]
  /// enough to fill the room over them; with fewer lines than the room
  /// holds, they stand at its foot.
  static ({double under, double tall}) _standsIn(
    double high,
    xterm.Terminal terminal,
    Size cell,
    EdgeInsets padding,
  ) {
    final (lines, drawn) = _linesOf(terminal);
    final under = (lines - drawn) * cell.height;
    return (
      under: under,
      tall: math.min(high + under, lines * cell.height + padding.vertical),
    );
  }

  /// How many lines [terminal] holds, its screen's among them, and how many
  /// of them it draws: on the alternate screen all, on the main one those
  /// down to the last row written, or the cursor's when it's lower.
  static (int, int) _linesOf(xterm.Terminal terminal) {
    final buffer = terminal.buffer;
    final lines = buffer.lines.length;
    if (terminal.isUsingAltBuffer) return (lines, lines);
    final top = lines - terminal.viewHeight;
    var last = buffer.cursorY;
    for (var row = terminal.viewHeight - 1; row > last; row--) {
      if (buffer.lines[top + row].getTrimmedLength() > 0) {
        last = row;
        break;
      }
    }
    return (lines, math.min(lines, top + last + 1));
  }

  /// Gives [event], a wheel's turn over [terminal]'s view [tall] high, to
  /// its program, a line at a time, at the cell under it, as a terminal
  /// reports the wheel.
  static void _wheel(
    xterm.Terminal terminal,
    PointerScrollEvent event,
    Size cell,
    EdgeInsets padding,
    double tall,
  ) => _turn(
    terminal,
    up: event.scrollDelta.dy < 0,
    turns: math.max(1, (event.scrollDelta.dy.abs() / cell.height).round()),
    at: _cellAt(terminal, event.localPosition, cell, padding, tall),
  );

  /// Turns the wheel [up] or down, [turns] lines, over the cell [at] of
  /// [terminal]'s screen, for its program, as a terminal reports the wheel.
  static void _turn(
    xterm.Terminal terminal, {
    required bool up,
    required int turns,
    required xterm.CellOffset at,
  }) {
    for (var turn = 0; turn < turns; turn++) {
      terminal.mouseInput(
        up
            ? xterm.TerminalMouseButton.wheelUp
            : xterm.TerminalMouseButton.wheelDown,
        xterm.TerminalMouseButtonState.down,
        at,
      );
    }
  }

  /// The cell of [terminal]'s screen at [local], a place in its view [tall]
  /// high, the nearest one when it's past the screen's edge.
  static xterm.CellOffset _cellAt(
    xterm.Terminal terminal,
    Offset local,
    Size cell,
    EdgeInsets padding,
    double tall,
  ) {
    // Its screen's rows end at the view's foot, above its padding.
    final top = tall - padding.bottom - terminal.viewHeight * cell.height;
    return xterm.CellOffset(
      ((local.dx - padding.left) / cell.width).floor().clamp(
        0,
        terminal.viewWidth - 1,
      ),
      ((local.dy - top) / cell.height).floor().clamp(
        0,
        terminal.viewHeight - 1,
      ),
    );
  }

  /// The cell [style] draws at, as xterm's view measures it.
  static Size _cellOf(xterm.TerminalStyle style, TextScaler scaler) {
    final painter = TextPainter(
      text: TextSpan(text: 'mmmmmmmmmm', style: style.toTextStyle()),
      textDirection: TextDirection.ltr,
      textScaler: scaler,
    )..layout();
    final cell = Size(painter.maxIntrinsicWidth / 10, painter.height);
    painter.dispose();
    return cell;
  }
}

/// A touch's pan of a terminal, which takes the drag once the finger moved
/// as far across, or as far up or down, as a drag one way takes to win,
/// rather than twice that, as a pan does: so a drag up or down in a terminal
/// standing in the phone's sheet is the terminal's, never the sheet's swipe.
/// Its slant counts for nothing, so an iPhone's swipe from the edge, which
/// counts what goes across alone, goes back over it (A627).
class _TerminalPan extends PanGestureRecognizer {
  _TerminalPan({super.supportedDevices});

  /// Where the finger went down, and where it is.
  Offset? _from;
  var _at = Offset.zero;

  @override
  void addAllowedPointer(PointerDownEvent event) {
    _from = event.position;
    _at = event.position;
    super.addAllowedPointer(event);
  }

  @override
  void handleEvent(PointerEvent event) {
    if (event is PointerMoveEvent) _at = event.position;
    super.handleEvent(event);
  }

  @override
  bool hasSufficientGlobalDistanceToAccept(
    PointerDeviceKind pointerDeviceKind,
    double? deviceTouchSlop,
  ) {
    final moved = _at - (_from ?? _at);
    return math.max(moved.dx.abs(), moved.dy.abs()) >
        computeHitSlop(pointerDeviceKind, gestureSettings);
  }
}

/// A live terminal's controller, for [TerminalScreen.controller]: what you
/// select in it, its pointer taking taps alone, as xterm 4.0.0's did
/// (L297).
xterm.TerminalController useTerminalController() {
  final controller = useMemoized(
    () => xterm.TerminalController(
      pointerInputs: const xterm.PointerInputs({xterm.PointerInput.tap}),
    ),
  );
  useEffect(() => controller.dispose, [controller]);
  return controller;
}

/// The cell [view] draws at [position] in the window; none beside its
/// cells, in the room it leaves around them.
xterm.CellOffset? _cellUnder(xterm.TerminalViewState? view, Offset position) {
  if (view == null || !view.mounted) return null;
  final cells = view.renderTerminal;
  final local = cells.globalToLocal(position);
  // Its nearest cell, which the view finds for any place in it.
  final cell = cells.getCellOffset(local);
  final corner = cells.getOffset(cell);
  final across = cells.getOffset(xterm.CellOffset(cell.x + 1, cell.y)).dx;
  final drawn = corner & Size(across - corner.dx, cells.lineHeight);
  return drawn.contains(local) ? cell : null;
}

/// [child], a terminal's view, where it [stands] in its room, cut at its
/// edges, and laid out again as [changes] move it, with nothing built: a build
/// asked for under a [LayoutBuilder] between frames waits for a frame of its
/// own, and would place it one late.
class _Placed extends HookWidget {
  const _Placed({
    required this.changes,
    required this.stands,
    required this.child,
  });

  final Listenable changes;

  /// How it stands in a room that high.
  final ({double under, double tall}) Function(double high) stands;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final standing = useMemoized(_Standing.new)..stands = stands;
    useEffect(() => standing.dispose, [standing]);
    useEffect(() {
      changes.addListener(standing.changed);
      return () => changes.removeListener(standing.changed);
    }, [changes]);
    return ClipRect(
      child: CustomSingleChildLayout(
        delegate: _Placing(standing),
        child: child,
      ),
    );
  }
}

/// How a terminal's view stands in the room it was last laid out in, told as
/// it would stand another way there.
class _Standing extends ChangeNotifier {
  late ({double under, double tall}) Function(double high) stands;

  double? _high;
  ({double under, double tall})? _at;

  /// How it stands now in a room [high] high, as it's laid out there.
  ({double under, double tall}) at(double high) {
    _high = high;
    return _at = stands(high);
  }

  /// Whether it stands another way than it was laid out.
  bool get moved => switch (_high) {
    final high? => stands(high) != _at,
    null => true,
  };

  void changed() {
    if (moved) notifyListeners();
  }
}

/// Lays a terminal's view as wide as its room, where [standing] has it.
class _Placing extends SingleChildLayoutDelegate {
  _Placing(this.standing) : super(relayout: standing);

  final _Standing standing;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) =>
      BoxConstraints.tightFor(
        width: constraints.maxWidth,
        height: standing.at(constraints.maxHeight).tall,
      );

  @override
  Offset getPositionForChild(Size size, Size childSize) => Offset(
    0,
    size.height + standing.at(size.height).under - childSize.height,
  );

  @override
  bool shouldRelayout(_Placing old) =>
      old.standing != standing || standing.moved;
}

/// [terminal]'s changes, as each output tells them, as a [Listenable].
class _Changes implements Listenable {
  _Changes(this.terminal);

  final xterm.Terminal terminal;

  @override
  void addListener(VoidCallback listener) => terminal.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      terminal.removeListener(listener);
}
