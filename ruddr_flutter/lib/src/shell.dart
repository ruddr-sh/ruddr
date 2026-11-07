import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shell/chat_area.dart';
import 'shell/rail.dart';
import 'shell/title_bar.dart';
import 'shell/window_frame.dart';
import 'theme/palette.dart';

/// The window's content on the page's ground: on a desktop, the title bar
/// over the rail and the chat area.
class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(windowFrameProvider);
    return ColoredBox(
      color: Palette.of(context).page,
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (frame != null) TitleBar(frame: frame),
            const Expanded(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Rail(),
                  Expanded(child: ChatArea()),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
