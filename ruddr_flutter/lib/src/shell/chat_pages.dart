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
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import 'decisions_state.dart';
import 'pages_state.dart';
import 'time.dart';

// A chat's pages from its header's Pages (design page 9, *The chat's pages*;
// navigation.md, *One door per kind*): the list it opens in the side panel.

/// A page as the chat's list shows it: its row, when its latest version
/// came, how many of its questions and notes are open, and how many of your
/// notes on it wait to be sent.
@immutable
class ListedPage {
  const ListedPage({
    required this.page,
    required this.at,
    required this.open,
    this.toSend = 0,
  });

  final AgentPage page;

  /// When its latest version came, as its thread says, or when it opened
  /// while its thread hasn't come, or has no version after its first; null
  /// for a page opened before the server kept when.
  final DateTime? at;

  /// How many of its questions and notes are open.
  final int open;

  /// How many of your notes on it wait to be sent (S81), as
  /// [pageNotesToSendProvider] counts them.
  final int toSend;

  @override
  bool operator ==(Object other) =>
      other is ListedPage &&
      other.page == page &&
      other.at == at &&
      other.open == open &&
      other.toSend == toSend;

  @override
  int get hashCode => Object.hash(page, at, open, toSend);
}

/// A chat's list of pages (How it behaves 2): its own, then its project's
/// others, each the latest first.
@immutable
class ChatPages {
  const ChatPages({required this.own, required this.others});

  final List<ListedPage> own;
  final List<ListedPage> others;

  @override
  bool operator ==(Object other) =>
      other is ChatPages &&
      listEquals(other.own, own) &&
      listEquals(other.others, others);

  @override
  int get hashCode => Object.hash(Object.hashAll(own), Object.hashAll(others));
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
  final questions = ref.watch(pageQuestionsProvider(id)).length;
  final made = view?.thread
      .where((entry) => entry.kind == PageEntryKind.version)
      .lastOrNull;
  return ListedPage(
    page: page,
    at: made?.at ?? page.openedAt,
    open:
        questions +
        (view?.notes ?? const <PageNote>[]).where((note) => note.open).length,
    toSend: ref.watch(pageNotesToSendProvider(id)),
  );
});

/// Chat [id]'s list of pages: those it holds, then the others of its
/// project, each the latest first, one with no time last.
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
  return ChatPages(own: _latestFirst(own), others: _latestFirst(others));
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

/// Chat [chat]'s list of pages under the side panel's Pages (design page
/// 9's `.plist`; How it behaves 2): This chat's pages, then its project's
/// other pages, each with its title, version, open threads, time and file,
/// and the others with their chat. A pick opens the page as the panel is,
/// its bar going back here.
class ChatPagesList extends HookConsumerWidget {
  const ChatPagesList({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final ChatPages(:own, :others) = ref.watch(chatPagesProvider(chat));
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final project = chats.where((each) => each.id == chat).firstOrNull?.project;
    final now = useTime(ref.watch(clockProvider), (now) {
      DateTime? soonest;
      for (final listed in [...own, ...others]) {
        final at = listed.at;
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
    return ColoredBox(
      color: palette.page,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(10, 8, 10, 10),
        children: [
          _PagesHead(label: "This chat's pages", count: own.length),
          for (final listed in own)
            _PageRow(
              key: ValueKey(listed.page.id),
              listed: listed,
              now: now,
              onTap: () => panel.pickPage(listed.page.id),
            ),
          if (others.isNotEmpty) ...[
            _PagesHead(
              label: project == null ? 'Other pages' : "$project's other pages",
              count: others.length,
            ),
            for (final listed in others)
              _PageRow(
                key: ValueKey(listed.page.id),
                listed: listed,
                now: now,
                chat: chatOf(listed.page),
                onTap: () => panel.pickPage(listed.page.id),
              ),
          ],
        ],
      ),
    );
  }
}

/// A part's heading in the list (design page 9's `.dl-h`), with how many it
/// holds.
class _PagesHead extends StatelessWidget {
  const _PagesHead({required this.label, required this.count});

  final String label;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        spacing: 6,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w600,
              height: 1.3,
              letterSpacing: .08 * FontSizes.xs,
              color: palette.ink3,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: FontSizes.xs,
              height: 1.3,
              color: palette.ink3,
            ),
          ),
        ],
      ),
    );
  }
}

/// A page's row in the list (design page 9's `.pl-r`): its icon, its title,
/// version, open threads, your notes waiting to be sent on it, in the
/// accent as what waits on you, and, for another chat's, that chat; when
/// its latest version came; and its file under them.
class _PageRow extends HookWidget {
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
    final hovered = useState(false);
    final ListedPage(:page, :at, :open, :toSend) = listed;
    final meta = [
      'v${page.latestVersion}',
      if (open > 0) '$open ${open == 1 ? 'thread' : 'threads'}',
    ];
    final muted = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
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
                SizedBox(
                  width: 16,
                  height: 18,
                  child: Center(
                    child: Glyph(Glyphs.web, size: 14, color: palette.ink3),
                  ),
                ),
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
                                text: page.titleLabel,
                                children: [
                                  TextSpan(
                                    text: ' · ${meta.join(' · ')}',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w400,
                                      color: palette.ink3,
                                    ),
                                  ),
                                  if (toSend > 0)
                                    TextSpan(
                                      text: ' · ${notesToSendLabel(toSend)}',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w400,
                                        color: palette.accent,
                                      ),
                                    ),
                                  if (chat case final chat?)
                                    TextSpan(
                                      text: ' · $chat',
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
                                color: palette.ink,
                              ),
                            ),
                          ),
                          if (at != null)
                            Text(stampLabel(at, now), style: muted),
                        ],
                      ),
                      Text(
                        page.file,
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
