import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'decisions_state.dart';
import 'list_groups.dart';
import 'live_pages.dart';
import 'pages_state.dart';
import 'time.dart';
import 'web_page_pane.dart' show LivePageRow;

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
/// where each stands, and its project's others; each the latest first.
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

/// Page [id] as the chat's list shows it, reading its thread while the
/// list shows; null while the window has no row for it.
final _listedPageProvider = Provider.autoDispose.family<ListedPage?, PageId>((
  ref,
  id,
) {
  final page = ref.watch(agentPageProvider(id));
  if (page == null) return null;
  final view = ref.watch(pageViewProvider(id)).value;
  final made = view?.thread
      .where((entry) => entry.kind == PageEntryKind.version)
      .lastOrNull;
  return ListedPage(
    page: page,
    at: made?.at ?? page.openedAt,
    standing: ref.watch(pageStandingProvider(id)),
    agent: ref.watch(agentNameProvider(page.chat)),
  );
});

/// Chat [id]'s list of pages: those it holds, by where each stands, then
/// the others of its project, each the latest first, one with no time
/// last.
final chatPagesProvider = Provider.autoDispose.family<ChatPages, ChatId>((
  ref,
  id,
) {
  final pages = ref.watch(agentPagesProvider).value ?? const <AgentPage>[];
  final chat = ref.watch(
    chatsProvider.select(
      (chats) => chats.value?.where((each) => each.id == id).firstOrNull,
    ),
  );
  final own = [
    for (final page in pages)
      if (page.chat == id) ?ref.watch(_listedPageProvider(page.id)),
  ];
  final ProjectId? project = chat?.projectId ?? own.firstOrNull?.page.project;
  final others = [
    for (final page in pages)
      if (page.chat != id && page.project == project)
        ?ref.watch(_listedPageProvider(page.id)),
  ];
  final byStanding = <Standing, List<ListedPage>>{};
  for (final listed in _latestFirst(own)) {
    (byStanding[listed.standing.standing] ??= []).add(listed);
  }
  return ChatPages(own: byStanding, others: _latestFirst(others));
});

/// [pages], the latest first; of those as late, the one opened last first.
List<ListedPage> _latestFirst(List<ListedPage> pages) {
  final indexed = pages.indexed.toList()
    ..sort((a, b) {
      final byTime = switch ((a.$2.at, b.$2.at)) {
        (final x?, final y?) => y.compareTo(x),
        (_?, null) => -1,
        (null, _?) => 1,
        _ => 0,
      };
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
  String count(int n, String one) => '$n ${n == 1 ? one : '${one}s'}';
  switch (standing.standing) {
    case Standing.waiting:
      return [
        if (standing.questions > 0) count(standing.questions, 'question'),
        if (standing.toSend > 0) notesToSendLabel(standing.toSend),
        if (standing.threads > 0) count(standing.threads, 'thread'),
      ];
    case Standing.answered:
      final waiting = standing.questionsOnAgent + standing.threadsOnAgent;
      final kinds = [
        if (standing.questionsOnAgent > 0)
          count(standing.questionsOnAgent, 'question'),
        if (standing.threadsOnAgent > 0)
          count(standing.threadsOnAgent, 'thread'),
      ];
      return [
        '${kinds.join(' and ')} ${waiting == 1 ? 'waits' : 'wait'} on $agent',
      ];
    case Standing.settled:
      return const [];
  }
}

/// Chat [chat]'s list of pages under the side panel's Pages (design page
/// 14's `.plist`; navigation.md, *Every list in three groups*): its own in
/// Waiting on you, Answered and Settled, each while it holds any, then its
/// project's other pages, folded under one row until a click opens them;
/// each row with its title, version, what stands it where it is, its time
/// and its file, and the others' with their chat. A page that comes to
/// stand elsewhere glides there (motion.md). A pick opens the page as the
/// panel is, its bar going back here. Over them, the chat's open live
/// pages, each awake or asleep (live.md, *The chat's Pages*; L105), which a
/// click shows again.
class ChatPagesList extends HookConsumerWidget {
  const ChatPagesList({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final ChatPages(:own, :others) = ref.watch(chatPagesProvider(chat));
    final othersOpen = useState(false);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final project = chats.where((each) => each.id == chat).firstOrNull?.project;
    final listed = [for (final group in own.values) ...group, ...others];
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final each in listed) {
        final at = each.at;
        final next = at == null ? null : stampLabelChanges(at, now);
        if (next != null && (soonest == null || next.isBefore(soonest))) {
          soonest = next;
        }
      }
      return soonest;
    });
    String? chatOf(AgentPage page) =>
        chats.where((each) => each.id == page.chat).firstOrNull?.name;
    final panel = ref.read(sidePanelProvider.notifier);
    final open = ref.watch(livePagesProvider.select((live) => live.of(chat)));
    final live = ref.read(livePagesProvider.notifier);
    // The panel draws no scrollbar, for calm, as the decisions' list does.
    final calm = ScrollConfiguration.of(context).copyWith(scrollbars: false);
    return ColoredBox(
      color: palette.page,
      child: ScrollConfiguration(
        behavior: calm,
        child: SingleChildScrollView(
          padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
          child: GlideColumn(
            children: [
              if (open.isNotEmpty) ...[
                ListSection('Open', open.length, key: const ValueKey('open')),
                for (final page in open)
                  LivePageRow(
                    key: ValueKey(('live', page.id)),
                    page: page,
                    onTap: () {
                      live.show(page.id);
                      panel.openWeb(page.url, from: chat);
                    },
                  ),
              ],
              for (final standing in Standing.values)
                if (own[standing] case final pages?) ...[
                  ListSection(
                    standing.label,
                    pages.length,
                    key: ValueKey(standing),
                  ),
                  for (final listed in pages)
                    _PageRow(
                      key: ValueKey(listed.page.id),
                      listed: listed,
                      now: now,
                      onTap: () => panel.pickPage(listed.page.id),
                    ),
                ],
              if (others.isNotEmpty)
                GroupRow(
                  key: const ValueKey('others'),
                  label: project == null
                      ? 'Other pages'
                      : "$project's other pages",
                  info: '${others.length}',
                  open: othersOpen.value,
                  onTap: () => othersOpen.value = !othersOpen.value,
                ),
              if (othersOpen.value)
                for (final listed in others)
                  _PageRow(
                    key: ValueKey(listed.page.id),
                    listed: listed,
                    now: now,
                    chat: chatOf(listed.page),
                    onTap: () => panel.pickPage(listed.page.id),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A page's row in the list (design page 14's `.pl-r`): its icon, its
/// title, version and what stands it where it is ([standsLabel]), muted,
/// and, for another chat's, that chat; when its latest version came; and
/// its file under them.
class _PageRow extends StatelessWidget {
  const _PageRow({
    super.key,
    required this.listed,
    required this.now,
    required this.onTap,
    this.chat,
  });

  final ListedPage listed;
  final DateTime now;
  final VoidCallback onTap;

  /// The chat that holds it, for one of the project's other pages.
  final String? chat;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ListedPage(:page, :at) = listed;
    final meta = ['v${page.latestVersion}', ...standsLabel(listed), ?chat];
    return ListedRow(
      leading: Glyph(Glyphs.web, size: 14, color: palette.ink3),
      title: page.titleLabel,
      meta: meta.join(' · '),
      end: at == null
          ? null
          : Text(
              stampLabel(at, now),
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
      under: page.file,
      onTap: onTap,
    );
  }
}

/// A row of a list of pages (design page 14's `.pl-r`; design page 19's
/// `.op`): [leading], 16 px, its [title], [meta] muted after it, and [end]
/// at its end, or [onHover] in its place while the pointer rests on the
/// row, as a live page's ✕; then [under] in the mono type. A click goes to
/// it, through [onTap]; it is grounded while the pointer rests on it.
class ListedRow extends HookWidget {
  const ListedRow({
    super.key,
    required this.leading,
    required this.title,
    this.meta,
    this.end,
    this.onHover,
    this.titleColor,
    required this.under,
    required this.onTap,
  });

  final Widget leading;
  final String title;
  final String? meta;
  final Widget? end;
  final Widget? onHover;

  /// Its title's ink: the first, unless given.
  final Color? titleColor;

  final String under;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final end = hovered.value ? onHover ?? this.end : this.end;
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: StateFade(
            on: hovered.value,
            builder: (context, t, row) => Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: palette.hover.withValues(alpha: palette.hover.a * t),
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: row,
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 10,
              children: [
                SizedBox(width: 16, height: 18, child: Center(child: leading)),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 1,
                    children: [
                      Row(
                        spacing: 10,
                        children: [
                          Expanded(
                            child: Text.rich(
                              TextSpan(
                                text: title,
                                children: [
                                  if (meta case final meta?)
                                    TextSpan(
                                      text: ' · $meta',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w400,
                                        color: palette.ink3,
                                      ),
                                    ),
                                ],
                              ),
                              maxLines: 1,
                              softWrap: false,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: FontSizes.s,
                                height: 18 / FontSizes.s,
                                fontWeight: FontWeight.w500,
                                color: titleColor ?? palette.ink,
                              ),
                            ),
                          ),
                          ?end,
                        ],
                      ),
                      Text(
                        under,
                        maxLines: 1,
                        softWrap: false,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: Fonts.mono,
                          fontSize: 11.5,
                          color: palette.ink3,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
