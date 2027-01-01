import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/files.dart' show FilesLinked;
import '../model/page.dart' show PageId;
import '../model/review.dart';
import 'files_state.dart' show FilesAt, FilesOf, filesPlaceProvider;
import 'glance_pane.dart' show GlancePane;
import 'menu_toast.dart' show menuToastProvider;
import 'issue_view.dart' show openNumberLinked;
import 'message_text.dart' show opensLink;
import 'page_reads.dart' show PagesRead;
import 'review_code.dart' show CodeBlock;

// The links of a Markdown file's page in a review (A706; review.md, *A Markdown
// file reads as its page*) and in Files (A731; docs.md, *A Markdown file in
// Files*): one to a file of the repository opens it, at the heading it names,
// and any other opens as a message's does.

/// A click on a link to [address] in [row]'s words, at the [side] they're from:
/// the base's for words that went.
typedef PageLinkTap =
    void Function(CodeBlock row, CodeSide side, String address);

/// Whether a link to [address] opens anything: a page on the web, as a
/// message's ([opensLink]), or a file of the repository. One of any other kind,
/// as one to mail, draws as its words alone.
bool opensOnPage(String? address) => opensLink(address) || _inFiles(address);

bool _inFiles(String? address) =>
    address != null &&
    address.trim().isNotEmpty &&
    !address.startsWith('//') &&
    Uri.tryParse(address)?.hasScheme == false;

/// Opens [address], a link's on the page of [from], a Markdown file of review
/// [page] as it was [at] a commit, null for one with none before it: a file of
/// the repository by [opens], where the server finds it there
/// ([Backend.reviewLinked]), a heading of [from] itself with nothing asked; one
/// to an issue of one of your projects as that issue, ‹ coming back to the
/// review (A770), and any other to the web as a site ([openNumberLinked]). One
/// whose file isn't there opens nothing, and says so, by its own name. An answer that comes once it no longer [lands], as after a
/// click on another link or a move away, does neither (SPEC §12.5).
Future<void> openPageLink(
  BuildContext context,
  WidgetRef ref, {
  required PageId page,
  required String from,
  required String? at,
  required String address,
  required bool Function() lands,
  required void Function(ReviewLinked to) opens,
}) async {
  if (opensLink(address)) {
    return openNumberLinked(
      context,
      ref,
      Uri.parse(address),
      here: GlancePane.asked(context, ref),
      lands: lands,
    );
  }
  if (address.startsWith('#')) {
    return opens((
      path: from,
      heading: _decoded(address.substring(1)),
      text: null,
    ));
  }
  final to = await _found(
    ref,
    address,
    finds: (backend) async =>
        at == null ? null : await backend.reviewLinked(page, from, at, address),
    lands: lands,
  );
  if (to != null) opens(to);
}

/// Opens the file of its repository that a link to [address] leads to, clicked on
/// the page of the Markdown file [from] in [files] (A731), as its worktree stands
/// now ([Backend.filesLinked]): in its place there, at the heading the link names,
/// else from its start ([FilesPlaces.openLinked]). It says that one isn't there,
/// and lands or not, as [openPageLink] does.
Future<void> openFileLink(
  WidgetRef ref, {
  required FilesOf files,
  required FilesAt from,
  required String address,
  required bool Function() lands,
}) async {
  final backend = ref.read(backendProvider);
  final places = ref.read(filesPlaceProvider(files).notifier);
  final (:project, :worktree, :path) = from;
  final FilesLinked? to = address.startsWith('#')
      ? (path: path, heading: _decoded(address.substring(1)))
      : await _found(
          ref,
          address,
          finds: (backend) =>
              backend.filesLinked(project, worktree, path, address),
          lands: lands,
        );
  if (to == null) return;
  int? line;
  if (to.heading case final heading?) {
    try {
      final file = await backend.filesFile(project, worktree, to.path);
      line = await PagesRead.headingLine(to.path, file.text ?? '', heading);
    } on Object {
      // Its text couldn't be read: it opens from its start, where it says why.
    }
  }
  if (!lands()) return;
  places.openLinked((
    project: project,
    worktree: worktree,
    path: to.path,
  ), line: line);
}

/// What [finds] finds of where a link to [address] leads. Null where it finds
/// nothing or can't look, which a toast says by the link's own name, and once the
/// click no longer [lands].
Future<T?> _found<T extends Object>(
  WidgetRef ref,
  String address, {
  required Future<T?> Function(Backend backend) finds,
  required bool Function() lands,
}) async {
  final toast = ref.read(menuToastProvider.notifier);
  final T? to;
  try {
    to = await finds(ref.read(backendProvider));
  } on Object catch (error) {
    if (lands()) {
      toast.show(
        "Couldn't open ${linkNameOf(address)}",
        line: error is Refused ? error.reason : null,
      );
    }
    return null;
  }
  if (!lands()) return null;
  if (to == null) {
    toast.show("${linkNameOf(address)} isn't in this repository");
  }
  return to;
}

/// What a link to [address] names, by its own last word: `models` for
/// `../concepts/models#sizes`.
String linkNameOf(String address) {
  final path = address.split(RegExp('[?#]')).first;
  final names = path.split('/').where((name) => name.isNotEmpty);
  return _decoded(names.lastOrNull ?? address);
}

String _decoded(String written) {
  try {
    return Uri.decodeComponent(written);
  } on ArgumentError {
    return written;
  }
}
