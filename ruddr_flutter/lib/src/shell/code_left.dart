import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'on_show.dart';
import 'review_code.dart' show CodeLines;

/// A place in a file's code: the line it [reads], by its number in the text it
/// was read in, and how far [down] the view it stood. None for a file left as
/// its page.
abstract interface class CodeSpot {
  CodeLines? get reads;
  double get down;
}

/// Where you left a file's code, [spot], as the view that showed it told it
/// as it went, or as the window that handed it over had it (shell.md,
/// *Opens where you left it*); and where it stands [now], which the view
/// showing it tells.
class CodeLeft<S extends Object> {
  CodeLeft([this.spot]);

  S? spot;

  S? Function()? _here;

  /// Has [here] tell where the code stands, while its view shows it; none
  /// while the view can't tell yet, as before it stands again.
  void tell(S? Function() here) => _here = here;

  /// Stops [here] telling, as its view goes.
  void forget(S? Function() here) {
    if (_here == here) _here = null;
  }

  /// Where the code stands, or else where you left it.
  S? get now => _here?.call() ?? spot;
}

/// Says that the code you read moved, as you scroll it or its folds open:
/// the window keeps where it stands once it rests, for the next start
/// (view_keeper.dart), as a page says it of itself.
class CodeMoves extends ChangeNotifier {
  void moved() => notifyListeners();
}

/// The one [CodeMoves] of the window.
final codeMovesProvider = Provider<CodeMoves>((ref) {
  final moves = CodeMoves();
  ref.onDispose(moves.dispose);
  return moves;
});

/// Code that says as it comes on screen, before it's laid out, and as it
/// goes, its view still laid out: the one door where it stands is kept by,
/// whatever takes it off screen. It goes with its view, and as its view is
/// kept out of sight ([OnShow]): under another screen of the phone's, and in
/// a panel that closes, turns to another of its kinds, or stays built under
/// a project's view, where it may never go (A210). What changed in it
/// meanwhile then moves no line under you as it comes back (A521).
class CodeStands extends StatefulWidget {
  const CodeStands({
    super.key,
    required this.onComes,
    this.onLeaves,
    required this.child,
  });

  final VoidCallback onComes;
  final VoidCallback? onLeaves;
  final Widget child;

  @override
  State<CodeStands> createState() => _CodeStandsState();
}

class _CodeStandsState extends State<CodeStands> {
  /// Whether it's on screen, as it last said: one made out of sight, as in
  /// a chat kept warm, hasn't come yet.
  var _here = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final shown = OnShow.of(context);
    if (shown == _here) return;
    _here = shown;
    shown ? widget.onComes() : widget.onLeaves?.call();
  }

  @override
  void deactivate() {
    if (_here) widget.onLeaves?.call();
    super.deactivate();
  }

  @override
  void activate() {
    super.activate();
    // Moved in one piece, as a chat's panel its preview opened.
    if (_here) widget.onComes();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
