import 'dart:async';

import 'package:flutter/foundation.dart' show listEquals;
import 'package:flutter/material.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/links.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/touch_target.dart';
import 'chat_pages.dart' show ListedRow;
import 'time.dart';
import 'web_page_pane.dart' show addressShownOf;

// A chat's artifacts and links in its Pages, after its open pages (live.md,
// *The chat's Pages*; design page 19's `links`; L118), and its links under
// a new page's field (*A new page*), from the one list.

/// Chat [chat]'s artifacts and links as the server lists them (S103's
/// chat.links), read while a list shows them and again as something comes
/// in the chat, which its row's latest says: none until the server says,
/// or while it can't; a link you remove leaves at once.
final chatLinksProvider = NotifierProvider.autoDispose
    .family<ChatLinksNotifier, ChatLinks, ChatId>(ChatLinksNotifier.new);

class ChatLinksNotifier extends Notifier<ChatLinks> {
  ChatLinksNotifier(this.chat);

  final ChatId chat;

  /// Numbers the reads, so that one that answers after a later one is
  /// left.
  var _reads = 0;

  @override
  ChatLinks build() {
    ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == chat).firstOrNull?.latestAt,
      ),
    );
    final read = ++_reads;
    unawaited(
      ref.watch(backendProvider).links(chat).then(
        (links) {
          if (ref.mounted && read == _reads) state = links;
        },
        // A server that can't say lists none.
        onError: (Object _, StackTrace _) {},
      ),
    );
    return stateOrNull ?? const ChatLinks();
  }

  /// Removes the link to [url] from the chat's Pages, at once here and on
  /// the server, until it goes by again; one the server can't remove is
  /// reported.
  void remove(String url) {
    state = ChatLinks(
      artifacts: state.artifacts,
      links: [
        for (final link in state.links)
          if (link.url != url) link,
      ],
    );
    unawaited(
      ref
          .read(backendProvider)
          .removeLink(chat, url)
          .catchError(
            (Object error, StackTrace stack) => FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stack,
                library: 'ruddr',
                context: ErrorDescription('while removing a link from Pages'),
              ),
            ),
          ),
    );
  }
}

/// Project [project]'s artifacts as the server lists them (S113's
/// projects.artifacts), each naming its chat, the newest first: read while a
/// list shows them, again as something comes in any of its chats, which
/// their rows' latest says, and as a chat joins it or leaves it; none until
/// the server says, or while it can't.
final projectArtifactsProvider = NotifierProvider.autoDispose
    .family<ProjectArtifactsNotifier, List<ArtifactLink>, ProjectId>(
      ProjectArtifactsNotifier.new,
    );

class ProjectArtifactsNotifier extends Notifier<List<ArtifactLink>> {
  ProjectArtifactsNotifier(this.project);

  final ProjectId project;

  /// Numbers the reads, so that one that answers after a later one is
  /// left.
  var _reads = 0;

  @override
  List<ArtifactLink> build() {
    ref.watch(
      chatsProvider.select(
        (chats) => _ChatsLatest([
          for (final chat in chats.value ?? const <Chat>[])
            if (chat.projectId == project) (chat.id, chat.latestAt),
        ]),
      ),
    );
    final read = ++_reads;
    unawaited(
      ref.watch(backendProvider).projectArtifacts(project).then(
        (artifacts) {
          if (ref.mounted && read == _reads) state = artifacts;
        },
        // A server that can't say lists none.
        onError: (Object _, StackTrace _) {},
      ),
    );
    return stateOrNull ?? const [];
  }
}

/// A project's chats as its artifacts follow them: each one's id and its
/// latest, in the window's order, equal to another while those are.
@immutable
final class _ChatsLatest {
  const _ChatsLatest(this.each);

  final List<(ChatId, DateTime?)> each;

  @override
  bool operator ==(Object other) =>
      other is _ChatsLatest && listEquals(other.each, each);

  @override
  int get hashCode => Object.hashAll(each);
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
    return Tooltip(
      message: label,
      child: Semantics(
        button: true,
        label: label,
        child: TouchTarget(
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
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Glyph(Glyphs.x, size: 12, color: palette.ink2),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
