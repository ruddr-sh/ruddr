import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/page.dart' show PageId;
import '../model/review.dart';
import 'menu_toast.dart' show menuToastProvider;
import 'message_text.dart' show openLinked, opensLink;
import 'review_code.dart' show CodeBlock;

// The links of a Markdown file's page in a review (A706; review.md, *A Markdown
// file reads as its page*): one to a file of the repository opens it, at the
// heading it names, and any other opens as a message's does.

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
/// ([Backend.reviewLinked]), a heading of [from] itself with nothing asked; any
/// other as a message's. One whose file isn't there opens nothing, and says so,
/// by its own name. An answer that comes once it no longer [lands], as after a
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
  if (opensLink(address)) return openLinked(context, ref, Uri.parse(address));
  if (address.startsWith('#')) {
    return opens((
      path: from,
      heading: _decoded(address.substring(1)),
      text: null,
    ));
  }
  final toast = ref.read(menuToastProvider.notifier);
  final ReviewLinked? to;
  try {
    to = at == null
        ? null
        : await ref.read(backendProvider).reviewLinked(page, from, at, address);
  } on Object catch (error) {
    if (!lands()) return;
    toast.show(
      "Couldn't open ${linkNameOf(address)}",
      line: error is Refused ? error.reason : null,
    );
    return;
  }
  if (!lands()) return;
  if (to == null) {
    return toast.show("${linkNameOf(address)} isn't in this repository");
  }
  opens(to);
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
