import 'package:flutter/widgets.dart';

/// A widget that stands among words, as a chip, a marker or a link in a
/// line, and grows with them once. Flutter draws what stands among words as
/// many times larger as the text is, so its own words stand at 100 % in it:
/// under a plain [WidgetSpan] they'd grow twice, four times their size at
/// 200 % (A496).
class AmongWords extends WidgetSpan {
  AmongWords({super.alignment, super.baseline, required Widget child})
    : among = child,
      super(child: _At100(child: child));

  /// What stands among the words.
  final Widget among;

  /// How many times its size at 100 % it is drawn among words in [around] at
  /// [scaler], its own room with its words.
  static double times(TextStyle around, TextScaler scaler) =>
      switch (around.fontSize) {
        final size? when size > 0 => scaler.scale(size) / size,
        _ => 1,
      };
}

class _At100 extends StatelessWidget {
  const _At100({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      MediaQuery.withNoTextScaling(child: child);
}
