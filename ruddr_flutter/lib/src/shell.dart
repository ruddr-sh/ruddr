import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shell/chat_area.dart';
import 'shell/chat_name.dart';
import 'shell/context_donut.dart';
import 'shell/pause.dart';
import 'shell/rail.dart';
import 'shell/team.dart';
import 'shell/thread_state.dart';
import 'shell/title_bar.dart';
import 'shell/window_frame.dart';
import 'widgets/least_height.dart';
import 'widgets/system_bars.dart';

/// How tall the rail stays at the least: its header, and Needs you's heading
/// and line in the half of the rest that Needs you takes at most.
const _railLeast = 120.0;

/// The window's content on the page's ground: on a desktop, the title bar
/// over the rail and the chat area. A phone turned sideways, as wide as a
/// desktop's window, gets them too, between Android's bars and clear of the
/// camera's cutout ([BetweenBars]), standing on the keyboard when one is up,
/// as the phone's chat does. A desktop's keyboard takes no room.
class Shell extends ConsumerWidget {
  const Shell({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final frame = ref.watch(windowFrameProvider);
    // Each chat's Allow?s and stops are kept from the start, whether or not
    // its chat is open as they come and go.
    ref.listen(attentionsProvider, (_, _) {});
    // So are the chats seen at a terminal, so that a member whose terminal
    // went reads as ended wherever its row shows later.
    ref.listen(hadTerminalProvider, (_, _) {});
    // And the names kept from a chat's name field and the idle rules as you
    // turned them, which hear each row as it comes until it brings them, and
    // the pauses and resumes you asked for, until the server answers,
    // whether or not their chat or its popover is open.
    ref.listen(keptNamesProvider, (_, _) {});
    ref.listen(keptRulesProvider, (_, _) {});
    ref.listen(keptPausesProvider, (_, _) {});
    return BetweenBars(
      // What you type into rides on the keyboard as it opens and closes,
      // and the thread, which rests on its foot, keeps its newest line in
      // view over it. Android counts the gesture bar the keyboard covers
      // out of the bars' room, so the two never add up.
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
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
                    // Over a keyboard that leaves the rail too little, it
                    // keeps its top, and its foot goes under the keyboard.
                    LeastHeight(
                      least: _railLeast,
                      alignment: Alignment.topCenter,
                      child: Rail(),
                    ),
                    Expanded(child: ChatArea()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
