import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/project.dart';
import '../phone/phone_page.dart' show PhoneRoute, ScreenFind;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/control.dart';
import '../widgets/field_drag.dart';
import '../widgets/glyph.dart';
import '../widgets/key_cap.dart';
import '../widgets/labeled_field.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/own_menu.dart';
import '../widgets/tip.dart';
import '../widgets/whole_line.dart';
import 'last_acted.dart' show ActedIn;
import 'side_panel.dart' show PanelWidths;
import 'warm_chat.dart' show WarmScope;
import 'window_keys.dart' show Keys;

// The one Find (shell.md, *One Find*; L153): the Decisions view's field, at
// the top of Decisions, Notes and Pages, which Ctrl+F puts the cursor in
// (navigation.md, *Keys for what's used most*; [FindKeys]).

/// The Finds that show, for Ctrl+F (navigation.md, *Keys for what's used
/// most*; doors/p1 A): each [FindField] joins as it shows, out of a warm
/// chat, and leaves as it goes. Ctrl+F puts the cursor in that of the side you
/// last acted in, the side panel or Threads' lane, else in the panel's, else
/// the lane's, else the one that joined last, of those that can take the keys:
/// none under something that covers it, as a phone's screen under another
/// ([PhoneRoute.shown]). What shows without its Find, as a phone's review with
/// a file open over its list, brings it first ([brings]).
abstract final class FindKeys {
  static final _shown =
      <({FocusNode focus, ActedIn Function() side, PhoneRoute? screen})>[];
  static final _brings = <bool Function()>[];
  static final _opens = <bool Function()>[];

  /// Joins [open], which opens the Find of what has the keys, as a page or a
  /// subagent's run you last clicked in, and says whether it did: before any other. What it returns
  /// leaves.
  static VoidCallback opens(bool Function() open) {
    _opens.add(open);
    return () => _opens.remove(open);
  }

  /// Opens the Find of what has the keys, where that has one of its own; whether
  /// it did.
  static bool opened() => _opens.reversed.any((open) => open());

  /// Joins [bring], which shows the Find of what's in front of you where that
  /// covers it, and says whether it did: the cursor goes in it as it shows.
  /// What it returns leaves.
  static VoidCallback brings(bool Function() bring) {
    _brings.add(bring);
    return () => _brings.remove(bring);
  }

  /// Joins [focus], a Find's field's, standing in [side] as it's asked, as
  /// Threads goes from the panel to its lane and back whole, in the phone's
  /// [screen] when it's in one; what it returns leaves.
  static VoidCallback join(
    FocusNode focus, {
    required ActedIn Function() side,
    PhoneRoute? screen,
  }) {
    final shown = (focus: focus, side: side, screen: screen);
    _shown.add(shown);
    return () => _shown.remove(shown);
  }

  /// Whether [side] shows a list with a Find of its own.
  static bool showsIn(ActedIn side) => _shown.any(
    (shown) =>
        shown.side() == side &&
        shown.focus.context != null &&
        shown.focus.canRequestFocus,
  );

  /// Puts the cursor in the Find of the list showing, that in the side you're
  /// [within] first; whether one shows, or was brought.
  static bool find({ActedIn within = ActedIn.panel}) {
    if (_brings.reversed.any((bring) => bring())) {
      WidgetsBinding.instance
        ..addPostFrameCallback((_) => find(within: within))
        ..ensureVisualUpdate();
      return true;
    }
    final latest = _shown.reversed.toList();
    for (final shown in [
      for (final side in {within, ActedIn.panel, ActedIn.lane, ActedIn.chat})
        ...latest.where((shown) => shown.side() == side),
    ]) {
      if (shown.focus.context == null ||
          !shown.focus.canRequestFocus ||
          !(shown.screen?.shown ?? true)) {
        continue;
      }
      shown.focus.requestFocus();
      return true;
    }
    return false;
  }
}

/// Find (the decisions page's `.dv-find`, and its find state, How it
/// behaves 1): the glass and [hint] on the well, what you type looked for
/// as you type it ([onChanged]), how many it [found] at its end while it
/// looks, and × after them, which clears it, as Escape does, and on the
/// phone the system's Back ([ScreenFind]; L667). As it narrows,
/// its count gives way first, then its glass, then its ×, so that nothing
/// runs past its end and your words keep what room there is. In the phone's
/// app bar it takes what room its [FindHolder] gives it, and tells it
/// whether it holds words. As a sheet's box ([sheet]), it is Go to's; in
/// place of what it searches ([onLeave]), an agent's card's models'.
class FindField extends HookWidget {
  const FindField({
    super.key,
    required this.hint,
    required this.text,
    required this.onChanged,
    this.found,
    this.maxWidth = width,
    this.focusNode,
    this.sheet = false,
    this.label,
    this.onClose,
    this.says,
    this.asks,
    this.onEscape,
    this.onTap,
  }) : onLeave = null,
       leaveLabel = '',
       height = 30;

  /// A search in place of what it searches, as an agent's card's tab row
  /// of models turns into it (picker.md, *Model*; page 28's `.msr`): on
  /// the page's ground ringed in the accent, [height] tall, the glass, your
  /// words with the cursor in them as it shows, and × at its end, named
  /// [leaveLabel], which leaves it, [onLeave], as Escape does, your words
  /// or none. Ctrl+F leaves it be.
  const FindField.inPlace({
    super.key,
    required this.hint,
    required this.text,
    required this.onChanged,
    required VoidCallback this.onLeave,
    required this.leaveLabel,
    required this.height,
    this.focusNode,
    this.label,
  }) : found = null,
       maxWidth = double.infinity,
       onClose = null,
       sheet = false,
       says = null,
       asks = null,
       onEscape = null,
       onTap = null;

  /// What it says while empty, as "Find a decision".
  final String hint;

  /// What it looks for, as its place keeps it.
  final String text;

  /// Looks for what you typed, the empty text once it's cleared.
  final ValueChanged<String> onChanged;

  /// How many it found, while it looks; nothing shows at null.
  final int? found;

  /// What it says at its end in place of how many it [found], as "6 so far"
  /// while a chat's Find still reads the chat back (A550); none for none.
  final String? says;

  /// Counts your asks for it: it opens with the cursor in it, all its words
  /// selected, and each ask puts it there again, as Ctrl+F does in a chat's;
  /// null for one that opens with the cursor where it was.
  final int? asks;

  /// What Escape does in it, in place of clearing its words.
  final VoidCallback? onEscape;

  /// What a tap on it does, in place of taking the cursor, as in the phone's
  /// chat at one its Find found: it holds your words, and no ×.
  final VoidCallback? onTap;

  /// How wide it is at the most: [width], or as wide as its place, as
  /// the first row of the side panel's Pages.
  final double maxWidth;

  /// The node your words take the keys on, as a sheet hears its own on it;
  /// its own unless given.
  final FocusNode? focusNode;

  /// Whether it is a sheet's box (Go to's, A155; round 4's `.pk-in`): as
  /// wide as the sheet, 48 tall on its ground over a line, the glass, your
  /// words in the code's type, the cursor in them as the sheet opens, and
  /// Esc at its end, which clears your words, then closes the sheet. It
  /// counts nothing and has no ×, and Ctrl+F leaves it be.
  final bool sheet;

  /// What screen readers name your words. The hint names the field if omitted.
  final String? label;

  /// Closes it, for one that opens and closes, as the rail's in its head's
  /// place (page 129's `.fld.on`), which stands ringed: × and Escape do,
  /// your words or none. Null for one that stands, whose × and Escape clear
  /// your words.
  final VoidCallback? onClose;

  /// Leaves it, in place of what it searches ([FindField.inPlace]); none
  /// for a Find.
  final VoidCallback? onLeave;

  /// What its × does, in place ([FindField.inPlace]), as its tip says.
  final String leaveLabel;

  /// How tall it is in place ([FindField.inPlace]).
  final double height;

  /// Its width, at most (`.dv-find`).
  static const width = 280.0;

  /// Its width beside a title in [room], the two of them together, as in a
  /// view's header or the phone's app bar: its own, or half of [room] when
  /// that's less, so that the title keeps the other half (L155).
  static double besideTitle(double room) => math.min(width, room / 2);

  /// Whether [besideTitle] in [room] reads under [context]: at the text's
  /// own size it always stands as its field (L155); with the phone's text
  /// larger, where it holds enough of its words to say what it looks for, as
  /// many as "Find a page", with the glass before them. A title whose Find
  /// doesn't has it as its glass (A649).
  static bool readsBesideTitle(BuildContext context, double room) =>
      !TextSize.larger(context) ||
      besideTitle(room) >=
          _readsFrom + _readsWords * TextSize.times(context, FontSizes.s);

  /// The room round the words of one that [readsBesideTitle], and the words'.
  static const _readsFrom = 42.0;
  static const _readsWords = 68.0;

  /// How wide it is at the least to show its count, its ×, and its glass
  /// with × and without, each with room for a few of your words: its
  /// room's start, the glass, the words, the count, × and its room's end.
  static const _countFrom = 160.0;
  static const _clearFrom = 62.0;
  static const _glassClearsFrom = 84.0;
  static const _glassFrom = 62.0;

  /// Whether one [width] wide holds the whole of [hint] in [context]'s type,
  /// after its glass.
  static bool holds(BuildContext context, String hint, double width) =>
      lineWidthOf(
        context,
        hint,
        style: const TextStyle(fontSize: FontSizes.s),
      ) <=
      width - 2 * _side - _glassRoom;

  /// The room at its sides, and what its glass takes before the words.
  static const _side = 10.0;
  static const _glassRoom = 22.0;

  /// The tip, and what screen readers say, of its ×.
  static const clearLabel = 'Clear';

  /// Those of the × of one that closes ([onClose]).
  static const closeLabel = 'Close Find';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final controller = useTextEditingController(text: text);
    final own = useFocusNode(debugLabel: 'Find');
    final focus = focusNode ?? own;
    final asks = this.asks;
    useEffect(() {
      if (asks == null) return null;
      focus.requestFocus();
      controller.selection = TextSelection(
        baseOffset: 0,
        extentOffset: controller.text.length,
      );
      return null;
    }, [focus, asks]);
    // Ctrl+F reaches it while it shows, the side panel's first; a warm
    // chat's, out of sight, never, nor a sheet's box.
    final warm = WarmScope.of(context) != null;
    final onLeave = this.onLeave;
    final apart = sheet || onLeave != null || onTap != null;
    final screen = PhoneRoute.maybeOf(context);
    useEffect(
      () => warm || apart
          ? null
          : FindKeys.join(
              focus,
              side: () => PanelWidths.sideOf(context),
              screen: screen,
            ),
      [focus, warm, apart, screen],
    );
    // In place, the cursor is in it as it shows, wherever it stands: in a
    // new chat's card too, under a box that holds the focus, where asking
    // it of its scope would leave it with the box (picker.md, *Model*).
    useEffect(() {
      if (onLeave != null) focus.requestFocus();
      return null;
    }, [focus]);
    // What its place clears or sets elsewhere comes into the field.
    useEffect(() {
      if (controller.text != text) controller.text = text;
      return null;
    }, [text]);
    final written = useListenableSelector(
      controller,
      () => controller.text.isNotEmpty,
    );
    final holder = FindHolder.of(context);
    useEffect(() {
      if (holder == null) return null;
      // The bar over it can't lay out again while the field builds, so it
      // hears once this frame is drawn.
      WidgetsBinding.instance.addPostFrameCallback((_) => holder(written));
      return null;
    }, [holder, written]);
    void clear() {
      controller.clear();
      onChanged('');
    }

    // On the phone, the system's Back closes it while it holds words, or
    // stands open in place of its glass, unless Escape goes somewhere from it,
    // where Back does too; and so does a keyboard's Escape (A660).
    final opens = FindHolder.opensIn(context);
    final stands = !apart && this.onClose == null && this.onEscape == null;
    void close() {
      clear();
      focus.unfocus();
    }

    final closes = useRef(close)..value = close;
    final closesInScreen = screen != null && stands;
    useEffect(() {
      if (screen == null || !stands) return null;
      final find = ScreenFind(closes: () => closes.value());
      void told() =>
          find.open = controller.text.isNotEmpty || opens && focus.hasFocus;
      told();
      controller.addListener(told);
      focus.addListener(told);
      screen.registerPopEntry(find);
      return () {
        screen.unregisterPopEntry(find);
        controller.removeListener(told);
        focus.removeListener(told);
        find.dispose();
      };
    }, [screen, stands, opens, controller, focus]);

    if (onLeave != null) return _inPlace(palette, controller, focus, onLeave);
    final onClose = this.onClose;
    final x = IconButtonGhost(
      glyph: Glyphs.x,
      label: onClose == null ? clearLabel : closeLabel,
      onPressed: onClose ?? clear,
    );
    final onEscape = this.onEscape;
    final field = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent ||
            event.logicalKey != LogicalKeyboardKey.escape ||
            onEscape == null &&
                onClose == null &&
                controller.text.isEmpty &&
                !(closesInScreen && opens)) {
          return KeyEventResult.ignored;
        }
        (onEscape ?? onClose ?? (closesInScreen ? close : clear))();
        return KeyEventResult.handled;
      },
      // Its tip names Ctrl+F, which puts the cursor in it (navigation.md,
      // *Keys for what's used most*); a sheet's box has none.
      child: sheet
          ? Container(
              height: TextSize.box(context, 48, fontSize: 14),
              padding: const EdgeInsets.symmetric(horizontal: 14),
              decoration: BoxDecoration(
                border: Border(bottom: BorderSide(color: palette.line)),
              ),
              child: Row(
                spacing: 10,
                children: [
                  Glyph(Glyphs.search, size: 14, color: palette.ink3),
                  Expanded(child: _words(palette, controller, focus)),
                  const KeyCap('Esc'),
                ],
              ),
            )
          : Tip(
              tip: 'Find',
              keys: Keys.find,
              excludeFromSemantics: true,
              child: Container(
                height: TextSize.box(context, 30),
                constraints: BoxConstraints(
                  maxWidth: holder == null ? maxWidth : double.infinity,
                ),
                decoration: BoxDecoration(
                  color: palette.well,
                  borderRadius: BorderRadius.circular(
                    Radii.control(TextSize.box(context, 30)),
                  ),
                  border: onClose == null
                      ? null
                      : Border.all(color: palette.line2),
                ),
                child: LayoutBuilder(
                  builder: (context, room) => _parts(
                    context,
                    room.maxWidth,
                    palette: palette,
                    controller: controller,
                    focus: focus,
                    written: written && onTap == null,
                    clear: x,
                  ),
                ),
              ),
            ),
    );
    return onTap == null
        ? field
        : Control(
            says: ControlSays.label,
            label: '$hint, $text',
            onTap: onTap,
            opaque: true,
            least: 0,
            child: ExcludeFocus(child: IgnorePointer(child: field)),
          );
  }

  /// It in place of what it searches ([FindField.inPlace]): Escape and ×
  /// leave it, [onLeave].
  Widget _inPlace(
    Palette palette,
    TextEditingController controller,
    FocusNode focus,
    VoidCallback onLeave,
  ) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    onKeyEvent: (node, event) {
      if (event is KeyUpEvent ||
          event.logicalKey != LogicalKeyboardKey.escape) {
        return KeyEventResult.ignored;
      }
      onLeave();
      return KeyEventResult.handled;
    },
    child: Container(
      height: height,
      padding: const EdgeInsetsDirectional.only(start: 10, end: 4),
      decoration: BoxDecoration(
        color: palette.page,
        borderRadius: BorderRadius.circular(Radii.control(height)),
        border: Border.all(color: palette.accent, width: 1.5),
      ),
      child: Row(
        spacing: 8,
        children: [
          Glyph(Glyphs.search, size: 13, color: palette.ink3),
          Expanded(child: _words(palette, controller, focus, autofocus: true)),
          IconButtonGhost(
            glyph: Glyphs.x,
            label: leaveLabel,
            onPressed: onLeave,
          ),
        ],
      ),
    ),
  );

  /// What it holds, [width] wide: as many of its parts as fit.
  Widget _parts(
    BuildContext context,
    double width, {
    required Palette palette,
    required TextEditingController controller,
    required FocusNode focus,
    required bool written,
    required Widget clear,
  }) {
    final says =
        this.says ??
        switch (found) {
          final found? => '$found found',
          null => null,
        };
    final counts =
        says != null && width >= _countFrom * TextSize.times(context, 11);
    final clears = (written || onClose != null) && width >= _clearFrom;
    return Padding(
      // × stands as far from the end as from the top and the foot.
      padding: EdgeInsetsDirectional.only(start: 10, end: clears ? 3 : 10),
      child: Row(
        children: [
          if (width >= (clears ? _glassClearsFrom : _glassFrom)) ...[
            Glyph(Glyphs.search, size: 14, color: palette.ink3),
            const SizedBox(width: 8),
          ],
          Expanded(
            // Keyed, so that the field keeps its state, and with it the
            // keys, as its glass comes or goes before it.
            key: const ValueKey('words'),
            child: _words(
              palette,
              controller,
              focus,
              hintSize: WholeLine.sizeIn(
                context,
                hint,
                const TextStyle(fontSize: FontSizes.s),
                width - 2 * _side - (width >= _glassFrom ? _glassRoom : 0),
              ),
            ),
          ),
          if (counts) ...[
            const SizedBox(width: 8),
            Text(
              says,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11,
                color: palette.ink3,
              ),
            ),
          ],
          if (clears) ...[const SizedBox(width: 4), clear],
        ],
      ),
    );
  }

  /// Where your words are written, on whatever ground it stands on: in the
  /// window's type, or a sheet's box's in the code's, the cursor in the
  /// accent there and in them as it opens. Its hint is [hintSize] big where
  /// the phone's larger text leaves it less room than it needs.
  Widget _words(
    Palette palette,
    TextEditingController controller,
    FocusNode focus, {
    bool autofocus = false,
    double? hintSize,
  }) {
    // Material's field asks for a Material over it; what it stands on is
    // the field's ground.
    final field = Material(
      type: MaterialType.transparency,
      child: FieldDrag(
        child: TextField(
          controller: controller,
          focusNode: focus,
          selectionWidthStyle: BoxWidthStyle.tight,
          contextMenuBuilder: fieldMenu,
          onChanged: onChanged,
          autofocus: sheet || autofocus,
          maxLines: 1,
          cursorColor: sheet ? palette.accent : palette.ink,
          cursorWidth: 1.5,
          // Material's field starts from its own type, so the window's is
          // set again in full.
          style: TextStyle(
            fontFamily: sheet ? Fonts.code : null,
            fontSize: sheet ? 14 : FontSizes.s,
            fontWeight: FontWeight.w400,
            letterSpacing: 0,
            height: Fonts.height,
            leadingDistribution: TextLeadingDistribution.even,
            color: palette.ink,
          ),
          decoration: InputDecoration(
            isCollapsed: true,
            border: InputBorder.none,
            floatingLabelBehavior: FloatingLabelBehavior.never,
            hintText: hint,
            hintStyle: TextStyle(color: palette.ink3, fontSize: hintSize),
            hintFadeDuration: Duration.zero,
          ),
        ),
      ),
    );
    // Material exposes the empty field's hint as its label. Keep that name
    // once there are words in the field and Material removes the hint.
    final label = this.label ?? (controller.text.isEmpty ? null : hint);
    return LabeledField(label: label, child: field);
  }
}

/// A bar that sizes its Find, and gives it its title's room while it holds
/// words (the phone's app bar, L155): told by its [FindField], a frame after
/// it changes, whether the field holds words.
class FindHolder extends InheritedWidget {
  const FindHolder({
    super.key,
    required this.holds,
    this.opens = false,
    required super.child,
  });

  /// Told whether its Find holds words.
  final ValueChanged<bool> holds;

  /// Whether its Find stands as its glass until it's opened, so that it's
  /// open while it has the focus, with no words too.
  final bool opens;

  /// What [context]'s Find tells whether it holds words; none outside a
  /// [FindHolder].
  static ValueChanged<bool>? of(BuildContext context) =>
      context.getInheritedWidgetOfExactType<FindHolder>()?.holds;

  /// Whether [context]'s Find [opens] from its glass.
  static bool opensIn(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<FindHolder>()?.opens ?? false;

  @override
  bool updateShouldNotify(FindHolder oldWidget) =>
      holds != oldWidget.holds || opens != oldWidget.opens;
}

/// Whether one of [texts] holds what [find] looks for, its case aside, as
/// the server's Find of decisions reads it: the words as you typed them,
/// their spaces at either end left out.
bool findsIn(String find, Iterable<String> texts) {
  final wanted = find.trim().toLowerCase();
  return wanted.isEmpty ||
      texts.any((text) => text.toLowerCase().contains(wanted));
}

/// What a Find looks for in one place, as you type it, while the place
/// shows: empty while it doesn't look.
class FindText extends Notifier<String> {
  @override
  String build() => '';

  /// Looks for [text] as you type it.
  void look(String text) => state = text;
}

/// What project [ProjectId]'s Notes' Find looks for, while Notes shows.
final notesFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, ProjectId>((_) => FindText());
