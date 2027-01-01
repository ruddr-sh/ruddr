import 'package:flutter_riverpod/misc.dart' show ProviderBase;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart' show chatsProvider;
import 'command_run.dart' show commandRunProvider;
import 'decisions_state.dart' show PanelKind, SidePanel, decisionViewProvider;
import 'files_state.dart';
import 'in_background.dart' show subagentsNowProvider;
import 'issue_glance.dart' show issueReadProvider;
import 'pages_state.dart' show pageViewProvider;
import 'review_state.dart' show reviewProvider;
import 'routines_state.dart' show chatRoutinesProvider;

/// Tells each time something moves that side panel [SidePanel] shows by a watch of
/// its own: a review, a page's or a decision's thread, a file, a chat's routines.
/// What it shows of its chat, and the lists of every chat's pages and decisions, tell
/// for themselves.
///
/// Out of sight, the panel's own views hear nothing until they show ([TickerMode]),
/// and what a stream told meanwhile would come to them a frame after. While this is
/// listened to, they have it in the frame that shows them (A811). It opens no watch:
/// it follows those the panel has open.
final panelReadsProvider = Provider.autoDispose.family<Object, SidePanel>((
  ref,
  panel,
) {
  T? follows<T>(ProviderBase<T> read) =>
      ref.read(read.exists) ? ref.watch(read) : null;
  for (final kind in panel.held) {
    switch (kind) {
      case PanelKind.pages:
        if (panel.agentPage case final page?) follows(pageViewProvider(page));
      case PanelKind.decisions:
        if (panel.decision case final decision?) {
          follows(decisionViewProvider(decision));
        }
      case PanelKind.code:
        if (panel.code.review case final review?) {
          follows(reviewProvider(review));
          follows(pageViewProvider(review));
        }
        for (final named in panel.code.named) {
          _followFiles(ref, follows, named);
        }
        if (panel.code.of case final chat?) {
          final project = ref.watch(
            chatsProvider.select(
              (chats) => chats.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull
                  ?.projectId,
            ),
          );
          if (project != null) {
            _followFiles(ref, follows, FilesOf(project, chat: chat));
          }
        }
      case PanelKind.routines:
        if (panel.routines case (:final of, name: _)?) {
          follows(chatRoutinesProvider(of));
        }
      case PanelKind.background:
        if (panel.background case final held?) {
          follows(subagentsNowProvider(held.of));
          // The commands that stand unfolded in its list.
          for (final id in held.unfolded ?? const <String>[]) {
            follows(commandRunProvider((chat: held.of, id: id)));
          }
        }
      case PanelKind.issue:
        if (panel.issue case final issue?) {
          follows(issueReadProvider((issue.project, issue.number)));
        }
      // Of the chat's own model, or watched only while they show.
      case PanelKind.threads || PanelKind.terminals || PanelKind.find:
        break;
    }
  }
  return Object();
});

/// Follows the worktree that [files] stand in, as far as it's read: its tree, its
/// notes, and the file open.
void _followFiles(
  Ref ref,
  void Function<T>(ProviderBase<T> read) follows,
  FilesOf files,
) {
  final shown = ref.watch(filesFrontProvider(files));
  if (!ref.read(filesWorktreeProvider(shown).exists)) return;
  final worktree = ref.watch(filesWorktreeProvider(shown))?.path;
  if (worktree == null) return;
  final at = (project: shown.project, worktree: worktree);
  follows(filesTreeProvider(at));
  follows(filesNotesProvider(at));
  if (ref.watch(filesPlaceProvider(shown)).file case final file?) {
    follows(
      filesShownProvider((
        project: shown.project,
        worktree: worktree,
        path: file,
      )),
    );
  }
}
