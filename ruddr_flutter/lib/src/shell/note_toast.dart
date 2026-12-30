import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../widgets/popover.dart' show PopoversWithin;
import '../widgets/toast.dart';
import 'chat_menu.dart';
import 'message_text.dart' show launchLinkProvider;
import 'notes_state.dart';

/// The toast of a note you deleted, or emptied and left (L133), or sent to
/// an agent (L153): that it was deleted, or the chat it was sent to, its
/// title or its words' first line, and Undo, which brings it back whole,
/// where it stood, a message sent staying sent. One posted as an issue
/// (flags.md) names the issue instead, with Open, which opens it on
/// GitHub. What you deleted unposted says so over its title (A398), or, one
/// draft of it, over its first line (A670), and what you deleted it in, as an
/// issue's Glance, stays open as you click it.
/// Where Start fresh's stands, as that one
/// rises in and fades out, after as long; the server forgets the note once
/// it goes.
class NoteToastLayer extends ConsumerWidget {
  const NoteToastLayer({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final deleted = ref.watch(noteToastProvider);
    final showing = deleted == null ? null : ValueKey(('note', deleted.shown));
    final toast = ToastSwitcher(
      showing: showing,
      alignment: Alignment.bottomRight,
      child: switch (deleted) {
        final deleted? => ToastStay(
          key: showing,
          shown: deleted.shown,
          onGone: () => ref.read(noteToastProvider.notifier).gone(deleted.note),
          child: PopoversWithin.hold(
            deleted.unposted?.within ?? const [],
            ToastFrame(
              child: ToastBody(
                head: Text(
                  switch ((deleted.posted, deleted.sentTo, deleted.unposted)) {
                    (final issue?, _, _) => 'Posted as issue #${issue.number}',
                    (_, final chat?, _) => 'Sent to $chat',
                    (_, _, final unposted?) => unposted.said,
                    _ => 'Note deleted',
                  },
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sizes.rowName,
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                line: Text(
                  deleted.line,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: sizes.rowText,
                    color: palette.ink3,
                  ),
                ),
                action: deleted.posted == null ? 'Undo' : 'Open',
                onOpen: switch (deleted.posted) {
                  final issue? => () => unawaited(
                    ref.read(launchLinkProvider)(
                      issue.url,
                      mode: LaunchMode.externalApplication,
                    ),
                  ),
                  null when !deleted.undoes => null,
                  null => switch ((
                    deleted.review,
                    deleted.issue,
                    deleted.unposted,
                    deleted.project,
                  )) {
                    (final review?, _, _, _) =>
                      () =>
                          ref.read(noteToastProvider.notifier).takeBack(review),
                    (_, final issue?, _, final project?) =>
                      () => ref
                          .read(noteToastProvider.notifier)
                          .takeIssueBack(project, issue),
                    (_, _, final unposted?, _) =>
                      () => ref
                          .read(noteToastProvider.notifier)
                          .undoUnposted(unposted.dropped),
                    _ =>
                      () => ref
                          .read(noteToastProvider.notifier)
                          .undo(deleted.note),
                  },
                },
              ),
            ),
          ),
        ),
        null => const SizedBox.shrink(),
      },
    );
    return FreshToastLayer.placedAtFoot(context, ref, toast);
  }
}
