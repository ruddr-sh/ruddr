import 'package:flutter/foundation.dart' show VoidCallback;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/page.dart';
import '../model/quoted_words.dart' show QuotedWords;
import 'composer.dart' show boxHolds, composerDraftsProvider;
import 'draft_sync.dart' show sentFromHere;
import 'page_pane.dart' show newNoteDraft;
import 'pages_state.dart' show pageViewProvider;

/// What the new note in a card open on a page, a review or an issue is on, as
/// the page's note has it once it's sent.
typedef NewNoteOn = ({String path, String address, QuotedWords? words});

/// Calls [sent] as the new note you're writing on [page], on what [on] says
/// while its card is open, goes from another of your devices (L692): the page
/// has it, from no send of this window's, and its box, the one on every
/// device, is empty. As a comment for GitHub it can go on fewer lines than it's
/// on here, [asComment] (A723). A box you emptied yourself has no such note, and
/// one you typed in since holds your words. Ends as what it answers is called.
VoidCallback hearNewNoteSent(
  WidgetRef ref,
  PageId page, {
  required NewNoteOn? Function() on,
  NewNoteOn? Function()? asComment,
  required VoidCallback sent,
}) {
  NewNoteOn? went;
  void look() {
    final now = on();
    if (now == null || went != now || boxHolds(ref, newNoteDraft(page))) {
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
          entry.kind == PageEntryKind.note &&
          !known.contains(entry.id) &&
          switch (entry.sendId) {
            final sendId? => !sentFromHere(sendId),
            // One a server before S491 took says nothing of whose it is.
            null => false,
          } &&
          switch ((
            path: entry.path ?? '',
            address: entry.address ?? '',
            words: entry.quoted,
          )) {
            final on => on == now || on == comment,
          },
    );
    if (!comes) return;
    went = now;
    look();
  });
  final words = ref.listenManual(
    composerDraftsProvider.select((all) => all[newNoteDraft(page)]),
    (_, _) => look(),
  );
  return () {
    view.close();
    words.close();
  };
}
