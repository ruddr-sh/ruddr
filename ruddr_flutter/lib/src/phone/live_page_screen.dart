import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../model/chat.dart';
import '../shell/list_groups.dart' show ListSection;
import '../shell/live_pages.dart';
import '../shell/web_page_pane.dart';
import '../theme/palette.dart';
import '../widgets/count_pill.dart';
import '../widgets/popover.dart';
import '../widgets/swipe_away.dart';
import '../widgets/touch_target.dart';
import 'app_bar.dart';

// A live page on the phone (live.md, *The phone*; design page 19 v6's
// phone states; live/p4 B; A93): every link opens as one, as on the
// desktop, on its own screen over the chat's pages.

/// Chat [chat]'s live page on the phone, the one its panel shows, on its
/// own screen: the app bar holding ←, which goes up to the chat's pages at
/// once, the site's icon, the page's title over its site, or its address in
/// their place while you type one, the count of the chat's open pages,
/// which opens them in a sheet ([LiveOpenPages]), and ⋯ with the desktop's
/// controls, the site's Back and Reload at their top ([LiveMore]); then the
/// page itself, as the panel shows it ([WebPagePane]). Android's Back goes
/// back through the site's history first, then up to the chat's pages.
///
/// A new page asked for in [chat] ([alone]; A114), from + in its Pages or
/// New page in its ⋮, has its field in the title's place, the keyboard up,
/// and its options under it on the page's ground, as the desktop's panel
/// has it alone; ← or Back puts it away, giving back what it stood over,
/// and Enter, or a link, opens its live page here in its place.
class LivePageScreen extends ConsumerWidget {
  const LivePageScreen({super.key, required this.chat, this.alone = false});

  final ChatId? chat;

  /// Whether it holds a new page asked for alone ([SidePanel.newPageOf]).
  final bool alone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    if (alone) {
      final asked = ref.read(liveNewPageProvider.notifier);
      return Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PhoneAppBar(
              // Put away as Escape does, so that what it stood over shows
              // again as it slides out.
              onBack: asked.close,
              title: NewPageField(key: ValueKey(('new', chat)), chat: chat),
            ),
            Container(height: 1, color: palette.line),
            Expanded(
              child: WebPagePane(chat: chat, expanded: false, alone: true),
            ),
          ],
        ),
      );
    }
    final page = ref.watch(
      livePagesProvider.select((pages) => pages.currentOf(chat)),
    );
    final editing = ref.watch(liveAddressProvider);
    return PopScope(
      canPop: !(page?.canBack ?? false),
      onPopInvokedWithResult: (didPop, _) {
        if (didPop || page == null) return;
        quietly(
          ref.read(livePagesProvider.notifier).surfaceOf(page.id)?.back(),
          'while going back',
        );
      },
      child: Padding(
        padding: EdgeInsets.only(
          bottom: MediaQuery.viewInsetsOf(context).bottom,
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            PhoneAppBar(
              // Up at once, where Android's Back goes back in the site
              // first.
              onBack: () => Navigator.of(context).pop(),
              title: switch (page) {
                final page? when editing == page.id => LiveAddressField(
                  key: ValueKey(page.id),
                  page: page,
                ),
                final page? => PhoneBarTitle(
                  leading: SiteIcon(icon: page.icon),
                  title: page.label,
                  // Its site, which its title, while it has none, says.
                  detail: page.title.isEmpty ? null : siteOf(page.url),
                ),
                null => const SizedBox.shrink(),
              },
              actions: [
                LiveOpenPages(chat: chat),
                if (page != null) LiveMore(page: page, appBar: true),
              ],
            ),
            Container(height: 1, color: palette.line),
            Expanded(child: WebPagePane(chat: chat, expanded: false)),
          ],
        ),
      ),
    );
  }
}

/// The count of chat [chat]'s open pages in a live page's app bar (design
/// page 19's `.cnt`), which opens them in the phone's sheet, as its tabs
/// (`.psheet`): each page's row, pinned ones first; a tap goes to it, a
/// swipe on it closes it, the row following the finger, then settling back
/// or going and folding away (motion.md, *Phone*), and a long press opens
/// its menu, its app bar's ⋯ (navigation.md, *Doors, menus and keys*, rule
/// 2).
class LiveOpenPages extends ConsumerWidget {
  const LiveOpenPages({super.key, required this.chat});

  final ChatId? chat;

  /// How tall and wide the count's ring is at the least.
  static const _ring = 24.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final count = ref.watch(
      livePagesProvider.select((pages) => pages.of(chat).length),
    );
    return Popover(
      toEnd: true,
      anchor: (context, toggle) => Semantics(
        button: true,
        label: 'Open pages',
        value: '$count',
        excludeSemantics: true,
        child: TouchTarget(
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: toggle,
            child: SizedBox.square(
              dimension: 32,
              child: Center(
                child: CountPill(
                  count,
                  across: _ring,
                  side: 6,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(7),
                    border: Border.all(color: palette.ink2, width: 1.5),
                  ),
                  style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    height: 1,
                    color: palette.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      panel: (context, close) => _OpenSheet(chat: chat, close: close),
    );
  }
}

class _OpenSheet extends HookConsumerWidget {
  const _OpenSheet({required this.chat, required this.close});

  final ChatId? chat;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(livePagesProvider);
    final open = pages.of(chat);
    final current = pages.current[chat];
    final live = ref.read(livePagesProvider.notifier);
    // The rows swiped away, by their pages' ids, their pages closed as they
    // went: each kept as it was while it folds, after the last row still
    // there of those that stood before it as it went, so that it folds in
    // its place, whichever went first.
    final folding = useState(const <int, ({LivePage page, Set<int> before})>{});
    final rows = [...open];
    for (final MapEntry(key: id, value: (:page, :before))
        in folding.value.entries) {
      if (rows.any((row) => row.id == id)) continue;
      var at = 0;
      for (final (index, row) in rows.indexed) {
        if (before.contains(row.id)) at = index + 1;
      }
      rows.insert(at, page);
    }
    return MenuPanel(
      width: 330,
      children: [
        // Its words where its rows' stand, 20 px in (L128).
        ListSection(
          'Open in this chat',
          open.length,
          padding: const EdgeInsets.fromLTRB(12, 12, 12, 4),
        ),
        for (final (index, page) in rows.indexed)
          SwipeAway(
            key: ValueKey(('open', page.id)),
            label: 'Close the page',
            onGone: () {
              folding.value = {
                ...folding.value,
                page.id: (
                  page: page,
                  before: {for (final row in rows.take(index)) row.id},
                ),
              };
              live.close(page.id);
            },
            onFolded: () => folding.value = {
              for (final MapEntry(:key, :value) in folding.value.entries)
                if (key != page.id) key: value,
            },
            child: RightClickMenu(
              menu: (context, asked) => LiveMore.onRow(
                page: page,
                openOn: asked,
                onShow: () {
                  close();
                  live.show(page.id);
                },
              ),
              child: LivePageRow(
                page: page,
                sheet: true,
                current: page.id == current,
                padding: const EdgeInsets.symmetric(
                  horizontal: 12,
                  vertical: 6,
                ),
                onTap: () {
                  close();
                  live.show(page.id);
                },
              ),
            ),
          ),
      ],
    );
  }
}
