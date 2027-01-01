import 'dart:async';

import 'package:flutter/foundation.dart' show ValueListenable;
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart' show SelectionGeometry, SelectionStatus;
import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../material.dart';
import '../model/chat.dart';
import '../model/quoted_words.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/control.dart';
import '../widgets/escape_order.dart';
import '../widgets/floating.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/own_menu.dart';
import '../widgets/menu_keys.dart' show MenuHeld, MenuKeys;
import '../widgets/popover.dart' show MenuDivider, MenuItem, MenuPanel, Popover;
import '../widgets/primary_key.dart';
import '../widgets/selection_lens.dart';
import '../widgets/selection_lines.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/words_under.dart';
import 'copy_button.dart' show copiedFor;
import 'open_chat.dart';
import 'search_engine.dart';

/// [child], what you read, its words selectable throughout (the owner,
/// 2026-11-15, L144; chat.md, *Every message's text is selectable*): by a
/// drag or a double click on the desktop, a long press on the phone, with
/// the platform's own handles, in the page's selection (`--accent-soft`).
///
/// Its menu on the desktop is the app's own (design page 73's `.sm`): Copy,
/// with its key, Search, the results a live page of [chat], else of the
/// chat open (live.md, *A new page*), and, for words in what can be quoted
/// ([Quotable]), a line, then what quotes them: Start a thread for a chat's
/// message's (`QuotableWords`), which opens a new thread's card on them in
/// its Threads, Note on these words for an issue's post's or comment's,
/// which opens a new note's card on them in its margin (docs.md, *A note
/// on words*; A429).
/// It grows from its corner at the pointer, as a menu does (motion.md). As
/// you let go of words you selected with the mouse, what of it is at hand
/// stands by the pointer before you ask for it: Copy, then what quotes them
/// where the menu has it ([SelectionBar]; the owner, 2026-12-22: "After
/// selecting a text on the chat, immediately show the copy/start thread
/// options on the landing place of the cursor"; design page 108). The
/// phone keeps the platform's toolbar, in a window of any size, with the
/// app's own actions alone (docs.md, *In a chat*; [ownMenuItems]): what
/// quotes the words first, which opens the same new card, then Copy and
/// Select all, then Search. A desktop's window made as narrow as the
/// phone's keeps the platform's toolbar too, Search beside Copy and what
/// quotes them last.
///
/// A row, a chip or a button in it keeps its press and its words out of a
/// selection (`Unselected`).
class ReadSelection extends HookConsumerWidget {
  const ReadSelection({
    super.key,
    this.chat,
    this.keys,
    this.whole = true,
    required this.child,
  });

  /// The chat whose live page Search's results open as, when not the chat
  /// open.
  final ChatId? chat;

  /// What holds the keys as you select in it, in its own place: the review's
  /// code's, whose keys go on as its pages' words are selected. It copies what
  /// is selected on Ctrl C, and lets go of it as it loses the keys.
  final FocusNode? keys;

  /// Whether the toolbar offers Select all: not in a review's code, of which
  /// only what's near the view is built, for a selection to take.
  final bool whole;

  final Widget child;

  /// What under the [ReadSelection] around [context] a selection's words
  /// can be quoted from; null outside one.
  static Set<Quotable>? quotablesOf(BuildContext context) =>
      context.getInheritedWidgetOfExactType<_Quotables>()?.messages;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The words selected in it, which Search beside Copy searches (L119).
    final selected = useRef('');
    final messages = useMemoized(() => <Quotable>{});
    // The phone's toolbar on the phone, whatever its window's size (A372),
    // and in a desktop's window made narrow.
    final onPhone = ref.watch(onPhoneProvider);
    final toolbar = onPhone || FormFactor.of(context) == FormFactor.phone;
    // The desktop's menu, which stands in the overlay from here rather than
    // in the selection's toolbar, so that it folds back as the toolbar goes
    // at once (motion.md): the toolbar only says where it opened and what it
    // holds, and when it goes ([_MenuAsked]). The bar where you let go
    // stands there too, by what tells that you did ([_LetGo]): the one or
    // the other, never both.
    final grows = useAnimationController(duration: Motion.of(context).short);
    grows.duration = Motion.of(context).short;
    final growing = useMemoized(() => Motion.curved(grows), [grows]);
    final entry = useMemoized(FloatingEntry.new);
    final shown =
        useRef<
          ({Offset at, List<SelectionAct> acts, bool bar, VoidCallback onGo})?
        >(null);
    final asked = useRef<Object?>(null);
    // What the bar asks by.
    final bar = useMemoized(Object.new);
    final going = useRef(false);
    useEffect(() {
      void gone(AnimationStatus status) {
        if (status == AnimationStatus.dismissed) entry.hide();
      }

      grows.addStatusListener(gone);
      return () {
        grows.removeStatusListener(gone);
        entry.hide();
        growing.dispose();
      };
    }, [grows, growing]);
    late final _MenuHost host;
    host = useMemoized(
      () => _MenuHost(
        // Nothing once the region itself went, its toolbar with it.
        open: (by, at, acts, onGo) {
          if (!context.mounted) return;
          asked.value = by;
          final was = shown.value;
          final again = by == bar && was != null && was.bar && was.at == at;
          grows.stop();
          // The bar of the word you double-clicked, on its way out since the
          // third click landed there too, turns back for the paragraph's.
          if (!again) grows.value = 0;
          shown.value = (at: at, acts: acts, bar: by == bar, onGo: onGo);
          going.value = false;
          entry.show(
            context,
            (_) => Popover.holding(context, switch (shown.value) {
              (:final at, :final acts, bar: false, :final onGo) =>
                SelectionMenu(
                  at: at,
                  growth: growing,
                  going: going.value,
                  acts: acts,
                  onGo: onGo,
                ),
              // Its own for each selection, so it never says Copied for
              // the selection before it.
              (:final at, :final acts, bar: true, :final onGo) => SelectionBar(
                key: ObjectKey(acts),
                at: at,
                growth: growing,
                going: going.value,
                acts: acts,
                onGo: onGo,
              ),
              null => const SizedBox.shrink(),
            }),
          );
          grows.forward();
        },
        update: (by, acts) {
          if (!context.mounted || asked.value != by) return;
          if (shown.value case (:final at, acts: _, :final bar, :final onGo)) {
            shown.value = (at: at, acts: acts, bar: bar, onGo: onGo);
            entry.rebuild();
          }
        },
        close: (by) {
          if (!context.mounted || asked.value != by) return;
          asked.value = null;
          going.value = true;
          entry.rebuild();
          grows.reverse();
        },
      ),
    );
    void dropBar() => host.close(bar);

    void quote(SelectableRegionState area, (Quotable, QuotedWords) on) {
      area
        ..hideToolbar()
        ..clearSelection();
      on.$1.onQuote(on.$2);
    }

    // What the desktop offers for the words selected, which the menu shows
    // whole and the bar what's at hand of.
    List<SelectionAct> actsOf(
      SelectableRegionState area, {
      required VoidCallback onSearch,
    }) {
      final words = quotedIn(messages, selected.value);
      final copy = area.contextMenuButtonItems
          .where((item) => item.type == ContextMenuButtonType.copy)
          .firstOrNull;
      return [
        SelectionAct(
          label: 'Copy',
          glyph: Glyphs.copy,
          keys: primaryKey(LogicalKeyboardKey.keyC),
          onTap: copy?.onPressed,
          atHand: true,
          done: 'Copied',
        ),
        if (selected.value.trim().isNotEmpty)
          SelectionAct(label: 'Search', glyph: Glyphs.search, onTap: onSearch),
        if (words case (final quotable, _)?)
          SelectionAct(
            label: quotable.label,
            glyph: quotable.glyph,
            onTap: () => quote(area, words),
            apart: true,
            atHand: true,
          ),
      ];
    }

    List<ContextMenuButtonItem> offered(SelectableRegionState area) => [
      for (final item in area.contextMenuButtonItems)
        if (whole || item.type != ContextMenuButtonType.selectAll) item,
    ];

    void search(SelectableRegionState area) {
      area.hideToolbar();
      searchSelected(
        context,
        ref,
        selected.value,
        chat: chat ?? ref.read(openChatProvider)?.id,
      );
    }

    Widget menuOf(BuildContext context, SelectableRegionState area) {
      if (toolbar) {
        final words = quotedIn(messages, selected.value);
        final thread = switch (words) {
          (final quotable, _)? => ContextMenuButtonItem(
            label: quotable.onPhone,
            onPressed: () => quote(area, words),
          ),
          null => null,
        };
        if (onPhone) {
          return phoneReadingToolbar(
            context,
            area,
            ownMenuItems(
              offered(area),
              first: [?thread],
              last: [
                ?searchItem(
                  selected: selected.value,
                  onSearch: () => search(area),
                ),
              ],
            ),
          );
        }
        return AdaptiveTextSelectionToolbar.buttonItems(
          anchors: area.contextMenuAnchors,
          buttonItems: [
            ...withSearch(
              offered(area),
              selected: selected.value,
              onSearch: () => search(area),
            ),
            ?thread,
          ],
        );
      }
      return _MenuAsked(
        host: host,
        at: area.contextMenuAnchors.primaryAnchor,
        acts: actsOf(area, onSearch: () => search(area)),
        onGo: area.hideToolbar,
      );
    }

    final focus = useMemoized(() => _ReadingFocus(onPhone), [onPhone]);
    focus.keys = keys;
    useEffect(() => focus.dispose, [focus]);
    final selectionKey = useMemoized(GlobalKey<SelectionAreaState>.new);
    final area = _Quotables(
      messages: messages,
      child: DefaultSelectionStyle.merge(
        selectionColor: Palette.of(context).accentSoft,
        child: SelectionArea(
          key: selectionKey,
          focusNode: focus,
          magnifierConfiguration: onPhone ? phoneReadingLens : null,
          onSelectionChanged: (content) =>
              selected.value = content?.plainText ?? '',
          contextMenuBuilder: (context, area) =>
              MenuFrom(place: area.context, child: menuOf(context, area)),
          child: _RowsInBoxes(
            child: onPhone
                ? WordsUnder(child: child)
                : _LetGo(
                    onLetGo: (area, at) {
                      if (toolbar || selected.value.trim().isEmpty) return;
                      final acts = [
                        for (final act in actsOf(
                          area,
                          onSearch: () => search(area),
                        ))
                          if (act.atHand && act.onTap != null) act,
                      ];
                      if (acts.isNotEmpty) host.open(bar, at, acts, dropBar);
                    },
                    onNone: dropBar,
                    child: WordsUnder(child: child),
                  ),
          ),
        ),
      ),
    );
    return onPhone
        ? ThreadKeyboard.readingSelection(
            clear: () => selectionKey.currentState?.selectableRegion
              ?..hideToolbar()
              ..clearSelection(),
            child: area,
          )
        : area;
  }
}

/// Moves the caret of a box in [child], what you read, a row up or down on ↑ or
/// ↓, as a box anywhere does: Flutter 3.50 hands both on to the selection area
/// round the box, which throws on them (flutter/flutter#192844), so they're
/// answered in between. With no box holding the keys they are the area's own,
/// which Shift with them selects by.
class _RowsInBoxes extends StatelessWidget {
  const _RowsInBoxes({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => Actions(
    actions: {ExtendSelectionVerticallyToAdjacentLineIntent: _ByRow(context)},
    child: child,
  );
}

class _ByRow extends ContextAction<DirectionalCaretMovementIntent> {
  _ByRow(this.area);

  /// Where the selection area's own action is found.
  final BuildContext area;

  @override
  bool isEnabled(
    DirectionalCaretMovementIntent intent, [
    BuildContext? context,
  ]) => callingAction?.isEnabled(intent) ?? true;

  @override
  Object? invoke(
    DirectionalCaretMovementIntent intent, [
    BuildContext? context,
  ]) => switch (callingAction) {
    final box? => box.invoke(intent),
    null => Actions.maybeInvoke(area, intent),
  };
}

class _ReadingFocus extends FocusNode {
  _ReadingFocus(this.onPhone) : super(debugLabel: 'ReadSelection');

  final bool onPhone;

  /// [ReadSelection.keys].
  FocusNode? keys;

  @override
  void requestFocus([FocusNode? node]) {
    if (keys case final keys?) return keys.requestFocus();
    final context = this.context;
    // The selection toolbar can work while the writer keeps focus and the
    // keyboard. The selection's own focus still serves its keys otherwise.
    if (onPhone && context != null && ThreadKeyboard.editing(context) != null) {
      return;
    }
    super.requestFocus(node);
  }
}

/// One of what the desktop offers for the words you selected ([label], by
/// its [glyph], which a press does through [onTap]): the menu a right-click
/// opens shows them all ([SelectionMenu]), and the bar where you let go
/// those at hand ([SelectionBar]), so that the bar offers nothing the menu
/// doesn't.
class SelectionAct {
  const SelectionAct({
    required this.label,
    required this.glyph,
    required this.onTap,
    this.keys,
    this.apart = false,
    this.atHand = false,
    this.done,
  });

  final String label;
  final GlyphData glyph;

  /// What it does; null while it can't.
  final VoidCallback? onTap;

  /// The key that does the same, which the menu names.
  final SingleActivator? keys;

  /// Whether the menu parts it from those over it by a line.
  final bool apart;

  /// Whether the bar offers it as you let go.
  final bool atHand;

  /// What the bar says of it for a moment once it's done, the words still
  /// selected, before it goes; null for what takes you elsewhere.
  final String? done;
}

/// What the selection's toolbar tells its [ReadSelection]'s menu, each by
/// the [_MenuAsked] that asked: that it opened at a place, with what it
/// offers and what closes it; that as it's built again; and that it went. Its
/// bar is told the same as you let go ([_LetGo]).
class _MenuHost {
  const _MenuHost({
    required this.open,
    required this.update,
    required this.close,
  });

  final void Function(
    Object by,
    Offset at,
    List<SelectionAct> acts,
    VoidCallback onGo,
  )
  open;
  final void Function(Object by, List<SelectionAct> acts) update;
  final void Function(Object by) close;
}

/// What the selection's toolbar holds on the desktop: nothing it draws, but
/// what tells [host] the menu it asks for, where it opened, [at], and its
/// [acts], from the frame it comes in, and that it went, from the frame it
/// goes in, as the toolbar comes and goes at once. A toolbar that went
/// after another came closes nothing.
class _MenuAsked extends StatefulWidget {
  const _MenuAsked({
    required this.host,
    required this.at,
    required this.acts,
    required this.onGo,
  });

  final _MenuHost host;
  final Offset at;
  final List<SelectionAct> acts;

  /// Closes the toolbar, and the menu with it.
  final VoidCallback onGo;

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
    _then(() => widget.host.open(_by, at, widget.acts, widget.onGo));
  }

  @override
  void didUpdateWidget(_MenuAsked old) {
    super.didUpdateWidget(old);
    _then(() => widget.host.update(_by, widget.acts));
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

/// What tells, of the selection around [child], that you let go of words
/// you selected with the mouse, and where the pointer landed, which may be
/// anywhere in the window ([onLetGo]): by a drag, a double click, a third
/// one or a click with Shift, never by a key, a right-click or a touch.
/// Told again when the selection holds nothing ([onNone]), whatever let it
/// go, as the message it was in leaving the thread.
class _LetGo extends StatefulWidget {
  const _LetGo({
    required this.onLetGo,
    required this.onNone,
    required this.child,
  });

  final void Function(SelectableRegionState area, Offset at) onLetGo;
  final VoidCallback onNone;
  final Widget child;

  @override
  State<_LetGo> createState() => _LetGoState();
}

class _LetGoState extends State<_LetGo> {
  /// Whether the selection is on its way or stands, as Flutter tells it.
  ValueListenable<SelectableRegionSelectionStatus>? _status;

  /// What it holds.
  ValueListenable<SelectionGeometry>? _held;

  /// The mouse's press on what you read; null for none, or a touch's. A
  /// right-click's selects as it lands, before it's let go.
  int? _pressed;

  /// Where the mouse that pressed is let go, while that is told: the
  /// selection stands by the end of it.
  Offset? _landed;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final status = SelectableRegionSelectionStatusScope.maybeOf(context);
    if (!identical(status, _status)) {
      _status?.removeListener(_stands);
      _status = status?..addListener(_stands);
    }
    final held = switch (SelectionContainer.maybeOf(context)) {
      final ValueListenable<SelectionGeometry> held => held,
      _ => null,
    };
    if (!identical(held, _held)) {
      _held?.removeListener(_holds);
      _held = held?..addListener(_holds);
    }
  }

  @override
  void dispose() {
    _status?.removeListener(_stands);
    _held?.removeListener(_holds);
    super.dispose();
  }

  void _stands() {
    final landed = _landed;
    if (landed == null ||
        _status?.value != SelectableRegionSelectionStatus.finalized) {
      return;
    }
    _landed = null;
    final area = context.findAncestorStateOfType<SelectableRegionState>();
    if (area != null) widget.onLetGo(area, landed);
  }

  bool get _none => _held?.value.status != SelectionStatus.uncollapsed;

  /// Once the frame is done: what it holds may be told as it's laid out,
  /// where nothing may build.
  void _holds() {
    if (!_none) return;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (mounted && _none) widget.onNone();
    });
  }

  @override
  Widget build(BuildContext context) => Listener(
    behavior: HitTestBehavior.translucent,
    onPointerDown: (event) =>
        _pressed = event.kind == PointerDeviceKind.mouse ? event.pointer : null,
    onPointerUp: (event) {
      if (event.pointer != _pressed) return;
      _pressed = null;
      _landed = event.position;
      // The selection hears it after this, before anything else happens.
      scheduleMicrotask(() => _landed = null);
    },
    child: widget.child,
  );
}

/// Words a selection can be quoted from, under a [ReadSelection]: what
/// reads the selection they hold, [held], and what quotes it, by its
/// [label] and [glyph], as the selection's bar, menu and toolbar offer it:
/// Start a thread for a chat's message's, Note on these words for an
/// issue's post's or comment's (A429), which the phone's toolbar, whose
/// acts are a word each, calls Note ([onPhone]; A473).
class Quotable {
  Quotable({
    required this.held,
    required this.label,
    String? onPhone,
    required this.glyph,
    this.offered,
    required this.onQuote,
  }) : onPhone = onPhone ?? label;

  final SelectionHeld held;
  final String label;

  /// What the phone's toolbar calls it: [label] unless given.
  final String onPhone;
  final GlyphData glyph;

  /// Whether it's offered for the words selected now, as they can lie where
  /// nothing can be on them; always, unless given.
  final bool Function()? offered;
  final ValueChanged<QuotedWords> onQuote;
}

/// What a selection of an issue's words, or of a review's page's, offers to
/// note them, on the desktop and on the phone's toolbar, whose acts are a word
/// each.
const noteWordsLabel = 'Note on these words';
const noteWordsOnPhoneLabel = 'Note';

/// The words [selected] holds as one of [messages] holds them all, with
/// what holds them; null for words not all in one of them, or none.
(Quotable, QuotedWords)? quotedIn(Set<Quotable> messages, String selected) {
  final whole = selected.trim();
  if (whole.isEmpty) return null;
  final holding = [
    for (final message in messages)
      if (message.held.words case final words?) (message, words),
  ];
  return switch (holding) {
    [(final message, final words)]
        when words.text == whole && (message.offered?.call() ?? true) =>
      (message, QuotedWords(text: words.text, start: words.start)),
    _ => null,
  };
}

/// What under a [ReadSelection] a selection's words can be quoted from, as
/// they come and go.
class _Quotables extends InheritedWidget {
  const _Quotables({required this.messages, required super.child});

  final Set<Quotable> messages;

  @override
  bool updateShouldNotify(_Quotables oldWidget) =>
      !identical(oldWidget.messages, messages);
}

/// The desktop's menu of what you selected (design page 73's `.sm`): the
/// app's menu panel, [acts] its items, standing at [at] where the pointer
/// was as it opened, under it or over it, where it fits
/// ([FloatBelow.atPointer]), inside the window, and growing from its corner
/// there by [growth], as a menu grows from its control's, and folding back
/// into it as it goes, taking no clicks while it [going]s. The keyboard goes
/// through its items as any menu's ([MenuKeys]), the words still selected, and
/// closes it by [onGo].
class SelectionMenu extends HookWidget {
  const SelectionMenu({
    super.key,
    required this.at,
    required this.growth,
    required this.going,
    required this.acts,
    required this.onGo,
  });

  /// Where it stands, in the window's pixels, as a pointer's place is.
  final Offset at;

  final Animation<double> growth;
  final bool going;
  final List<SelectionAct> acts;
  final VoidCallback onGo;

  /// How wide it is (`.sm`).
  static const width = 208.0;

  @override
  Widget build(BuildContext context) {
    final keys = useMemoized(MenuKeys.new);
    final closes = useRef(onGo)..value = onGo;
    useEffect(
      () => going
          ? null
          : keys.open(takes: () => true, close: () => closes.value()),
      [going],
    );
    return _ByPointer(
      at: at,
      growth: growth,
      going: going,
      modal: true,
      child: MenuHeld(
        keys: keys,
        child: MenuPanel(
          width: width,
          children: [
            for (final act in acts) ...[
              if (act.apart) const MenuDivider(),
              MenuItem(
                label: act.label,
                glyph: act.glyph,
                keys: act.keys,
                onTap: act.onTap,
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// The bar where you let go of words you selected (design page 108's
/// `.bar3`): [acts], those of the menu's at hand, side by side, each its
/// glyph and its words, just under and right of where the pointer landed,
/// [at], or over it where the window has no room below. It is never under
/// the pointer, so that a third click still takes the paragraph. It grows
/// from its corner by the pointer by [growth] and folds back into it, as the
/// menu does.
///
/// It asks to go ([onGo]) as you press anywhere else, scroll or press a key,
/// Escape first of what Escape closes; and a moment after it did what leaves
/// the words selected, which it says meanwhile ([SelectionAct.done]).
class SelectionBar extends HookWidget {
  const SelectionBar({
    super.key,
    required this.at,
    required this.growth,
    required this.going,
    required this.acts,
    required this.onGo,
  });

  /// Where the pointer landed, in the window's pixels.
  final Offset at;

  final Animation<double> growth;
  final bool going;
  final List<SelectionAct> acts;
  final VoidCallback onGo;

  /// The pointer's own room, from where it points, which the bar stands
  /// clear of (page 108).
  static const _pointer = EdgeInsets.fromLTRB(0, 12, 10, 24);

  /// The room around its buttons, and between them, and how tall they are.
  static const _room = 3.0;
  static const _gap = 1.0;
  static const _height = 26.0;

  /// The keys held with another, which do nothing by themselves.
  static final _held = {
    LogicalKeyboardKey.shift,
    LogicalKeyboardKey.control,
    LogicalKeyboardKey.alt,
    LogicalKeyboardKey.meta,
  };

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final done = useState<SelectionAct?>(null);
    useEffect(() {
      if (done.value == null) return null;
      return Timer(copiedFor, onGo).cancel;
    }, [done.value]);
    useEffect(() {
      if (going) return null;
      bool keyed(KeyEvent event) {
        final key = LogicalKeyboardKey.collapseSynonyms({
          event.logicalKey,
        }).first;
        // Escape comes to it in its order, so that one press closes the bar
        // alone.
        if (event is KeyDownEvent &&
            key != LogicalKeyboardKey.escape &&
            !_held.contains(key)) {
          onGo();
        }
        return false;
      }

      void pointed(PointerEvent event) {
        if (event is PointerScrollEvent || event is PointerPanZoomStartEvent) {
          onGo();
        }
      }

      final leaveEscapes = EscapeOrder.join(() {
        onGo();
        return true;
      });
      HardwareKeyboard.instance.addHandler(keyed);
      GestureBinding.instance.pointerRouter.addGlobalRoute(pointed);
      return () {
        leaveEscapes();
        HardwareKeyboard.instance.removeHandler(keyed);
        GestureBinding.instance.pointerRouter.removeGlobalRoute(pointed);
      };
    }, [going]);
    final corner = Radii.control(_height);
    return _ByPointer(
      at: at,
      clear: _pointer,
      growth: growth,
      going: going,
      child: TapRegion(
        onTapOutside: (_) => onGo(),
        child: Container(
          padding: const EdgeInsets.all(_room),
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: BorderRadius.circular(Radii.around(corner, _room)),
            border: PixelBorder.allOf(context, color: palette.line2),
            boxShadow: palette.shadow2,
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _gap,
            children: [
              for (final act in acts)
                Control(
                  onTap: () {
                    act.onTap?.call();
                    if (act.done != null) done.value = act;
                  },
                  opaque: true,
                  builder: (context, look, _) => Container(
                    height: _height,
                    padding: const EdgeInsets.only(left: 8, right: 9),
                    decoration: BoxDecoration(
                      color: palette.hoverRaised.withValues(
                        alpha: palette.hoverRaised.a * look.hover,
                      ),
                      borderRadius: BorderRadius.circular(corner),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      spacing: 7,
                      children: [
                        Glyph(act.glyph, size: 14, color: palette.ink2),
                        GlideSize(
                          child: Text(
                            done.value == act ? act.done! : act.label,
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: FontSizes.s,
                              color: palette.ink,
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
    );
  }
}

/// [child], what a selection offers, standing by [at] where the pointer
/// was, in the window's pixels: its corner there, under the pointer or over
/// it where it fits ([FloatBelow.atPointer]), or [clear] of it, on the far
/// side of what the pointer takes, over it where the window has no room
/// below; inside the window, and growing from its corner there by [growth].
/// It takes no clicks while it [going]s.
///
/// It stands in the overlay itself, as what floats does ([Floating]), out
/// of the selection's toolbar's place, which follows the selection's area
/// as if nothing zoomed the window (`CompositedTransformFollower`). A press
/// on it is one in what the selection stands in: it keeps to the group of
/// taps the selection takes as its own, and closes no popover the words are
/// in ([Popover.holding]).
class _ByPointer extends StatelessWidget {
  const _ByPointer({
    required this.at,
    this.clear = EdgeInsets.zero,
    required this.growth,
    required this.going,
    this.modal = false,
    required this.child,
  });

  final Offset at;
  final EdgeInsets clear;
  final Animation<double> growth;
  final bool going;
  final bool modal;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // In the overlay's points, which the app's zoom draws bigger.
    final overlay =
        Overlay.of(context).context.findRenderObject() as RenderBox?;
    final local = overlay?.globalToLocal(at) ?? at;
    final panel = TextFieldTapRegion(
      child: FloatingAt(
        anchor: Rect.fromLTRB(
          local.dx + clear.right,
          local.dy - clear.top,
          local.dx + clear.right,
          local.dy + clear.bottom,
        ),
        place: clear == EdgeInsets.zero
            ? const FloatBelow.atPointer()
            : const FloatBelow(gap: 0, orAbove: true),
        growth: growth,
        child: IgnorePointer(ignoring: going, child: child),
      ),
    );
    return modal ? FloatingRouteSemantics(child: panel) : panel;
  }
}
