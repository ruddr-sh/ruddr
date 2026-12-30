import 'package:flutter/widgets.dart';

import '../theme/sizes.dart';

/// [child] in the middle of its room, no wider than a chat's thread reads
/// ([Sizes.threadColumn]), with [around] more on each side for the room it
/// keeps itself: a chat's Threads given the whole window (threads.md;
/// small-r3/p1 A), and, on a tablet, what you read and write in (A655). As
/// wide as its room where the thread has no column, as on a phone.
class InColumn extends StatelessWidget {
  const InColumn({super.key, this.around = 0, required this.child});

  final double around;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    // One tree with a column and with none, so that what it holds keeps its
    // place, its words and its keyboard as a phone folds and unfolds.
    final column = Sizes.of(context).threadColumn ?? double.infinity;
    return Align(
      alignment: Alignment.topCenter,
      heightFactor: 1,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: column + 2 * around),
        child: SizedBox(width: double.infinity, child: child),
      ),
    );
  }
}
