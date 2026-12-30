import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../model/review.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import 'message_text.dart' show launchLinkProvider;

// Open in VS Code (BRIEF §3: editing stays in VS Code), as Files and the
// review have it (review.md, *Round 3*; A136): the file in front of you at
// its line, from Files' head or the review's, or a definition's from its
// peek. Lifted from Files for the review (A136).

/// The link that opens the file at [full], its full path, at [line] in VS
/// Code: through WSL's [distro] the server runs in, when it does, else at
/// its full path on this machine.
Uri vsCodeLink(String full, int line, {String? distro}) => switch (distro) {
  final distro? => Uri.parse('vscode://vscode-remote/wsl+$distro$full:$line'),
  null => Uri.parse('vscode://file$full:$line'),
};

/// [path] in full, from the folder at [top]: its `.` and `..` gone, as
/// `../kestrel-optimizer/lib/x.dart` from a chat's folder; as it is when it's
/// full already, as one of the SDK's.
String fullPathOf(String top, String path) {
  if (path.startsWith('/')) return path;
  final parts = top.split('/');
  for (final part in path.split('/')) {
    if (part == '..') {
      if (parts.length > 1) parts.removeLast();
    } else if (part.isNotEmpty && part != '.') {
      parts.add(part);
    }
  }
  return parts.join('/');
}

/// The link that opens [review]'s file at [path], or one of the SDK's at
/// its full path, at [line] in VS Code, where its code lives: in its
/// folder's full path, by the longest of the review's folders' keys that
/// starts it, as the server finds a file's folder, a team's unit's its
/// member's worktree (S131); else in the folder the review reads (S184),
/// a chat's other folders by their paths from it (S130). None while the
/// server doesn't say where that is.
Uri? reviewVsCodeLink(Review review, String path, int line) {
  if (path.startsWith('/')) {
    return vsCodeLink(path, line, distro: review.wslDistro);
  }
  return switch (reviewFileOnDisk(review, path)) {
    (:final folder, path: final inIt) => vsCodeLink(
      fullPathOf(folder, inIt),
      line,
      distro: review.wslDistro,
    ),
    null => null,
  };
}

/// Where the file [review] names [path] is on your PC: its folder's full path,
/// and its path in it, by the folder as [reviewVsCodeLink] finds it. None while
/// the server doesn't say.
({String folder, String path})? reviewFileOnDisk(Review review, String path) {
  ReviewFolder? folder;
  for (final each in review.folders) {
    if (each.key.isEmpty || !path.startsWith('${each.key}/')) continue;
    if (folder == null || each.key.length > folder.key.length) folder = each;
  }
  final inIt = folder == null ? path : path.substring(folder.key.length + 1);
  if (folder?.path case final top?) return (folder: top, path: inIt);
  if (review.path case final top? when !review.ofTeam || folder == null) {
    return (folder: fullPathOf(top, folder?.key ?? ''), path: inIt);
  }
  // A team's unit's file whose worktree the server doesn't say.
  return null;
}

/// Where [change] stands at its head: the first line it adds, else its
/// first line there.
int headLineOf(ReviewChange change) =>
    change.lines
        .where((line) => line.kind == ReviewLineKind.added)
        .firstOrNull
        ?.newLine ??
    change.lines.map((line) => line.newLine).nonNulls.firstOrNull ??
    change.newStart;

/// Open in VS Code for the change in front of you, [front], of [review]'s
/// file [file]: its file at its first line at the head; none for a file
/// the head removed, or one whose folder the review doesn't say
/// ([reviewVsCodeLink]).
({Uri link, int line})? frontVsCode(
  Review? review,
  ReviewFile? file,
  ReviewChange? front,
) {
  if (review == null || file == null || front == null) return null;
  if (file.status == ReviewFileStatus.removed) return null;
  final line = headLineOf(front);
  return switch (reviewVsCodeLink(review, file.path, line)) {
    final link? => (link: link, line: line),
    null => null,
  };
}

/// Opens [link] in VS Code, outside the app.
void openInVsCode(WidgetRef ref, Uri link) => unawaited(
  ref.read(launchLinkProvider)(link, mode: LaunchMode.externalApplication),
);

/// Open in VS Code as an icon (`.ib2`), with its tip: [link], a file at
/// [line].
class VsCodeButton extends ConsumerWidget {
  const VsCodeButton({super.key, required this.link, required this.line});

  final Uri link;
  final int line;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButtonGhost(
    glyph: Glyphs.pop,
    label: 'Open in VS Code',
    tip: 'Open in VS Code, at line $line',
    onPressed: () => openInVsCode(ref, link),
  );
}
