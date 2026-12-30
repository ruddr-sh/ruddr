import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:hooks_riverpod/misc.dart' show ProviderListenable;

import '../backend/acts.dart' show actedOnEach;
import '../backend/backend.dart';
import '../backend/device_pictures.dart' show DevicePictures;
import '../model/chat.dart';
import '../model/chat_model.dart';
import '../model/count_label.dart';
import '../model/decision.dart' show DecisionId;
import '../model/links.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../model/thread.dart' show webAddressOf;
import '../model/time_order.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/coming_picture.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyList;
import '../widgets/middle_cut.dart';
import '../widgets/menu_keys.dart' show MenuEntry;
import '../widgets/popover.dart' show RightClickMenu;
import '../widgets/reported.dart';
import '../widgets/swipe_away.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'chat_avatar.dart';
import 'chat_draws.dart';
import 'chat_links.dart';
import 'project_kept.dart';
import 'chat_models.dart'
    show chatDecisionProvider, liveChatModelProvider, modelPagesProvider;
import 'decisions_state.dart';
import 'in_turn.dart';
import 'list_spots.dart';
import 'find_field.dart';
import 'found_rows.dart';
import 'list_groups.dart';
import 'live_pages.dart';
import 'mentions.dart' show ChatNames, chatNamesProvider;
import 'message_text.dart' show openWebPage;
import 'pages_state.dart';
import 'time.dart';
import '../widgets/unselected.dart';
import 'read_selection.dart';
import 'web_page_pane.dart'
    show LiveMore, LivePageRow, addressShownOf, showSite;
import 'on_its_way.dart';
import 'page_card.dart' show pageGlyph;
import 'trail.dart';

// A chat's pages from its header's Pages (design page 9, *The chat's pages*;
// navigation.md, *One door per kind* and *Every list in three groups*):
// the list it opens in the side panel.

/// A page as the chat's list shows it: its row, when its latest version
/// came, what of it waits on you or on its agent, and its agent's name.
@immutable
class ListedPage {
  const ListedPage({
    required this.page,
    required this.at,
    this.standing = const PageStanding(),
    this.agent = '',
  });

  final AgentPage page;

  /// When its latest version came, as its thread says, or when it opened
  /// while its thread hasn't come, or has no version after its first; null
  /// for a page opened before the server kept when.
  final DateTime? at;

  /// What of it waits, by kind, and so where it stands.
  final PageStanding standing;

  /// The name of the agent of the chat that holds it, as what waits on it
  /// says it.
  final String agent;

  @override
  bool operator ==(Object other) =>
      other is ListedPage &&
      other.page == page &&
      other.at == at &&
      other.standing == standing &&
      other.agent == agent;

  @override
  int get hashCode => Object.hash(page, at, standing, agent);
}

/// A chat's list of pages (How it behaves 2; design page 14): its own, by
/// where each stands, and its project's others; each the latest first. A
/// project's holds every page of its chats as its own, and no others
/// (L121).
@immutable
class ChatPages {
  const ChatPages({required this.own, required this.others});

  /// Its own pages, by where each stands, a group for each that holds any.
  final Map<Standing, List<ListedPage>> own;

  final List<ListedPage> others;

  @override
  bool operator ==(Object other) =>
      other is ChatPages &&
      Standing.values.every(
        (standing) => listEquals(other.own[standing], own[standing]),
      ) &&
      listEquals(other.others, others);

  @override
  int get hashCode => Object.hash(
    Object.hashAll([
      for (final standing in Standing.values)
        Object.hashAll(own[standing] ?? const <ListedPage>[]),
    ]),
    Object.hashAll(others),
  );
}

/// [page] as a list shows it, its latest version and its thread [view],
/// and [standing], what of it waits.
ListedPage _listedOf(
  Ref ref,
  AgentPage page,
  AgentPageView? view,
  PageStanding standing,
) {
  final made = view?.thread
      .where((entry) => entry.kind == PageEntryKind.version)
      .lastOrNull;
  return ListedPage(
    page: page,
    at: made?.at ?? page.openedAt,
    standing: standing,
    // A review no chat holds is never listed as a page: no agent's.
    agent: switch (page.chat) {
      final chat? => ref.watch(agentNameProvider(chat)),
      null => '',
    },
  );
}

/// [held], a page as a chat's model or a project's kept list holds it, as
/// a list shows it, with [asked], the questions asked on it as that holds
/// them: its row, its version's time and what of it waits, counted as a
/// chat's model's are ([pageStandingOf]), with no page's own view read.
ListedPage _listedFrom(Ref ref, ChatPageState held, List<ChatDecision> asked) =>
    _listedOf(ref, held.page, held.view, _standingFrom(held, asked));

/// What of [held] waits, with [asked], as [_listedFrom] says.
PageStanding _standingFrom(ChatPageState held, List<ChatDecision> asked) {
  final ChatPageState(:page, :view) = held;
  return pageStandingOf(
    view,
    [for (final ChatDecision(:decision) in asked) decision],
    toSend: notesToSendOn(page, view, [
      for (final ChatDecision(:decision, :view) in asked)
        (decision, view.thread),
    ]),
  );
}

/// Page [id] as a list shows it, as whoever holds it has it
/// ([heldPageProvider], A138), its questions as that model holds them, so
/// that the list is whole in its first frame. Null while no model the
/// stream keeps current holds it, as one an archived chat holds alone,
/// whose model, read once as it opened, would stand as it was then.
final _heldListedPageProvider = Provider.autoDispose
    .family<ListedPage?, PageId>((ref, id) {
      final held = ref.watch(heldPageProvider(id));
      if (held == null) return null;
      return _listedFrom(ref, held.state, [
        for (final question in held.state.questions)
          ?ref.watch(chatDecisionProvider((held.chat, question))),
      ]);
    });

/// Page [PageId] as a list shows it, as project [ProjectId]'s kept list
/// holds it (S173), its questions as that list holds them; null while the
/// list hasn't come, or holds no such page. Each read alone from the list,
/// so that a change of another page, a question asked on another, or an
/// artifact recounts none of it.
final _keptListedPageProvider = Provider.autoDispose
    .family<ListedPage?, (ProjectId, PageId)>((ref, of) {
      final (project, id) = of;
      final held = ref.watch(
        projectKeptProvider(project).select((kept) => kept.value?.pages[id]),
      );
      if (held == null) return null;
      return _listedFrom(ref, held, [
        for (final question in held.questions)
          ?ref.watch(
            projectKeptProvider(
              project,
            ).select((kept) => kept.value?.questions[question]),
          ),
      ]);
    });

/// Page [PageId] of project [ProjectId] as a list shows it: as whoever
/// holds it has it ([_heldListedPageProvider]); else, for a page no live
/// model holds, as an archived chat's, as the project's kept list holds
/// it ([_keptListedPageProvider]), which the server keeps current (S173).
/// Null while neither has it.
final _listedPageProvider = Provider.autoDispose
    .family<ListedPage?, (ProjectId, PageId)>(
      (ref, of) =>
          ref.watch(_heldListedPageProvider(of.$2)) ??
          ref.watch(_keptListedPageProvider(of)),
    );

/// Page [id]'s row as every list reads it, from whoever holds it
/// ([agentPageProvider]), for which chat's list, which project's and
/// whether dropped.
AgentPage? _rowOf(Ref ref, PageId id) => ref.watch(agentPageProvider(id));

/// Pages' ids, equal when they hold the same ones, so that a list of them
/// is read again only when one comes or goes.
@immutable
class _PageIds {
  _PageIds(Iterable<PageId> ids)
    : ids = List.unmodifiable(
        ids.toSet().toList()..sort((a, b) => a.value.compareTo(b.value)),
      );

  /// In the order they were opened.
  final List<PageId> ids;

  @override
  bool operator ==(Object other) =>
      other is _PageIds && listEquals(other.ids, ids);

  @override
  int get hashCode => Object.hashAll(ids);
}

/// The ids of project [ProjectId]'s pages that live chat models hold
/// (A138), in the order they were opened.
final _heldPageIdsProvider = Provider.autoDispose.family<_PageIds, ProjectId>(
  (ref, project) => ref.watch(
    modelPagesProvider.select(
      (held) => _PageIds([
        for (final (_, pages) in held)
          for (final MapEntry(key: id, value: state) in pages.entries)
            if (state.page.project == project) id,
      ]),
    ),
  ),
);

/// How many of project [ProjectId]'s pages that live chat models hold wait
/// on you: what the window knows of them with nothing read, for the rail
/// until the server's number comes (A440).
final heldPagesWaitingProvider = Provider.autoDispose.family<int, ProjectId>(
  (ref, project) => [
    for (final id in ref.watch(_heldPageIdsProvider(project)).ids)
      if (ref.watch(_heldListedPageProvider(id)) case final listed?
          when !listed.page.dropped &&
              !listed.page.review &&
              listed.standing.standing == Standing.waiting)
        id,
  ].length,
);

/// The ids of project [ProjectId]'s pages the window holds (S173): those a
/// live chat model holds as the project's ([_heldPageIdsProvider]), and
/// those its kept list holds, an archived chat's among them, in the order
/// they were opened.
final _projectPageIdsProvider = Provider.autoDispose
    .family<_PageIds, ProjectId>((ref, project) {
      final held = ref.watch(_heldPageIdsProvider(project));
      final kept = ref.watch(
        projectKeptProvider(project).select((kept) => kept.value?.pages),
      );
      return kept == null ? held : _PageIds([...held.ids, ...kept.keys]);
    });

/// Page [PageId]'s row as project [ProjectId]'s lists read it (S173): from
/// whoever holds it ([heldPageProvider]), else from the project's kept
/// list, which the server keeps current; never from the global list of
/// the pages' rows, which a page the kept list holds alone may have come
/// to stand ahead of, or behind.
AgentPage? _projectRowOf(Ref ref, ProjectId project, PageId id) =>
    ref.watch(heldPageProvider(id).select((held) => held?.state.page)) ??
    ref.watch(
      projectKeptProvider(
        project,
      ).select((kept) => kept.value?.pages[id]?.page),
    );

/// Project [project]'s pages as the window holds them (S173): those a live
/// chat model holds, before the kept list comes too, as Projects opens or
/// after a reconnect, whatever the list last told; and those the kept list
/// holds that none does, an archived chat's. Each one's row as its holder
/// has it ([_projectRowOf]): the ids of those [lists] takes, none its agent
/// dropped, nor a review, which is never a page (A156).
List<PageId> _projectPagesOf(
  Ref ref,
  ProjectId? project,
  bool Function(AgentPage row) lists,
) {
  if (project == null) return const [];
  return [
    for (final id in ref.watch(_projectPageIdsProvider(project)).ids)
      if (_projectRowOf(ref, project, id) case final row?
          when lists(row) && !row.dropped && !row.review)
        id,
  ];
}

/// The pages chat [id] holds, which its agent hasn't dropped (S83), none a
/// review, which is never a page (A156), in no order: those its model
/// holds (S166, A138), with or without the pages' rows, each as whoever
/// holds it has it; none while that model is on its way. An archived
/// chat's, whose model the stream doesn't keep, those its project's pages
/// the window holds ([_projectPagesOf], S173).
final chatOwnPagesProvider = Provider.autoDispose
    .family<List<ListedPage>, ChatId>(
      (ref, id) => ref.watch(_ownPagesProvider(id)) ?? const [],
    );

/// Whether what tells chat [id]'s own pages has told them yet
/// ([chatOwnPagesProvider]).
final chatOwnPagesToldProvider = Provider.autoDispose.family<bool, ChatId>(
  (ref, id) => _archived(ref, id)
      ? ref.watch(_ownPagesProvider(id)) != null
      : ref.watch(liveChatModelProvider(id).select((model) => model != null)),
);

bool _archived(Ref ref, ChatId id) => ref.watch(
  chatsProvider.select(
    (chats) =>
        chats.value?.where((each) => each.id == id).firstOrNull?.archived ??
        false,
  ),
);

/// How many of chat [id]'s own pages wait on you, for its door; null for none
/// of its own ([chatOwnPagesProvider]). It's counted at one go, by the rules
/// its list goes by ([_standingFrom]), keeping nothing for each page: a chat
/// that opens needs the count alone, and the list reads each page apart once
/// it shows (A692). It's counted again as one of the pages it goes by moves,
/// never for another chat's.
final chatPagesWaitingProvider = Provider.autoDispose.family<int?, ChatId>((
  ref,
  id,
) {
  int? waitingOf(Iterable<PageStanding> own) => own.isEmpty
      ? null
      : own.where((each) => each.standing == Standing.waiting).length;

  final model = _archived(ref, id)
      ? null
      : ref.watch(
          liveChatModelProvider(id).select(
            (model) => model == null
                ? null
                : (pages: model.pages, decisions: model.decisions),
          ),
        );
  if (model == null) {
    final own = ref.watch(chatOwnPagesProvider(id));
    return waitingOf([for (final listed in own) listed.standing]);
  }
  final acted = actedOnEach(ref, chatPageActs);
  final decided = actedOnEach(ref, chatDecisionActs);
  final viewed = actedOnEach(ref, chatDecisionViewActs);
  // As [chatDecisionProvider] has it: from this model, else as it says.
  ChatDecision? askedBy(ChatId chat, DecisionId question) {
    final held = chat == id ? model.decisions[question] : null;
    if (held == null) return ref.watch(chatDecisionProvider((chat, question)));
    return ChatDecision(
      decided(question, held.decision),
      viewed(question, (id: question, view: held.view)).view,
    );
  }

  final held = ref.watch(
    heldPagesProvider.select(
      (held) => _HeldPages([for (final key in model.pages.keys) ?held[key]]),
    ),
  );
  return waitingOf([
    for (final each in held.pages)
      if (acted(each.state.page.id, each.state) case final state
          when state.page.chat == id &&
              !state.page.dropped &&
              !state.page.review)
        _standingFrom(state, [
          for (final question in state.questions) ?askedBy(each.chat, question),
        ]),
  ]);
});

/// Some pages as the live models hold them: the same as others while each is
/// the very state it was, so that what's counted from them stands.
@immutable
class _HeldPages {
  const _HeldPages(this.pages);

  final List<HeldPage> pages;

  @override
  bool operator ==(Object other) =>
      other is _HeldPages &&
      other.pages.length == pages.length &&
      pages.indexed.every(
        (each) =>
            identical(each.$2.state, other.pages[each.$1].state) &&
            each.$2.chat == other.pages[each.$1].chat,
      );

  @override
  int get hashCode => Object.hashAll([
    for (final HeldPage(:state) in pages) identityHashCode(state),
  ]);
}

/// [chatOwnPagesProvider], null while chat [id]'s model is on its way, or
/// an archived one's project's kept list is, for its list to wait on.
final _ownPagesProvider = Provider.autoDispose
    .family<List<ListedPage>?, ChatId>((ref, id) {
      final (:archived, :project) = ref.watch(
        chatsProvider.select((chats) {
          final chat = chats.value?.where((each) => each.id == id).firstOrNull;
          return (archived: chat?.archived ?? false, project: chat?.projectId);
        }),
      );
      if (archived) {
        if (project == null) return const [];
        if (!ref.watch(
          projectKeptProvider(project).select((kept) => kept.hasValue),
        )) {
          return null;
        }
        return [
          for (final page in _projectPagesOf(
            ref,
            project,
            (row) => row.chat == id,
          ))
            ?ref.watch(_listedPageProvider((project, page))),
        ];
      }
      final pages = ref.watch(
        liveChatModelProvider(id).select((model) => model?.pages),
      );
      if (pages == null) return null;
      return [
        for (final page in pages.keys)
          if (_rowOf(ref, page) case final row?
              when row.chat == id && !row.dropped && !row.review)
            ?ref.watch(_heldListedPageProvider(page)),
      ];
    });

/// How far the pages of chat [chat], or of [project], are read: on their
/// way while a chat's model is ([chatOwnPagesProvider]); an archived
/// chat's and a project's as the project's kept list is (S173), failed
/// while it can't be read.
AsyncValue<void> _pagesReadingOf(
  WidgetRef ref, {
  ChatId? chat,
  ProjectId? project,
}) {
  var kept = project;
  if (chat != null) {
    final (:archived, :projectId) = ref.watch(
      chatsProvider.select((chats) {
        final of = chats.value?.where((each) => each.id == chat).firstOrNull;
        return (archived: of?.archived ?? false, projectId: of?.projectId);
      }),
    );
    if (!archived) {
      return ref.watch(_ownPagesProvider(chat)) == null
          ? const AsyncLoading()
          : const AsyncData(null);
    }
    kept = projectId;
  }
  if (kept == null) return const AsyncData(null);
  return ref.watch(projectKeptProvider(kept).select(readingOf));
}

/// Chat [id]'s list of pages: those it holds, by where each stands, as its
/// model holds them ([chatOwnPagesProvider]), then the others of its
/// project, as the window holds them ([_projectPagesOf], S173), each the
/// latest first, one with no time last; none its agent dropped (S83),
/// until it brings it back, and none its own list holds.
final chatPagesProvider = Provider.autoDispose.family<ChatPages, ChatId>((
  ref,
  id,
) {
  final own = ref.watch(chatOwnPagesProvider(id));
  final ProjectId? project =
      ref.watch(_projectOf(id)) ?? own.firstOrNull?.page.project;
  final owned = {for (final listed in own) listed.page.id};
  final others = [
    for (final page in _projectPagesOf(
      ref,
      project,
      (row) => row.chat != id && row.project == project,
    ))
      if (!owned.contains(page))
        ?ref.watch(_listedPageProvider((project!, page))),
  ];
  return ChatPages(own: _byStanding(own), others: _latestFirst(others));
});

/// Project [id]'s list of pages (L121; shell.md, *A Projects view*): every
/// page of its chats, as the window holds them ([_projectPagesOf], S173),
/// an archived chat's too, by where each stands, each the latest first;
/// none an agent dropped (S83).
final projectPagesProvider = Provider.autoDispose.family<ChatPages, ProjectId>((
  ref,
  id,
) {
  return ChatPages(
    own: _byStanding([
      for (final page in _projectPagesOf(ref, id, (row) => row.project == id))
        ?ref.watch(_listedPageProvider((id, page))),
    ]),
    others: const [],
  );
});

/// [pages] by where each stands, a group for each that holds any, each the
/// latest first.
Map<Standing, List<ListedPage>> _byStanding(List<ListedPage> pages) {
  final byStanding = <Standing, List<ListedPage>>{};
  for (final listed in _latestFirst(pages)) {
    (byStanding[listed.standing.standing] ??= []).add(listed);
  }
  return byStanding;
}

/// [pages], the latest first; of those as late, the one opened last first.
List<ListedPage> _latestFirst(List<ListedPage> pages) {
  final indexed = pages.indexed.toList()
    ..sort((a, b) {
      final byTime = laterFirst(a.$2.at, b.$2.at);
      return byTime != 0 ? byTime : b.$1.compareTo(a.$1);
    });
  return [for (final (_, page) in indexed) page];
}

/// What a page's row says after its version of what stands it where it is
/// (design page 14's `.pl-r .w span`): waiting on you, how many of its
/// questions, of your notes to send and of its threads wait on you, in that
/// order; answered, how many of its questions and threads wait on its
/// agent; settled, nothing.
List<String> standsLabel(ListedPage listed) {
  final ListedPage(:standing, :agent) = listed;
  switch (standing.standing) {
    case Standing.waiting:
      return [
        if (standing.questions > 0) countLabel(standing.questions, 'question'),
        if (standing.toSend > 0) notesToSendLabel(standing.toSend),
        if (standing.threads > 0) countLabel(standing.threads, 'thread'),
      ];
    case Standing.answered:
      final waiting = standing.questionsOnAgent + standing.threadsOnAgent;
      final kinds = [
        if (standing.questionsOnAgent > 0)
          countLabel(standing.questionsOnAgent, 'question'),
        if (standing.threadsOnAgent > 0)
          countLabel(standing.threadsOnAgent, 'thread'),
      ];
      return [
        '${kinds.join(' and ')} ${waiting == 1 ? 'waits' : 'wait'} on $agent',
      ];
    case Standing.settled:
      return const [];
  }
}

/// The style your lists of pages take on the phone, true, or the desktop,
/// false, as the server keeps it (pages.md, *One style everywhere*): none
/// until it says, then the one you turn them to, which every list takes at
/// once and the server keeps.
final pagesStyleProvider =
    NotifierProvider.family<PagesStyleNotifier, PagesStyle?, bool>(
      PagesStyleNotifier.new,
    );

class PagesStyleNotifier extends Notifier<PagesStyle?> {
  PagesStyleNotifier(this.phone);

  final bool phone;

  @override
  PagesStyle? build() {
    // A style the server can't say is a list, until you turn it.
    unawaited(
      ref
          .watch(backendProvider)
          .pagesStyle(phone: phone)
          .then(_heard, onError: (Object _, StackTrace _) => _heard(null)),
    );
    return null;
  }

  /// Takes [kept], the server's, unless you turned the style meanwhile.
  void _heard(PagesStyle? kept) {
    if (ref.mounted && state == null) state = kept ?? PagesStyle.list;
  }

  /// The styles sent to the server, each after the one before it has gone,
  /// so that it keeps the last you chose however quickly you turn them.
  Future<void> _sent = Future.value();

  /// Turns your lists of pages to the next style, list, pictures, gallery
  /// and back to the list, which the server keeps: sent once the style
  /// turned before has gone, one that can't go reported.
  void turn() {
    final style = (state ?? PagesStyle.list).next;
    state = style;
    final backend = ref.read(backendProvider);
    _sent = _sent.then(
      (_) => backend
          .keepPagesStyle(style, phone: phone)
          .catchError(
            (Object error, StackTrace stack) =>
                reportError(error, stack, "while keeping the pages' style"),
          ),
    );
  }
}

/// Version [key].$2 of page [key].$1 pictured in the dark theme, [key].$3
/// true, or the light (S93): held once it comes, as a version's picture stays
/// as it was taken, while a list shows it, and among the device's pictures
/// after ([DevicePictures.drawn]); none while the server can't picture it,
/// which a list asks again as it shows the page again.
final pagePictureProvider = FutureProvider.autoDispose
    .family<Uint8List?, (PageId, int, bool)>((ref, key) {
      final (id, version, dark) = key;
      final backend = ref.watch(backendProvider);
      final (:bytes, :left) = backend.pictures.drawn(
        'page ${id.value} v$version ${dark ? 'dark' : 'light'}',
        () => backend.agentPagePicture(id, version, dark: dark),
      );
      ref.onDispose(left);
      return bytes;
    }, retry: (_, _) => null);

/// The artifact at [key].$2, chat [key].$1's, pictured in the dark theme,
/// [key].$4 true, or the light (S113), at its version [key].$3, which a
/// publish moves on: held as a page's is ([pagePictureProvider]); none once
/// its file has gone or while the server can't picture it, which a list
/// asks again as it shows the artifact again.
final artifactPictureProvider = FutureProvider.autoDispose
    .family<Uint8List?, (ChatId, Uri, int?, bool)>((ref, key) {
      final (chat, url, version, dark) = key;
      final backend = ref.watch(backendProvider);
      final (:bytes, :left) = backend.pictures.drawn(
        'artifact ${chat.value} $url v$version ${dark ? 'dark' : 'light'}',
        () => backend.artifactPicture(chat, url, dark: dark),
      );
      ref.onDispose(left);
      return bytes;
    }, retry: (_, _) => null);

/// [page]'s picture (design page 15's `.th`): its latest version's top, in
/// the app's theme, [width] wide at 16 by 10, its corners rounded and its
/// line inside its edge, on the surface until it comes, when it fades in,
/// as a decision's capture does (pages.md, *Motion*). It is decoded at
/// about the size it's drawn, not at its own 1,280 by 800.
class PagePicture extends ConsumerWidget {
  const PagePicture({super.key, required this.page, required this.width});

  final AgentPage page;
  final double width;

  /// Its width by its height, as the server takes it.
  static const shape = 16 / 10;

  /// The pixels its decoded width rounds up to a whole step of, so that a
  /// panel dragged wider decodes it again only now and then.
  static const decodeStep = 32;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shown = (page.id, page.latestVersion, dark);
    // A review has no version to picture (A101): its mark on a plain tile.
    if (page.review) {
      return _Picture(
        shown: shown,
        bytes: null,
        plain: true,
        glyph: Glyphs.review,
        width: width,
      );
    }
    return _Picture(
      shown: shown,
      bytes: ref.watch(pagePictureProvider(shown)).value,
      width: width,
    );
  }
}

/// [artifact]'s picture, chat [chat]'s (design page 15's round 2, `.th`):
/// the top of the file it was last published from, in the app's theme, as
/// a page's picture is drawn; one whose file has gone, or that the server
/// can't picture, its mark on a plain tile (`.th.none`), fading in as a
/// picture does.
class ArtifactPicture extends ConsumerWidget {
  const ArtifactPicture({
    super.key,
    required this.chat,
    required this.artifact,
    required this.width,
  });

  final ChatId chat;
  final ArtifactLink artifact;
  final double width;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dark = Theme.of(context).brightness == Brightness.dark;
    final shown = (chat, artifact.url, artifact.version, dark);
    final picture = ref.watch(artifactPictureProvider(shown));
    return _Picture(
      shown: shown,
      bytes: picture.value,
      plain: picture.hasError || (picture.hasValue && picture.value == null),
      width: width,
    );
  }
}

/// A picture of a page or an artifact (design page 15's `.th`): [bytes],
/// known as [shown], [width] wide at 16 by 10, its corners rounded and its
/// line inside its edge, on the surface until it comes, when it fades in;
/// [plain], none to come, the web's mark, or [glyph], on the well's ground
/// in its place. It is decoded at about the size it's drawn, not at its own
/// 1,280 by 800.
class _Picture extends StatelessWidget {
  const _Picture({
    required this.shown,
    required this.bytes,
    required this.width,
    this.plain = false,
    this.glyph = Glyphs.web,
  });

  final Object shown;
  final Uint8List? bytes;
  final double width;
  final bool plain;
  final GlyphData glyph;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final bytes = this.bytes;
    final pixels = width * MediaQuery.devicePixelRatioOf(context);
    final decoded =
        (pixels / PagePicture.decodeStep).ceil() * PagePicture.decodeStep;
    // A picture alone in the page, a box (look.md, *Corners*).
    final shape = BorderRadius.circular(Radii.card);
    return SizedBox(
      width: width,
      child: AspectRatio(
        aspectRatio: PagePicture.shape,
        child: Container(
          clipBehavior: Clip.antiAlias,
          decoration: BoxDecoration(
            color: palette.surface,
            borderRadius: shape,
          ),
          // Its line inside its edge, over the picture, as the page's
          // outline is.
          foregroundDecoration: BoxDecoration(
            borderRadius: shape,
            border: PixelBorder.allOf(context, color: palette.line),
          ),
          child: ComingPicture(
            of: shown,
            bytes: bytes,
            empty: plain
                ? ColoredBox(
                    key: const ValueKey('plain'),
                    color: palette.well,
                    child: Center(
                      child: Glyph(glyph, size: 20, color: palette.ink4),
                    ),
                  )
                : null,
            decodeWidth: decoded,
            alignment: Alignment.topLeft,
          ),
        ),
      ),
    );
  }
}

/// The style button (design page 15's `.ib.sty`), in the head of a panel
/// that lists pages and in the phone's bar over them: its icon the style
/// your lists of pages are in, its tip the one a click turns them to, which
/// the server keeps (pages.md, *Three styles, one button*).
class PagesStyleButton extends ConsumerWidget {
  const PagesStyleButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    // The device's style, whatever frame its window takes.
    final onPhone = ref.watch(onPhoneProvider);
    final style = ref.watch(pagesStyleProvider(onPhone));
    final next = (style ?? PagesStyle.list).next;
    return IconButtonGhost(
      glyph: switch (style ?? PagesStyle.list) {
        PagesStyle.list => Glyphs.list,
        PagesStyle.pictures => Glyphs.rows,
        PagesStyle.gallery => Glyphs.grid,
      },
      label: next.label,
      small: !phone,
      onPressed: style == null
          ? null
          : ref.read(pagesStyleProvider(onPhone).notifier).turn,
    );
  }
}

/// How many of a group of the chat's Pages show before the rest fold under
/// "N more" (design page 19's rule 15), but Waiting on you's, which never
/// folds.
const _shownInGroup = 5;

/// How wide a list of pages keeps its rows given the window, as a reading
/// width (design page 15's 860), and its gallery (its 1,440).
const pagesReadingWidth = 860.0;
const galleryReadingWidth = 1440.0;

/// How a list of pages lays out in its style (design page 15): its rows'
/// grounds, how large a row's picture is and how far from its words, and
/// the gallery's room between its pictures; docked, given the window
/// ([wide]) or on the phone.
@immutable
class _Look {
  const _Look({required this.style, required this.wide, required this.phone});

  final PagesStyle style;
  final bool wide;
  final bool phone;

  /// How wide its rows keep given the window, as a reading width, and its
  /// gallery.
  double get readingWidth => !wide
      ? double.infinity
      : style == PagesStyle.gallery
      ? galleryReadingWidth
      : pagesReadingWidth;

  /// The room around the list, under the panel's head.
  EdgeInsets get padding => EdgeInsets.fromLTRB(10, wide ? 16 : 8, 10, 10);

  /// The room inside a list's row (`.pl-r`).
  EdgeInsets get listRow => wide
      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 9)
      : const EdgeInsets.all(8);

  /// The room inside a row led by its picture (`.pr`).
  EdgeInsets get pictureRow => wide || phone
      ? const EdgeInsets.symmetric(horizontal: 10, vertical: 8)
      : const EdgeInsets.symmetric(horizontal: 8, vertical: 7);

  /// How wide a row's picture is.
  double get picture => phone
      ? 72
      : wide
      ? 128
      : 80;

  /// The room between a row's picture and its words.
  double get pictureGap => wide ? 16 : 12;

  /// The room around a part's pictures in the gallery (`.gal`).
  EdgeInsets get gallery =>
      EdgeInsets.fromLTRB(phone ? 10 : 8, 2, phone ? 10 : 8, 6);

  /// The room between two pictures side by side, and between two lines of
  /// them.
  double get across => phone
      ? 12
      : wide
      ? 18
      : 14;
  double get down => phone
      ? 14
      : wide
      ? 20
      : 16;

  /// A picture's least width in the gallery given the window, so that as
  /// many columns as fit are five at 1,600 px (pages.md).
  static const _leastTile = 240.0;

  /// How many pictures a line of the gallery holds, [width] wide inside its
  /// room: two docked and on the phone, and as many as fit given the
  /// window.
  int columnsIn(double width) => wide
      ? math.max(2, ((width + across) / (_leastTile + across)).floor())
      : 2;
}

/// What a list of pages holds, a chat's or a project's ([pagesIn]): the
/// chat's open live pages, its own pages by where each stands, its
/// artifacts and its links, and its project's other pages and artifacts;
/// a project's, every chat's pages and artifacts. Find narrows it
/// ([found]).
@immutable
class PagesInList {
  const PagesInList({
    this.open = const [],
    this.own = const {},
    this.others = const [],
    this.artifacts = const [],
    this.projectArtifacts = const [],
    this.links = const [],
    this.linksRead = true,
  });

  final List<LivePage> open;
  final Map<Standing, List<ListedPage>> own;
  final List<ListedPage> others;

  /// The chat's own artifacts; none in a project's.
  final List<ArtifactLink> artifacts;

  /// The project's artifacts: a chat's other chats', or a project's every
  /// chat's.
  final List<ArtifactLink> projectArtifacts;
  final List<ChatLink> links;

  /// Whether the server has said which artifacts and links the chat has
  /// ([ChatLinks.read]).
  final bool linksRead;

  /// How many it holds.
  int get count =>
      open.length +
      own.values.fold<int>(0, (count, pages) => count + pages.length) +
      others.length +
      artifacts.length +
      projectArtifacts.length +
      links.length;

  /// What of it [find] finds (shell.md, *One Find*; pages.md, *Find a
  /// page*; L155): each page whose title, file or why line holds it, as its
  /// row says them, the chat [chatOf] gives in its why line in a project's;
  /// each artifact by its title, its file or address and its version; each
  /// live page and link by its title and address. Each stays in its group,
  /// and a group left with none goes.
  PagesInList found(
    String find, {
    required String? Function(AgentPage) chatOf,
  }) {
    bool holds(List<String> texts) => findsIn(find, texts);
    bool page(ListedPage listed) => holds([
      listed.page.titleLabel,
      listed.page.file,
      _metaOf(listed, chatOf(listed.page)).join(' · '),
    ]);
    bool artifact(ArtifactLink artifact) => holds([
      artifact.title ?? addressShownOf(artifact.url),
      artifact.path ?? addressShownOf(artifact.url),
      [?_versionOf(artifact), 'claude.ai'].join(' · '),
    ]);
    return PagesInList(
      open: [
        for (final live in open)
          if (holds([live.title, live.url.toString()])) live,
      ],
      own: {
        for (final MapEntry(key: standing, value: pages) in own.entries)
          if (pages.where(page).toList() case final found when found.isNotEmpty)
            standing: found,
      },
      others: others.where(page).toList(),
      artifacts: artifacts.where(artifact).toList(),
      projectArtifacts: projectArtifacts.where(artifact).toList(),
      links: [
        for (final link in links)
          if (holds([?link.title, link.url])) link,
      ],
      linksRead: linksRead,
    );
  }
}

/// What the list of pages of [chat], or of [project], holds as it shows
/// ([PagesInList]), read for its build.
PagesInList pagesIn(WidgetRef ref, {ChatId? chat, ProjectId? project}) {
  final ChatPages(:own, :others) = ref.watch(switch (project) {
    final project? => projectPagesProvider(project),
    null => chatPagesProvider(chat!),
  });
  // A chat's artifacts and links after its pages; none in a project's.
  final ChatLinks(:artifacts, :links, read: linksRead) = chat == null
      ? const ChatLinks()
      : ref.watch(chatLinksProvider(chat));
  final ProjectId? projectId =
      project ??
      ref.watch(_projectOf(chat)) ??
      own.values.firstOrNull?.firstOrNull?.page.project;
  return PagesInList(
    open: chat == null
        ? const []
        : ref.watch(livePagesProvider.select((live) => live.of(chat))),
    own: own,
    others: others,
    artifacts: artifacts,
    projectArtifacts: projectId == null
        ? const []
        : [
            for (final artifact
                in ref.watch(
                      projectKeptProvider(
                        projectId,
                      ).select((kept) => kept.value?.artifacts),
                    ) ??
                    const <ArtifactLink>[])
              if (chat == null || artifact.chat != chat) artifact,
          ],
    links: links,
    linksRead: linksRead,
  );
}

/// What the Find of the list of pages of a chat, or of a project, looks
/// for, while it shows, by the chat or the project.
final pagesFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, (ChatId?, ProjectId?)>((_) => FindText());

/// The Find of the list of pages of [chat], or of [project] (pages.md, *Find
/// a page*; L155): "Find a page", and how many of its pages, artifacts,
/// live pages and links it finds while it looks. Where Pages has a header,
/// at its right, before the style button, as Decisions' and Notes' are;
/// in the side panel, the list's first row ([PanelPages]), as wide
/// as the list.
class PagesFind extends ConsumerWidget {
  const PagesFind({super.key, this.chat, this.project, this.wide = false});

  final ChatId? chat;
  final ProjectId? project;

  /// Whether it is as wide as its place, not Find's own width.
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final key = (chat, project);
    final find = ref.watch(pagesFindProvider(key));
    final names = ref.watch(chatNamesProvider);
    final found = find.trim().isEmpty
        ? null
        // Never "found 0" while its links are still being read (loading.md).
        : switch (pagesIn(ref, chat: chat, project: project).found(
            find,
            chatOf: (page) => chat == null ? _nameIn(names, page.chat) : null,
          )) {
            PagesInList(count: 0, linksRead: false) => null,
            PagesInList(:final count) => count,
          };
    return FindField(
      hint: 'Find a page',
      text: find,
      onChanged: ref.read(pagesFindProvider(key).notifier).look,
      found: found,
      maxWidth: wide ? double.infinity : FindField.width,
    );
  }
}

/// The name of chat [id] in [names], as a page's row names the chat that
/// holds it; null for none, or one the window doesn't list.
String? _nameIn(ChatNames names, ChatId? id) =>
    id == null ? null : names.numbered(id.value)?.name;

/// The project chat [id] is in; null for none, or while the window has no such
/// chat.
ProviderListenable<ProjectId?> _projectOf(ChatId? id) => chatsProvider.select(
  (chats) => chats.value?.where((each) => each.id == id).firstOrNull?.projectId,
);

/// [artifact]'s version, as its row says it.
String? _versionOf(ArtifactLink artifact) => switch (artifact.version) {
  final version? => 'v$version',
  null => null,
};

/// Chat [chat]'s list of pages under the side panel's Pages (design page
/// 14's `.plist`; navigation.md, *Every list in three groups*): its own in
/// Waiting on you, Answered and Settled, each while it holds any, then its
/// project's other pages, folded under one row until a click opens them,
/// in the style the style button left it in (design page 15; pages.md,
/// *Three styles, one button*): a row a page; each row led by its page's
/// picture; or a gallery of the pictures, two a row docked and as many as
/// fit given the window ([wide]), where its rows keep to a reading width.
/// Each row says its title, version, what stands it where it is, its time
/// and its file, and the others' their chat. A page that comes to stand
/// elsewhere glides there (motion.md), and a change of style cross-fades
/// the list in place. A pick opens the page as the panel is, its bar going
/// back here. Over them, the chat's open live pages, each awake or asleep
/// (live.md, *The chat's Pages*; L105), which a click shows again, and a
/// right-click opens its head's ⋯ menu, as a long press does on the phone
/// ([LiveMore.onRow]): rows in every style, as a live page has no picture. After its pages, its
/// artifacts (design page 15's round 2), in the list's style too: a row
/// each, its version and the file it was published from; a row led by its
/// picture; or a tile, its version and claude.ai under its title. Then
/// every link that went by in it, once each, the newest first, local ones
/// marked (L118; design page 19's `links`), rows in every style, a click
/// opening each, and each artifact, as a link in a bubble does; resting on
/// a link puts × in place of its time, which removes it from Pages until it
/// goes by again, and on the phone a swipe on it does. Until the server
/// says which it has, its agent's face says that they're being read where
/// they'll come (loading.md). Each group shows its
/// first five and folds the rest under "N more", but Waiting on you, which
/// never folds, so that Links stays in reach. The project's other pages and
/// their artifacts fold at the foot, opening under each chat's name and
/// face, the chat with the newest first: its pages, then its artifacts,
/// each the newest first. A project's, from its Pages view
/// ([ChatPagesList.ofProject]; L121), is the same list with the project
/// as its scope: every page of its chats in the three groups, each naming
/// its chat, then every chat's artifacts under its name, as the fold has
/// them; none open, no link, and none folded after them; with none at all,
/// Ruddr's face at rest says so (A474). While its Find
/// looks ([PagesFind]; L155), it shows what Find finds
/// ([PagesInList.found]), each in its group, every group unfolded and the
/// project's other pages open, a group left with none folding away; as it
/// was once Find is cleared.
class ChatPagesList extends HookConsumerWidget {
  const ChatPagesList({super.key, required ChatId this.chat, this.wide = false})
    : project = null;

  const ChatPagesList.ofProject({
    super.key,
    required ProjectId this.project,
    this.wide = false,
  }) : chat = null;

  /// The chat whose pages it lists; null for a project's.
  final ChatId? chat;

  /// The project whose pages it lists; null for a chat's.
  final ProjectId? project;

  /// Whether it has the window.
  final bool wide;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    // The device's style, whatever frame its window takes; the look the
    // frame's.
    final style = ref.watch(pagesStyleProvider(ref.watch(onPhoneProvider)));
    final chat = this.chat;
    // The chat's pages as its model holds them, an archived chat's and a
    // project's as the project's kept list holds them, until they come.
    final kept = this.project ?? ref.watch(_projectOf(chat));
    final all = pagesIn(ref, chat: chat, project: this.project);
    // Once read, a project's with none says so over the face at rest
    // (github.md, *A view that holds nothing says so with its face at rest*;
    // A474). A chat with none has no door to its list.
    final pagesWait =
        waitOf(
          _pagesReadingOf(ref, chat: chat, project: this.project),
          reading: 'Reading the pages',
          failed: "Couldn't read the pages",
          again: () {
            if (kept != null) ref.invalidate(projectKeptProvider(kept));
          },
        ) ??
        (chat == null && all.count == 0
            ? const ViewNone('No pages yet')
            : null);
    // A chat's folds stand as you left them in it (A344); a project's are
    // its list's own.
    final folds = chat == null
        ? null
        : ref.read(listSpotsProvider).foldsOf(chat);
    final othersOpen = useKept(folds?.pagesOthers, false);
    final names = ref.watch(chatNamesProvider);
    final project = ref.watch(drawnOf(chat, (chat) => chat.project));
    // The chat that holds a page, as its row names it.
    String? chatOf(AgentPage page) => _nameIn(names, page.chat);
    // While Find looks, what it finds, each in its group, and every group
    // and fold open on it; as it was once Find is cleared.
    final looking = ref.watch(pagesFindProvider((chat, this.project)));
    final finding = looking.trim().isNotEmpty;
    final PagesInList(
      :open,
      :own,
      :others,
      :artifacts,
      :projectArtifacts,
      :links,
      :linksRead,
    ) = finding
        ? all.found(
            looking,
            chatOf: (page) => chat == null ? chatOf(page) : null,
          )
        : all;
    final listed = [
      for (final group in all.own.values) ...group,
      ...all.others,
    ];
    // The others, and a project's artifacts, under each chat's name.
    final othersByChat = _byChat(
      chat == null ? const [] : others,
      chat == null ? const [] : projectArtifacts,
    );
    final artifactsByChat = chat == null
        ? _byChat(const [], projectArtifacts)
        : const <_ChatPart>[];
    // The groups opened past their first five, by their keys.
    final unfolded = useKept(folds?.pagesGroups, const <Object>{});
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelsChange([
        for (final each in listed) ?each.at,
        for (final each in all.artifacts) each.at,
        for (final each in all.projectArtifacts) each.at,
        for (final each in all.links) each.at,
      ], now),
    );
    final panel = ref.read(sidePanelProvider.notifier);
    void show(LivePage site) =>
        showSite(ref, site, place: PlaceHere.of(context, ref));
    void remove(String url) =>
        ref.read(chatLinksProvider(chat!).notifier).remove(url);

    // How many pictures a line of the gallery holds in [look]'s room,
    // [width] wide, and how wide each is.
    (int, double) tilesIn(_Look look, double width) {
      final inside = width - look.gallery.horizontal;
      final columns = look.columnsIn(inside);
      return (columns, (inside - (columns - 1) * look.across) / columns);
    }

    // [pages] in [look]'s style, a project's with their chat: a row each,
    // or a tile each in the gallery's lines, [width] wide, each known by its
    // page.
    List<Widget> rowsOf(List<ListedPage> pages, _Look look, double width) {
      String? chatFor(ListedPage listed) =>
          chat == null ? chatOf(listed.page) : null;
      void open(ListedPage listed) =>
          panel.openPage(listed.page.id, from: PlaceHere.of(context, ref));
      switch (look.style) {
        case PagesStyle.list:
          return [
            for (final listed in pages)
              _PageRow(
                key: ValueKey(listed.page.id),
                listed: listed,
                now: now,
                padding: look.listRow,
                chat: chatFor(listed),
                onTap: () => open(listed),
              ),
          ];
        case PagesStyle.pictures:
          return [
            for (final listed in pages)
              _PictureRow(
                key: ValueKey(listed.page.id),
                picture: PagePicture(page: listed.page, width: look.picture),
                title: listed.page.titleLabel,
                meta: _metaOf(listed, chatFor(listed)).join(' · '),
                at: listed.at,
                file: listed.page.file,
                fileOnPhone: true,
                now: now,
                look: look,
                onTap: () => open(listed),
              ),
          ];
        case PagesStyle.gallery:
          final (columns, tile) = tilesIn(look, width);
          // A tile each, known by its page as a row is, so that one that
          // changes group glides there (motion.md, *Lists*), the room
          // around and between the lines the column's, so that one
          // crossing lines carries none of it.
          return [
            for (final listed in pages)
              GlideTile(
                key: ValueKey(listed.page.id),
                columns: columns,
                across: look.across,
                down: look.down,
                inset: look.gallery,
                child: _Tile(
                  picture: PagePicture(page: listed.page, width: tile),
                  title: listed.page.titleLabel,
                  at: listed.at,
                  file: listed.page.file,
                  why: _metaOf(listed, chatFor(listed)).join(' · '),
                  now: now,
                  phone: phone,
                  onTap: () => open(listed),
                ),
              ),
          ];
      }
    }

    // [artifacts], chat [of]'s, in [look]'s style (design page 15's round
    // 2): a row each, its version and its file; a row led by its picture;
    // or a tile each in the gallery's lines, [width] wide, its version and
    // claude.ai under its title. Each is known by its chat and address, as
    // one two chats tell stands under each, and a click opens it as a live
    // page of its own chat, [of], as its line in that chat does, whichever
    // chat or project lists it.
    List<Widget> artifactRowsOf(
      List<ArtifactLink> artifacts,
      ChatId of,
      _Look look,
      double width,
    ) {
      Key keyOf(ArtifactLink artifact) =>
          ValueKey(('artifact', of, artifact.url));
      void open(ArtifactLink artifact) =>
          openWebPage(context, ref, artifact.url, from: of);
      String titleOf(ArtifactLink artifact) =>
          artifact.title ?? addressShownOf(artifact.url);
      switch (look.style) {
        case PagesStyle.list:
          return [
            for (final artifact in artifacts)
              ArtifactRow(
                key: keyOf(artifact),
                artifact: artifact,
                now: now,
                padding: look.listRow,
                onTap: () => open(artifact),
              ),
          ];
        case PagesStyle.pictures:
          return [
            for (final artifact in artifacts)
              _PictureRow(
                key: keyOf(artifact),
                picture: ArtifactPicture(
                  chat: of,
                  artifact: artifact,
                  width: look.picture,
                ),
                title: titleOf(artifact),
                meta: _versionOf(artifact),
                at: artifact.at,
                file: artifact.path ?? addressShownOf(artifact.url),
                now: now,
                look: look,
                onTap: () => open(artifact),
              ),
          ];
        case PagesStyle.gallery:
          final (columns, tile) = tilesIn(look, width);
          return [
            for (final artifact in artifacts)
              GlideTile(
                key: keyOf(artifact),
                columns: columns,
                across: look.across,
                down: look.down,
                inset: look.gallery,
                child: _Tile(
                  picture: ArtifactPicture(
                    chat: of,
                    artifact: artifact,
                    width: tile,
                  ),
                  title: titleOf(artifact),
                  at: artifact.at,
                  why: [?_versionOf(artifact), 'claude.ai'].join(' · '),
                  now: now,
                  phone: phone,
                  onTap: () => open(artifact),
                ),
              ),
          ];
      }
    }

    // [parts], each chat's under its name and face, its pages then its
    // artifacts, in [look]'s style.
    List<Widget> byChatIn(List<_ChatPart> parts, _Look look, double width) => [
      for (final part in parts) ...[
        _ChatHeading(
          key: ValueKey(('chat', part.chat)),
          chat: part.chat,
          name: _nameIn(names, part.chat),
          count: part.pages.length + part.artifacts.length,
        ),
        ...rowsOf(part.pages, look, width),
        ...artifactRowsOf(part.artifacts, part.chat, look, width),
      ],
    ];

    // [items], group [group]'s, as it shows them through [rows]: its first
    // five, then "N more", which a click opens, the rest under it, and
    // folds again (design page 19's rule 15); all of them while Find looks.
    List<Widget> foldedIn<T>(
      Object group,
      List<T> items,
      List<Widget> Function(List<T> items) rows,
    ) {
      if (finding || items.length <= _shownInGroup) return rows(items);
      final isOpen = unfolded.value.contains(group);
      return [
        ...rows(items.take(_shownInGroup).toList()),
        GroupRow(
          key: ValueKey(('more', group)),
          label: '${items.length - _shownInGroup} more',
          info: '',
          open: isOpen,
          onTap: () => unfolded.value = isOpen
              ? {...unfolded.value}.difference({group})
              : {...unfolded.value, group},
        ),
        if (isOpen) ...rows(items.skip(_shownInGroup).toList()),
      ];
    }

    // [link]'s row: × in place of its time as the pointer rests on it, and
    // on the phone a swipe on it, removing it from Pages, the row following
    // the finger, then folding away in place, the column keeping it as it
    // folds.
    Widget linkRow(ChatLink link, _Look look) {
      void open() {
        if (webAddressOf(link.url) case final url?) {
          openWebPage(context, ref, url, from: chat);
        }
      }

      if (!phone) {
        return LinkRow(
          key: ValueKey(('link', link.url)),
          link: link,
          now: now,
          padding: look.listRow,
          onTap: open,
          onRemove: () => remove(link.url),
        );
      }
      return SwipeAway(
        key: ValueKey(('link', link.url)),
        label: 'Remove from Pages',
        onGone: () => remove(link.url),
        onFolded: () {},
        child: LinkRow(
          link: link,
          now: now,
          padding: look.listRow,
          onTap: open,
        ),
      );
    }

    // Whether the chat's artifacts and links stand in the list, what they
    // came in under gone.
    final linkedWait = linksRead
        ? null
        : const ViewReading('Reading the links');
    final linkedStand = _useStands(chat, linkedWait);
    final linkedStood = usePrevious(linkedStand) ?? linkedStand;

    // A chat's artifacts, then its links.
    List<Widget> linkedIn(_Look look, double width) => [
      if (artifacts.isNotEmpty) ...[
        ListSection(
          'Artifacts',
          artifacts.length,
          key: const ValueKey('artifacts'),
        ),
        ...foldedIn(
          'artifacts',
          artifacts,
          (artifacts) => artifactRowsOf(artifacts, chat!, look, width),
        ),
      ],
      if (links.isNotEmpty) ...[
        ListSection('Links', links.length, key: const ValueKey('links')),
        ...foldedIn(
          'links',
          links,
          (links) => [for (final link in links) linkRow(link, look)],
        ),
      ],
    ];

    // A chat's list stands where you left it, and a project's (L713).
    final spots = ref.read(listSpotsProvider);
    final (left, stood) = switch ((chat, this.project)) {
      (final chat?, _) => (
        spots.scrollOf(chat, PanelKind.pages),
        spots.rowsOf(chat, PanelKind.pages),
      ),
      (_, final project?) => (
        spots.projectScrollOf(project, PanelKind.pages),
        spots.projectRowsOf(project, PanelKind.pages),
      ),
      _ => (null, null),
    };
    final found = useMemoized(FoundRows.new)
      ..looks(finding: finding, left: left);

    // How many lines of rows, or of the gallery's tiles, [height] shows at the
    // most, each taken as short as its two lines of words or its picture.
    int linesIn(double height, _Look look, double width) {
      final line = switch (look.style) {
        PagesStyle.list => look.listRow.vertical + 2 * FontSizes.xs,
        PagesStyle.pictures =>
          look.pictureRow.vertical + look.picture / PagePicture.shape,
        PagesStyle.gallery => tilesIn(look, width).$2 / PagePicture.shape,
      };
      return (height / line).ceil();
    }

    Widget listIn(PagesStyle style) => LayoutBuilder(
      builder: (context, room) {
        final atRest = style == PagesStyle.gallery && !finding;
        final look = _Look(style: style, wide: wide, phone: phone);
        final padding = look.padding;
        final width = math.max(
          0.0,
          math.min(room.maxWidth - padding.horizontal, look.readingWidth),
        );
        // What Find finds stands from its top (A344).
        final spot = finding ? null : left;
        final linked = chat == null ? const <Widget>[] : linkedIn(look, width);
        final children = [
          if (open.isNotEmpty) ...[
            ListSection('Open', open.length, key: const ValueKey('open')),
            ...foldedIn(
              'open',
              open,
              (pages) => [
                for (final page in pages)
                  // A right-click opens its head's ⋯ menu under the pointer,
                  // and on the phone a long press, its sheet (navigation.md,
                  // *Doors, menus and keys*, rule 2).
                  RightClickMenu(
                    key: ValueKey(('live', page.id)),
                    menu: (context, ref, asked) => LiveMore.onRow(
                      page: page,
                      openOn: asked,
                      onShow: () => show(page),
                    ),
                    child: LivePageRow(
                      page: page,
                      padding: look.listRow,
                      onTap: () => show(page),
                    ),
                  ),
              ],
            ),
          ],
          for (final standing in Standing.values)
            if (own[standing] case final pages?) ...[
              ListSection(
                standing.label,
                pages.length,
                key: ValueKey(standing),
              ),
              // What waits on you never folds.
              if (standing == Standing.waiting)
                ...rowsOf(pages, look, width)
              else
                ...foldedIn(
                  standing,
                  pages,
                  (pages) => rowsOf(pages, look, width),
                ),
            ],
          // Until the server says which it has, its agent's face where
          // they'll come, once they've been on their way a while
          // (loading.md, *Inside a view that already shows something*).
          // Once they stand there, they're rows of the list as any other,
          // which builds those in sight.
          if (linkedStand && !atRest)
            ...linked
          else if (chat != null && (!linksRead || linked.isNotEmpty))
            WaitsInPlace(
              key: _linkedComing,
              wait: linkedWait,
              chat: chat,
              room: const EdgeInsets.symmetric(vertical: 12),
              // No more of them rise in than the view shows: the rest come
              // with the list's own.
              builder: (_) => GlideColumn(
                children: atRest
                    ? linked
                    : linked
                          .take(
                            linesIn(room.maxHeight, look, width) *
                                (style == PagesStyle.gallery
                                    ? tilesIn(look, width).$1
                                    : 1),
                          )
                          .toList(),
              ),
            ),
          // A project's artifacts, at the foot of its pages' groups, as an
          // artifact never waits (L121).
          if (artifactsByChat.isNotEmpty) ...[
            ListSection(
              'Artifacts',
              projectArtifacts.length,
              key: const ValueKey('artifacts'),
            ),
            ...byChatIn(artifactsByChat, look, width),
          ],
          if (othersByChat.isNotEmpty)
            GroupRow(
              key: const ValueKey('others'),
              label: switch ((project, projectArtifacts.isNotEmpty)) {
                (null, false) => 'Other pages',
                (null, true) => 'Other pages and artifacts',
                (final project?, false) => "$project's other pages",
                (final project?, true) =>
                  "$project's other pages and artifacts",
              },
              info: '${others.length + projectArtifacts.length}',
              open: othersOpen.value || finding,
              onTap: () => othersOpen.value = !othersOpen.value,
            ),
          if (othersOpen.value || finding)
            ...byChatIn(othersByChat, look, width),
        ];
        // At rest, the gallery's tiles glide from line to line, as a column
        // that lays them all out places them.
        if (atRest) {
          return GlideScrollView(
            padding: padding,
            spot: spot,
            child: Align(
              alignment: Alignment.topCenter,
              child: SizedBox(
                width: width,
                child: KeyList.whole(child: GlideColumn(children: children)),
              ),
            ),
          );
        }
        final rows = _tilesInLines(children);
        final atOnce = found.atOnce({
          for (final row in rows) row.key!,
        }, fits: linesIn(room.maxHeight, look, width));
        final side = (room.maxWidth - padding.horizontal - width) / 2;
        return GlideScrollView.slivers(
          padding:
              padding + EdgeInsets.symmetric(horizontal: math.max(0, side)),
          spot: spot,
          slivers: [
            // A screen of them at a time, in the panel of a chat that opens
            // (A711).
            SliverInTurn(
              part: Part.rows,
              stretch: 480,
              sliver: GlideList(
                rows: finding ? null : stood,
                whole: {
                  ...atOnce,
                  // What came in there stands on as the list's own.
                  if (linkedStand && !linkedStood) ...{
                    _linkedComing,
                    for (final row in linked) row.key!,
                  },
                },
                children: rows,
              ),
            ),
          ],
        );
      },
    );

    return ColoredBox(
      color: palette.page,
      child: ReadSelection(
        chat: chat,
        child: AnimatedSwitcher(
          duration: motion.medium,
          switchInCurve: Motion.curve,
          switchOutCurve: Motion.reverseCurve,
          layoutBuilder: (current, previous) =>
              Stack(fit: StackFit.expand, children: [...previous, ?current]),
          // Until the server says the style and lists the pages, the
          // chat's agent's face, or a project's Ruddr's, once it has been on
          // its way a while; the list fades in as it goes (loading.md).
          child: switch ((style, pagesWait)) {
            // The gallery Find looks in is another list than the one at rest.
            (final style?, null) => KeyedSubtree(
              key: ValueKey((
                style,
                finding && style == PagesStyle.gallery,
                found.returns,
              )),
              child: listIn(style),
            ),
            (_, final wait) => KeyedSubtree(
              key: const ValueKey('none'),
              child: WaitsFor(
                wait: wait ?? const ViewReading('Reading the pages'),
                chat: chat,
                builder: (_) => const SizedBox(),
              ),
            ),
          },
        ),
      ),
    );
  }
}

/// What a chat's artifacts and links come in as, under their face.
const _linkedComing = ValueKey('linked');

/// Whether what [chat] lists stands as rows of its list, once nothing [wait]s
/// for it: at once, but where its agent's face stood for it a while, once it
/// has risen in as that one left ([WaitsInPlace]).
bool _useStands(ChatId? chat, ViewWait? wait) {
  final faced = useMemoized(() => ObjectRef(false), [chat]);
  if (useOnItsWay(wait) != null) faced.value = true;
  final risen = useState(0);
  final rise = Motion.of(useContext()).long;
  final waits = wait != null;
  useEffect(() {
    if (waits || !faced.value) return null;
    return Timer(rise, () {
      faced.value = false;
      risen.value++;
    }).cancel;
  }, [faced, waits]);
  return !waits && !faced.value;
}

/// [children], the gallery's tiles among them ([GlideTile]) each line of them
/// as one child, so that a list builds the lines in sight alone. A line stands
/// by its place under what's over it, and shows other tiles at once.
List<Widget> _tilesInLines(List<Widget> children) {
  final lined = <Widget>[];
  Key? over;
  for (var at = 0; at < children.length;) {
    final child = children[at];
    if (child is! GlideTile) {
      lined.add(child);
      over = child.key;
      at++;
      continue;
    }
    final tiles = [
      for (final each
          in children.skip(at).takeWhile((each) => each is GlideTile))
        each as GlideTile,
    ];
    at += tiles.length;
    final GlideTile(:columns, :across, :down, :inset) = child;
    for (var from = 0; from < tiles.length; from += columns) {
      final line = tiles.skip(from).take(columns).toList();
      lined.add(
        Padding(
          key: ValueKey(('line', over, from ~/ columns)),
          padding: EdgeInsets.fromLTRB(
            inset.left,
            from == 0 ? inset.top : 0,
            inset.right,
            from + columns < tiles.length ? down : inset.bottom,
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: across,
            children: [
              for (final tile in line)
                Expanded(key: tile.key, child: tile.child),
              for (var none = line.length; none < columns; none++)
                const Expanded(child: SizedBox.shrink()),
            ],
          ),
        ),
      );
    }
  }
  return lined;
}

/// Chat [chat]'s list of pages in the side panel ([ChatPagesList]), its
/// Find its first row, as wide as the list, since the panel's head holds
/// its doors and the style button (L155): Find stays as the list scrolls.
class PanelPages extends StatelessWidget {
  const PanelPages({super.key, required this.chat, this.wide = false});

  final ChatId chat;

  /// Whether it has the window.
  final bool wide;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Palette.of(context).page,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // In the list's room.
        Padding(
          padding: _Look(
            style: PagesStyle.list,
            wide: wide,
            phone: FormFactor.of(context) == FormFactor.phone,
          ).padding.copyWith(bottom: 0),
          child: PagesFind(chat: chat, wide: true),
        ),
        Expanded(
          child: ChatPagesList(chat: chat, wide: wide),
        ),
      ],
    ),
  );
}

/// What a page's row says after its title (design page 14's `.pl-r .w
/// span`): its version, what stands it where it is ([standsLabel]), and,
/// for another chat's, that chat.
List<String> _metaOf(ListedPage listed, String? chat) => [
  // A review has no version (A101).
  if (listed.page.review) 'Review' else 'v${listed.page.latestVersion}',
  ...standsLabel(listed),
  ?chat,
];

/// A row's [title], then [meta], muted, on one line cut short, [size]
/// large, in [color] or the first ink, at [weight] or 500.
Widget _titleLine(
  BuildContext context,
  String title,
  String? meta, {
  double size = FontSizes.s,
  Color? color,
  FontWeight? weight,
}) {
  final palette = Palette.of(context);
  return Text.rich(
    TextSpan(
      text: title,
      children: [
        if (meta != null)
          TextSpan(
            text: ' · $meta',
            style: TextStyle(fontWeight: FontWeight.w400, color: palette.ink3),
          ),
      ],
    ),
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: TextStyle(
      fontSize: size,
      height: 18 / FontSizes.s,
      fontWeight: weight ?? FontWeight.w500,
      color: color ?? palette.ink,
    ),
  );
}

/// A row's [file] under its title, in the mono type, cut short, [size]
/// large: at its end, or in its [middle], so that its folder gives way and
/// its name stays, as a file's line does (chat.md, *A file's line leads
/// with its name*).
Widget _fileLine(
  BuildContext context,
  String file, {
  double size = 11.5,
  bool middle = false,
}) {
  final style = TextStyle(
    fontFamily: Fonts.mono,
    fontSize: size,
    color: Palette.of(context).ink3,
  );
  if (middle) return MiddleCut(file, style: style);
  return Text(
    file,
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
}

/// A page's row in a list (design page 14's `.pl-r`): its icon, its title,
/// version and what stands it where it is, muted, and, for another chat's,
/// that chat; when its latest version came; and its file under them.
class _PageRow extends StatelessWidget {
  const _PageRow({
    super.key,
    required this.listed,
    required this.now,
    required this.padding,
    required this.onTap,
    this.chat,
  });

  final ListedPage listed;
  final DateTime now;

  /// The room inside it, more given the window.
  final EdgeInsets padding;

  final VoidCallback onTap;

  /// The chat that holds it, for one of the project's other pages, or in
  /// the project's list.
  final String? chat;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final ListedPage(:page, :at) = listed;
    return ListedRow(
      leading: Glyph(pageGlyph(page), size: 14, color: palette.ink3),
      title: page.titleLabel,
      meta: _metaOf(listed, chat).join(' · '),
      end: at == null
          ? null
          : Text(
              stampLabel(at, now, hours),
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
      under: page.file,
      padding: padding,
      onTap: onTap,
    );
  }
}

/// A row of a list of pages (design page 14's `.pl-r`; design page 19's
/// `.op`): [leading], 16 px, its [title], [meta] muted after it, and [end]
/// at its end, or [onHover] in its place while the pointer rests on it, as
/// a live page's ✕, or [cover] over it, centred on the row, as a link's ×
/// (design page 19's `.pl-r.lk .x`), [end] keeping its place unseen; then
/// [under], if any, in the mono type; [padding] inside it. A
/// click goes to it, through [onTap]; it is grounded while the pointer
/// rests on it, as every page's row is ([_RowGround]), or on its [ground]
/// at rest. A [large] one is the phone's sheet's (design page 19's
/// `.psheet .op`; A93): [leading] 18 px, its words larger, at least 56 px
/// tall, in rounder corners.
class ListedRow extends HookWidget {
  const ListedRow({
    super.key,
    required this.leading,
    required this.title,
    this.meta,
    this.end,
    this.onHover,
    this.cover,
    this.titleColor,
    this.titleWeight,
    this.under,
    this.padding = room,
    this.large = false,
    this.ground,
    required this.onTap,
  });

  /// The room inside a row docked, as design page 14 draws it.
  static const room = EdgeInsets.all(8);

  /// How big a large row's [leading] is.
  static const largeLeading = 18.0;

  final Widget leading;
  final String title;
  final String? meta;
  final Widget? end;
  final Widget? onHover;
  final Widget? cover;

  /// How far in from the row's end [cover] stands.
  static const coverInset = 6.0;

  /// Its title's ink: the first, unless given.
  final Color? titleColor;

  /// Its title's weight: 500, unless given.
  final FontWeight? titleWeight;

  /// The line under its title; none for a row of its title alone.
  final String? under;
  final EdgeInsets padding;
  final bool large;
  final Color? ground;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final hovered = useState(false);
    final lit = MenuEntry.litOf(context, hovered: hovered.value);
    final cover = lit ? this.cover : null;
    final end = switch (lit ? onHover ?? this.end : this.end) {
      final end? when cover != null => Visibility.maintain(
        visible: false,
        child: end,
      ),
      final end => end,
    };
    final leadingSize = large ? largeLeading : 16.0;
    final row = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: large ? 12 : 10,
      children: [
        SizedBox(
          width: leadingSize,
          height: large ? 20 : 18,
          child: Center(child: leading),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: large ? 2 : 1,
            children: [
              Row(
                spacing: 10,
                children: [
                  Expanded(
                    child: _titleLine(
                      context,
                      title,
                      meta,
                      size: large ? FontSizes.l : FontSizes.s,
                      color: titleColor,
                      weight: titleWeight,
                    ),
                  ),
                  ?end,
                ],
              ),
              if (under case final under?)
                _fileLine(context, under, size: large ? 12.5 : 11.5),
            ],
          ),
        ),
      ],
    );
    return ListRowGround(
      padding: padding,
      onTap: onTap,
      onHover: (on) => hovered.value = on,
      ground: ground,
      minHeight: large ? 56 : 0,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          row,
          if (cover != null)
            Positioned(
              top: 0,
              bottom: 0,
              right: coverInset - padding.right,
              child: Center(child: cover),
            ),
        ],
      ),
    );
  }
}

/// A page's or an artifact's row led by its picture (design page 15's
/// `.pr`): the [picture], then its [title], [meta] muted after it, when it
/// came, [at], and its [file] under them, its folder giving way in its
/// middle, but on the phone, where the row is its line alone (`.phone
/// .pr.ph`), unless it shows its file there too, [fileOnPhone], as a page's
/// does (the owner, 2026-11-15, L143); the picture larger given the window.
class _PictureRow extends StatelessWidget {
  const _PictureRow({
    super.key,
    required this.picture,
    required this.title,
    this.meta,
    this.at,
    required this.file,
    this.fileOnPhone = false,
    required this.now,
    required this.look,
    required this.onTap,
  });

  final Widget picture;
  final String title;
  final String? meta;
  final DateTime? at;
  final String file;
  final bool fileOnPhone;
  final DateTime now;
  final _Look look;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final at = this.at;
    return ListRowGround(
      padding: look.pictureRow,
      onTap: onTap,
      child: Row(
        spacing: look.pictureGap,
        children: [
          picture,
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 3,
              children: [
                Row(
                  spacing: 12,
                  children: [
                    Expanded(
                      child: _titleLine(
                        context,
                        title,
                        meta,
                        size: look.phone ? 14 : FontSizes.s,
                      ),
                    ),
                    if (at != null)
                      Text(
                        stampLabel(at, now, hours),
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          color: palette.ink3,
                        ),
                      ),
                  ],
                ),
                if (!look.phone || fileOnPhone)
                  _fileLine(context, file, middle: true),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// A page or an artifact in the gallery (design page 15's `.gt`): its
/// [picture], then its [title] and when it came, [at], a page's [file]
/// under them, its folder giving way in its middle (the owner, 2026-11-15,
/// L143), and under them [why]: a page's version, what stands it where it
/// is and, in a project's list, its chat; an artifact's version and
/// claude.ai.
class _Tile extends StatelessWidget {
  const _Tile({
    required this.picture,
    required this.title,
    this.at,
    this.file,
    required this.why,
    required this.now,
    required this.phone,
    required this.onTap,
  });

  final Widget picture;
  final String title;
  final DateTime? at;
  final String? file;
  final String why;
  final DateTime now;
  final bool phone;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final at = this.at;
    final muted = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    // Its time under its title with the phone's text larger, which leaves
    // the title too little beside it (A497).
    final under = TextSize.larger(context);
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: Unselected(
          joins: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                picture,
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: 1,
                  children: [
                    Row(
                      spacing: 8,
                      children: [
                        Expanded(
                          child: Text(
                            title,
                            maxLines: 1,
                            softWrap: false,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: phone ? 13.5 : FontSizes.s,
                              fontWeight: FontWeight.w500,
                              color: palette.ink,
                            ),
                          ),
                        ),
                        if (at != null && !under)
                          Text(stampLabel(at, now, hours), style: muted),
                      ],
                    ),
                    if (at != null && under)
                      Text(
                        stampLabel(at, now, hours),
                        maxLines: 1,
                        style: muted,
                      ),
                    if (file case final file?)
                      _fileLine(context, file, middle: true),
                    Text(
                      why,
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: muted,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// A chat's part of a list by chat (design page 15's round 2, `.chh`): its
/// pages, then its artifacts, each the newest first.
typedef _ChatPart = ({
  ChatId chat,
  List<ListedPage> pages,
  List<ArtifactLink> artifacts,
});

/// [pages] and [artifacts] under each chat's name, the chat with the newest
/// first, and of those as new, the one listed first; one with no time last.
/// An artifact that names no chat, from a server before S113, is left out.
List<_ChatPart> _byChat(List<ListedPage> pages, List<ArtifactLink> artifacts) {
  final order = <ChatId>[];
  final newest = <ChatId, DateTime>{};
  void saw(ChatId chat, DateTime? at) {
    if (!order.contains(chat)) order.add(chat);
    final was = newest[chat];
    if (at != null && (was == null || at.isAfter(was))) newest[chat] = at;
  }

  final pagesOf = <ChatId, List<ListedPage>>{};
  for (final listed in _latestFirst(pages)) {
    // A review no chat holds is in no chat's group (S567).
    final chat = listed.page.chat;
    if (chat == null) continue;
    saw(chat, listed.at);
    (pagesOf[chat] ??= []).add(listed);
  }
  final artifactsOf = <ChatId, List<ArtifactLink>>{};
  final latest = artifacts.indexed.toList()
    ..sort((a, b) {
      final byTime = b.$2.at.compareTo(a.$2.at);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  for (final (_, artifact) in latest) {
    final chat = artifact.chat;
    if (chat == null) continue;
    saw(chat, artifact.at);
    (artifactsOf[chat] ??= []).add(artifact);
  }
  final chats = order.indexed.toList()
    ..sort((a, b) {
      final byTime = laterFirst(newest[a.$2], newest[b.$2]);
      return byTime != 0 ? byTime : a.$1.compareTo(b.$1);
    });
  return [
    for (final (_, chat) in chats)
      (
        chat: chat,
        pages: pagesOf[chat] ?? const [],
        artifacts: artifactsOf[chat] ?? const [],
      ),
  ];
}

/// A chat's heading over its part of a list by chat (design page 15's
/// round 2, `.chh`): its face, its name, and how many of its pages and
/// artifacts the part holds, [count]; no face or name for one the window
/// doesn't list.
class _ChatHeading extends StatelessWidget {
  const _ChatHeading({
    super.key,
    required this.chat,
    required this.name,
    required this.count,
  });

  final ChatId chat;

  /// Its name; null for one the window doesn't list.
  final String? name;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 10, 8, 2),
      child: Row(
        spacing: 8,
        children: [
          if (name case final name?) ...[
            FaceOf(chat: chat, size: 16, ring: palette.page),
            Flexible(
              child: Text(
                name,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  fontWeight: FontWeight.w500,
                  color: palette.ink2,
                ),
              ),
            ),
          ],
          Text(
            '$count',
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
        ],
      ),
    );
  }
}
