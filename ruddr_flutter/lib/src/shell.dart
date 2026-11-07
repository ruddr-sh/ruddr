import 'package:flutter/widgets.dart';

import 'theme/palette.dart';

/// The window's content, on the page's ground.
class Shell extends StatelessWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Palette.of(context).page,
      child: const SizedBox.expand(),
    );
  }
}
