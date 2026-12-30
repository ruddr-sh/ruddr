import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/decision.dart';
import '../shell/decision_history.dart';
import '../shell/decision_view.dart';
import '../shell/mentions.dart';
import '../shell/pages_state.dart' show topicCalled;
import '../shell/read_selection.dart';
import 'page_screen.dart' show ListScreen;

// A decision's history on the phone (design page 23, The phone; A114):
// History in its ⋮ shows it on a screen of its own over the decision, and
// Show a version on another over that, ← going up one level at a time.

/// [id], as the list of decisions has it; null while it isn't there.
Decision? _decisionOf(WidgetRef ref, DecisionId id) => ref.watch(
  decisionsProvider.select(
    (decisions) => decisions.value?.where((each) => each.id == id).firstOrNull,
  ),
);

/// Its code and topic, as its own screen's app bar says them.
String? _named(WidgetRef ref, Decision? decision) => decision == null
    ? null
    : '${decision.codeLabel} · ${topicCalled(ref.watch, decision)}';

/// Decision [id]'s history on the phone, over its screen ([ListScreen]):
/// History over its code and topic, muted, its Find in the app bar
/// ([HistoryFind]; navigation.md, *Doors, menus and keys*, the phone), then
/// the history the desktop's panel shows, without its header
/// ([DecisionHistory]); Show opens a version over it
/// ([DecisionVersionScreen]).
class DecisionHistoryScreen extends ConsumerWidget {
  const DecisionHistoryScreen({super.key, required this.id});

  final DecisionId id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decision = _decisionOf(ref, id);
    return ListScreen(
      title: 'History',
      detail: _named(ref, decision),
      find: HistoryFind(id: id),
      child: MentionsFor(
        chat: decision?.chat,
        note: true,
        child: ReadSelection(
          chat: decision?.chat,
          child: DecisionHistory(id: id, bar: false),
        ),
      ),
    );
  }
}

/// [version] of decision [id] on the phone, read-only, over its history,
/// from Show ([ListScreen]): the version over its code and topic, muted,
/// then the decision as it was, as the desktop's panel shows it, without
/// its header ([DecisionPane]).
class DecisionVersionScreen extends ConsumerWidget {
  const DecisionVersionScreen({
    super.key,
    required this.id,
    required this.version,
  });

  final DecisionId id;
  final int version;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final decision = _decisionOf(ref, id);
    return ListScreen(
      title: 'v$version',
      detail: _named(ref, decision),
      child: MentionsFor(
        chat: decision?.chat,
        note: true,
        child: ReadSelection(
          chat: decision?.chat,
          child: DecisionPane(id: id, version: version, bar: false),
        ),
      ),
    );
  }
}
