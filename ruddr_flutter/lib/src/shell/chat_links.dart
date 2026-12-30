import 'dart:async';

import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/links.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/first_click.dart';
import '../widgets/glyph.dart';
import '../widgets/touch_target.dart';
import 'chat_pages.dart' show ListedRow;
import 'sent_once.dart' show sendOnce;
import 'time.dart';
import 'web_page_pane.dart' show addressShownOf;
import '../widgets/tip.dart';

// A chat's artifacts and links in its Pages, after its open pages (live.md,
// *The chat's Pages*; design page 19's `links`; L118), and its links under
// a new page's field (*A new page*), from the one list.

/// Chat [chat]'s artifacts and links as the server lists them (S103's
/// chat.links), read while a list shows them and again as something comes
/// in the chat, which its row's latest says: [ChatLinks.unread] until the
/// server first says, a read lost on its way asked again as it's reached,
/// and none from one that can't say; a link you remove leaves at once, and the list is
/// read again once the server took it off.
final chatLinksProvider = NotifierProvider.autoDispose
    .family<ChatLinksNotifier, ChatLinks, ChatId>(ChatLinksNotifier.new);

class ChatLinksNotifier extends Notifier<ChatLinks> {
  ChatLinksNotifier(this.chat);

  final ChatId chat;

  /// Its reads of the chat's list (SPEC §12.5): one that answers after a
  /// later one is left, and so is one asked before a link was removed,
  /// which may still hold it: the removal's own read follows.
  final _reads = KeyedReads<ChatId>();

  /// How many removals are on their way to the server, while which no
  /// read is asked: the server's list may still hold their links, and the
  /// last removal's own read follows it.
  var _removing = 0;

  @override
  ChatLinks build() {
    ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.latestAt,
      ),
    );
    _read(ref.watch(backendProvider));
    return stateOrNull ?? const ChatLinks.unread();
  }

  /// Reads the chat's list from [backend], which lands as its newest read,
  /// once no removal is on its way.
  void _read(Backend backend) {
    if (_removing > 0) return;
    final read = _reads.begin(chat);
    unawaited(
      sendOnce(backend.reach, () => backend.links(chat)).then(
        (links) {
          if (ref.mounted && read.lands) state = links;
        },
        // A server that can't say lists none, or what it said before.
        onError: (Object _, StackTrace _) {
          if (ref.mounted && read.lands && !state.read) {
            state = const ChatLinks();
          }
        },
      ),
    );
  }

  /// Removes the link to [url] from the chat's Pages, at once here and on
  /// the server, until it goes by again; one the server can't remove is
  /// reported.
  void remove(String url) {
    _reads.drop(chat);
    state = ChatLinks(
      artifacts: state.artifacts,
      links: [
        for (final link in state.links)
          if (link.url != url) link,
      ],
      read: state.read,
    );
    final backend = ref.read(backendProvider);
    _removing++;
    unawaited(
      backend
          .removeLink(chat, url)
          .then(
            (_) {
              _removing--;
              if (ref.mounted) _read(backend);
            },
            onError: (Object error, StackTrace stack) {
              _removing--;
              FlutterError.reportError(
                FlutterErrorDetails(
                  exception: error,
                  stack: stack,
                  library: 'ruddr',
                  context: ErrorDescription('while removing a link from Pages'),
                ),
              );
            },
          ),
    );
  }
}

/// [link]'s address as its row says it (design page 19's `.pl-r.lk .w`):
/// with no scheme, and no `/` where that is all its path is.
String linkShownOf(String link) {
  final whole = link.replaceFirst(RegExp('^https?://'), '');
  final slash = whole.indexOf('/');
  return slash >= 0 && slash == whole.length - 1
      ? whole.substring(0, slash)
      : whole;
}

/// The chat's links among [links] that [typed] matches, as a new page's
/// field lists them under it (live.md, *A new page*): those whose address
/// or title holds it, ignoring case, the newest first, five at the most;
/// none for nothing typed.
List<ChatLink> linksMatching(List<ChatLink> links, String typed) {
  final words = typed.trim().toLowerCase();
  if (words.isEmpty) return const [];
  return [
    for (final link in links)
      if (link.url.toLowerCase().contains(words) ||
          (link.title?.toLowerCase().contains(words) ?? false))
        link,
  ].take(5).toList();
}

/// An artifact's row in the chat's Pages (design page 19's `.pl-r` under
/// Artifacts): the web's glyph, its title, else its address, and its
/// version, muted; when it last went by; and the file it was published
/// from, else its address, under them.
class ArtifactRow extends StatelessWidget {
  const ArtifactRow({
    super.key,
    required this.artifact,
    required this.now,
    required this.padding,
    required this.onTap,
  });

  final ArtifactLink artifact;
  final DateTime now;
  final EdgeInsets padding;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ArtifactLink(:url, :title, :path, :version, :at) = artifact;
    return ListedRow(
      leading: Glyph(Glyphs.web, size: 14, color: palette.ink3),
      title: title ?? addressShownOf(url),
      meta: version == null ? null : 'v$version',
      end: Text(
        stampLabel(at, now),
        style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
      ),
      under: path ?? addressShownOf(url),
      padding: padding,
      onTap: onTap,
    );
  }
}

/// A link's row in the chat's Pages (design page 19's `.pl-r.lk`): the
/// web's glyph, its address ([linkShownOf]), local ones marked; when it
/// last went by; and under them its title, and the call it went by in,
/// else its address whole. Resting on it puts × in place of its time, its
/// tip Remove from Pages ([onRemove]). Under a new page's field (its `.np
/// .op`), [named]: its title over its address, else its address alone.
class LinkRow extends StatelessWidget {
  const LinkRow({
    super.key,
    required this.link,
    required this.now,
    required this.padding,
    required this.onTap,
    this.onRemove,
    this.named = false,
  });

  final ChatLink link;
  final DateTime now;
  final EdgeInsets padding;
  final VoidCallback onTap;
  final VoidCallback? onRemove;
  final bool named;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ChatLink(:url, :title, :from, :local, :at) = link;
    final shown = linkShownOf(url);
    final said = [?title, if (from != null) 'from $from'].join(', ');
    final under = named
        ? (title == null ? null : shown)
        : said.isEmpty
        ? url
        : said;
    return ListedRow(
      leading: Glyph(Glyphs.web, size: 14, color: palette.ink4),
      title: named ? title ?? shown : shown,
      meta: local && !named ? 'local' : null,
      end: Text(
        stampLabel(at, now),
        style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
      ),
      cover: switch (onRemove) {
        final onRemove? => _RemoveLink(onTap: onRemove),
        null => null,
      },
      under: under,
      padding: padding,
      onTap: onTap,
    );
  }
}

/// A link's × (design page 19's `.pl-r.lk .x`): on the raised hover's
/// ground, its tip Remove from Pages.
class _RemoveLink extends StatelessWidget {
  const _RemoveLink({required this.onTap});

  final VoidCallback onTap;

  static const label = 'Remove from Pages';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Tip(
      tip: label,
      onPhone: true,
      excludeFromSemantics: true,
      child: Semantics(
        button: true,
        label: label,
        child: TouchTarget(
          child: FirstClickOnly(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: Container(
                  width: 26,
                  height: 26,
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: palette.hoverRaised,
                    borderRadius: BorderRadius.circular(Radii.control(26)),
                  ),
                  child: Glyph(Glyphs.x, size: 12, color: palette.ink2),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
