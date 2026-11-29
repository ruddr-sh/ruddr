import 'dart:async';
import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/scheduler.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:xterm/xterm.dart' as xterm;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/wheel_glide.dart';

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

/// Each chat's agent's live terminal while a view shows it ([LiveScreen]),
/// the desktop's screen view or the phone's, so that the one that takes the
/// other's place as the window crosses the phone's width shows it from its
/// first frame, as it stood: nothing blinks, and nothing is watched again.
final liveTerminalProvider = NotifierProvider.autoDispose
    .family<LiveTerminal, LiveScreen, ChatId>(LiveTerminal.new);

/// Whether [chat]'s agent has a live terminal to watch, as Terminal in its
/// menu and Ctrl+` ask (A124): one in hc, whose program hasn't exited, while
/// it isn't paused. The server keeps an exited agent's terminal id, and
/// refuses to watch it.
bool hasLiveTerminal(Chat chat) =>
    chat.agentId != null && chat.stop != AgentStop.exited && !chat.paused;

/// A chat's live terminal as it stands: the emulator, which tells the view
/// that draws it as each output changes it, and how many columns wide it is.
@immutable
class LiveScreen {
  const LiveScreen({required this.terminal, this.cols = 0});

  final xterm.Terminal terminal;

  /// Its width in cells, as its stream told it last; none before it did.
  final int cols;
}

/// [chat]'s agent's terminal, watched as soon as a view asks for it and
/// until none does ([Backend.terminal]): each output written into its
/// emulator as it comes, a character split between two kept whole, and how
/// much of it was drawn told back once a frame has drawn it. After a drop
/// it is watched again by the backend, in a terminal of its own from the
/// new watch's first event, which paints the screen whole, so what showed
/// until then stays until it does. Its program's end ends it, and a
/// refusal leaves what it showed. A new agent in the chat, as when it
/// resumes, is a new terminal.
class LiveTerminal extends Notifier<LiveScreen> {
  LiveTerminal(this.chat);

  final ChatId chat;

  /// What tells the watch how much of its output was drawn.
  StreamController<int>? _drawn;

  /// How many bytes of the watch's output were written, and whether a
  /// frame will tell them.
  var _written = 0;
  var _telling = false;

  /// Whether the watch's next event starts a terminal of its own.
  var _anew = false;

  ByteConversionSink? _decoder;

  @override
  LiveScreen build() {
    final backend = ref.watch(backendProvider);
    ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.agentId,
      ),
    );
    _written = 0;
    _anew = false;
    final screen = LiveScreen(terminal: _terminal());
    final drawn = _drawn = StreamController<int>();
    final watch = backend
        .terminal(chat, drawn.stream)
        // A refusal ends it, and what it showed stays.
        .listen(_heard, onError: (Object _) {});
    ref.onDispose(() {
      _drawn = null;
      unawaited(watch.cancel());
      unawaited(drawn.close());
    });
    return screen;
  }

  xterm.Terminal _terminal() {
    final terminal = xterm.Terminal(maxLines: terminalScrollback);
    _decoder = const Utf8Decoder(
      allowMalformed: true,
    ).startChunkedConversion(_Writes(terminal));
    return terminal;
  }

  void _heard(TerminalEvent event) {
    if (_anew && event is! TerminalDropped) {
      _anew = false;
      state = LiveScreen(terminal: _terminal());
    }
    switch (event) {
      case TerminalDropped():
        // The watch again counts its own output, from 0.
        _anew = true;
        _written = 0;
      case TerminalSized(:final cols, :final rows):
        state.terminal.resize(cols, rows);
        state = LiveScreen(terminal: state.terminal, cols: cols);
      case TerminalOutput(:final bytes):
        _decoder?.add(bytes);
        _written += bytes.length;
        _tellDrawn();
      case TerminalEnded():
        _decoder?.close();
        _decoder = null;
    }
  }

  /// Tells the watch open how much of its output was drawn, once the frame
  /// that draws what came has: one telling a frame, however much came.
  void _tellDrawn() {
    if (_telling) return;
    _telling = true;
    SchedulerBinding.instance
      ..addPostFrameCallback((_) {
        _telling = false;
        if (_drawn case final drawn? when !drawn.isClosed) {
          drawn.add(_written);
        }
      })
      ..scheduleFrame();
  }
}

/// Writes the text a decoder gives into [terminal], as it comes. A sequence
/// xterm can't take, such as a colour missing its values, throws once xterm
/// has read it, as any program's output can hold one: the rest goes on
/// from there, as a terminal leaves out what it can't read.
class _Writes implements Sink<String> {
  _Writes(this.terminal);

  final xterm.Terminal terminal;

  @override
  void add(String data) {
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

/// The terminal's own sixteen colours, as xterm's default theme has them,
/// on the screen's ground, in its ink, with its cursor in that ink and what
/// you select in its selection's colour (app.css's `.screen`): the same in
/// both themes, as the screen is.
xterm.TerminalTheme terminalThemeOf(Palette palette) {
  const own = xterm.TerminalThemes.defaultTheme;
  return xterm.TerminalTheme(
    cursor: palette.screenInk,
    selection: palette.screenSel.withValues(alpha: .35),
    foreground: palette.screenInk,
    background: palette.screenBg,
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

/// [chat]'s agent's live terminal ([liveTerminalProvider]), drawn by
/// xterm's own view at the terminal's own size, [fontSize] in the screen's
/// mono, in its colours ([terminalThemeOf]), with its cursor, [padding]
/// inside its ground. It opens on the screen the terminal shows now, keeps
/// to its foot as output comes while you're there, and scrolls back
/// through what it streamed, its wheel gliding. Where the terminal is wider
/// than its room it pans across from its left edge, its lines never
/// wrapping nor shrinking: a drag on a touch screen moves it both ways,
/// and on the desktop Shift with the wheel, or a trackpad's sideways
/// scroll, moves it across. It takes no key or tap of its own: [focus],
/// once it has the focus, fills its cursor; with none, a tap takes no
/// focus.
class TerminalScreen extends HookConsumerWidget {
  const TerminalScreen({
    super.key,
    required this.chat,
    required this.fontSize,
    required this.padding,
    this.focus,
  });

  final ChatId chat;
  final double fontSize;
  final EdgeInsets padding;
  final FocusNode? focus;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final screen = ref.watch(liveTerminalProvider(chat));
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
    );
    final scaler = MediaQuery.textScalerOf(context);
    final cell = useMemoized(() => _cellOf(style, scaler), [fontSize, scaler]);
    final theme = useMemoized(() => terminalThemeOf(palette), [palette]);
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

    void fling(Velocity velocity) {
      final speed = velocity.pixelsPerSecond;
      for (final (controller, move) in [(across, speed.dx), (down, speed.dy)]) {
        if (!controller.hasClients) continue;
        final position = controller.position;
        if (position is ScrollPositionWithSingleContext) {
          position.goBallistic(-move);
        }
      }
    }

    return ScrollConfiguration(
      behavior: scrolls.copyWith(
        dragDevices: {...scrolls.dragDevices}..remove(PointerDeviceKind.touch),
      ),
      child: GestureDetector(
        supportedDevices: const {PointerDeviceKind.touch},
        // A touch stops a fling where it is, as a scroll's does.
        onPanDown: (_) => pan(Offset.zero),
        onPanUpdate: (details) => pan(details.delta),
        onPanEnd: (details) => fling(details.velocity),
        child: LayoutBuilder(
          builder: (context, room) => GlideScrollView(
            scrollbar: true,
            controller: across,
            scrollDirection: Axis.horizontal,
            child: SizedBox(
              width: math.max(
                room.maxWidth,
                (screen.cols * cell.width + padding.horizontal).ceilToDouble(),
              ),
              height: room.maxHeight,
              // The view sets the window's padding inside it, which the
              // screen's own room already keeps.
              child: MediaQuery.removePadding(
                context: context,
                removeLeft: true,
                removeTop: true,
                removeRight: true,
                removeBottom: true,
                child: xterm.TerminalView(
                  screen.terminal,
                  theme: theme,
                  textStyle: style,
                  padding: padding,
                  scrollController: down,
                  focusNode: focus ?? none,
                  autoResize: false,
                  readOnly: true,
                  hardwareKeyboardOnly: true,
                  simulateScroll: false,
                  mouseCursor: SystemMouseCursors.basic,
                ),
              ),
            ),
          ),
        ),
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
