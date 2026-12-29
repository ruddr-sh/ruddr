import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/acts.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/live_terminal.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/head_tab.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../phone/emergency_screen.dart' show PhoneTerminal, TerminalKeysRow;
import 'chat_menu.dart' show chatActionsProvider;
import 'decisions_state.dart';
import 'live_terminal.dart';
import 'on_its_way.dart' show ViewReading, WaitsFor;
import 'on_show.dart' show OnShow;
import 'open_chat.dart' show openChatIdProvider, typeInProvider;
import 'screen_view.dart' show KeyedTerminal, useTerminalKeys;
import 'terminal_links.dart' show copyTerminalSelection;
import 'window_bar.dart' show WindowFrameRegion;
import 'window_keys.dart' show Keys;

// A chat's own terminals (A257; terminal.md, *A chat's own terminals*;
// design page 38 v10, section 5's D and section 7's C): login shells of
// yours in hc, its team's, behind a door in its head. On the desktop they
// open in the side panel, their tabs in its head; on the phone they rise as
// a sheet from the foot. Each is the agent's terminal view, reused, with
// no box of its own: its keys go to it once a click takes them.

/// Chat [ChatId]'s terminals of yours, its team's, as the server lists them
/// (S378): a member's chat lists its coordinator's, each chat's oldest
/// first. One the server refuses fails it, and it stays failed. A terminal
/// you start stands for its place until this lists it ([chatTerminalActs];
/// A519).
final chatTerminalsProvider = StreamProvider.autoDispose
    .family<List<ChatTerminal>, ChatId>(
      (ref, chat) => heldWithActs(
        ref,
        chatTerminalActs,
        ref.watch(backendProvider).watchChatTerminals(chat),
        (listed) => listed,
        (terminal) => terminal.address,
        withList: (_, made, {required heard}) => made,
        whole: true,
      ),
      retry: (_, _) => null,
    );

/// A terminal of yours chat [chat] starts, on its way (A519; [Act.what]):
/// the place [tab] stands for behind its door until the server lists it.
typedef StartingTerminal = ({ChatId chat, String tab});

/// The place of the terminal chat [ChatId] starts, on its way from the press
/// until its list holds it; null with none.
final startingTerminalProvider = Provider.autoDispose.family<String?, ChatId>(
  (ref, chat) => ref.watch(
    actsProvider.select(
      (acts) => [
        for (final act in acts)
          if (act.what case StartingTerminal(
            chat: final of,
            :final tab,
          ) when of == chat)
            tab,
      ].lastOrNull,
    ),
  ),
);

/// Whether chat [ChatId]'s door shows the place of the terminal it starts,
/// whose face stands there: not once you picked another tab meanwhile.
final showsStartingProvider = Provider.autoDispose.family<bool, ChatId>((
  ref,
  chat,
) {
  final starting = ref.watch(startingTerminalProvider(chat));
  return starting != null &&
      ref.watch(
        shownTerminalsProvider.select((shown) => shown[chat] == starting),
      );
});

/// The place a terminal that starts stands for ([StartingTerminal.tab]):
/// each its own, no terminal's address.
String _placeOf(int start) => 'starting:$start';

bool _isPlace(String? tab) => tab?.startsWith('starting:') ?? false;

/// The tab each chat's door showed as the window Reopen replaced left it,
/// by its chat, as it handed it over (A257); none by default.
final startTerminalsProvider = Provider<Map<ChatId, String>>((ref) => const {});

/// The tab each chat's door shows, by its address, as you left it: picked,
/// started from the chat, or the one after a tab you ended; first, as the
/// window Reopen replaced left it.
final shownTerminalsProvider =
    NotifierProvider<ShownTerminals, Map<ChatId, String>>(ShownTerminals.new);

class ShownTerminals extends Notifier<Map<ChatId, String>> {
  @override
  Map<ChatId, String> build() => ref.read(startTerminalsProvider);

  /// Shows the terminal at [address] behind [chat]'s door.
  void show(ChatId chat, String address) {
    if (state[chat] == address) return;
    state = {...state, chat: address};
  }

  var _starts = 0;

  /// Shows the place of a terminal [chat] starts, and gives it with the tab
  /// it takes the place of ([goBack]).
  ({String tab, String? was}) starts(ChatId chat) {
    final was = state[chat];
    final tab = _placeOf(++_starts);
    show(chat, tab);
    return (tab: tab, was: was);
  }

  /// Shows [address] in the place of [tab] behind [chat]'s door, the tab it
  /// left for none, unless you picked another meanwhile. Whether it did.
  bool take(ChatId chat, {required String tab, required String? address}) {
    if (state[chat] != tab) return false;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != chat) key: value,
      chat: ?address,
    };
    return true;
  }
}

/// The terminal chat [ChatId]'s door shows: the one you left showing while
/// it's listed, else the first; null while the chat has none, or while one
/// it starts stands for its place ([showsStartingProvider]), whose terminal,
/// the last listed, shows once it's here.
final shownTerminalProvider = Provider.autoDispose
    .family<ChatTerminal?, ChatId>((ref, chat) {
      final listed =
          ref.watch(chatTerminalsProvider(chat)).value ??
          const <ChatTerminal>[];
      final shown = ref.watch(
        shownTerminalsProvider.select((shown) => shown[chat]),
      );
      if (ref.watch(showsStartingProvider(chat))) return null;
      if (_isPlace(shown)) return listed.lastOrNull;
      return listed.where((each) => each.address == shown).firstOrNull ??
          listed.firstOrNull;
    });

/// The terminal whose view takes the keys as it shows, by its address, as
/// Ctrl+Shift+` and + start one (terminal.md: "opens the panel to it and
/// gives it the keys"), until its view takes them.
final terminalKeysAskProvider = NotifierProvider<TerminalKeysAsk, String?>(
  TerminalKeysAsk.new,
);

class TerminalKeysAsk extends Notifier<String?> {
  @override
  String? build() => null;

  /// Asks the view of the terminal at [address] to take the keys.
  void ask(String address) => state = address;

  /// The view of the terminal at [address] took them.
  void taken(String address) {
    if (state == address) state = null;
  }
}

/// Opens chat [chat] with its door's panel on its terminals, on the one at
/// [address] when given, else on the one it last showed, as a terminal's
/// row in its project's Terminals opens it (A258; terminal.md, p8 A); on
/// the phone, as their sheet over the chat.
void showChatTerminals(WidgetRef ref, ChatId chat, {String? address}) {
  ref.read(openChatIdProvider.notifier).open(chat);
  if (address != null) {
    ref.read(shownTerminalsProvider.notifier).show(chat, address);
  }
  ref.read(sidePanelProvider.notifier).showTerminals(chat);
}

/// The terminal to show behind chat [chat]'s door in place of [terminal],
/// as it ends: the tab after it, else the one before; none for its last.
ChatTerminal? nextTerminal(List<ChatTerminal> listed, ChatTerminal terminal) {
  final at = listed.indexWhere((each) => each.address == terminal.address);
  final left = [
    for (final each in listed)
      if (each.address != terminal.address) each,
  ];
  if (left.isEmpty) return null;
  return at >= 0 && at < left.length ? left[at] : left.last;
}

/// The dot that says a terminal printed while hidden (design page 38's
/// `.tdot`): [size] across, in the accent, fading in as it comes and out as
/// it goes, as a small change of state does (motion.md). Its room stands
/// either way, so nothing beside it moves.
class PrintedDot extends StatelessWidget {
  const PrintedDot({super.key, required this.shown});

  final bool shown;

  static const size = 6.0;

  @override
  Widget build(BuildContext context) => StateFade(
    on: shown,
    builder: (context, t, dot) => Opacity(opacity: t, child: dot),
    child: Container(
      width: size,
      height: size,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: Palette.of(context).accent,
      ),
    ),
  );
}

/// Chat [chat]'s terminals' tabs (design page 38's `.thead`), in the order
/// the server lists them: one for each, named by what runs in it, the one
/// that shows marked, scrolling across when they're more than its width;
/// then + ([Keys.newTerminal]), which starts another and gives it the keys
/// on the desktop; then [trailing] at its end, the panel's Expand and ✕. On
/// the [phone], the tab that shows carries its ×.
class TerminalTabs extends HookConsumerWidget {
  const TerminalTabs({
    super.key,
    required this.chat,
    this.trailing = const [],
    this.phone = false,
  });

  final ChatId chat;
  final List<Widget> trailing;
  final bool phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final now =
        ref.watch(chatTerminalsProvider(chat)).value ?? const <ChatTerminal>[];
    // Its last one ended, what holds them closes.
    final (:listed, :shown) = useAsItStood((
      listed: now,
      shown: ref.watch(shownTerminalProvider(chat))?.address,
    ), leaving: now.isEmpty);
    return Row(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // The tabs take what they need of the room before the head's end,
        // + right after the last.
        Expanded(
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Flexible(
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 2,
                    children: [
                      for (final terminal in listed)
                        _TerminalTab(
                          key: ValueKey(terminal.address),
                          terminal: terminal,
                          current: terminal.address == shown,
                          phone: phone,
                          onShow: () => ref
                              .read(shownTerminalsProvider.notifier)
                              .show(chat, terminal.address),
                          onEnd: () => ref
                              .read(chatActionsProvider)
                              .endTerminal(chat, terminal),
                        ),
                    ],
                  ),
                ),
              ),
              Center(
                child: IconButtonGhost(
                  glyph: Glyphs.plus,
                  label: 'New terminal',
                  keys: phone ? null : Keys.newTerminal,
                  onPressed: () => ref
                      .read(chatActionsProvider)
                      .newTerminal(chat, keys: !phone),
                ),
              ),
            ],
          ),
        ),
        for (final end in trailing) Center(child: end),
      ],
    );
  }
}

/// A terminal's tab (design page 38's `.ttab`): its icon and what runs in
/// it, muted, in ink once it shows, on the accent's line along its foot,
/// gliding there as it comes to show; the dot after it while it printed
/// hidden ([PrintedDot]); and in the dot's place its × while the pointer
/// rests on it, its room kept either way, as a live page's tab's (live/p1
/// A), or on the [phone] while it shows. A click shows it, and a middle
/// click or its × ends it.
class _TerminalTab extends StatelessWidget {
  const _TerminalTab({
    super.key,
    required this.terminal,
    required this.current,
    required this.phone,
    required this.onShow,
    required this.onEnd,
  });

  final ChatTerminal terminal;
  final bool current;
  final bool phone;
  final VoidCallback onShow;
  final VoidCallback onEnd;

  /// How wide a tab stands at the most, its name cut past it.
  static const _most = 220.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return HeadTab(
      current: current,
      onShow: onShow,
      onClose: onEnd,
      builder: (context, t, hovered) {
        // Its × shows in its dot's place while the pointer rests on
        // it, and on the phone while it shows.
        final closes = hovered || (phone && current);
        final ink = Color.lerp(palette.ink3, palette.ink, t)!;
        return Container(
          constraints: const BoxConstraints(maxWidth: _most),
          padding: const EdgeInsets.fromLTRB(10, 0, 4, 0),
          decoration: BoxDecoration(
            border: Border(
              bottom: BorderSide(
                color: palette.accent.withValues(alpha: palette.accent.a * t),
                width: 2,
              ),
            ),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: 7,
            children: [
              Glyph(Glyphs.terminal, size: 14, color: ink),
              Flexible(
                child: Semantics(
                  button: true,
                  selected: current,
                  label: terminal.unseen
                      ? '${terminal.name}, printed while hidden'
                      : terminal.name,
                  excludeSemantics: true,
                  child: Text(
                    terminal.name,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 12.5, color: ink),
                  ),
                ),
              ),
              // The dot and the ×, one in the other's place, so that a
              // tab keeps the room the page draws it in.
              Stack(
                alignment: AlignmentDirectional.centerStart,
                children: [
                  Visibility.maintain(
                    visible: !closes,
                    child: PrintedDot(shown: terminal.unseen),
                  ),
                  Visibility.maintain(
                    visible: closes,
                    child: IconButtonGhost(
                      glyph: Glyphs.x,
                      label: 'End the terminal',
                      firstClickOnly: true,
                      least: true,
                      onPressed: onEnd,
                    ),
                  ),
                ],
              ),
            ],
          ),
        );
      },
    );
  }
}

/// What shows behind chat [chat]'s door to its terminals, the terminal its
/// tab shows as [builder] builds it, in the panel or the phone's sheet: from
/// New terminal's press until that terminal is here, the face, in its place,
/// saying it starts, with no wait before it (A519; loading.md).
class StartingTerminalFace extends ConsumerWidget {
  const StartingTerminalFace({
    super.key,
    required this.chat,
    required this.builder,
  });

  final ChatId chat;
  final WidgetBuilder builder;

  /// What it says.
  static const label = 'Starting a terminal';

  @override
  Widget build(BuildContext context, WidgetRef ref) => WaitsFor(
    wait: ref.watch(showsStartingProvider(chat))
        ? const ViewReading(label)
        : null,
    atOnce: true,
    builder: builder,
  );
}

/// What Terminals shows in the side panel (A257; design page 38, section
/// 5's D): the terminal chat [chat]'s door shows, while [active], the
/// agent's terminal view reused ([KeyedTerminal]) on the panel's ground,
/// edge to edge, sized to its own view, with no box of its own. Its chat's
/// terminals listed as none, their last gone here or on another device,
/// the panel that holds them, [owner]'s, lets them go
/// ([SidePanels.dropTerminals]), shown, warm or left: it closes while it
/// shows them, and keeps what else it shows.
class TerminalsShows extends HookConsumerWidget {
  const TerminalsShows({super.key, required this.chat, required this.owner});

  final ChatId chat;

  /// What the panel that holds it belongs to ([panelOwnerProvider]).
  final Object? owner;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // One it starts is on its way, though none is listed yet.
    final starting = ref.watch(startingTerminalProvider(chat)) != null;
    final none =
        !starting &&
        (ref.watch(
              chatTerminalsProvider(
                chat,
              ).select((listed) => listed.value?.isEmpty),
            ) ??
            false);
    useEffect(() {
      if (!none) return null;
      // After the frame that read it, as a panel can't change while the
      // window builds.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(sidePanelsProvider.notifier).dropTerminals(owner, chat);
      });
      return null;
    }, [none]);
    final shown = ref.watch(shownTerminalProvider(chat));
    // Only while it's on show, its kind the panel's, is its terminal
    // watched, as you looking at it (A280's OnShow).
    if (!OnShow.of(context)) return const SizedBox.shrink();
    return StartingTerminalFace(
      chat: chat,
      builder: (context) => shown == null
          ? const SizedBox.shrink()
          : YourTerminalView(
              key: ValueKey(shown.address),
              terminal: YourTerminal(shown.address, chat: chat),
            ),
    );
  }
}

/// A terminal you type in, on the desktop: a terminal of yours in the side
/// panel, or a subscription's sign-in in Add (S411). A click in it takes
/// the keys, and each press then goes to it as a terminal sends it, a
/// click outside giving them back, but one on the window's own frame, and
/// Ctrl+` giving them back, to its chat's box where it has a chat. One of
/// yours started with the keys asked for takes them as it shows
/// ([terminalKeysAskProvider]).
class YourTerminalView extends HookConsumerWidget {
  const YourTerminalView({super.key, required this.terminal});

  final TerminalOf terminal;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final keys = useTerminalKeys();
    LiveTerminal live() => ref.read(liveTerminalProvider(terminal).notifier);
    final address = switch (terminal) {
      YourTerminal(:final address) => address,
      _ => null,
    };
    final asked = ref.watch(
      terminalKeysAskProvider.select(
        (asked) => address != null && asked == address,
      ),
    );
    useEffect(() {
      if (!asked) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        keys.take();
        ref.read(terminalKeysAskProvider.notifier).taken(address!);
      });
      return null;
    }, [asked]);
    return TapRegion(
      onTapOutside: WindowFrameRegion.elsewhere(keys.giveBack),
      child: KeyedTerminal(
        terminal: terminal,
        focus: keys.focus,
        onClick: keys.take,
        onGiveBack: () {
          keys.giveBack();
          if (terminal.chat case final chat?) {
            ref.read(typeInProvider.notifier).ask(chat);
          }
        },
        onKey: (key) => live().pressKey(key),
        onPaste: (text) => live().paste(text),
      ),
    );
  }
}

/// Chat [chat]'s terminals as the phone's sheet (A257; design page 38,
/// section 7's Open), risen from the foot by its door ([ChatDoor]): its
/// grab, its tabs in its head ([TerminalTabs]), and the terminal its tab
/// shows, the phone's view of it reused ([PhoneTerminal]), sized to the
/// phone, over the keys a phone's keyboard lacks ([TerminalKeysRow]), at
/// its foot as it has no box. A tap in the terminal brings the keyboard
/// up, the sheet standing on it. It goes back down, [onClose], as the
/// side panel's state stops showing them, or its last one goes, as it
/// stood ([useAsItStood]).
class TerminalsSheet extends HookConsumerWidget {
  const TerminalsSheet({super.key, required this.chat, required this.onClose});

  final ChatId chat;
  final VoidCallback onClose;

  /// How much of the screen's height it takes at the most, as the page
  /// draws it on its phone (`.psheet5`).
  static const share = 520 / 915;

  /// How tall its head is (`.psheet5 .thead`).
  static const head = 44.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    ref.listen(
      sidePanelProvider.select((panel) => panel.terminalsShown == chat),
      (_, shows) {
        if (!shows) onClose();
      },
    );
    ref.listen(chatTerminalsProvider(chat), (was, now) {
      if ((was?.value?.isNotEmpty ?? false) && (now.value?.isEmpty ?? false)) {
        onClose();
      }
    });
    final now = ref.watch(shownTerminalProvider(chat));
    final shown = useAsItStood(now, leaving: now == null);
    return Container(
      height: MediaQuery.sizeOf(context).height * share,
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: const BorderRadius.vertical(
          top: Radius.circular(Radii.sheet),
        ),
        boxShadow: palette.shadow2,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetGrab(
            margin: EdgeInsets.only(top: SheetSizes.overGrab, bottom: 4),
          ),
          Container(
            height: head,
            padding: const EdgeInsets.symmetric(horizontal: 8),
            decoration: BoxDecoration(
              border: Border(bottom: BorderSide(color: palette.line)),
            ),
            child: TerminalTabs(chat: chat, phone: true),
          ),
          Expanded(
            child: StartingTerminalFace(
              chat: chat,
              builder: (context) => shown == null
                  ? const SizedBox.shrink()
                  : PhoneYourTerminal(
                      key: ValueKey(shown.address),
                      terminal: YourTerminal(shown.address, chat: chat),
                    ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A terminal you type in, in the phone's sheet: one of yours, or a
/// subscription's sign-in in Add's sheet (S411). The phone's view of it
/// ([PhoneTerminal]), a tap in it bringing the keyboard up, whose keys go
/// to it as you type, over the keys a phone's keyboard lacks. Ctrl+C goes
/// to it at once, as it's never an agent, or copies what you selected.
class PhoneYourTerminal extends HookConsumerWidget {
  const PhoneYourTerminal({super.key, required this.terminal});

  final TerminalOf terminal;

  /// The room above the keys, and under them over the screen's foot.
  static const _keysTop = 8.0;
  static const _keysFoot = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    LiveTerminal live() => ref.read(liveTerminalProvider(terminal).notifier);
    final typing = useFocusNode(debugLabel: 'Terminal keyboard');
    final selection = useTerminalController();
    // The terminal and its keys: a tap on either keeps the input there.
    final keysGroup = useMemoized(Object.new);
    void press(String key) {
      if (key == 'ctrl+c' &&
          copyTerminalSelection(
            ref.read(liveTerminalProvider(terminal)).terminal,
            selection,
          )) {
        return;
      }
      live().press(key);
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: TapRegion(
            groupId: keysGroup,
            onTapOutside: (_) {
              if (typing.hasFocus) typing.unfocus();
            },
            child: PhoneTerminal(
              terminal: terminal,
              selection: selection,
              typing: typing,
              waiting: false,
              onKey: press,
              // No box gives the keys back: the keyboard going down does.
              giveBack: null,
            ),
          ),
        ),
        TapRegion(
          groupId: keysGroup,
          child: Padding(
            padding: EdgeInsets.fromLTRB(
              10,
              _keysTop,
              10,
              _keysFoot + MediaQuery.paddingOf(context).bottom,
            ),
            child: TerminalKeysRow(onKey: press),
          ),
        ),
      ],
    );
  }
}
