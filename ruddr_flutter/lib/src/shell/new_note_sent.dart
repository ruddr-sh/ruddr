import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/page.dart';
import '../model/quoted_words.dart' show QuotedWords;
import 'composer.dart' show boxHolds, composerDraftsProvider;
import 'draft_sync.dart' show sentFromHere;
import 'kept_boxes.dart' show KeptBox;
import 'pages_state.dart' show pageViewProvider;

/// What the new note in a card open on a page, a review or an issue is on, as
/// the page's note has it once it's sent.
typedef NewNoteOn = ({String path, String address, QuotedWords? words});

/// Calls [sent] as the new note you're writing on [page], on what [on] says
/// and in the box [box] says while its card is open, goes from another of your
/// devices (L692): the page has it, from no send of this window's, and its box,
/// its place's on every device, is empty. As a comment for GitHub it can go on
/// fewer lines than it's on here, [asComment] (A723), and its draft says whose
/// send it is, not the note it begins ([_begunBy]). A box you emptied yourself
/// has no such note, and one you typed in since holds your words. Ends as what
/// it answers is called.
VoidCallback hearNewNoteSent(
  WidgetRef ref,
  PageId page, {
  required NewNoteOn? Function() on,
  required KeptBox? Function() box,
  NewNoteOn? Function()? asComment,
  required VoidCallback sent,
}) {
  NewNoteOn? went;
  void look() {
    final now = on();
    final written = box();
    if (now == null ||
        went != now ||
        written == null ||
        boxHolds(ref, written)) {
      return;
    }
    went = null;
    sent();
  }

  final view = ref.listenManual(pageViewProvider(page), (last, next) {
    final now = on();
    final had = last?.value;
    final has = next.value;
    if (now == null || had == null || has == null) return;
    final known = {for (final entry in had.thread) entry.id};
    final comment = asComment?.call();
    final comes = has.thread.any(
      (entry) =>
          !known.contains(entry.id) &&
          switch (entry.sendId) {
            final sendId? => !sentFromHere(sendId),
            // One a server before S491 took says nothing of whose it is.
            null => false,
          } &&
          switch (_begunBy(entry, has.thread)) {
            final note? => switch ((
              path: note.path ?? '',
              address: note.address ?? '',
              words: note.quoted,
            )) {
              final on => on == now || on == comment,
            },
            null => false,
          },
    );
    if (!comes) return;
    went = now;
    look();
  });
  final words = ref.listenManual(
    composerDraftsProvider.select((all) => all[box()]),
    (_, _) => look(),
  );
  return () {
    view.close();
    words.close();
  };
}

/// The note [entry] begins in its page's [thread]: itself; or, for the draft of
/// a comment for GitHub begun on lines, the note with no words it came with.
/// Null for one that begins none.
PageEntry? _begunBy(PageEntry entry, List<PageEntry> thread) {
  if (entry.kind == PageEntryKind.note) return entry;
  if (entry.kind != PageEntryKind.draft) return null;
  final its = thread.where((each) => each.note == entry.note);
  return switch (its.take(2).toList()) {
    [final note, final first]
        when note.kind == PageEntryKind.note &&
            (note.words ?? '').isEmpty &&
            first.id == entry.id =>
      note,
    _ => null,
  };
}
