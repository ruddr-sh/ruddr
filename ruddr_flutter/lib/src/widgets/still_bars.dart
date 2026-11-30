import 'package:flutter/widgets.dart';

import '../theme/palette.dart';

/// Where the lines of a popup that opens at once will be while they're on
/// their way, as a definition's in the code or what a name's language says
/// (loading.md, *Motion*): [count] still bars, one a row [rowHeight] tall,
/// in its middle, from [start] in, each as long as a line of text might be,
/// in turn, of the room past it; the lines fade in over them as they come.
/// They never move: nothing loops but a working face (motion.md).
class StillBars extends StatelessWidget {
  const StillBars({
    super.key,
    required this.count,
    required this.rowHeight,
    this.start = 0,
  });

  final int count;
  final double rowHeight;
  final double start;

  /// How thick a bar is, about a line's letters.
  static const thickness = 6.0;

  /// Each bar's length, of the room past [start], in turn.
  static const _lengths = [.56, .74, .42, .68, .5, .8, .36, .62, .46, .7, .54];

  @override
  Widget build(BuildContext context) {
    final color = Palette.of(context).line;
    return ExcludeSemantics(
      child: LayoutBuilder(
        builder: (context, room) {
          final across = (room.maxWidth - start).clamp(0.0, double.infinity);
          return Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              for (var at = 0; at < count; at++)
                SizedBox(
                  height: rowHeight,
                  child: Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: Padding(
                      padding: EdgeInsetsDirectional.only(start: start),
                      child: Container(
                        width: across * _lengths[at % _lengths.length],
                        height: thickness,
                        decoration: BoxDecoration(
                          color: color,
                          borderRadius: BorderRadius.circular(thickness / 2),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
