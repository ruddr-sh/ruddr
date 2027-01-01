import 'package:flutter/widgets.dart';

import '../model/background_opened.dart';
import '../shell/run_opened.dart';
import '../shell/trail.dart';
import 'page_screen.dart';

/// A subagent's run on the phone (A766; design page 150's `#phone-sub`), whole,
/// over its chat, as the desktop's panel shows it, under what it was started for
/// and what it is. Back returns to where it was opened from.
class RunScreen extends StatelessWidget {
  const RunScreen({super.key, required this.run});

  final RunOf run;

  @override
  Widget build(BuildContext context) {
    final Place place = (PlaceKind.subagent, run);
    return PlaceHere(
      place: place,
      child: RunTitle(
        run: place,
        builder: (title) => RunTitle.detail(
          run: place,
          builder: (detail) => ListScreen(
            title: title ?? '',
            detail: detail,
            child: SubagentRunShows(run: run),
          ),
        ),
      ),
    );
  }
}
