import 'package:flutter/widgets.dart';

import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart' show PixelBorder;
import 'review_code.dart' show threadFoldHeight;

/// A thread folded to one line under what it's on (round 4's `.th-fold`), as
/// your note's is, one of GitHub's, and a note you've begun: [children] on its
/// card's ground and line. A click opens it, [onOpen]; [label] says it for a
/// screen reader.
class ThreadFoldLine extends StatelessWidget {
  const ThreadFoldLine({
    super.key,
    required this.label,
    required this.onOpen,
    required this.children,
  });

  final String label;
  final VoidCallback onOpen;
  final List<Widget> children;

  /// How tall its line stands, within the room above and under it.
  static const height = 30.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget.heard(
      child: Semantics(
        button: true,
        label: label,
        onTap: onOpen,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onOpen,
            child: Padding(
              padding: const EdgeInsets.symmetric(
                vertical: (threadFoldHeight - height) / 2,
              ),
              child: Container(
                height: height,
                padding: const EdgeInsets.symmetric(horizontal: 10),
                decoration: BoxDecoration(
                  color: palette.page,
                  borderRadius: BorderRadius.circular(Radii.control(height)),
                  border: PixelBorder.allOf(context, color: palette.line2),
                ),
                child: DefaultTextStyle.merge(
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
                  child: Row(spacing: 8, children: children),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
