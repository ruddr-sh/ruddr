import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'phone/machine_foot.dart' show DemoBand;
import 'phone/pair_with_pc.dart' show leaveDemoProvider;
import 'shell/news.dart';
import 'shell/quick_note.dart';
import 'shell/side_panel.dart';
import 'shell/status_bar.dart';
import 'shell/thread_state.dart';
import 'widgets/system_bars.dart';

/// The window's content on the page's ground ([BetweenBars]): the rail, the
/// chat area and the side panel ([WindowBody]), whose top rows are the
/// window's bar, with no title bar over them, and the status bar under them
/// ([StatusBar]). It's a desktop's alone: a tablet and an unfolded phone keep
/// the phone's frame (`FormFactor.ofWindow`; A655).
class Shell extends ConsumerWidget {
  const Shell({super.key});

  /// How many times their sizes a desktop's window draws its widgets, the
  /// window's buttons included: 10% bigger than first drawn (the owner,
  /// 2026-11-09), as the phone draws its screens 7% bigger
  /// ([PhoneShell.zoom]). The app's root zooms it once the window's width
  /// has given the form factor ([AppRoot]), and the window's own sizes stay
  /// the window's ([WindowBody.besideIn]).
  static const zoom = 1.1;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Each chat's Allow?s and stops are kept from the start, whether or not
    // its chat is open as they come and go.
    ref.listen(attentionsProvider, (_, _) {});
    // The server hears as you see a chat and stop seeing it, from the
    // start.
    ref.listen(chatSeenProvider, (_, _) {});
    // The note dialog knows the project you were in last from the start,
    // which it files into where none is in view (design page 20, v2).
    ref.listen(quickNoteProvider, (_, _) {});
    return BetweenBars(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const Expanded(child: WindowBody()),
          // A layer of its own, which what moves above it, as the rail's glide,
          // paints none of (A210).
          RepaintBoundary(
            // The demo's band stands in its place, saying it's the demo,
            // with Leave (A402).
            child: switch (ref.watch(leaveDemoProvider)) {
              final leave? => DemoBand.bar(onLeave: leave),
              null => const StatusBar(),
            },
          ),
        ],
      ),
    );
  }
}
