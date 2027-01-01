import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../cupertino.dart'
    show CupertinoTextSelectionToolbar, CupertinoTextSelectionToolbarButton;
import '../material.dart';
import '../theme/form_factor.dart' show onPhoneProvider;
import '../theme/palette.dart';
import '../theme/tokens.dart' show Radii;
import 'touch_target.dart' show TouchTarget;
import 'zoom.dart' show Zoom;

/// The items of a selection's menu on the phone ([onPhoneProvider]), the
/// app's own actions alone (docs.md, *In a chat*; the owner, 2026-12-20:
/// "Can we opt-out from this madness?"): [first], as Start a thread, so
/// that the row never pushes it out of sight; then the items of Flutter's
/// own in [items] that the place offers, Cut, Copy, Paste and Select all,
/// in their order; then [last], as Search. The desktop's menus stay as
/// they were.
///
/// Nothing else in [items] comes in: neither the text action of another app
/// that Android brings to every selection, as a translator's or an
/// assistant's, which Flutter adds as an item of no type of its own
/// ([ContextMenuButtonType.custom]), nor Share, which hands the words to
/// one.
List<ContextMenuButtonItem> ownMenuItems(
  Iterable<ContextMenuButtonItem> items, {
  List<ContextMenuButtonItem> first = const [],
  List<ContextMenuButtonItem> last = const [],
}) => [
  ...first,
  ...items.where((item) => _flutters.contains(item.type)),
  ...last,
];

/// Flutter's own items that a selection's menu on the phone keeps.
const _flutters = {
  ContextMenuButtonType.cut,
  ContextMenuButtonType.copy,
  ContextMenuButtonType.paste,
  ContextMenuButtonType.selectAll,
};

/// [items] with Paste, where Flutter puts its own, after Cut and Copy: a
/// field's come without it while the clipboard holds no text, though the
/// place takes what it holds (A644).
List<ContextMenuButtonItem> withPaste(
  List<ContextMenuButtonItem> items, {
  required VoidCallback onPaste,
}) {
  if (items.any((item) => item.type == ContextMenuButtonType.paste)) {
    return items;
  }
  final after = items.lastIndexWhere(
    (item) =>
        item.type == ContextMenuButtonType.cut ||
        item.type == ContextMenuButtonType.copy,
  );
  return [...items]..insert(
    after + 1,
    ContextMenuButtonItem(
      type: ContextMenuButtonType.paste,
      onPressed: onPaste,
    ),
  );
}

/// [child], the menu of the words selected at [place], with the themes that
/// words there have: Flutter draws it over all there is, in the window's own
/// overlay, and since 3.50 with that one's themes alone. `OnTop` goes by them,
/// so that no menu stands over what opens over its words (L678).
class MenuFrom extends StatefulWidget {
  const MenuFrom({super.key, required this.place, required this.child});

  final BuildContext place;
  final Widget child;

  @override
  State<MenuFrom> createState() => _MenuFromState();
}

class _MenuFromState extends State<MenuFrom> {
  /// As they were when it opened: its place may go before it does.
  late final CapturedThemes _themes;

  @override
  void initState() {
    super.initState();
    _themes = InheritedTheme.capture(
      from: widget.place,
      to: Navigator.maybeOf(widget.place)?.context,
    );
  }

  @override
  Widget build(BuildContext context) => _themes.wrap(widget.child);
}

/// The menu of the words selected in a [field], for its
/// `contextMenuBuilder`: on the phone, its items of Flutter's own alone
/// ([ownMenuItems]); on the desktop, the menu Flutter gives a field.
Widget fieldMenu(BuildContext context, EditableTextState field) =>
    MenuFrom(place: field.context, child: _fieldMenu(context, field));

Widget _fieldMenu(BuildContext context, EditableTextState field) {
  if (ProviderScope.containerOf(context, listen: false).read(onPhoneProvider)) {
    return phoneFieldToolbar(
      context,
      field,
      ownMenuItems(field.contextMenuButtonItems),
    );
  }
  // Flutter's own field's, as `TextField` builds it.
  if (SystemContextMenu.isSupportedByField(field)) {
    return SystemContextMenu.editableText(editableTextState: field);
  }
  return AdaptiveTextSelectionToolbar.editableText(editableTextState: field);
}

/// The phone's menu for a text field, with the actions that field offers.
Widget phoneFieldToolbar(
  BuildContext context,
  EditableTextState field,
  List<ContextMenuButtonItem> items,
) {
  final anchors = field.contextMenuAnchors;
  final glyphs = anchors.secondaryAnchor == null
      ? (startGlyphHeight: 0.0, endGlyphHeight: 0.0)
      : field.getGlyphHeights();
  return _phoneSelectionToolbar(
    context,
    source: field.context,
    selectionBox: field.renderEditable,
    anchors: anchors,
    endpoints: anchors.secondaryAnchor == null
        ? const []
        : field.renderEditable.getEndpointsForSelection(
            field.textEditingValue.selection,
          ),
    startGlyphHeight: glyphs.startGlyphHeight,
    endGlyphHeight: glyphs.endGlyphHeight,
    items: items,
  );
}

/// The phone's menu for words in a selection area.
Widget phoneReadingToolbar(
  BuildContext context,
  SelectableRegionState area,
  List<ContextMenuButtonItem> items,
) {
  final anchors = area.contextMenuAnchors;
  return _phoneSelectionToolbar(
    context,
    source: area.context,
    selectionBox: area.context.findRenderObject()! as RenderBox,
    anchors: anchors,
    endpoints: anchors.secondaryAnchor == null
        ? const []
        : area.selectionEndpoints,
    startGlyphHeight: anchors.secondaryAnchor == null
        ? 0
        : area.startGlyphHeight,
    endGlyphHeight: anchors.secondaryAnchor == null ? 0 : area.endGlyphHeight,
    items: items,
  );
}

/// The phone's menu for words selected in [source] that are no field's of Flutter's
/// and no selection area's, as those of a page you type in (A762): what's selected
/// ends at [endpoints], in [source]'s own box.
Widget phoneWordsToolbar(
  BuildContext context, {
  required BuildContext source,
  required List<TextSelectionPoint> endpoints,
  required double startGlyphHeight,
  required double endGlyphHeight,
  required List<ContextMenuButtonItem> items,
}) {
  final box = source.findRenderObject()! as RenderBox;
  return _phoneSelectionToolbar(
    context,
    source: source,
    selectionBox: box,
    anchors: TextSelectionToolbarAnchors.fromSelection(
      renderBox: box,
      startGlyphHeight: startGlyphHeight,
      endGlyphHeight: endGlyphHeight,
      selectionEndpoints: endpoints,
    ),
    endpoints: endpoints,
    startGlyphHeight: startGlyphHeight,
    endGlyphHeight: endGlyphHeight,
    items: items,
  );
}

/// Flutter sizes the toolbar in the root overlay, but paints it through a
/// follower that inherits the selection's zoom. Lay out and paint it in the
/// same screen coordinates, so the platform toolbar can keep its row in view.
///
/// A touch on it is its own, whatever control stands near under it
/// ([TouchTarget.over]).
Widget _phoneSelectionToolbar(
  BuildContext context, {
  required BuildContext source,
  required RenderBox selectionBox,
  required TextSelectionToolbarAnchors anchors,
  required List<TextSelectionPoint> endpoints,
  required double startGlyphHeight,
  required double endGlyphHeight,
  required List<ContextMenuButtonItem> items,
}) {
  final scale = Zoom.factorOf(source) / Zoom.factorOf(context);
  final ground = StandingOn.floatOver(source);
  if (scale == 1) {
    return TouchTarget.over(
      child: HeldMenu(anchors: anchors, items: items, ground: ground),
    );
  }

  // Flutter's placement already accounts for the screen size of the region,
  // so only the local endpoints and glyph heights need scaling. A single
  // anchor from a secondary click is already in screen coordinates.
  final screenAnchors = anchors.secondaryAnchor == null
      ? anchors
      : TextSelectionToolbarAnchors.fromSelection(
          renderBox: selectionBox,
          startGlyphHeight: startGlyphHeight * scale,
          endGlyphHeight: endGlyphHeight * scale,
          selectionEndpoints: [
            for (final endpoint in endpoints)
              TextSelectionPoint(endpoint.point * scale, endpoint.direction),
          ],
        );
  final toolbarOrigin = (source.findRenderObject()! as RenderBox).localToGlobal(
    Offset.zero,
  );
  return Transform.scale(
    scale: 1 / scale,
    alignment: Alignment.topLeft,
    origin: toolbarOrigin,
    child: TouchTarget.over(
      child: HeldMenu(anchors: screenAnchors, items: items, ground: ground),
    ),
  );
}

/// The menu over the words you hold on the phone, as Android draws its own,
/// or on an iPhone as iOS does, with Flutter's own buttons, but on the ground
/// and in the line that the app's own menus wear (L744): Flutter's takes the
/// page's colour on Android, on which it can't be told from the page in dark,
/// and a grey of its own on an iPhone.
class HeldMenu extends StatelessWidget {
  const HeldMenu({
    super.key,
    required this.anchors,
    required this.items,
    required this.ground,
  });

  final TextSelectionToolbarAnchors anchors;
  final List<ContextMenuButtonItem> items;

  /// What it's drawn on, as [StandingOn.floatOver] says.
  final Color ground;

  /// How tall Android's row stands, its ends round.
  static const _androidRow = 44.0;

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) return const SizedBox.shrink();
    final line = Palette.of(context).line;
    final above = anchors.primaryAnchor;
    final below = anchors.secondaryAnchor ?? above;
    if (Theme.of(context).platform == TargetPlatform.iOS) {
      final buttons = [
        for (final item in items)
          CupertinoTextSelectionToolbarButton.buttonItem(buttonItem: item),
      ];
      // Its shape and its arrow are Flutter's, which draws them round
      // whatever it's given.
      final shaped = CupertinoTextSelectionToolbar(
        anchorAbove: above,
        anchorBelow: below,
        children: buttons,
      ).toolbarBuilder;
      return CupertinoTextSelectionToolbar(
        anchorAbove: above,
        anchorBelow: below,
        toolbarBuilder: (context, above, below, child) => shaped(
          context,
          above,
          below,
          _IPhoneGround(
            above: above,
            below: below,
            ground: ground,
            line: line,
            child: child,
          ),
        ),
        children: buttons,
      );
    }
    return TextSelectionToolbar(
      anchorAbove: above,
      anchorBelow: below,
      toolbarBuilder: (context, child) => Material(
        type: MaterialType.card,
        color: ground,
        elevation: 1,
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(_androidRow / 2),
          side: BorderSide(color: line),
        ),
        child: child,
      ),
      // Android's own whatever the theme's platform, as its row is: a
      // desktop's take a menu's whole width each, and the row shows none.
      children: [
        for (final (index, item) in items.indexed)
          TextSelectionToolbarTextButton(
            padding: TextSelectionToolbarTextButton.getPadding(
              index,
              items.length,
            ),
            onPressed: item.onPressed,
            alignment: AlignmentDirectional.centerStart,
            child: Text(
              AdaptiveTextSelectionToolbar.getButtonLabel(context, item),
            ),
          ),
      ],
    );
  }
}

/// The ground and the line of the iPhone's menu, inside the shape that
/// Flutter cuts it to, whose edge and arrow the line follows. Flutter keeps
/// that shape to itself, so the line's is drawn here to the same figures.
class _IPhoneGround extends SingleChildRenderObjectWidget {
  const _IPhoneGround({
    required this.above,
    required this.below,
    required this.ground,
    required this.line,
    required super.child,
  });

  /// What its arrow points at, on the screen: over it, or under it where it
  /// has no room over it.
  final Offset above;
  final Offset below;
  final Color ground;
  final Color line;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderIPhoneGround(above, below, ground, line);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderIPhoneGround renderObject,
  ) => renderObject
    ..above = above
    ..below = below
    ..ground = ground
    ..line = line
    ..markNeedsPaint();
}

class _RenderIPhoneGround extends RenderProxyBox {
  _RenderIPhoneGround(this.above, this.below, this.ground, this.line);

  Offset above;
  Offset below;
  Color ground;
  Color line;

  /// Its arrow, and its corners.
  static const _arrow = Size(14, 7);
  static const _corner = Radius.circular(Radii.iPhoneMenu);

  /// The edge of what shows of it: its row, the arrow's height in from its
  /// top and its foot, and the arrow at the one that faces the words.
  Path _edge() {
    final row = RRect.fromRectAndRadius(
      Rect.fromLTRB(0, _arrow.height, size.width, size.height - _arrow.height),
      _corner,
    );
    final shape = Path()..addRRect(row);
    final least = _corner.x + _arrow.width / 2;
    if (size.width < 2 * least) return shape;
    final over = above.dy >= size.height - _arrow.height;
    final tip = globalToLocal(
      over ? above : below,
    ).dx.clamp(least, size.width - least);
    final (base, point) = over ? (row.bottom, size.height) : (row.top, 0.0);
    return Path.combine(
      PathOperation.union,
      shape,
      Path()..addPolygon([
        Offset(tip - _arrow.width / 2, base),
        Offset(tip, point),
        Offset(tip + _arrow.width / 2, base),
      ], true),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    context.canvas.drawRect(offset & size, Paint()..color = ground);
    super.paint(context, offset);
    // Its outer half is cut off with the shape's outside, a point staying.
    context.canvas.drawPath(
      _edge().shift(offset),
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2
        ..color = line,
    );
  }
}
