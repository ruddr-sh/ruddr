import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shell/chat_area.dart';
import 'shell/rail.dart';
import 'shell/thread_state.dart';
import 'shell/title_bar.dart';
import 'shell/window_frame.dart';
import 'widgets/system_bars.dart';

/// The window's content on the page's ground: on a desktop, the title bar
/// over the rail and the chat area. A phone turned sideways, as wide as a
/// desktop's window, gets them too, between Android's bars and clear of the
/// camera's cutout ([BetweenBars]).
class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(windowFrameProvider);
    // Each chat's Allow?s and stops are kept from the start, whether or not
    // its chat is open as they come and go.
    ref.listen(attentionsProvider, (_, _) {});
    return BetweenBars(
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
