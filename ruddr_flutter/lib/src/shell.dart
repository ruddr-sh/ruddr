import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'shell/agent_card.dart';
import 'shell/chat_name.dart';
import 'shell/context_donut.dart';
import 'shell/news.dart';
import 'shell/pause.dart';
import 'shell/quick_note.dart';
import 'shell/side_panel.dart';
import 'shell/status_bar.dart';
import 'shell/thread_state.dart';
import 'shell/web_page_pane.dart' show NewPageKeys;
import 'widgets/system_bars.dart';

/// The window's content on the page's ground: the rail, the chat area and
/// the side panel ([WindowBody]), whose top rows are the window's bar on a
/// desktop, with no title bar over them, and the status bar under them
/// ([StatusBar]). An Android screen as big as a desktop's window gets them
/// too, between Android's bars and clear of the camera's cutout
/// ([BetweenBars]), standing on the keyboard when one is up, as the phone's
/// chat does, with the status bar under it. A desktop's keyboard takes no
/// room.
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
    // So are the names kept from a chat's name field and the idle rules as
    // you turned them, which hear each row as it comes until it brings them,
    // and the pauses, resumes and picks you asked for, until the server
    // answers, whether or not their chat or its popover is open.
    ref.listen(keptNamesProvider, (_, _) {});
    ref.listen(keptRulesProvider, (_, _) {});
    ref.listen(keptPausesProvider, (_, _) {});
    ref.listen(keptPicksProvider, (_, _) {});
    // The server hears as you see a chat and stop seeing it, and the rows of
    // Needs you and Not blocking whose count an agent changed are kept from
    // the start (round 2 of design page 2).
    ref.listen(chatSeenProvider, (_, _) {});
    ref.listen(needDotsProvider, (_, _) {});
    // The note dialog knows the project you were in last from the start,
    // which it files into where none is in view (design page 20, v2).
    ref.listen(quickNoteProvider, (_, _) {});
    // Android counts the gesture bar the keyboard covers out of the bars'
    // room, so the two never add up: the room the keyboard took of it is
    // what it has risen into so far.
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    final gestureBar = MediaQuery.viewPaddingOf(context).bottom;
    final taken = gestureBar - MediaQuery.paddingOf(context).bottom;
    return BetweenBars(
      child: DefaultTextStyle(
        style: Theme.of(context).textTheme.bodyMedium!,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              // What you type into rides on the keyboard once it reaches it,
              // and the thread, which rests on its foot, keeps its newest
              // line in view over it.
              child: Padding(
                padding: EdgeInsets.only(
                  bottom: math.max(0, keyboard - gestureBar - StatusBar.height),
                ),
                // Ctrl+T asks for a new page from anywhere in the chat
                // (live.md, *A new page*).
                child: const NewPageKeys(child: WindowBody()),
              ),
            ),
            // The status bar stays where it is, over the gesture bar, as the
            // keyboard rises over it.
            const StatusBar(),
            SizedBox(height: math.max(0, taken)),
          ],
        ),
      ),
    );
  }
}
