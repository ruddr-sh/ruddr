import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart' show onPhoneProvider;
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

/// The menu of the words selected in a [field], for its
/// `contextMenuBuilder`: on the phone, its items of Flutter's own alone
/// ([ownMenuItems]); on the desktop, the menu Flutter gives a field.
Widget fieldMenu(BuildContext context, EditableTextState field) {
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
  if (scale == 1) {
    return TouchTarget.over(
      child: AdaptiveTextSelectionToolbar.buttonItems(
        anchors: anchors,
        buttonItems: items,
      ),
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
      child: AdaptiveTextSelectionToolbar.buttonItems(
        anchors: screenAnchors,
        buttonItems: items,
      ),
    ),
  );
}
