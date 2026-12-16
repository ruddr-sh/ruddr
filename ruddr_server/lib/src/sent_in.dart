/// The entry of [thread] that the app's send [sendId] took already, each
/// entry's own read by [sendIdOf] (S491): a send of that id again, as the
/// app sends one whose answer it lost, writes nothing and is answered with
/// it, as a chat's send is (S301). Null for none, and for a send with no
/// id. A decision's and a page's thread take their sends through it, and a
/// block's on the state (S497).
T? sentIn<T>(
  Iterable<T> thread,
  String? sendId,
  Object? Function(T entry) sendIdOf,
) {
  if (sendId == null) return null;
  for (final entry in thread) {
    if (sendIdOf(entry) == sendId) return entry;
  }
  return null;
}
