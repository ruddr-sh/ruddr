import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';

/// What draws the field you write in, the one your cursor is in; null while
/// it's in none. What scrolls it keeps where it stands ([StillList.read],
/// [GlideList.holdsSight], the code's rows; A721).
RenderObject? writtenField() {
  final at = _keysAt();
  return at?.findAncestorWidgetOfExactType<EditableText>() == null
      ? null
      : at!.findRenderObject();
}

/// That field itself; null while your cursor is in none.
EditableTextState? writtenBox() =>
    _keysAt()?.findAncestorStateOfType<EditableTextState>();

/// What has the keys, to look up from; null while nothing has.
BuildContext? _keysAt() {
  final at = FocusManager.instance.primaryFocus?.context;
  if (at == null || !at.mounted) return null;
  // As a view goes, its place is read once what's over it has gone, the keys'
  // own place among it, which a debug build lets nobody look up.
  var gone = false;
  assert(() {
    gone = !(at as Element).debugIsActive;
    return true;
  }());
  return gone ? null : at;
}

/// How far down [within] what draws [part] of it was last laid out, whatever
/// glides there still; null for what it doesn't hold.
double? laidOutIn(RenderObject within, RenderObject part) {
  var down = 0.0;
  for (RenderObject? at = part; at != null; at = at.parent) {
    if (at == within) return down;
    if (at.parentData case BoxParentData(:final offset)) down += offset.dy;
  }
  return null;
}
