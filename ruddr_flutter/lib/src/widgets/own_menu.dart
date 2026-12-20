import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/form_factor.dart' show onPhoneProvider;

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

/// The menu of the words selected in a [field], for its
/// `contextMenuBuilder`: on the phone, its items of Flutter's own alone
/// ([ownMenuItems]); on the desktop, the menu Flutter gives a field.
Widget fieldMenu(BuildContext context, EditableTextState field) {
  if (ProviderScope.containerOf(context, listen: false).read(onPhoneProvider)) {
    return AdaptiveTextSelectionToolbar.buttonItems(
      anchors: field.contextMenuAnchors,
      buttonItems: ownMenuItems(field.contextMenuButtonItems),
    );
  }
  // Flutter's own field's, as `TextField` builds it.
  if (SystemContextMenu.isSupportedByField(field)) {
    return SystemContextMenu.editableText(editableTextState: field);
  }
  return AdaptiveTextSelectionToolbar.editableText(editableTextState: field);
}
