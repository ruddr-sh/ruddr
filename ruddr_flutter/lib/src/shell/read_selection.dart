import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../model/quoted_words.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../widgets/floating.dart';
import '../widgets/glyph.dart';
import '../widgets/own_menu.dart';
import '../widgets/popover.dart' show MenuDivider, MenuItem, MenuPanel;
import '../widgets/primary_key.dart';
import '../widgets/selection_lines.dart';
import 'decisions_state.dart' show sidePanelProvider;
import 'open_chat.dart';
import 'search_engine.dart';

/// [child], what you read, its words selectable throughout (the owner,
/// 2026-11-15, L144; chat.md, *Every message's text is selectable*): by a
/// drag or a double click on the desktop, a long press on the phone, with
/// the platform's own handles, in the page's selection (`--accent-soft`).
///
/// Its menu on the desktop is the app's own (design page 73's `.sm`): Copy,
/// with its key, Search, the results a live page of [chat], else of the
/// chat open (live.md, *A new page*), and, for words in one of a chat's
/// messages (`QuotableWords`), a line, then Start a thread, which opens a
/// new thread's card on them in its Threads (docs.md, *A note on words*).
/// It grows from its corner at the pointer, as a menu does (motion.md). The
/// phone keeps the platform's toolbar, in a window of any size, with the
/// app's own actions alone (docs.md, *In a chat*; [ownMenuItems]): Start a
/// thread first for the same words, which opens the same new thread's card
/// in the phone's Threads, then Copy and Select all, then Search. A
/// desktop's window made as narrow as the phone's keeps the platform's
/// toolbar too, Search beside Copy and Start a thread last.
///
/// A row, a chip or a button in it keeps its press and its words out of a
/// selection (`Unselected`).
class ReadSelection extends HookConsumerWidget {
  const ReadSelection({super.key, this.chat, required this.child});

  /// The chat whose live page Search's results open as, when not the chat
  /// open.
  final ChatId? chat;

  final Widget child;

  /// The chat's messages under the [ReadSelection] around [context] whose
  /// words a selection can start a thread on; null outside one.
  static Set<QuotableMessage>? quotablesOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Quotables>()?.messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The words selected in it, which Search beside Copy searches (L119).
    final selected = useRef('');
    final messages = useMemoized(() => <QuotableMessage>{});
    // The phone's toolbar on the phone, whatever its window's size (A372),
    // and in a desktop's window made narrow.
    final onPhone = ref.watch(onPhoneProvider);
    final toolbar = onPhone || FormFactor.of(context) == FormFactor.phone;
    // The desktop's menu, which stands in the overlay from here rather than
    // in the selection's toolbar, so that it folds back as the toolbar goes
    // at once (motion.md): the toolbar only says where it opened and what it
    // holds, and when it goes ([_MenuAsked]).
    final grows = useAnimationController(duration: Motion.of(context).short);
    grows.duration = Motion.of(context).short;
    final growing = useMemoized(() => Motion.curved(grows), [grows]);
    final portal = useMemoized(OverlayPortalController.new);
    final shown = useState<({Offset at, List<Widget> items})?>(null);
    final asked = useRef<Object?>(null);
    final going = useState(false);
    useEffect(() {
      void gone(AnimationStatus status) {
        if (status == AnimationStatus.dismissed) portal.hide();
      }

      grows.addStatusListener(gone);
      return () {
        grows.removeStatusListener(gone);
        growing.dispose();
      };
    }, [grows, growing]);
    final host = useMemoized(
      () => _MenuHost(
        // Nothing once the region itself went, its toolbar with it.
        open: (by, at, items) {
          if (!context.mounted) return;
          asked.value = by;
          grows
            ..stop()
            ..value = 0;
          shown.value = (at: at, items: items);
          going.value = false;
          portal.show();
          grows.forward();
        },
        update: (by, items) {
          if (!context.mounted || asked.value != by) return;
          if (shown.value case (:final at, items: _)) {
            shown.value = (at: at, items: items);
          }
        },
        close: (by) {
          if (!context.mounted || asked.value != by) return;
          asked.value = null;
          going.value = true;
          grows.reverse();
        },
      ),
    );
    void search(SelectableRegionState area) {
      area.hideToolbar();
      searchSelected(
        ref,
        selected.value,
        chat: chat ?? ref.read(openChatProvider)?.id,
      );
    }

    final area = _Quotables(
      messages: messages,
      child: DefaultSelectionStyle.merge(
        selectionColor: Palette.of(context).accentSoft,
        child: SelectionArea(
          onSelectionChanged: (content) =>
              selected.value = content?.plainText ?? '',
          contextMenuBuilder: (context, area) {
            final words = quotedIn(messages, selected.value);
            void startThread(
              ({ChatId chat, String item, QuotedWords words}) on,
            ) {
              area
                ..hideToolbar()
                ..clearSelection();
              ref
                  .read(sidePanelProvider.notifier)
                  .replyInThread(on.chat, on.item, words: on.words);
            }

            if (toolbar) {
              final thread = words == null
                  ? null
                  : ContextMenuButtonItem(
                      label: 'Start a thread',
                      onPressed: () => startThread(words),
                    );
              return AdaptiveTextSelectionToolbar.buttonItems(
                anchors: area.contextMenuAnchors,
                buttonItems: onPhone
                    ? ownMenuItems(
                        area.contextMenuButtonItems,
                        first: [?thread],
                        last: [
                          ?searchItem(
                            selected: selected.value,
                            onSearch: () => search(area),
                          ),
                        ],
                      )
                    : [
                        ...withSearch(
                          area.contextMenuButtonItems,
                          selected: selected.value,
                          onSearch: () => search(area),
                        ),
                        ?thread,
                      ],
              );
            }
            final copy = area.contextMenuButtonItems
                .where((item) => item.type == ContextMenuButtonType.copy)
                .firstOrNull;
            return _MenuAsked(
              host: host,
              at: area.contextMenuAnchors.primaryAnchor,
              items: [
                MenuItem(
                  label: 'Copy',
                  glyph: Glyphs.copy,
                  keys: primaryKey(LogicalKeyboardKey.keyC),
                  onTap: copy?.onPressed,
                ),
                if (selected.value.trim().isNotEmpty)
                  MenuItem(
                    label: 'Search',
                    glyph: Glyphs.search,
                    onTap: () => search(area),
                  ),
                if (words != null) ...[
                  const MenuDivider(),
                  MenuItem(
                    label: 'Start a thread',
                    glyph: Glyphs.thread,
                    onTap: () => startThread(words),
                  ),
                ],
              ],
            );
          },
          child: child,
        ),
      ),
    );
    return OverlayPortal(
      controller: portal,
      overlayChildBuilder: (context) => switch (shown.value) {
        (:final at, :final items) => SelectionMenu(
          at: at,
          growth: growing,
          going: going.value,
          children: items,
        ),
        null => const SizedBox.shrink(),
      },
      child: area,
    );
  }
}

/// What the selection's toolbar tells its [ReadSelection]'s menu, each by
/// the [_MenuAsked] that asked: that it opened at a place, with its items;
/// its items as they're built again; and that it went.
class _MenuHost {
  const _MenuHost({
    required this.open,
    required this.update,
    required this.close,
  });

  final void Function(Object by, Offset at, List<Widget> items) open;
  final void Function(Object by, List<Widget> items) update;
  final void Function(Object by) close;
}

/// What the selection's toolbar holds on the desktop: nothing it draws, but
/// what tells [host] the menu it asks for, where it opened, [at], and its
/// [items], from the frame it comes in, and that it went, from the frame it
/// goes in, as the toolbar comes and goes at once. A toolbar that went
/// after another came closes nothing.
class _MenuAsked extends StatefulWidget {
  const _MenuAsked({required this.host, required this.at, required this.items});

  final _MenuHost host;
  final Offset at;
  final List<Widget> items;

  @override
  State<_MenuAsked> createState() => _MenuAskedState();
}

class _MenuAskedState extends State<_MenuAsked> {
  /// What it asks by: itself, as a toolbar once shown.
  final _by = Object();

  @override
  void initState() {
    super.initState();
    // Where it opened is where the pointer was as it opened, which the
    // selection's anchors say once.
    final at = widget.at;
    _then(() => widget.host.open(_by, at, widget.items));
  }

  @override
  void didUpdateWidget(_MenuAsked old) {
    super.didUpdateWidget(old);
    _then(() => widget.host.update(_by, widget.items));
  }

  @override
  void dispose() {
    final host = widget.host;
    _then(() => host.close(_by));
    super.dispose();
  }

  /// Does [what] once the frame it's asked in is done: nothing else may
  /// build while the toolbar does, or as it goes.
  void _then(VoidCallback what) =>
      SchedulerBinding.instance.addPostFrameCallback((_) => what());

  @override
  Widget build(BuildContext context) => const SizedBox.shrink();
}

/// A chat's message whose words a selection can start a thread on: the
/// chat, the message by its id, and what reads the selection it holds.
typedef QuotableMessage = ({ChatId chat, String item, SelectionHeld held});

/// The words [selected] holds as one of [messages] holds them all, with
/// that message and its chat; null for words not all in one of them, or
/// none.
({ChatId chat, String item, QuotedWords words})? quotedIn(
  Set<QuotableMessage> messages,
  String selected,
) {
  final whole = selected.trim();
  if (whole.isEmpty) return null;
  final holding = [
    for (final message in messages)
      if (message.held.words case final words?) (message, words),
  ];
  return switch (holding) {
    [(final message, final words)] when words.text == whole => (
      chat: message.chat,
      item: message.item,
      words: QuotedWords(text: words.text, start: words.start),
    ),
    _ => null,
  };
}

/// The chat's messages under a [ReadSelection] that a selection can start
/// a thread on, as they come and go.
class _Quotables extends InheritedWidget {
  const _Quotables({required this.messages, required super.child});

  final Set<QuotableMessage> messages;

  @override
  bool updateShouldNotify(_Quotables oldWidget) =>
      !identical(oldWidget.messages, messages);
}

/// The desktop's menu of what you selected (design page 73's `.sm`): the
/// app's menu panel, [children] its items, standing at [at] where the
/// pointer was as it opened, inside the window, and growing from its corner
/// there by [growth], as a menu grows from its control's, and folding back
/// into it as it goes, taking no clicks while it [going]s.
///
/// It stands in the overlay itself, as what floats does ([Floating]), out
/// of the selection's toolbar's place, which follows the selection's area
/// as if nothing zoomed the window (`CompositedTransformFollower`), and
/// keeps to the group of taps the selection takes as its own.
class SelectionMenu extends StatelessWidget {
  const SelectionMenu({
    super.key,
    required this.at,
    required this.growth,
    required this.going,
    required this.children,
  });

  /// Where it stands, in the window's pixels, as a pointer's place is.
  final Offset at;

  final Animation<double> growth;
  final bool going;
  final List<Widget> children;

  /// How wide it is (`.sm`).
  static const width = 208.0;

  @override
  Widget build(BuildContext context) {
    // In the overlay's points, which the app's zoom draws bigger.
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    final local = overlay?.globalToLocal(at) ?? at;
    return TextFieldTapRegion(
      child: FloatingAt(
        anchor: Rect.fromLTWH(local.dx, local.dy, 0, 0),
        place: const FloatBelow(gap: 0),
        growth: growth,
        child: IgnorePointer(
          ignoring: going,
          child: MenuPanel(width: width, children: children),
        ),
      ),
    );
  }
}
