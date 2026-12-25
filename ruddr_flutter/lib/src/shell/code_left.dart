import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'on_show.dart';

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
/// goes, its view still laid out.
class CodeStands extends StatefulWidget {
  const CodeStands({
    super.key,
    required this.onComes,
    this.onLeaves,
    this.rests = false,
    required this.child,
  });

  final VoidCallback onComes;
  final VoidCallback? onLeaves;

  /// Whether it goes as another screen stands over it, and comes as it's on
  /// show again ([OnShow]): the phone's, which is laid out no more there, so
  /// that what changed in it meanwhile moves no line under you (A521).
  final bool rests;
  final Widget child;

  @override
  State<CodeStands> createState() => _CodeStandsState();
}

class _CodeStandsState extends State<CodeStands> {
  /// Whether it's on screen, as it last said.
  var _here = true;

  @override
  void initState() {
    super.initState();
    widget.onComes();
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!widget.rests) return;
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
  Widget build(BuildContext context) => widget.child;
}
