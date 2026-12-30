import 'package:flutter/widgets.dart';

import '../model/background_opened.dart';
import '../shell/run_opened.dart';
import '../shell/trail.dart';
import 'page_screen.dart';

/// One of what a chat's agent runs beside its turn on the phone (A766; design
/// page 150's `#phone-sub`), whole, over its chat: a subagent's run or, for a
/// [command], that, as the desktop's panel shows them, under what it was started
/// for and what it is. Back returns to where it was opened from.
class RunScreen extends StatelessWidget {
  const RunScreen({super.key, required this.run, required this.command});

  final RunOf run;
  final bool command;

  @override
  Widget build(BuildContext context) {
    final Place place = (command ? PlaceKind.command : PlaceKind.subagent, run);
    return PlaceHere(
      place: place,
      child: RunTitle(
        run: place,
        builder: (title) => RunTitle.detail(
          run: place,
          builder: (detail) => ListScreen(
            title: title ?? '',
            detail: detail,
            child: command
                ? CommandRunShows(run: run)
                : SubagentRunShows(run: run),
          ),
        ),
      ),
    );
  }
}
