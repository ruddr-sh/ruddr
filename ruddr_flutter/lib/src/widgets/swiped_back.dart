/// What Android's swipe back moves under the finger, before you let go and it
/// says whether Back goes (A587; small-r9/p1 A): the phone's screen that
/// shows, or a sheet over it. What Back then does is Back's own, from where
/// the finger left it.
abstract interface class SwipedBack {
  /// Whether a swipe moves it now: at rest, its motion on, and Back taking
  /// itself off, never a step back inside it.
  bool get takesSwipe;

  /// The finger takes it, from the screen's [left] edge, or its right.
  void swipeTakes({required bool left});

  /// The finger is [across] of the screen's width from its edge, and [down]
  /// from where it came down, in the screen's points.
  void swipeFollows({required double across, required double down});

  /// Whether the finger still has it: not once something else took it off.
  bool get swipeHolds;

  /// The finger went back to its edge, so you stay: it settles back in its
  /// place.
  void swipeStays();
}
