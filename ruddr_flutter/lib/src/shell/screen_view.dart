import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'composer.dart';
import 'input_while_shown.dart';
import 'open_chat.dart';
import 'time.dart';
import 'window_bar.dart';

/// How often the screen view reads the agent's screen while it is open.
const screenReadEvery = Duration(seconds: 1);

/// What each chat's screen sends its agent, and what you type there until
/// you send it, which stays while you're away. Keys go out one at a time, in
/// the order pressed, whether or not the screen still shows: what you type
/// waits for the keys before it. One that fails stops what waits behind it,
/// which would go in after only a part of what came before, and the lines
/// typed among them come back to where you type, in their order, ahead of
/// what you typed since.
final screenKeysProvider = NotifierProvider.family<ScreenKeys, String, ChatId>(
  ScreenKeys.new,
);

class ScreenKeys extends Notifier<String> {
  ScreenKeys(this.chat);

  final ChatId chat;

  /// The keys that wait to go out, done once the last of them went.
  Future<void> _out = Future.value();

  /// Moves on with each key that fails, which drops whatever waited behind
  /// it.
  var _drops = 0;

  /// The lines typed whose keys haven't all gone, the oldest first.
  var _lines = <String>[];

  /// What you're typing to the agent.
  @override
  String build() => '';

  /// Keeps [text] as what you're typing.
  void write(String text) {
    if (state != text) state = text;
  }

  /// Presses [key] in the agent, once the keys before it went.
  void press(String key) => _send([key]);

  /// Types [line] in the agent, then Enter, once the keys before it went.
  void type(String line) => _send([...line.characters, 'enter'], line: line);

  void _send(List<String> presses, {String? line}) {
    final backend = ref.read(backendProvider);
    final drop = _drops;
    if (line != null) _lines.add(line);
    _out = _out.then((_) async {
      if (drop != _drops) return;
      try {
        for (final key in presses) {
          await backend.keys(chat, key);
        }
        if (line != null) _lines.removeAt(0);
      } catch (error, stack) {
        _failed(error, stack);
      }
    });
  }

  void _failed(Object error, StackTrace stack) {
    _drops++;
    if (ref.mounted) {
      state = [..._lines, state].where((line) => line.isNotEmpty).join(' ');
    }
    _lines = [];
    FlutterError.reportError(
      FlutterErrorDetails(
        exception: error,
        stack: stack,
        library: 'ruddr',
        context: ErrorDescription('while pressing a key in the agent'),
      ),
    );
  }
}

/// Each chat's agent's screen as the server read it last, whichever view
/// asked, while a view shows it. The view that takes its place as the window
/// crosses the phone's width, from one frame to the other, shows it from its
/// first frame, until its own read comes: nothing blinks.
final lastScreenTextProvider = NotifierProvider.autoDispose
    .family<LastScreenText, ScreenText?, ChatId>((_) => LastScreenText());

class LastScreenText extends Notifier<ScreenText?> {
  @override
  ScreenText? build() => null;

  /// Keeps [screen], unless the server read the one kept after it, as when
  /// a view that is leaving gets its read back late.
  void keep(ScreenText screen) {
    if (state case final kept? when screen.readAt.isBefore(kept.readAt)) {
      return;
    }
    state = screen;
  }
}

/// [chat]'s agent's screen as text, read now and every second after while
/// the widget that asks for it shows, starting from the text read last
/// while another view showed it ([lastScreenTextProvider]). Reads can come
/// back out of turn, and only one newer than the text shown takes its
/// place; one that fails leaves the text read last.
ScreenText? useScreenText(WidgetRef ref, ChatId chat) {
  final backend = ref.watch(backendProvider);
  final last = lastScreenTextProvider(chat);
  ref.listen(last, (_, _) {});
  final screen = useState<ScreenText?>(ref.read(last));
  useEffect(() {
    var live = true;
    var asked = 0;
    var shown = 0;
    Future<void> read() async {
      final turn = ++asked;
      try {
        final read = await backend.screen(chat);
        if (!live || turn < shown) return;
        shown = turn;
        screen.value = read;
        ref.read(last.notifier).keep(read);
      } catch (_) {
        // The next read tries again; the text read last stays.
      }
    }

    unawaited(read());
    final every = Timer.periodic(screenReadEvery, (_) => read());
    return () {
      live = false;
      every.cancel();
    };
  }, [backend, chat]);
  return screen.value;
}

/// What you type to [chat]'s agent until you send it, which stays the
/// chat's while you're away ([screenKeysProvider]), and into which a line
/// that didn't go comes back.
TextEditingController useScreenTyping(WidgetRef ref, ChatId chat) {
  final keys = ref.read(screenKeysProvider(chat).notifier);
  final typing = useTextEditingController(
    text: ref.read(screenKeysProvider(chat)),
  );
  useEffect(() {
    void wrote() => keys.write(typing.text);
    typing.addListener(wrote);
    return () => typing.removeListener(wrote);
  }, [typing, keys]);
  ref.listen(screenKeysProvider(chat), (_, text) {
    if (text == typing.text) return;
    typing.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: text.length),
    );
  });
  return typing;
}

/// The agent's screen in place of its chat (the shell page, emergency): its
/// text from hc, read every second while it shows, for whatever its card
/// can't answer. Click into it and your keyboard goes to the agent, one key
/// per press; Ctrl+C asks first. Typed text goes in with Enter. Both go out
/// in turn ([screenKeysProvider]).
class ScreenView extends HookConsumerWidget {
  const ScreenView({super.key, required this.known, required this.chat});

  /// What its chat is known by in the chat area, the key its new chat had
  /// or its id, as its thread's view is.
  final Object? known;

  final Chat chat;

  /// How tall it is at the least: its header, 49 px, and where you type,
  /// 28, with the room around it, 16 above the screen's text, 12 under it
  /// and 16 at the foot, the text then having none.
  static const least = 49.0 + 16 + 12 + 28 + 16;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final read = useScreenText(ref, chat.id);
    final asking = useState(false);
    final focus = useFocusNode(debugLabel: 'Screen');
    final keys = ref.read(screenKeysProvider(chat.id).notifier);
    final typing = useScreenTyping(ref, chat.id);

    void askedCtrlC(bool yes) {
      asking.value = false;
      if (yes) keys.press('ctrl+c');
      focus.requestFocus();
    }

    final word = chat.wordShown;
    // How long ago the text shown was read moves on while reads fail.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => read == null ? null : agoLabelChanges(read.readAt, now),
    );
    // No key or click reaches its agent once it leaves: back to its chat, to
    // another chat or a new one, each of which closes the screen, as its chat
    // goes from the list, or as its chat's view takes its new chat's key.
    return InputWhileShown(
      shows: (ref) => chatAreaShows(ref, known, screen: true),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          WindowDrag(
            child: Container(
              height: 49,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              decoration: BoxDecoration(
                color: palette.page,
                border: PixelBorder.of(
                  context,
                  bottom: BorderSide(color: palette.line),
                ),
              ),
              child: WindowRow(
                children: [
                  Button(
                    label: 'Chat',
                    glyph: Glyphs.back,
                    look: ButtonLook.ghost,
                    small: true,
                    onPressed: ref.read(openScreenProvider.notifier).close,
                  ),
                  const SizedBox(width: 8),
                  ChatAvatar(chat: chat, size: 24, ring: palette.page),
                  const SizedBox(width: 10),
                  Text(
                    chat.kind.label,
                    style: const TextStyle(
                      fontSize: FontSizes.l,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      [
                        chat.name,
                        chat.project,
                        ?word,
                        if (read != null)
                          'screen text from ${agoLabel(read.readAt, now)}',
                      ].join(' · '),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                  // For anything more, the agent's terminal in a terminal of
                  // your own.
                  if (chat.agentId case final agent?) ...[
                    const SizedBox(width: 8),
                    Button(
                      label: 'Copy hc attach',
                      glyph: Glyphs.terminal,
                      small: true,
                      onPressed: () => unawaited(
                        Clipboard.setData(
                          ClipboardData(text: 'hc attach $agent'),
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: _Screen(
                      text: read?.text ?? '',
                      focus: focus,
                      onKey: (key) {
                        if (key == 'ctrl+c') {
                          asking.value = true;
                        } else {
                          keys.press(key);
                        }
                      },
                      asking: asking.value,
                      onAnswer: askedCtrlC,
                    ),
                  ),
                  const SizedBox(height: 12),
                  // Ctrl+C's question takes the place where you type, which
                  // keeps what you typed under it.
                  SizedBox(
                    height: 28,
                    child: StateFade(
                      on: asking.value,
                      builder: (context, t, _) => Stack(
                        fit: StackFit.expand,
                        children: [
                          Offstage(
                            offstage: t == 1,
                            child: Opacity(
                              opacity: 1 - t,
                              child: IgnorePointer(
                                ignoring: asking.value,
                                child: ScreenTypeRow(
                                  controller: typing,
                                  onSend: keys.type,
                                  height: 28,
                                  maxWidth: 440,
                                ),
                              ),
                            ),
                          ),
                          if (asking.value || t > 0)
                            Opacity(
                              opacity: t,
                              child: IgnorePointer(
                                ignoring: !asking.value,
                                child: AskCtrlC(
                                  onAnswer: askedCtrlC,
                                  height: 28,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// An agent's screen as text, as its terminal shows it: the line its cursor
/// marks (❯), the option Enter takes, in the terminal's selection colour, and
/// the rest in its ink.
TextSpan screenSpan(String text, Palette palette) {
  final lines = text.split('\n');
  return TextSpan(
    children: [
      for (final (index, line) in lines.indexed)
        TextSpan(
          text: index == lines.length - 1 ? line : '$line\n',
          style: line.trimLeft().startsWith('❯')
              ? TextStyle(color: palette.screenSel)
              : null,
        ),
    ],
  );
}

/// The key [Backend.keys] presses for [event], with Shift held as
/// [shifted]: a named key, or the character it types. Null for one it can't
/// press, or one held with Ctrl other than Ctrl+C.
String? keyOf(KeyEvent event, {required bool shifted, required bool ctrl}) {
  final key = event.logicalKey;
  if (ctrl) return key == LogicalKeyboardKey.keyC ? 'ctrl+c' : null;
  if (key == LogicalKeyboardKey.enter ||
      key == LogicalKeyboardKey.numpadEnter) {
    return 'enter';
  }
  if (key == LogicalKeyboardKey.escape) return 'esc';
  if (key == LogicalKeyboardKey.tab) return shifted ? 'shift+tab' : 'tab';
  if (key == LogicalKeyboardKey.backspace) return 'backspace';
  if (key == LogicalKeyboardKey.arrowUp) return 'up';
  if (key == LogicalKeyboardKey.arrowDown) return 'down';
  if (key == LogicalKeyboardKey.arrowLeft) return 'left';
  if (key == LogicalKeyboardKey.arrowRight) return 'right';
  final character = event.character;
  if (character != null && canPress(character)) return character;
  return null;
}

/// The screen's text on the terminal's ground (app.css's `.screen`). It
/// takes the focus when clicked, and then each key goes to the agent; its
/// lines never wrap, and it scrolls both ways.
class _Screen extends HookWidget {
  const _Screen({
    required this.text,
    required this.focus,
    required this.onKey,
    required this.asking,
    required this.onAnswer,
  });

  final String text;
  final FocusNode focus;
  final void Function(String key) onKey;

  /// Whether Ctrl+C waits for your yes, which Enter gives and Esc takes back.
  final bool asking;
  final void Function(bool send) onAnswer;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final focused = useListenable(focus).hasFocus;
    final across = useWheelGlideController();
    final down = useWheelGlideController();
    return Focus(
      focusNode: focus,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final keyboard = HardwareKeyboard.instance;
        // The terminal presses no key with Alt or Meta, and one held with
        // them never goes without them.
        if (keyboard.isAltPressed || keyboard.isMetaPressed) {
          return KeyEventResult.ignored;
        }
        final key = keyOf(
          event,
          shifted: keyboard.isShiftPressed,
          ctrl: keyboard.isControlPressed,
        );
        if (asking) {
          if (key == 'enter') onAnswer(true);
          if (key == 'esc') onAnswer(false);
          return KeyEventResult.handled;
        }
        if (key == null) return KeyEventResult.ignored;
        onKey(key);
        return KeyEventResult.handled;
      },
      child: GestureDetector(
        onTap: focus.requestFocus,
        child: StateFade(
          on: focused,
          // app.css's focus ring: 2 px of the ink, 2 px outside.
          builder: (context, t, screen) => CustomPaint(
            foregroundPainter: _Ring(
              color: palette.ink.withValues(alpha: palette.ink.a * t),
            ),
            child: screen,
          ),
          child: Container(
            clipBehavior: Clip.hardEdge,
            decoration: BoxDecoration(
              color: palette.screenBg,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            child: Scrollbar(
              controller: down,
              child: GlideScrollView(
                controller: down,
                padding: const EdgeInsets.symmetric(
                  horizontal: 16,
                  vertical: 14,
                ),
                child: GlideScrollView(
                  controller: across,
                  scrollDirection: Axis.horizontal,
                  child: Text.rich(
                    screenSpan(text, palette),
                    softWrap: false,
                    style: TextStyle(
                      fontFamily: Fonts.mono,
                      fontSize: 12.5,
                      height: 1.45,
                      color: palette.screenInk,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A focus ring around a [Radii.card] box, 2 px outside it.
class _Ring extends CustomPainter {
  _Ring({required this.color});

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    if (color.a == 0) return;
    final ring = BorderRadius.circular(
      Radii.card + 3,
    ).toRRect((Offset.zero & size).inflate(3));
    canvas.drawRRect(
      ring,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2,
    );
  }

  @override
  bool shouldRepaint(_Ring old) => old.color != color;
}

/// Where you type to the agent (app.css's `.sv-type`): the field, which
/// takes only what the terminal can press, and Send, both [height] tall.
/// Enter sends too.
class ScreenTypeRow extends StatelessWidget {
  const ScreenTypeRow({
    super.key,
    required this.controller,
    required this.onSend,
    required this.height,
    this.maxWidth,
    this.waiting = false,
  });

  final TextEditingController controller;
  final void Function(String line) onSend;

  /// How tall the field and Send are: 28 px in the window, 40 on the phone.
  final double height;

  /// How wide the field is at most, or null for all the row's width.
  final double? maxWidth;

  /// Whether it waits for an answer given elsewhere, as for Ctrl+C's
  /// question on the phone, whose keyboard stays up meanwhile: what you
  /// type then changes nothing, and Enter, the keyboard's action key
  /// included, does nothing, so what you typed before stays unsent.
  final bool waiting;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);

    void send() {
      final line = controller.text;
      if (waiting || line.isEmpty) return;
      controller.clear();
      onSend(line);
    }

    return Row(
      children: [
        Flexible(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth ?? double.infinity),
            // A touch on the field stays its own, in Send's touch too.
            child: TouchTarget.only(
              child: Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 8),
                alignment: Alignment.centerLeft,
                decoration: BoxDecoration(
                  color: palette.well,
                  borderRadius: BorderRadius.circular(Radii.control),
                ),
                // app.css's `.inp`: a line inside its edge.
                foregroundDecoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(Radii.control),
                  border: PixelBorder.allOf(context, color: palette.line),
                ),
                child: Material(
                  type: MaterialType.transparency,
                  child: TextField(
                    controller: controller,
                    onSubmitted: (_) => send(),
                    // While it waits, the keyboard stays up as it is.
                    onEditingComplete: waiting ? () {} : null,
                    inputFormatters: [
                      if (waiting) const _Unchanged(),
                      // The terminal presses no other character.
                      FilteringTextInputFormatter.allow(const _Pressable()),
                    ],
                    cursorColor: palette.ink,
                    style: TextStyle(
                      fontSize: FontSizes.m,
                      fontWeight: FontWeight.w400,
                      letterSpacing: 0,
                      height: 1.2,
                      color: palette.ink,
                    ),
                    decoration: InputDecoration(
                      isCollapsed: true,
                      contentPadding: EdgeInsets.zero,
                      border: InputBorder.none,
                      floatingLabelBehavior: FloatingLabelBehavior.never,
                      hintText: 'Type to the agent',
                      hintStyle: TextStyle(color: palette.ink3),
                      hintFadeDuration: Duration.zero,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        SendButton(onPressed: send, size: height),
      ],
    );
  }
}

/// Keeps what was typed as it was, whatever the keyboard types.
class _Unchanged extends TextInputFormatter {
  const _Unchanged();

  @override
  TextEditingValue formatEditUpdate(
    TextEditingValue oldValue,
    TextEditingValue newValue,
  ) => oldValue;
}

/// The characters the terminal presses, as [canPress] says, each a match of
/// its own, which the field where you type keeps.
class _Pressable implements Pattern {
  const _Pressable();

  /// One character, whichever it is.
  static final _one = RegExp(r'[\s\S]');

  @override
  Iterable<Match> allMatches(String string, [int start = 0]) => [
    for (var at = start; at < string.length; at++) ?matchAsPrefix(string, at),
  ];

  @override
  Match? matchAsPrefix(String string, [int start = 0]) =>
      start < string.length && canPress(string[start])
      ? _one.matchAsPrefix(string, start)
      : null;
}

/// Ctrl+C asks first, in place of where you type, [height] tall as that
/// is: it stops what the agent runs.
class AskCtrlC extends StatelessWidget {
  const AskCtrlC({super.key, required this.onAnswer, required this.height});

  final void Function(bool send) onAnswer;

  /// How tall the row where you type is, whose place it takes.
  final double height;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      height: height,
      child: Row(
        children: [
          Text(
            'Send Ctrl+C to the agent?',
            style: TextStyle(
              fontSize: FontSizes.m,
              color: Palette.of(context).ink2,
            ),
          ),
          const SizedBox(width: 12),
          Button(
            label: 'Send',
            look: ButtonLook.primary,
            small: true,
            onPressed: () => onAnswer(true),
          ),
          const SizedBox(width: 8),
          Button(
            label: 'Cancel',
            small: true,
            onPressed: () => onAnswer(false),
          ),
        ],
      ),
    );
  }
}
