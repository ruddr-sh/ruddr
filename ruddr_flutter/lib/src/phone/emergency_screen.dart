import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../shell/live_terminal.dart';
import '../shell/screen_view.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/least_height.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'app_bar.dart';

/// An agent's screen pushed over its chat (the shell page's phone,
/// Emergency; shell.md, *The agent's live terminal*), from Open screen on
/// its card or Terminal in its menu: the same live terminal as the
/// desktop's screen view ([TerminalScreen]), unwrapped so the agent's
/// layout holds. It opens watching only, with Take the keys at its foot;
/// once you take them, the keys a phone's keyboard lacks open in over where
/// you type to the agent, one press per tap, and what you type goes in with
/// Enter. Ctrl+C asks first, in place of where you type, and the other
/// keys, the keyboard's included, wait for your answer. It stands on the
/// keyboard when one is up, and over one that leaves little room it gives
/// way from the top, as the desktop's screen view does: the terminal
/// first, then its app bar, keeping the keys and where you type whole above
/// the keyboard.
class EmergencyScreen extends HookConsumerWidget {
  const EmergencyScreen({super.key, required this.chat});

  final Chat chat;

  /// How tall it is at the least: its app bar, the keys and where you type,
  /// with the room between them and under it, the screen's text then having
  /// none.
  static const least =
      PhoneAppBar.height + _gap + _Keys.height + _gap + _typeHeight + _foot;

  /// The type size of the app bar's first line (`.ab-t b`).
  static const _titleSize = 16.0;

  /// How tall where you type and its Send are, as the page draws them.
  static const _typeHeight = 40.0;

  /// The room between the screen, the keys and where you type (the view's
  /// grid gap).
  static const _gap = 12.0;

  /// The room under where you type.
  static const _foot = 10.0;

  /// How the keys show while they wait: as what has nothing to do
  /// (`.btn.off`).
  static const _waiting = .45;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final taken = ref.watch(screenKeysTakenProvider);
    final typing = useScreenTyping(ref, chat.id);
    final keys = ref.read(screenKeysProvider(chat.id).notifier);
    final asking = useState(false);

    void press(String key) {
      if (key == 'ctrl+c') {
        asking.value = true;
      } else {
        keys.press(key);
      }
    }

    void answered(bool yes) {
      asking.value = false;
      if (yes) keys.press('ctrl+c');
    }

    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final screen = Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          PhoneAppBar(
            onBack: () => Navigator.of(context).maybePop(),
            title: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  '${ref.watch(agentProvider(chat.kind)).name} · screen',
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    fontSize: _titleSize,
                    fontWeight: FontWeight.w600,
                    height: 1.25,
                  ),
                ),
                Text(
                  [chat.name, chat.project, ?chat.word].join(' · '),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    height: 1.25,
                    color: palette.ink3,
                  ),
                ),
              ],
            ),
          ),
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(12, 0, 12, _foot),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(child: _Terminal(chat: chat.id)),
                  const SizedBox(height: _gap),
                  // Taking the keys opens them in over where you type, as
                  // the terminal gives them room.
                  Fold(
                    child: taken
                        ? Padding(
                            padding: const EdgeInsets.only(bottom: _gap),
                            // The keys wait while Ctrl+C asks.
                            child: StateFade(
                              on: asking.value,
                              builder: (context, t, grid) => Opacity(
                                opacity: 1 - (1 - _waiting) * t,
                                child: IgnorePointer(
                                  ignoring: asking.value,
                                  child: grid,
                                ),
                              ),
                              child: _Keys(
                                onKey: press,
                                enabled: !asking.value,
                              ),
                            ),
                          )
                        : null,
                  ),
                  SizedBox(
                    height: _typeHeight,
                    child: KeysTakenFade(
                      taken: taken,
                      watching: Align(
                        alignment: Alignment.centerLeft,
                        child: Button(
                          label: 'Take the keys',
                          tall: true,
                          onPressed: ref
                              .read(screenKeysTakenProvider.notifier)
                              .take,
                        ),
                      ),
                      // Ctrl+C's question takes the place where you type,
                      // which keeps what you typed under it, and the
                      // keyboard, which types nothing and sends nothing
                      // until you answer.
                      typing: StateFade(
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
                                    height: _typeHeight,
                                    waiting: asking.value,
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
                                    onAnswer: answered,
                                    height: _typeHeight,
                                  ),
                                ),
                              ),
                          ],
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
    // Over a keyboard that leaves it less room than that, it keeps its least
    // above the keyboard, and its top goes out of sight.
    return LeastHeight(least: least + keyboard, child: screen);
  }
}

/// The agent's live terminal on its ground (app.css's `.screen`, 11 px on
/// the phone; [TerminalScreen]): its lines never wrap, so the agent's
/// layout holds, and it scrolls both ways. It takes no taps: the keys and
/// where you type are the phone's.
class _Terminal extends StatelessWidget {
  const _Terminal({required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      clipBehavior: Clip.hardEdge,
      decoration: BoxDecoration(
        color: palette.screenBg,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: TerminalScreen(
        chat: chat,
        fontSize: 11,
        padding: const EdgeInsets.all(12),
      ),
    );
  }
}

/// The keys a phone's keyboard lacks (app.css's `.keygrid`): Esc, Tab and
/// Ctrl+C over Enter, and beside them the arrows in the PC's inverted T. Each
/// tap presses its key once.
class _Keys extends StatelessWidget {
  const _Keys({required this.onKey, required this.enabled});

  /// Presses the key a tap names: `esc`, `tab`, `ctrl+c`, `enter`, `up`,
  /// `left`, `down` or `right`.
  final void Function(String key) onKey;

  /// Whether a tap presses a key, which it doesn't while Ctrl+C asks.
  final bool enabled;

  /// How tall the keys are: two rows of them, a gap apart.
  static const height = _Key.height + _gap + _Key.height;

  /// The room between keys.
  static const _gap = 8.0;

  /// An arrow's width, and the empty places beside ↑.
  static const _arrow = 48.0;

  /// The room between the keys on the left and the arrows: two gaps around
  /// a 4 px column.
  static const _apart = _gap + 4 + _gap;

  @override
  Widget build(BuildContext context) {
    Widget key(String label, String press, {bool hot = false}) => _Key(
      label: label,
      name: label,
      hot: hot,
      onTap: enabled ? () => onKey(press) : null,
    );
    Widget arrow(String label, String press, String name) => SizedBox(
      width: _arrow,
      child: _Key(
        label: label,
        name: name,
        arrow: true,
        onTap: enabled ? () => onKey(press) : null,
      ),
    );
    const gap = SizedBox(width: _gap);
    const empty = SizedBox(width: _arrow);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: key('Esc', 'esc')),
            gap,
            Expanded(child: key('Tab', 'tab')),
            gap,
            Expanded(child: key('Ctrl+C', 'ctrl+c', hot: true)),
            const SizedBox(width: _apart),
            empty,
            gap,
            arrow('↑', 'up', 'Up'),
            gap,
            empty,
          ],
        ),
        const SizedBox(height: _gap),
        Row(
          children: [
            Expanded(child: key('Enter', 'enter')),
            const SizedBox(width: _apart),
            arrow('←', 'left', 'Left'),
            gap,
            arrow('↓', 'down', 'Down'),
            gap,
            arrow('→', 'right', 'Right'),
          ],
        ),
      ],
    );
  }
}

/// A key (app.css's `.key`): its label in mono on the raised ground, over
/// an edge 2 px deep at its foot, into which it sinks a pixel while pressed.
/// Ctrl+C's is hot, in the negative's ink, and an arrow's label is larger.
class _Key extends StatefulWidget {
  const _Key({
    required this.label,
    required this.name,
    required this.onTap,
    this.hot = false,
    this.arrow = false,
  });

  final String label;

  /// What it presses, for screen readers: an arrow's direction.
  final String name;

  /// What a tap does, or null while the key waits.
  final VoidCallback? onTap;

  final bool hot;
  final bool arrow;

  /// How tall a key is, its edge included.
  static const height = 44.0;

  @override
  State<_Key> createState() => _KeyState();
}

class _KeyState extends State<_Key> {
  var _down = false;

  /// How deep the key's edge is, at rest.
  static const _edge = 2.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final enabled = widget.onTap != null;
    return TouchTarget(
      child: Semantics(
        button: true,
        enabled: enabled,
        label: widget.name,
        excludeSemantics: true,
        child: GestureDetector(
          onTapDown: enabled ? (_) => setState(() => _down = true) : null,
          onTapUp: (_) => setState(() => _down = false),
          onTapCancel: () => setState(() => _down = false),
          onTap: widget.onTap,
          child: StateFade(
            on: _down,
            builder: (context, t, label) => Transform.translate(
              offset: Offset(0, t),
              child: Container(
                height: _Key.height,
                decoration: BoxDecoration(
                  color: palette.line2,
                  borderRadius: BorderRadius.circular(8),
                ),
                padding: EdgeInsets.only(bottom: _edge - t),
                child: Container(
                  alignment: Alignment.center,
                  padding: const EdgeInsets.symmetric(horizontal: 6),
                  decoration: BoxDecoration(
                    color: palette.hoverRaised,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: label,
                ),
              ),
            ),
            child: Text(
              widget.label,
              maxLines: 1,
              softWrap: false,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: widget.arrow ? 16 : 12.5,
                fontWeight: FontWeight.w500,
                height: 1,
                color: widget.hot ? palette.negative : palette.ink,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
