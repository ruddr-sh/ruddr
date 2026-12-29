import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:xterm2/xterm.dart' as xterm;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart' show AgentTerminal, TerminalOf;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart' show Popover;
import '../widgets/key_layout.dart';
import '../widgets/primary_key.dart';
import '../widgets/tip.dart' show keyName;
import '../widgets/state_fade.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'chat_composer.dart';
import 'composer.dart';
import 'copy_button.dart';
import 'input_while_shown.dart';
import 'live_terminal.dart';
import 'open_chat.dart';
import 'terminal_links.dart';
import 'window_bar.dart';
import 'window_keys.dart';

/// The agent's screen in place of its chat (the shell page, emergency;
/// terminal.md): its live terminal, streamed as it changes, filling the
/// chat's area under its header edge to edge ([TerminalScreen]), over the
/// chat's own box, which waits docked at its foot as a sliver
/// ([BoxSliver]). A click on the sliver slides the box up over the
/// terminal's prompt, the same composer as the chat's ([ChatComposer]),
/// with what's staged on its top edge ([StagedOver]), and it slides back
/// down after a send, or Esc. A click in the terminal takes the keys, each
/// press going to it as bytes ([LiveTerminal.press]), Ctrl+C asking first
/// in the box's place, until a click anywhere else, or Ctrl+`, gives them
/// back. Esc goes back to the chat, unless the terminal has your keys,
/// which passes it on to the agent.
class ScreenView extends HookConsumerWidget {
  const ScreenView({super.key, required this.known, required this.chat});

  /// What its chat is known by in the chat area, the key its new chat had
  /// or its id, as its thread's view is, and so its composer's draft.
  final Object? known;

  final Chat chat;

  /// How tall it is at the least: its header, 49 px, and the room under the
  /// terminal, where the box waits docked, the terminal then having none.
  static const least = 49.0 + _dock;

  /// The room under the terminal, where the box waits docked (`.dockpad`):
  /// its sliver, and a gap above it, so that at rest the sliver never
  /// covers the terminal's last line (n23).
  static const _dock = 18.0;

  /// How far above the foot the box stands, slid up (`.composer.up`).
  static const _upFoot = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final terminal = AgentTerminal(chat.id);
    LiveTerminal live() => ref.read(liveTerminalProvider(terminal).notifier);
    final asking = useState(false);
    // The box slid up, by the ask that put you in it; null while it waits
    // docked.
    final up = useState<Object?>(null);
    final keys = useTerminalKeys();
    final focus = keys.focus;
    // The terminal and Ctrl+C's question, a click on either keeping the
    // keys where they are.
    final keysGroup = useMemoized(Object.new);

    // A click in the terminal takes the keys, the box giving way as the
    // page's state draws it, docked.
    void take() {
      up.value = null;
      keys.take();
    }

    void giveBack() => keys.giveBack();

    void askedCtrlC(bool yes) {
      asking.value = false;
      if (yes) live().press('ctrl+c');
      focus.requestFocus();
    }

    // Esc goes back to the chat while it shows, as ‹ Chat does: what has
    // the focus takes it first, the terminal with your keys sending it on.
    useEffect(
      () => EscapeOrder.join(() {
        if (!chatAreaShows(ref, known, screen: true)) return false;
        ref.read(openScreenProvider.notifier).close();
        return true;
      }),
      [known],
    );
    // The box slid up takes Esc before that, sliding back down.
    final raised = up.value != null;
    useEffect(
      () => raised
          ? EscapeOrder.join(() {
              up.value = null;
              return true;
            })
          : null,
      [raised],
    );

    // The box, or Ctrl+C's question in its place, slides up from the
    // sliver as a sheet does, and back down into it (motion.md).
    final motion = Motion.of(context);
    final rise = useAnimationController(duration: motion.medium);
    rise.duration = motion.medium;
    final rising = useMemoized(() => Motion.curved(rise), [rise]);
    useEffect(() => rising.dispose, [rising]);
    final shows = asking.value || raised;
    useEffect(() {
      shows ? rise.forward() : rise.reverse();
      return null;
    }, [shows]);
    // What it showed last stays as it slides back down.
    final question = useRef(false);
    if (shows) question.value = asking.value;
    // Under reduced motion it stands where it goes in the frame that asks
    // it to.
    final still = useMemoized(() => AlwaysStoppedAnimation(shows ? 1.0 : 0.0), [
      shows,
    ]);
    final risen = motion.medium == Duration.zero ? still : rising;
    // It's there from the frame that asks it to rise, taking keys as it
    // moves (motion.md), until it's back down.
    final down = useListenableSelector(risen, () => risen.value == 0);
    final margin = Sizes.of(context).composerMargin;

    final word = chat.word;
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
                    ref.watch(agentProvider(chat.kind)).name,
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
                        if (chat.project.isNotEmpty) chat.project,
                        ?word,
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
                  // The copy icon with its tip, as every Copy is
                  // (navigation.md, *Doors, menus and keys*, rule 1).
                  if (chat.agentId case final agent?) ...[
                    const SizedBox(width: 8),
                    CopyButton(
                      text: 'hc attach $agent',
                      label: 'Copy hc attach',
                      ghost: true,
                    ),
                  ],
                ],
              ),
            ),
          ),
          Expanded(
            child: BoxPlace(
              // The view under its header is the box's place, as the chat
              // under its header is (polish.md, *4*).
              child: Stack(
                clipBehavior: Clip.hardEdge,
                children: [
                  Positioned.fill(
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: _dock),
                      child: TapRegion(
                        groupId: keysGroup,
                        onTapOutside: WindowFrameRegion.elsewhere(giveBack),
                        child: KeyedTerminal(
                          terminal: terminal,
                          focus: focus,
                          onClick: take,
                          onGiveBack: giveBack,
                          onKey: (key) {
                            if (isCtrlC(key)) {
                              asking.value = true;
                            } else {
                              live().pressKey(key);
                            }
                          },
                          onPaste: (text) => live().paste(text),
                          asking: asking.value,
                          onAnswer: askedCtrlC,
                        ),
                      ),
                    ),
                  ),
                  // The box docked, which a click slides up; it gives way to
                  // the box as that rises over it.
                  Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: IgnorePointer(
                      ignoring: shows,
                      child: FadeTransition(
                        opacity: ReverseAnimation(risen),
                        child: ComposerColumn(
                          child: BoxSliver(onTap: () => up.value = Object()),
                        ),
                      ),
                    ),
                  ),
                  if (shows || !down)
                    Positioned(
                      left: 0,
                      right: 0,
                      top: 0,
                      bottom: _upFoot - margin.bottom,
                      // At its foot, as tall as it needs up to all the room.
                      child: Align(
                        alignment: Alignment.bottomCenter,
                        // Going back down, it takes no key or click.
                        child: IgnorePointer(
                          ignoring: !shows,
                          child: ExcludeFocus(
                            excluding: !shows,
                            // Cut at the foot, it comes up whole from under it,
                            // and folds back down into it.
                            child: FoldTransition(
                              sizeFactor: risen,
                              alignment: Alignment.topCenter,
                              child: question.value
                                  ? TapRegion(
                                      groupId: keysGroup,
                                      child: Padding(
                                        padding: EdgeInsets.only(
                                          bottom: margin.bottom,
                                        ),
                                        child: ComposerColumn(
                                          child: AskCtrlCBox(
                                            onAnswer: askedCtrlC,
                                            floats: true,
                                          ),
                                        ),
                                      ),
                                    )
                                  : HookConsumer(
                                      builder: (context, ref, composer) =>
                                          StagedOver(
                                            chat: chat.id,
                                            room: useStagedRoom(
                                              context,
                                              ref,
                                              chat.id,
                                            ),
                                            child: composer!,
                                          ),
                                      child: ChatComposer(
                                        known: known,
                                        chat: chat.id,
                                        typeIn: up.value,
                                        floats: true,
                                        onSent: () => up.value = null,
                                      ),
                                    ),
                            ),
                          ),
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

/// The chat's box docked at the screen view's foot (`.sliver`): a sliver on
/// the status bar, as wide as the box, with its grab, which a click slides
/// up.
class BoxSliver extends StatelessWidget {
  const BoxSliver({super.key, required this.onTap});

  final VoidCallback onTap;

  /// How tall it is, its grab 4 px from its top.
  static const height = 12.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Container(
          height: height,
          padding: const EdgeInsets.only(top: 4),
          alignment: Alignment.topCenter,
          decoration: BoxDecoration(
            color: palette.well,
            // The box's own top corners, a box in the page's.
            borderRadius: const BorderRadius.vertical(
              top: Radius.circular(Radii.card),
            ),
            // A line along its top, outside it.
            boxShadow: [
              BoxShadow(color: palette.line, offset: const Offset(0, -1)),
            ],
          ),
          child: Container(
            width: 36,
            height: 3,
            decoration: BoxDecoration(
              color: palette.ink4,
              borderRadius: BorderRadius.circular(Radii.round),
            ),
          ),
        ),
      ),
    );
  }
}

/// The muted notes at the terminal's top right, right-aligned, taking no
/// click: first the narrow line while the terminal is [narrow] (n21, n32),
/// standing at once as the terminal's first size tells it and fading as
/// that changes later, then, while your keys go to it, the keys note
/// ([KeysNote]), whose second line says how they come back, [giveBack],
/// where something gives them back. Where its place is narrower than its
/// line, as on the phone with its text larger, each is drawn as large as
/// that holds it, over no more of the terminal's lines (A496).
class TerminalNotes extends StatelessWidget {
  const TerminalNotes({
    super.key,
    required this.narrow,
    required this.keys,
    required this.giveBack,
  });

  /// Whether the terminal is narrow; null until its size is told.
  final bool? narrow;
  final bool keys;
  final String? giveBack;

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (narrow case final narrow?) NarrowNote(shown: narrow),
          KeysNote(shown: keys, giveBack: giveBack),
        ],
      ),
    );
  }
}

/// The muted line at the terminal's top right while it's narrower than the
/// agent's screen's readers need, [shown] (`.narrow`; terminal.md, *Its
/// size*). It fades in as the terminal narrows, opening its room above the
/// keys note, and fades out as it widens, its room folding away.
class NarrowNote extends StatelessWidget {
  const NarrowNote({super.key, required this.shown});

  final bool shown;

  /// The room between it and the keys note under it.
  static const _gap = 5.0;

  @override
  Widget build(BuildContext context) {
    return StateFade(
      on: shown,
      builder: (context, t, line) => t == 0
          ? const SizedBox.shrink()
          : ClipRect(
              child: Align(
                alignment: Alignment.topRight,
                heightFactor: t,
                child: Opacity(opacity: t, child: line),
              ),
            ),
      child: Padding(
        padding: const EdgeInsets.only(bottom: _gap),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            'A narrow terminal might lead Ruddr to miss a question',
            softWrap: false,
            style: TextStyle(fontSize: 11, color: Palette.of(context).ink3),
          ),
        ),
      ),
    );
  }
}

/// The muted note at the terminal's top right while your keys go to it
/// (`.kmute`; terminal.md, n25), right-aligned on two lines: the second
/// says how they come back, [giveBack], where something gives them back;
/// with nothing to, as the phone's sheet of your terminals, which has no
/// box (A257), the first alone. It fades in as the terminal takes the keys
/// and out as it gives them back, and takes no click.
class KeysNote extends StatelessWidget {
  const KeysNote({super.key, required this.shown, required this.giveBack});

  final bool shown;
  final String? giveBack;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return IgnorePointer(
      child: StateFade(
        on: shown,
        builder: (context, t, note) =>
            t == 0 ? const SizedBox.shrink() : Opacity(opacity: t, child: note),
        child: FittedBox(
          fit: BoxFit.scaleDown,
          child: Text(
            ['Your keys go to the terminal as you type.', ?giveBack].join('\n'),
            textAlign: TextAlign.right,
            softWrap: false,
            style: TextStyle(fontSize: 11.5, height: 1.5, color: palette.ink3),
          ),
        ),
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

/// The key [LiveTerminal.pressKey] presses for [event], with Shift held as
/// [shifted], Ctrl as [ctrl] and Alt as [alt], as xterm's own view reads a
/// key: the key xterm knows it by, the modifiers, and the character it
/// types, which xterm's encoders send as a terminal does (terminal.md, *A
/// click in the terminal takes the keys*; A356). Ctrl and Alt go with every
/// key, the editing keys too, which only a modifier sends; Shift with a
/// character key and Tab alone.
///
/// Ctrl with Alt is how Windows reports AltGr, so a key that types a
/// character with both held types that character alone, and is never read
/// as a shortcut (n1); so does Option, on the Mac, as the Mac's terminals
/// type it. Null for a key it can't press, and for the app's own where Ctrl
/// is its primary key: Ctrl with Enter, Send notes, and with 1 to 4, the
/// chat's doors.
TerminalPress? keyOf(
  KeyEvent event, {
  required bool shifted,
  required bool ctrl,
  required bool alt,
}) {
  final logical = event.logicalKey;
  final character = switch (event.character) {
    // A control character is a key's own, named below.
    final typed?
        when typed.runes.every((rune) => rune >= 0x20 && rune != 0x7f) =>
      typed,
    _ => null,
  };
  TerminalPress typing(String text) => (
    key: xterm.TerminalKey.none,
    ctrl: false,
    alt: false,
    shift: false,
    text: text,
  );
  if (ctrl && alt) return character == null ? null : typing(character);
  final named = switch (logical) {
    LogicalKeyboardKey.enter ||
    LogicalKeyboardKey.numpadEnter => xterm.TerminalKey.enter,
    LogicalKeyboardKey.escape => xterm.TerminalKey.escape,
    LogicalKeyboardKey.tab => xterm.TerminalKey.tab,
    LogicalKeyboardKey.backspace => xterm.TerminalKey.backspace,
    LogicalKeyboardKey.arrowUp => xterm.TerminalKey.arrowUp,
    LogicalKeyboardKey.arrowDown => xterm.TerminalKey.arrowDown,
    LogicalKeyboardKey.arrowLeft => xterm.TerminalKey.arrowLeft,
    LogicalKeyboardKey.arrowRight => xterm.TerminalKey.arrowRight,
    _ => null,
  };
  // The editing keys only a modifier sends.
  final editing = switch (logical) {
    LogicalKeyboardKey.home => xterm.TerminalKey.home,
    LogicalKeyboardKey.end => xterm.TerminalKey.end,
    LogicalKeyboardKey.pageUp => xterm.TerminalKey.pageUp,
    LogicalKeyboardKey.pageDown => xterm.TerminalKey.pageDown,
    LogicalKeyboardKey.insert => xterm.TerminalKey.insert,
    LogicalKeyboardKey.delete => xterm.TerminalKey.delete,
    _ => named,
  };
  if (ctrl || alt) {
    // Send notes' key.
    if (ctrl && !primaryIsCommand && named == xterm.TerminalKey.enter) {
      return null;
    }
    if (editing != null) {
      return (key: editing, ctrl: ctrl, alt: alt, shift: shifted, text: null);
    }
    // Option, on the Mac's keyboards, whose primary key is ⌘.
    if (alt && primaryIsCommand) {
      return character == null ? null : typing(character);
    }
    final key = _characterKeyOf(event, typed: character, shifted: shifted);
    if (ctrl && !primaryIsCommand && _appsWithCtrl.contains(key)) return null;
    if (key == null && character == null) return null;
    return (
      key: key ?? xterm.TerminalKey.none,
      ctrl: ctrl,
      alt: alt,
      shift: shifted,
      text: character,
    );
  }
  if (named != null) {
    return (
      key: named,
      ctrl: false,
      alt: false,
      shift: shifted && named == xterm.TerminalKey.tab,
      text: null,
    );
  }
  if (character == null) return null;
  return (
    key:
        _characterKeyOf(event, typed: character, shifted: shifted) ??
        xterm.TerminalKey.none,
    ctrl: false,
    alt: false,
    shift: shifted,
    text: character,
  );
}

/// The keys the app keeps with Ctrl, where Ctrl is its primary key: the
/// chat's four doors ([Keys.pages] to [Keys.code]).
const _appsWithCtrl = {
  xterm.TerminalKey.digit1,
  xterm.TerminalKey.digit2,
  xterm.TerminalKey.digit3,
  xterm.TerminalKey.digit4,
};

/// xterm's key for the character key [event] stands for, unshifted, as
/// kitty's protocol names a key: by the character it types in the
/// keyboard's own layout, ç for the key beside L on a Portuguese one
/// (A356). So by the character it [typed], in lower case, where Shift,
/// [shifted], didn't pick it or only made it a capital, and as no key of
/// xterm's when xterm has none for it, so that its encoders read the
/// character. A key that typed none, as with Ctrl, or a mark Shift picked,
/// as ! for 1, goes by what its logical key reads, as A or 1, else by
/// where it stands on the keyboard.
xterm.TerminalKey? _characterKeyOf(
  KeyEvent event, {
  required String? typed,
  required bool shifted,
}) {
  if (typed case final text?
      when text.runes.length == 1 && (!shifted || text.toLowerCase() != text)) {
    return terminalKeyOf(text.toLowerCase()) ?? xterm.TerminalKey.none;
  }
  return terminalKeyOf(event.logicalKey.keyLabel.toLowerCase()) ??
      switch (_standsFor[event.physicalKey]) {
        final character? => terminalKeyOf(character),
        null => null,
      };
}

/// The character each key of a keyboard's digits and marks stands for,
/// unshifted, as a US keyboard has it.
final _standsFor = {
  PhysicalKeyboardKey.digit1: '1',
  PhysicalKeyboardKey.digit2: '2',
  PhysicalKeyboardKey.digit3: '3',
  PhysicalKeyboardKey.digit4: '4',
  PhysicalKeyboardKey.digit5: '5',
  PhysicalKeyboardKey.digit6: '6',
  PhysicalKeyboardKey.digit7: '7',
  PhysicalKeyboardKey.digit8: '8',
  PhysicalKeyboardKey.digit9: '9',
  PhysicalKeyboardKey.digit0: '0',
  PhysicalKeyboardKey.minus: '-',
  PhysicalKeyboardKey.equal: '=',
  PhysicalKeyboardKey.bracketLeft: '[',
  PhysicalKeyboardKey.bracketRight: ']',
  PhysicalKeyboardKey.backslash: r'\',
  PhysicalKeyboardKey.semicolon: ';',
  PhysicalKeyboardKey.quote: "'",
  PhysicalKeyboardKey.backquote: '`',
  PhysicalKeyboardKey.comma: ',',
  PhysicalKeyboardKey.period: '.',
  PhysicalKeyboardKey.slash: '/',
};

/// A terminal's keys (terminal.md, *The message box and the keys*): its
/// [focus], which only [take] lets it have, as a click in it does, so that
/// a drag, which only selects, never takes it; and [giveBack], which gives
/// it up. The window going to the background keeps them: the focus comes
/// back to the terminal with the window; and so does a popover they're lent
/// to, as it closes ([Popover.givesBackTo]).
({FocusNode focus, VoidCallback take, VoidCallback giveBack})
useTerminalKeys() {
  final context = useContext();
  // Whether a click put your keys in the terminal, until they're given
  // back: only then can it take the focus.
  final clicked = useState(false);
  final focus = useFocusNode(
    debugLabel: 'Screen',
    canRequestFocus: clicked.value,
  );
  useEffect(() {
    // Lent to a popover that gives them back as it closes, as Keys' sheet
    // over the window takes them, they stay the terminal's (A394).
    void moved() {
      if (focus.hasFocus || !context.mounted) return;
      if (Popover.givesBackTo(focus)) return;
      final life = WidgetsBinding.instance.lifecycleState;
      if (life == null || life == AppLifecycleState.resumed) {
        clicked.value = false;
      }
    }

    focus.addListener(moved);
    return () => focus.removeListener(moved);
  }, [focus]);
  return (
    focus: focus,
    take: () {
      clicked.value = true;
      focus
        ..canRequestFocus = true
        ..requestFocus();
    },
    giveBack: () {
      if (focus.hasFocus) focus.unfocus();
    },
  );
}

/// A terminal, [terminal], on the chat's ground, edge to edge
/// ([TerminalScreen]), whose lines never wrap. A click in it, [onClick],
/// takes the keys, and then each key goes to it but Ctrl+`, which gives
/// them back, [onGiveBack], and Ctrl+V, Shift+Insert or ⌘V, which paste the
/// clipboard's text, [onPaste]; a drag only selects. A click with Ctrl held
/// on a link opens it instead. What you select, Ctrl+C copies, the keys
/// yours or not, a wrapped address as one line ([copyTerminalSelection]):
/// it goes to the terminal only with nothing selected (terminal.md, *Ctrl+C
/// copies what you selected*). The narrow line stands at its top right
/// while the terminal is narrow, and the keys note while they're yours.
///
/// The agent's and yours take each key with Ctrl or Alt alike, as a
/// terminal sends it ([keyOf]; A356), and leave to the app every key held
/// with Ctrl and Shift, whose keys they are, as Ctrl+Shift+` and
/// Ctrl+Shift+N (A257), and Ctrl with Enter or 1 to 4. The agent's asks
/// first on Ctrl+C ([asking]); yours sends it, as a shell is no agent.
class KeyedTerminal extends HookConsumerWidget {
  const KeyedTerminal({
    super.key,
    required this.terminal,
    required this.focus,
    required this.onClick,
    required this.onGiveBack,
    required this.onKey,
    required this.onPaste,
    this.asking = false,
    this.onAnswer,
  });

  final TerminalOf terminal;

  /// The terminal's focus, which only a click lets it take.
  final FocusNode focus;

  final VoidCallback onClick;
  final VoidCallback onGiveBack;
  final void Function(TerminalPress key) onKey;

  /// Pastes the clipboard's text, as it comes.
  final void Function(Future<String?> text) onPaste;

  /// Whether Ctrl+C waits for your yes, which Enter gives and Esc takes
  /// back, [onAnswer] hearing it.
  final bool asking;
  final void Function(bool send)? onAnswer;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = useListenable(focus).hasFocus;
    final onPhone = ref.watch(onPhoneProvider);
    final narrow = ref.watch(
      liveTerminalProvider(terminal).select((screen) => screen.narrow),
    );
    useValueListenable(KeyLayout.now);
    final selection = useTerminalController();
    // What you select with the keys not yours takes the focus of its own,
    // which takes Ctrl+C alone, the keys staying where they were.
    final selected = useFocusNode(
      debugLabel: 'Terminal selection',
      skipTraversal: true,
    );
    useEffect(() {
      void moved() {
        if (selection.selection != null && !focus.hasFocus) {
          selected.requestFocus();
        }
      }

      selection.addListener(moved);
      return () => selection.removeListener(moved);
    }, [selection, focus]);
    // Ctrl+C, ⌘C on the Mac, copies what's selected, if anything is.
    bool copied(KeyEvent event) {
      if (event is! KeyDownEvent ||
          event.logicalKey != LogicalKeyboardKey.keyC ||
          !heldAsIn(primaryKey(LogicalKeyboardKey.keyC))) {
        return false;
      }
      return copyTerminalSelection(
        ref.read(liveTerminalProvider(terminal)).terminal,
        selection,
      );
    }

    return Focus(
      focusNode: selected,
      onKeyEvent: (node, event) =>
          copied(event) ? KeyEventResult.handled : KeyEventResult.ignored,
      child: Focus(
        focusNode: focus,
        onKeyEvent: (node, event) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          if (copied(event)) return KeyEventResult.handled;
          final keyboard = HardwareKeyboard.instance;
          // Ctrl+` gives the keys back, and never reaches the agent, as in
          // VS Code's own terminal.
          if (Keys.terminal.accepts(event, keyboard)) {
            onGiveBack();
            return KeyEventResult.handled;
          }
          // Ctrl+Tab is the window's, back through the chats opened (A370),
          // as Ctrl+Shift+Tab is, by the rule for Ctrl and Shift below.
          if (Keys.olderChat.accepts(event, keyboard)) {
            return KeyEventResult.ignored;
          }
          // Ctrl+/ is the window's too, Keys (A394), where a program would
          // read it as Ctrl+_: on a desktop alone, as the window binds it.
          if (!onPhone && Keys.showKeys.accepts(event, keyboard)) {
            return KeyEventResult.ignored;
          }
          // A paste goes as the terminal pastes, bracketed once the program
          // asks for it, before what you type after it.
          if (!asking && _pastes(event, keyboard)) {
            onPaste(
              Clipboard.getData(
                Clipboard.kTextPlain,
              ).then((data) => data?.text),
            );
            return KeyEventResult.handled;
          }
          // The terminal presses no key with Meta, and one held with it
          // never goes without it.
          if (keyboard.isMetaPressed) return KeyEventResult.ignored;
          // A key with Ctrl and Shift is the app's.
          if (keyboard.isControlPressed &&
              keyboard.isShiftPressed &&
              !keyboard.isAltPressed) {
            return KeyEventResult.ignored;
          }
          final key = keyOf(
            event,
            shifted: keyboard.isShiftPressed,
            ctrl: keyboard.isControlPressed,
            alt: keyboard.isAltPressed,
          );
          if (asking) {
            if (key == _enter) onAnswer?.call(true);
            if (key == _esc) onAnswer?.call(false);
            return KeyEventResult.handled;
          }
          if (key == null) return KeyEventResult.ignored;
          onKey(key);
          return KeyEventResult.handled;
        },
        child: Stack(
          fit: StackFit.expand,
          children: [
            TerminalScreen(
              terminal: terminal,
              fontSize: 12.5,
              padding: const EdgeInsets.fromLTRB(10, 8, 10, 6),
              focus: focus,
              onClick: onClick,
              controller: selection,
            ),
            Positioned(
              top: 8,
              right: 12,
              child: TerminalNotes(
                narrow: narrow,
                keys: keys,
                giveBack:
                    'Press ${keyName(Keys.terminal)} to give the input back.',
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Enter and Esc alone, which answer Ctrl+C's question.
const TerminalPress _enter = (
  key: xterm.TerminalKey.enter,
  ctrl: false,
  alt: false,
  shift: false,
  text: null,
);
const TerminalPress _esc = (
  key: xterm.TerminalKey.escape,
  ctrl: false,
  alt: false,
  shift: false,
  text: null,
);

/// Whether [key] is Ctrl+C alone, which the agent's terminal asks about
/// first (terminal.md).
bool isCtrlC(TerminalPress key) =>
    key.key == xterm.TerminalKey.keyC && key.ctrl && !key.alt && !key.shift;

/// Whether [event] pastes the clipboard, as a terminal takes Ctrl+V,
/// Shift+Insert, and ⌘V on the Mac, [keyboard] holding them.
bool _pastes(KeyEvent event, HardwareKeyboard keyboard) {
  final key = event.logicalKey;
  if (key == LogicalKeyboardKey.insert) {
    return keyboard.isShiftPressed &&
        !keyboard.isControlPressed &&
        !keyboard.isAltPressed;
  }
  if (key != LogicalKeyboardKey.keyV || keyboard.isAltPressed) return false;
  return keyboard.isControlPressed != keyboard.isMetaPressed;
}

/// Ctrl+C's question in the box's place (terminal.md): on the box's ground
/// and in its shape, the question with Send and Cancel, as the box [floats]
/// on the desktop, slid up over the terminal. It stops what the agent runs.
class AskCtrlCBox extends StatelessWidget {
  const AskCtrlCBox({super.key, required this.onAnswer, this.floats = false});

  final void Function(bool send) onAnswer;

  /// Whether it floats over the terminal, with the shadow of what floats.
  final bool floats;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    const look = BoxLook.chat;
    return Container(
      padding: look.padding,
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(look.radius),
        boxShadow: floats ? palette.shadow2 : null,
      ),
      child: AskCtrlC(onAnswer: onAnswer, height: look.send),
    );
  }
}

/// Ctrl+C asks first, [height] tall: it stops what the agent runs.
class AskCtrlC extends StatelessWidget {
  const AskCtrlC({super.key, required this.onAnswer, required this.height});

  final void Function(bool send) onAnswer;

  /// How tall its row is.
  final double height;

  @override
  Widget build(BuildContext context) {
    final larger = TextSize.larger(context);
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(fontSize: FontSizes.m, color: Palette.of(context).ink2),
    );
    final asks = Text(
      _asks,
      maxLines: larger ? null : 1,
      overflow: larger ? null : TextOverflow.ellipsis,
      style: style,
    );
    final send = Button(
      label: 'Send',
      firstClickOnly: true,
      look: ButtonLook.ink,
      small: true,
      onPressed: () => onAnswer(true),
    );
    final cancel = Button(
      label: 'Cancel',
      small: true,
      onPressed: () => onAnswer(false),
    );
    final beside = Row(
      children: [
        Flexible(child: asks),
        const SizedBox(width: _toButtons),
        send,
        const SizedBox(width: _between),
        cancel,
      ],
    );
    if (!larger) return SizedBox(height: height, child: beside);
    // With the phone's text larger, on two lines beside its buttons, or, where
    // they leave it too little, over them (A497).
    return LayoutBuilder(
      builder: (context, room) => _fitsBeside(context, style, room.maxWidth)
          ? ConstrainedBox(
              constraints: BoxConstraints(minHeight: height),
              child: beside,
            )
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 8,
              children: [
                asks,
                FootButtons(children: [send, cancel]),
              ],
            ),
    );
  }

  static const _asks = 'Send Ctrl+C to the agent?';

  /// The room between it and its buttons, and between them.
  static const _toButtons = 12.0;
  static const _between = 8.0;

  /// Whether its question, in [style], takes two lines at the most beside
  /// its buttons, in [room].
  static bool _fitsBeside(BuildContext context, TextStyle style, double room) {
    final words = TextPainter(
      text: TextSpan(text: _asks, style: style),
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 2,
    );
    final left =
        room -
        _toButtons -
        _between -
        Button.widthOf(context, 'Send', small: true) -
        Button.widthOf(context, 'Cancel', small: true);
    final fits = left > 0 && !(words..layout(maxWidth: left)).didExceedMaxLines;
    words.dispose();
    return fits;
  }
}
