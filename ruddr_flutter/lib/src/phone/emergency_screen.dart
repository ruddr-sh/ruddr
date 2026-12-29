import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:xterm2/xterm.dart' as xterm;

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart' show AgentTerminal, TerminalOf;
import '../shell/chat_composer.dart';
import '../shell/composer.dart';
import '../shell/live_terminal.dart';
import '../shell/screen_view.dart';
import '../shell/terminal_links.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/least_height.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'app_bar.dart';
import 'phone_page.dart' show PhoneRoute;

/// An agent's screen pushed over its chat (the shell page's phone,
/// Emergency; terminal.md, *On the phone*), from Open screen on its card or
/// Terminal in its menu: the same live terminal as the desktop's screen view
/// ([TerminalScreen]), edge to edge and sized to the phone, over the keys
/// a phone's keyboard lacks, one press per tap, and the chat's own box
/// ([ChatComposer]), with what's staged on its top edge, under the keys
/// ([StagedOver]). A tap in the terminal brings the keyboard up, whose
/// keys then go to the agent as you type, until a tap in the box, or
/// anywhere else, gives the input back. Ctrl+C asks first, in the box's
/// place, and the other keys, the keyboard's included, wait for your
/// answer. It stands on the keyboard when one is up, and over one that
/// leaves little room it gives way from the top, as the desktop's screen
/// view does: the terminal first, then its app bar, keeping the keys and
/// the box whole above the keyboard.
class EmergencyScreen extends HookConsumerWidget {
  const EmergencyScreen({super.key, required this.known, required this.chat});

  /// What its chat is known by, as its chat's screen is, and so its box's
  /// draft.
  final Object? known;

  final Chat chat;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  /// The room above the keys (`.ph-keys`), and between them and the box
  /// (`.ph-view .composer`).
  static const _keysTop = 8.0;
  static const _boxTop = 8.0;

  /// How the keys show while they wait: as what has nothing to do
  /// (`.btn.off`).
  static const _waiting = .45;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final terminal = AgentTerminal(chat.id);
    LiveTerminal live() => ref.read(liveTerminalProvider(terminal).notifier);
    final asking = useState(false);
    // Where the phone's keyboard types into the terminal, no one seeing it:
    // its focus is the keys being yours.
    final typing = useFocusNode(debugLabel: 'Screen keyboard');
    // The terminal, the keys and Ctrl+C's question: a tap on any of them
    // keeps the input where it is.
    final keysGroup = useMemoized(Object.new);

    // What you select in the terminal, which its Ctrl+C copies.
    final selection = useTerminalController();

    void press(String key) {
      if (key == 'ctrl+c') {
        // With something selected, it copies that, as on the desktop.
        if (!copyTerminalSelection(
          ref.read(liveTerminalProvider(terminal)).terminal,
          selection,
        )) {
          asking.value = true;
        }
      } else {
        live().press(key);
      }
    }

    void answered(bool yes) {
      asking.value = false;
      if (yes) live().press('ctrl+c');
    }

    // What's staged waits on the box's top edge, in room the screen keeps
    // for it as it opens and folds.
    final stagedRoom = useStagedRoom(context, ref, chat.id);
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final margin = Sizes.of(context).composerMargin;
    final larger = TextSize.larger(context);
    // How tall it is at the least: its app bar, the keys and the box, with
    // the room between them and what's staged on the box's edge, the
    // screen's text then having none.
    final least =
        PhoneAppBar.heightOf(context) +
        _keysTop +
        TerminalKeysRow.heightOf(context) +
        _boxTop +
        stagedRoom +
        Composer.least(context);
    final screen = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhoneAppBar(
            onBack: () => PhoneRoute.of(context).back(),
            title: ScreenHeadLines(
              title: ScreenHeading(
                child: Text(
                  '${ref.watch(agentProvider(chat.kind)).name} · terminal',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: _titleSize,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
              ),
              under: Text(
                screenLineOf(chat),
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  height: 1.25,
                  color: palette.ink3,
                ),
              ),
            ),
          ),
          // The keys and the box stand at the foot, as tall as they need up
          // to all the room, and the terminal takes the rest, as a chat's
          // thread does over its composer.
          Expanded(
            child: CustomMultiChildLayout(
              delegate: ComposerUnder(),
              children: [
                LayoutId(
                  id: ComposerPart.above,
                  child: TapRegion(
                    groupId: keysGroup,
                    onTapOutside: (_) {
                      if (typing.hasFocus) typing.unfocus();
                    },
                    child: PhoneTerminal(
                      terminal: terminal,
                      selection: selection,
                      typing: typing,
                      waiting: asking.value,
                      onKey: press,
                    ),
                  ),
                ),
                LayoutId(
                  id: ComposerPart.composer,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      TapRegion(
                        groupId: keysGroup,
                        child: Padding(
                          padding: const EdgeInsets.fromLTRB(
                            10,
                            _keysTop,
                            10,
                            0,
                          ),
                          // The keys wait while Ctrl+C asks, out of sight
                          // where its question takes their room (A497).
                          child: StateFade(
                            on: asking.value,
                            builder: (context, t, row) => Opacity(
                              opacity: 1 - (1 - (larger ? 0 : _waiting)) * t,
                              child: IgnorePointer(
                                ignoring: asking.value,
                                child: row,
                              ),
                            ),
                            child: TerminalKeysRow(
                              onKey: press,
                              enabled: !asking.value,
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(height: _boxTop),
                      // The box grows only into the room the terminal can
                      // give it, and keeps its least over a keyboard that
                      // leaves little, as under a chat's thread.
                      Flexible(
                        child: LeastHeight(
                          least: Composer.least(context),
                          // Ctrl+C's question takes the box's place, the box
                          // keeping what you wrote under it.
                          child: StateFade(
                            on: asking.value,
                            builder: (context, t, box) => Stack(
                              children: [
                                Visibility(
                                  visible: t < 1,
                                  maintainState: true,
                                  maintainAnimation: true,
                                  maintainSize: true,
                                  child: Opacity(
                                    opacity: 1 - t,
                                    child: IgnorePointer(
                                      ignoring: asking.value,
                                      child: box,
                                    ),
                                  ),
                                ),
                                if (asking.value || t > 0)
                                  Positioned.fill(
                                    child: Opacity(
                                      opacity: t,
                                      child: IgnorePointer(
                                        ignoring: !asking.value,
                                        child: TapRegion(
                                          groupId: keysGroup,
                                          child: Padding(
                                            padding: EdgeInsets.only(
                                              bottom: margin.bottom,
                                            ),
                                            // Taller than the box with the
                                            // phone's text larger, it stands
                                            // up over the keys' room.
                                            child: OverflowBox(
                                              alignment: Alignment.bottomCenter,
                                              minWidth: 0,
                                              minHeight: 0,
                                              maxHeight: larger
                                                  ? double.infinity
                                                  : null,
                                              child: ComposerColumn(
                                                child: AskCtrlCBox(
                                                  onAnswer: answered,
                                                ),
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                              ],
                            ),
                            // What's staged waits on the box's top edge,
                            // lifting the keys as it comes.
                            child: StagedOver(
                              chat: chat.id,
                              room: stagedRoom,
                              child: ChatComposer(known: known, chat: chat.id),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
    // Over a keyboard that leaves it less room than that, it keeps its least
    // above the keyboard, and its top goes out of sight; what's staged and
    // the box stay whole, the room under the box giving way before they do.
    return LeastHeight(
      least: least + keyboard,
      keeps: stagedRoom + Composer.least(context) + keyboard,
      under: Sizes.of(context).composerMargin.bottom,
      child: screen,
    );
  }
}

/// A terminal, [terminal], an agent's or one of yours, on the chat's
/// ground, edge to edge, 11 px on the phone (the page's `.ph-tw .tw`;
/// [TerminalScreen]): its lines never wrap, so its program's layout holds.
/// A tap in it brings the keyboard up on [typing], whose keys go to it,
/// [onKey], as you type, the keys note at its top right meanwhile, under
/// the narrow line while the terminal is narrow, saying how they come
/// back, [giveBack], where its box gives them back; a tap on a link opens it
/// instead (terminal.md, *On the phone*), and a drag only scrolls.
class PhoneTerminal extends HookConsumerWidget {
  const PhoneTerminal({
    super.key,
    required this.terminal,
    required this.selection,
    required this.typing,
    required this.waiting,
    required this.onKey,
    this.giveBack = 'Tap the box to give the input back.',
  });

  final TerminalOf terminal;

  /// What you select in it ([TerminalScreen.controller]).
  final xterm.TerminalController selection;

  final FocusNode typing;

  /// Whether the keys wait for Ctrl+C's answer, which the keyboard's then
  /// do too.
  final bool waiting;

  final void Function(String key) onKey;

  /// How the keys come back, as the keys note's second line says it; none
  /// where nothing but the keyboard takes them, as the sheet of your
  /// terminals, which has no box (A257).
  final String? giveBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final yours = useListenable(typing).hasFocus;
    final narrow = ref.watch(
      liveTerminalProvider(terminal).select((screen) => screen.narrow),
    );
    final field = useMemoized(GlobalKey<EditableTextState>.new);
    return Stack(
      fit: StackFit.expand,
      children: [
        TerminalScreen(
          terminal: terminal,
          fontSize: 11,
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
          controller: selection,
          // The keyboard comes up, again when it was put away.
          onClick: () => field.currentState?.requestKeyboard(),
        ),
        Positioned(
          top: 8,
          left: 8,
          right: 8,
          child: TerminalNotes(narrow: narrow, keys: yours, giveBack: giveBack),
        ),
        Positioned(
          left: 0,
          top: 0,
          width: 1,
          height: 1,
          child: KeyboardKeys(
            field: field,
            focus: typing,
            waiting: waiting,
            onKey: onKey,
          ),
        ),
      ],
    );
  }
}

/// Where the phone's keyboard types into the agent's terminal, which no
/// one sees: each character goes as typed, whatever it is, and backspace
/// and Enter as keys, with no suggestion nor correction between
/// (terminal.md, *On the phone*). While the keys [waiting] for Ctrl+C's answer, what it types
/// goes nowhere, and the keyboard stays up.
class KeyboardKeys extends HookWidget {
  const KeyboardKeys({
    super.key,
    required this.field,
    required this.focus,
    required this.waiting,
    required this.onKey,
  });

  final GlobalKey<EditableTextState> field;
  final FocusNode focus;
  final bool waiting;
  final void Function(String key) onKey;

  /// What it holds between keys, the caret at its end: room for backspace
  /// to take from.
  static const _rest = TextEditingValue(
    text: '  ',
    selection: TextSelection.collapsed(offset: 2),
  );

  @override
  Widget build(BuildContext context) {
    final controller = useMemoized(
      () => TextEditingController.fromValue(_rest),
    );
    useEffect(() => controller.dispose, [controller]);
    final latest = useRef((waiting: waiting, onKey: onKey));
    latest.value = (waiting: waiting, onKey: onKey);
    useEffect(() {
      void typed() {
        final value = controller.value;
        // A word the keyboard still composes goes once it's done.
        if (value == _rest || value.composing.isValid) return;
        final (:waiting, :onKey) = latest.value;
        if (!waiting) {
          final text = value.text;
          final rest = _rest.text;
          var start = 0;
          while (start < text.length &&
              start < rest.length &&
              text[start] == rest[start]) {
            start++;
          }
          var end = 0;
          while (end < text.length - start &&
              end < rest.length - start &&
              text[text.length - 1 - end] == rest[rest.length - 1 - end]) {
            end++;
          }
          for (var taken = rest.length - start - end; taken > 0; taken--) {
            onKey('backspace');
          }
          for (final character
              in text.substring(start, text.length - end).characters) {
            if (character == '\n') {
              onKey('enter');
            } else if (character.runes.every((rune) => rune >= 0x20)) {
              onKey(character);
            }
          }
        }
        controller.value = _rest;
      }

      controller.addListener(typed);
      return () => controller.removeListener(typed);
    }, [controller]);
    final palette = Palette.of(context);
    return IgnorePointer(
      child: ExcludeSemantics(
        child: Opacity(
          opacity: 0,
          child: EditableText(
            key: field,
            controller: controller,
            focusNode: focus,
            selectionWidthStyle: BoxWidthStyle.tight,
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
            cursorColor: palette.ink,
            backgroundCursorColor: palette.ink3,
            autocorrect: false,
            enableSuggestions: false,
            enableIMEPersonalizedLearning: false,
            enableInteractiveSelection: false,
            smartDashesType: SmartDashesType.disabled,
            smartQuotesType: SmartQuotesType.disabled,
            keyboardType: TextInputType.visiblePassword,
            textInputAction: TextInputAction.done,
            // Enter, the keyboard's action key, goes as a key, and the
            // keyboard stays up for the next.
            onSubmitted: (_) {
              if (!latest.value.waiting) latest.value.onKey('enter');
            },
            onEditingComplete: () {},
            // Only a tap in the box, or outside the terminal and its keys,
            // takes the keyboard from it.
            onTapOutside: (_) {},
          ),
        ),
      ),
    );
  }
}

/// The keys a phone's keyboard lacks, in a row as wide as the phone, each
/// in an equal column (`.ph-keys`; n7, n19): Esc, Tab, the arrows, Ctrl+C
/// and Enter. Each tap presses its key once.
class TerminalKeysRow extends StatelessWidget {
  const TerminalKeysRow({super.key, required this.onKey, this.enabled = true});

  /// Presses the key a tap names: `esc`, `tab`, `up`, `down`, `left`,
  /// `right`, `ctrl+c` or `enter`.
  final void Function(String key) onKey;

  /// Whether a tap presses a key, which it doesn't while Ctrl+C asks.
  final bool enabled;

  /// How tall the row is under [context].
  static double heightOf(BuildContext context) => _Key.heightOf(context);

  /// The room between keys.
  static const _gap = 6.0;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, String name, String press) => Expanded(
      child: _Key(
        label: label,
        name: name,
        onTap: enabled ? () => onKey(press) : null,
      ),
    );
    const gap = SizedBox(width: _gap);
    return Row(
      children: [
        key('Esc', 'Esc', 'esc'),
        gap,
        key('Tab', 'Tab', 'tab'),
        gap,
        key('↑', 'Up', 'up'),
        gap,
        key('↓', 'Down', 'down'),
        gap,
        key('←', 'Left', 'left'),
        gap,
        key('→', 'Right', 'right'),
        gap,
        key('^C', 'Ctrl+C', 'ctrl+c'),
        gap,
        key('⏎', 'Enter', 'enter'),
      ],
    );
  }
}

/// A key (`.ph-keys span`): its label in mono on the surface, which darkens
/// while pressed.
class _Key extends StatefulWidget {
  const _Key({required this.label, required this.name, required this.onTap});

  final String label;

  /// What it presses, for screen readers: Ctrl+C, Enter, an arrow's
  /// direction.
  final String name;

  /// What a tap does, or null while the key waits.
  final VoidCallback? onTap;

  /// How big its label is.
  static const _size = 12.5;

  /// How tall a key is under [context]: 32, or as tall as its label needs
  /// where the phone's text is larger ([TextSize]).
  static double heightOf(BuildContext context) =>
      TextSize.box(context, 32, fontSize: _size, height: 1);

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  var _down = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = widget.onTap != null;
    final height = _Key.heightOf(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.name,
        onTap: widget.onTap,
        excludeSemantics: true,
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: StateFade(
            on: _down,
            builder: (context, t, label) => Container(
              height: height,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Color.lerp(palette.surface, palette.hoverRaised, t),
                borderRadius: BorderRadius.circular(Radii.control(height)),
              ),
              child: label,
            ),
            // An eighth of the row holds its label a little smaller where
            // the phone's text is large.
            child: FittedBox(
              fit: BoxFit.scaleDown,
              child: Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.clip,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: _Key._size,
                  fontWeight: FontWeight.w500,
                  height: 1,
                  color: palette.ink2,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
