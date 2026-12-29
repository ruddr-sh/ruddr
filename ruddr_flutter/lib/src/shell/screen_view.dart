import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:xterm2/xterm.dart' as xterm;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/lent_keys.dart';
import '../widgets/key_layout.dart';
import '../widgets/primary_key.dart';
import '../widgets/tip.dart' show keyName;
import '../widgets/state_fade.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'chat_composer.dart';
import 'chat_terminals.dart' show chatTerminalsProvider;
import 'composer.dart';
import 'copy_button.dart';
import 'input_while_shown.dart';
import 'keys_place.dart' show useKeysTerminal;
import 'live_terminal.dart';
import 'on_its_way.dart' show onItsWayAfter, useOnItsWay;
import 'open_chat.dart';
import 'project_terminals.dart' show endedWords;
import 'terminal_links.dart';
import 'time.dart';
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
    final keys = useTerminalKeys(ref, terminal);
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
                      screenLineOf(chat),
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

/// What stands by the agent's name over its screen, the desktop's and the
/// phone's: its [chat], its project, and hc's word for it, or resuming, as
/// its team's strip says it, until a terminal joins, when hc has one.
String screenLineOf(Chat chat) => [
  chat.name,
  if (chat.project.isNotEmpty) chat.project,
  ?(chat.resuming ? 'resuming' : chat.word),
].join(' · ');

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
    return Semantics(
      button: true,
      label: 'Open message box',
      child: MouseRegion(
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
      ),
    );
  }
}

/// The muted notes at [terminal]'s top right, right-aligned, taking no
/// click: first the narrow line while it's narrow (n21, n32), standing at
/// once as the terminal's first size tells it and fading as that changes
/// later, but never over the terminal's only row, as a phone's keyboard can
/// leave it with its text large (A649); then what stands of its keys, one
/// line in another's place ([KeysNote]; A627):
/// - while your [keys] go to it, that they do, and how they come back,
///   [giveBack], where something gives them back;
/// - while it takes none, its screen not drawn again since a drop, that it
///   doesn't, in the first's place, once that has held [onItsWayAfter], so
///   that a short drop changes nothing;
/// - once it ended, whether they're yours or not, when it did, and that its
///   PC's restart ended it where it did: one of yours whenever you open it,
///   an agent's where it ended with its view open, a drop between included.
///   A sign-in says its end itself.
///
/// Where its place is narrower than its line, as on the phone with its text
/// larger, each is drawn as large as that holds it, over no more of the
/// terminal's lines (A496).
class TerminalNotes extends HookConsumerWidget {
  const TerminalNotes({
    super.key,
    required this.terminal,
    required this.keys,
    required this.giveBack,
  });

  final TerminalOf terminal;
  final bool keys;
  final String? giveBack;

  /// What the keys' note says while they go to the terminal, and while it
  /// takes none.
  static const _goes = 'Your keys go to the terminal as you type.';
  static const _takesNone = "The terminal takes no keys until it's back.";

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (narrow, end) = ref.watch(
      liveTerminalProvider(terminal).select(
        (screen) => (
          switch (screen.narrow) {
            final narrow? => narrow && screen.rows > 1,
            null => null,
          },
          screen.end,
        ),
      ),
    );
    final away = useTerminalAway(ref, terminal);
    // One of yours as the server lists it, which says when it ended.
    final (:ran, :endedAt) = switch (terminal) {
      YourTerminal(:final address, :final chat) => ref.watch(
        chatTerminalsProvider(chat).select((listed) {
          final yours = listed.value
              ?.where((each) => each.address == address)
              .firstOrNull;
          return (ran: !(yours?.running ?? true), endedAt: yours?.endedAt);
        }),
      ),
      _ => (ran: false, endedAt: end?.at),
    };
    final at = endedAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : stampLabelChanges(at, now),
    );
    final ended = (ran || end != null) && terminal is! SignInTerminal
        ? [
            endedWords(at, now),
            if (end?.restarted ?? false) 'as your PC restarted',
          ].join(', ')
        : null;
    // As its agent comes back in a terminal of its own, it goes as it stood.
    final said = useAsItStood(ended, leaving: ended == null);
    return IgnorePointer(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          if (narrow case final narrow?) NarrowNote(shown: narrow),
          Stack(
            alignment: Alignment.topRight,
            children: [
              KeysNote(
                shown: keys && !away && ended == null,
                lines: [_goes, ?giveBack],
              ),
              KeysNote(
                shown: keys && away && ended == null,
                lines: [_takesNone, ?giveBack],
              ),
              KeysNote(shown: ended != null, lines: [?said]),
            ],
          ),
        ],
      ),
    );
  }
}

/// Whether [terminal]'s screen isn't drawn again since a drop, once that has
/// held [onItsWayAfter] (loading.md): what says that it takes no keys then
/// says so, as a shorter one goes unsaid ([LiveScreen.away]).
bool useTerminalAway(WidgetRef ref, TerminalOf terminal) =>
    useOnItsWay(
      ref.watch(liveTerminalProvider(terminal).select((screen) => screen.away))
          ? true
          : null,
    ) ??
    false;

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

/// A muted note at the terminal's top right on what stands of its keys
/// (`.kmute`; terminal.md, n25), its [lines] right-aligned: that they go to
/// it, then how they come back, where something gives them back; with
/// nothing to, as the phone's sheet of your terminals, which has no box
/// (A257), the first alone. It fades in, as the terminal takes the keys, and
/// out as it gives them back, and takes no click.
class KeysNote extends StatelessWidget {
  const KeysNote({super.key, required this.shown, required this.lines});

  final bool shown;
  final List<String> lines;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: shown,
      builder: (context, t, note) =>
          t == 0 ? const SizedBox.shrink() : Opacity(opacity: t, child: note),
      child: FittedBox(
        fit: BoxFit.scaleDown,
        child: Text(
          lines.join('\n'),
          textAlign: TextAlign.right,
          softWrap: false,
          style: TextStyle(fontSize: 11.5, height: 1.5, color: palette.ink3),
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

/// What each key of a real keyboard does in a terminal whose keys are yours
/// (terminal.md, *The message box and the keys*), the same on the desktop
/// and in the phone's view, a window as narrow as a phone or a keyboard
/// attached to one (A627):
/// - Ctrl+C with something selected, ⌘C on the Mac, copies it ([copy]);
/// - Ctrl+` gives the keys back, [giveBack], and never reaches the program,
///   as in VS Code's own terminal;
/// - every key held with Ctrl and Shift, and Ctrl with Tab, Enter or 1 to 4,
///   is the app's, as a key held with Meta, which a terminal has none for;
/// - Ctrl+V, Shift+Insert or ⌘V pastes the clipboard's text, [paste];
/// - any other is pressed, as a terminal sends it ([keyOf]; A356), [press].
///
/// While Ctrl+C asks, [asking], Enter gives your yes and Esc takes it back,
/// [answer] hearing it, and no other reaches the program; and none does
/// while the terminal takes no keys, [takes].
final class TerminalKeyboard {
  const TerminalKeyboard({
    required this.onPhone,
    required this.takes,
    required this.copy,
    required this.giveBack,
    required this.press,
    required this.paste,
    this.asking = false,
    this.answer,
    this.typesInField = false,
  });

  /// Whether the app stands on a phone, which has no Ctrl+/ of its own.
  final bool onPhone;

  /// Whether what you press reaches the program now
  /// ([LiveScreen.takesKeys]).
  final bool Function() takes;

  /// Copies what's selected; false with nothing selected.
  final bool Function() copy;

  final VoidCallback giveBack;
  final void Function(TerminalPress key) press;

  /// Pastes the clipboard's text, as it comes.
  final void Function(Future<String?> text) paste;

  final bool asking;
  final void Function(bool send)? answer;

  /// Whether a field under it types what a key types, Backspace and Enter
  /// too, in the order you typed, an accent joined to its letter
  /// (`KeyboardKeys`): those go on to it.
  final bool typesInField;

  /// Whether [event] is Ctrl+C, ⌘C on the Mac, with something selected,
  /// which it copies.
  bool copies(KeyEvent event) =>
      event is KeyDownEvent &&
      event.logicalKey == LogicalKeyboardKey.keyC &&
      heldAsIn(primaryKey(LogicalKeyboardKey.keyC)) &&
      copy();

  KeyEventResult hears(KeyEvent event) {
    if (event is KeyUpEvent) return KeyEventResult.ignored;
    if (copies(event)) return KeyEventResult.handled;
    final keyboard = HardwareKeyboard.instance;
    if (Keys.terminal.accepts(event, keyboard)) {
      giveBack();
      return KeyEventResult.handled;
    }
    // Ctrl+Tab is the window's, back through the chats opened (A370), as
    // Ctrl+Shift+Tab is, by the rule for Ctrl and Shift below.
    if (Keys.olderChat.accepts(event, keyboard)) return KeyEventResult.ignored;
    // Ctrl+/ is the window's too, Keys (A394), where a program would read it
    // as Ctrl+_: on a desktop alone, as the window binds it.
    if (!onPhone && Keys.showKeys.accepts(event, keyboard)) {
      return KeyEventResult.ignored;
    }
    // A paste goes as the terminal pastes, bracketed once the program asks
    // for it, before what you type after it.
    if (!asking && _pastes(event, keyboard)) {
      paste(Clipboard.getData(Clipboard.kTextPlain).then((data) => data?.text));
      return KeyEventResult.handled;
    }
    // The terminal presses no key with Meta, and one held with it never goes
    // without it.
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
      if (key == _enter) answer?.call(true);
      if (key == _esc) answer?.call(false);
      return KeyEventResult.handled;
    }
    if (key == null) return KeyEventResult.ignored;
    if (!takes()) return KeyEventResult.handled;
    if (typesInField && _typed(key)) return KeyEventResult.ignored;
    press(key);
    return KeyEventResult.handled;
  }

  /// Whether a field types [key] itself: what types a character, and
  /// Backspace and Enter alone.
  static bool _typed(TerminalPress key) =>
      key.text != null && !key.ctrl && !key.alt ||
      key == _enter ||
      key == _backspace;
}

/// The keys of [terminal] (terminal.md, *The message box and the keys*): its
/// [focus], which only [take] lets it have, as a click in it does, so that
/// a drag, which only selects, never takes it ([TakenFocusNode]); and
/// [giveBack], which gives it up. The window going to the background keeps
/// them, what opens over the window only borrows them ([LentKeys]), and it
/// has them again as its chat comes back with it ([useKeysTerminal]).
({FocusNode focus, VoidCallback take, VoidCallback giveBack}) useTerminalKeys(
  WidgetRef ref,
  TerminalOf terminal,
) {
  final focus = useMemoized(() => TakenFocusNode(debugLabel: 'Screen'));
  useEffect(() => focus.dispose, [focus]);
  useKeysTerminal(ref, terminal: terminal, focus: focus);
  return (
    focus: focus,
    take: focus.take,
    giveBack: () {
      if (focus.hasFocus) focus.unfocus();
    },
  );
}

/// A terminal, [terminal], on the chat's ground, edge to edge
/// ([TerminalScreen]), whose lines never wrap. A click in it, [onClick],
/// takes the keys, and then each key goes to it as [TerminalKeyboard] says:
/// [onKey], but Ctrl+`, which gives them back, [onGiveBack], and what pastes
/// the clipboard's text, [onPaste]; a drag only selects. A click with Ctrl
/// held on a link opens it instead. What you select, Ctrl+C copies, the keys
/// yours or not, a wrapped address as one line ([copyTerminalSelection]):
/// it goes to the terminal only with nothing selected (terminal.md, *Ctrl+C
/// copies what you selected*). Its notes stand at its top right
/// ([TerminalNotes]).
///
/// The agent's and yours take each key alike. The agent's asks first on
/// Ctrl+C ([asking]); yours sends it, as a shell is no agent.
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
    LiveScreen screen() => ref.read(liveTerminalProvider(terminal));
    final keyboard = TerminalKeyboard(
      onPhone: onPhone,
      takes: () => screen().takesKeys,
      copy: () => copyTerminalSelection(screen().terminal, selection),
      giveBack: onGiveBack,
      press: onKey,
      paste: onPaste,
      asking: asking,
      answer: onAnswer,
    );

    return Focus(
      focusNode: selected,
      onKeyEvent: (node, event) => keyboard.copies(event)
          ? KeyEventResult.handled
          : KeyEventResult.ignored,
      child: Focus(
        focusNode: focus,
        onKeyEvent: (node, event) => keyboard.hears(event),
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
                terminal: terminal,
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

/// Enter, Esc and Backspace alone: the first two answer Ctrl+C's question.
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

const TerminalPress _backspace = (
  key: xterm.TerminalKey.backspace,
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
