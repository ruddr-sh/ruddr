/// What the lines of a decision's and a page's threads mean, said once for
/// both (S904): the numbers of their entries, what you deleted, the latest
/// of yours, where each of a page's threads stands, and what a send of the
/// app's wrote. Each reads a thread's
/// entries as [ThreadFile] and [HeldThreads] give them, and keeps nothing.
///
/// Your words on a decision are notes and answers, and on a page notes and
/// writes: neither thread holds the other's kind, so one rule reads both.
library;

import 'package:ruddr_client/standing.dart' show ThreadStanding;

import '../sent_in.dart';
import 'thread_file.dart';

/// An entry's id: `n` and its number.
final _entryId = RegExp(r'^n([1-9][0-9]*)$');

/// The number of an entry's [id], as 3 for n3; 0 for no such id.
int entryNumberOf(Object? id) =>
    int.tryParse(_entryId.firstMatch('${id ?? ''}')?.group(1) ?? '') ?? 0;

/// The number the next entry of [thread] with an id takes, past those its
/// lines that can't be read may have taken ([ThreadView.lostAfter]).
int nextEntryNumber(List<Map<String, Object?>> thread) =>
    thread.fold(0, (last, entry) {
      final number = entryNumberOf(entry['id']);
      return number > last ? number : last;
    }) +
    ThreadView.lostAfter(thread) +
    1;

/// The ids of yours in [thread] you deleted while they waited to be sent
/// (S81): an answer another of yours replaced goes with it (S136), and so do
/// the writes in a note you deleted.
Set<String> deletedIn(List<Map<String, Object?>> thread) {
  final deleted = {
    for (final entry in thread)
      if (entry case {
        'kind': 'delete' || 'answer',
        'deletes': final String id,
      })
        id,
  };
  if (deleted.isEmpty) return deleted;
  return {
    ...deleted,
    for (final entry in thread)
      if (entry case {
        'kind': 'write',
        'id': final String id,
        'note': final String note,
      } when deleted.contains(note))
        id,
  };
}

/// The number of the latest of yours in [thread], what you deleted aside,
/// and each that [givesNothing] says gives its agent nothing, as a page's
/// may; 0 for none.
int latestOfYours(
  List<Map<String, Object?>> thread, {
  bool Function(Map<String, Object?> entry)? givesNothing,
}) {
  final gone = deletedIn(thread);
  return thread.fold(0, (last, entry) {
    if (entry['kind'] case 'note' || 'answer' || 'write') {
      if (gone.contains(entry['id'])) return last;
      if (givesNothing?.call(entry) ?? false) return last;
      final number = entryNumberOf(entry['id']);
      return number > last ? number : last;
    }
    return last;
  });
}

/// Where each thread of [thread] stands, by the note that starts it,
/// yours or its agent's own (S333), as the app's lists read them
/// ([ThreadStanding]; S621). A note or a write you deleted counts for
/// nothing, and neither does a finding (S131), a team's review's.
Map<String, ThreadStanding> standsIn(
  List<Map<String, Object?>> thread,
) {
  final gone = deletedIn(thread);
  final stands = <String, ThreadStanding>{};
  for (final entry in thread) {
    if (gone.contains(entry['id'])) continue;
    final upTo = entry['upTo'] as int? ?? 0;
    switch (entry) {
      case {'kind': 'note' || 'agentNote', 'id': final String note}:
        stands[note] ??= ThreadStanding(
          entryNumberOf(note),
          agents: entry['kind'] == 'agentNote',
        );
      case {'kind': 'write', 'note': final String note}:
        stands[note]?.wrote(entryNumberOf(entry['id']));
      case {'kind': 'reply', 'note': final String note}:
        stands[note]?.replied();
      case {'kind': 'draft', 'note': final String note}:
        stands[note]?.drafted(
          entryNumberOf(entry['id']),
          byYou: (entry['yourWord'] ?? entry['yours']) == true,
        );
      case {'kind': 'discard', 'note': final String note}:
        stands[note]?.discarded();
      case {'kind': 'posted', 'note': final String note}:
        stands[note]?.posted(switch (entry['sent']) {
          final String sent => entryNumberOf(sent),
          _ => null,
        });
      case {'kind': 'resolve', 'note': final String note}:
        stands[note]?.closed(upTo);
      // As you opened GitHub's thread again (S1006).
      case {'kind': 'reopen', 'note': final String note}:
        stands[note]?.openedAgain();
      case {'kind': 'version', 'answers': final List<Object?> answers}:
        for (final note in answers) {
          stands[note]?.closed(upTo);
        }
    }
  }
  return stands;
}

/// Your entry in [thread] that the app's send [sendId] took already, your
/// edits of it applied ([sentIn]; S491): a send of its id again, as the app
/// sends one whose answer it lost, writes nothing and is answered with it,
/// as a chat's send is (S301). An edit's is its edit, with the words it gave
/// (S497). Null for none, and for a send with no id.
Map<String, Object?>? entrySentAs(
  List<Map<String, Object?>> thread,
  String? sendId,
) => sentIn(thread, sendId, (entry) => entry['sendId']);
