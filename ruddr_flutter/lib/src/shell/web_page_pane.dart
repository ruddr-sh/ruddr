import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart'
    show InputDecoration, Material, MaterialType, TextField, Theme;
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../backend/backend.dart' show chatsProvider;
import '../model/chat.dart';
import '../model/links.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/toast.dart' show ToastStay, ToastSwitcher;
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'chat_links.dart';
import 'chat_pages.dart' show ListedRow;
import 'decisions_state.dart';
import 'list_groups.dart' show ListSection;
import 'live_pages.dart';
import 'on_its_way.dart' show OnItsWayFace, ViewFailed, ViewWait;
import 'message_text.dart';
import 'page_web.dart';
import 'pages_state.dart' show pageSpotsProvider;
import 'search_engine.dart';
import 'side_panel.dart';
import 'time.dart';
import 'window_keys.dart';

/// A chat's live page under the side panel's Pages (decisions.md, *Any page
/// by its address*; live.md; L52, L105), as a chat's artifact line or a
/// link opens it: the line saying it slept, once it woke from its address,
/// over the site's own page, laid out at the width the panel rests at,
/// docked or given the window, as a page is (L45, L46). Its head is the
/// panel's ([LiveHead]). None of a page's own: no notes, Threads, versions
/// or Seen, and no layer of the app's in it. Its links go on in it, and
/// where they take it is kept, for Reopen to hand over. It lasts as you
/// leave its chat, within limits ([LivePagesNotifier]), the same view
/// showing again as you come back.
class WebPagePane extends ConsumerStatefulWidget {
  const WebPagePane({
    super.key,
    required this.chat,
    required this.expanded,
    this.alone = false,
  });

  /// The chat whose live page it shows, its current one.
  final ChatId? chat;

  /// Whether it has the whole window.
  final bool expanded;

  /// Whether it holds a new page asked for alone in [chat], its options on
  /// the page's ground with none of the chat's live pages under them
  /// ([SidePanel.newPageOf]).
  final bool alone;

  @override
  ConsumerState<WebPagePane> createState() => _WebPagePaneState();
}

class _WebPagePaneState extends ConsumerState<WebPagePane> {
  late final StreamSubscription<(int, SiteKey)> _keys;

  /// The new page last asked for in its chat, whose options a new page
  /// alone keeps as the panel slides out once it closes.
  NewPageAsked? _asked;

  @override
  void initState() {
    super.initState();
    // The head's keys, pressed in the page's own view.
    _keys = ref.read(livePagesProvider.notifier).keys.listen((pressed) {
      final (id, key) = pressed;
      final page = ref.read(livePagesProvider).currentOf(widget.chat);
      if (mounted && !widget.alone && page?.id == id) {
        liveKey(ref, page!, key);
      }
    });
  }

  @override
  void dispose() {
    unawaited(_keys.cancel());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final expanded = widget.expanded;
    final page = widget.alone
        ? null
        : ref.watch(
            livePagesProvider.select((pages) => pages.currentOf(widget.chat)),
          );
    final life = page == null
        ? null
        : ref.read(livePagesProvider.notifier).lifeOf(page.id);
    // A new page's options stand over the page, which stays as it is
    // under them (live.md, *A new page*), or alone on the page's ground.
    final asked = ref.watch(liveNewPageProvider);
    if (asked != null && asked.chat == widget.chat) _asked = asked;
    final newing = widget.alone || (asked != null && asked.chat == widget.chat);
    return LiveShortcuts(
      page: page,
      child: ColoredBox(
        color: palette.page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Expanded(
              child: LayoutBuilder(
                builder: (context, room) {
                  // Laid out at the width the panel rests at, docked or
                  // given the window, from the start of its motion, which
                  // uncovers it (L45, L46).
                  final widths = PanelWidths.of(context);
                  final width = expanded
                      ? widths?.whole ?? room.maxWidth
                      : widths?.docked ?? room.maxWidth;
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      ClipRect(
                        child: OverflowBox(
                          alignment: Alignment.topLeft,
                          minWidth: width,
                          maxWidth: width,
                          child: Semantics(
                            container: true,
                            label: 'The web page',
                            // Each page's own view, as its life has it:
                            // as it was left, what the window drew of it
                            // standing in its place until it paints, and
                            // a new one once its renderer went (A93), at
                            // 100% (L189).
                            child: switch (life) {
                              final life? => ListenableBuilder(
                                listenable: life,
                                builder: (context, _) => life.view(
                                  key: ObjectKey(life),
                                  over: [
                                    // Why its page didn't load, over what
                                    // its view shows of that (L256).
                                    if (siteFailedWait(
                                          life.failure,
                                          again: life.again,
                                        )
                                        case final wait?)
                                      Positioned.fill(
                                        child: ColoredBox(
                                          color: palette.page,
                                          child: OnItsWayFace(
                                            wait: wait,
                                            chat: ref.watch(
                                              chatsProvider.select(
                                                (chats) => chats.value
                                                    ?.where(
                                                      (each) =>
                                                          each.id == page?.chat,
                                                    )
                                                    .firstOrNull,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              null => const SizedBox.expand(),
                            },
                          ),
                        ),
                      ),
                      // Over the page, which never moves under it as it
                      // comes and goes (live.md, *Round 2*).
                      Positioned(
                        top: _SleptBand.inset,
                        left: _SleptBand.inset,
                        right: _SleptBand.inset,
                        child: _SleptBand.over(page),
                      ),
                      if (newing)
                        _NewPageOptions(
                          asked: _asked ?? NewPageAsked(widget.chat),
                        ),
                    ],
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Which live page's head takes an address typed in place of its title, as
/// Ctrl+L and Address… ask (live.md, *Its head*); null for none.
final liveAddressProvider = NotifierProvider<LiveAddress, int?>(
  LiveAddress.new,
);

class LiveAddress extends Notifier<int?> {
  @override
  int? build() => null;

  /// Turns page [id]'s title into its address, or, null, gives the title
  /// back.
  void edit(int? id) => state = id;
}

/// A new page asked for in a chat's head (live.md, *A new page*): the
/// chat, and the words or the address typed in its field so far.
@immutable
class NewPageAsked {
  const NewPageAsked(this.chat, [this.typed = '', this.overPages = false]);

  final ChatId? chat;
  final String typed;

  /// Whether it was asked for over [chat]'s list of pages, as + in their
  /// head asks: the phone's screen of it stands over that list, and over
  /// the chat otherwise (A114).
  final bool overPages;

  @override
  bool operator ==(Object other) =>
      other is NewPageAsked &&
      other.chat == chat &&
      other.typed == typed &&
      other.overPages == overPages;

  @override
  int get hashCode => Object.hash(chat, typed, overPages);
}

/// The new page asked for, whose field takes the head's title's place, and
/// whose options stand over the page; null for none.
final liveNewPageProvider = NotifierProvider<LiveNewPage, NewPageAsked?>(
  LiveNewPage.new,
);

class LiveNewPage extends Notifier<NewPageAsked?> {
  /// The panel a new page asked for alone took the place of, and whose it
  /// is, for closing it to give back ([ask]); null for one asked for in a
  /// live page's head.
  ({Object? owner, SidePanel panel})? _back;

  @override
  NewPageAsked? build() => null;

  /// Asks for a new page in [chat]'s head, as a live page's Ctrl+T, + in
  /// its strip and New page do, in place of an address typed there; the
  /// panel one asked for alone before it took is given back first.
  void open(ChatId? chat) => _open(NewPageAsked(chat));

  void _open(NewPageAsked asked) {
    _giveBack();
    ref.read(liveAddressProvider.notifier).edit(null);
    state = asked;
  }

  /// Asks for a new page from anywhere in [chat], as Ctrl+T there and + in
  /// the head of its Pages do (live.md, *A new page*): in the head of its
  /// live page while the panel shows one ([open]), else alone under Pages,
  /// in place of what the panel held, the panel opening on it if it was
  /// closed ([SidePanelNotifier.askNewPage]). Closing it gives the panel
  /// back as it was.
  void ask(ChatId chat) {
    final shown = ref.read(sidePanelProvider);
    final there =
        shown.webFrom == chat &&
        (shown.webShown != null || shown.newPageOf != null);
    // Its field is there already, with what you typed in it.
    if (there && state?.chat == chat) return;
    _open(NewPageAsked(chat, '', shown.pagesShown == chat));
    if (there) return;
    // A page in the panel comes back where it stood, its state and as far
    // down, as when the chat area leaves it (A60).
    final spot = switch (shown.agentPage) {
      final page? => ref.read(pageSpotsProvider).here(page),
      null => null,
    };
    _back = (
      owner: ref.read(panelOwnerProvider),
      panel: spot == null ? shown : shown.at(spot),
    );
    ref.read(sidePanelProvider.notifier).askNewPage(chat);
  }

  /// What its field holds now.
  void type(String typed) {
    final asked = state;
    if (asked != null) {
      state = NewPageAsked(asked.chat, typed, asked.overPages);
    }
  }

  /// Gives the head its title back, and a new page asked for alone the
  /// panel it took the place of, as it was ([ask]).
  void close() {
    state = null;
    _giveBack();
  }

  /// Gives back the panel a new page asked for alone took the place of.
  void _giveBack() {
    final back = _back;
    _back = null;
    if (back == null) return;
    ref.read(sidePanelProvider.notifier).giveBack(back.owner, back.panel);
  }

  /// Opens what its field took, and gives the head its title back
  /// ([openNewPage]); with nothing in it, closes as Escape does.
  void go() {
    final asked = state;
    if (asked == null) return;
    if (asked.typed.trim().isEmpty) return close();
    state = null;
    _back = null;
    openNewPage(ref.read, asked.typed, chat: asked.chat);
  }

  /// Opens [url], one of the chat's links its field lists, as Enter on its
  /// address would, and gives the head its title back.
  void goTo(Uri url) {
    final asked = state;
    if (asked == null) return;
    state = null;
    _back = null;
    openLivePage(ref.read, url, from: asked.chat);
  }
}

/// + in the head of a chat's Pages (live.md, *A new page*), and beside
/// Find in the phone's Pages, at its app bar's size (design page 23, The
/// phone): an icon button, its tip naming its key, which asks for a new
/// page in [chat] as Ctrl+T does ([LiveNewPage.ask]).
class NewPageButton extends ConsumerWidget {
  const NewPageButton({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButtonGhost(
    glyph: Glyphs.plus,
    label: 'New page',
    keys: Keys.newPage,
    small: FormFactor.of(context) != FormFactor.phone,
    onPressed: () => ref.read(liveNewPageProvider.notifier).ask(chat),
  );
}

/// Asks for a new page in the chat the window shows, as Ctrl+T anywhere in
/// it does on the desktop, from its composer, its thread, its header, its
/// side panel or a page's view ([WindowKeys]; live.md, *A new page*; the
/// owner, 2026-11-19: "CTRL+T is not working from the chat"), as + in the
/// head of its Pages does ([LiveNewPage.ask]); with none, as in a project's
/// view, nothing.
void askNewPageHere(WidgetRef ref) {
  if (ref.read(panelOwnerProvider) case final ChatId chat) {
    ref.read(liveNewPageProvider.notifier).ask(chat);
  }
}

/// Does what [key], pressed in [page]'s view or for its head, asks of it;
/// the window's own keys as anywhere in its chat ([windowKey]).
void liveKey(WidgetRef ref, LivePage page, SiteKey key) => switch (key) {
  SiteKey.address => ref.read(liveAddressProvider.notifier).edit(page.id),
  SiteKey.close => ref.read(livePagesProvider.notifier).close(page.id),
  SiteKey.newPage => ref.read(liveNewPageProvider.notifier).open(page.chat),
  _ => windowKey(ref, key),
};

/// [page]'s head's keys (live.md, *Its head*): Alt+← and Alt+→, Ctrl+R,
/// Ctrl+L, Ctrl+W and Ctrl+T. They work wherever the focus is in the
/// window while it shows in the panel ([WindowKeys]; navigation.md, *Doors,
/// menus and keys*, rule 5), and in its pane on the phone
/// ([LiveShortcuts]). In the page's own view, WebView2 takes the first
/// three, and the page hands the app the others ([handedKeys]).
Map<ShortcutActivator, VoidCallback> liveBindings(
  WidgetRef ref,
  LivePage page,
) {
  SiteSurface? surface() =>
      ref.read(livePagesProvider.notifier).surfaceOf(page.id);
  return {
    Keys.back: () => quietly(surface()?.back(), 'while going back'),
    Keys.forward: () => quietly(surface()?.forward(), 'while going forward'),
    Keys.reload: () =>
        quietly(surface()?.reload(), 'while loading a web page again'),
    Keys.address: () => liveKey(ref, page, SiteKey.address),
    Keys.close: () => liveKey(ref, page, SiteKey.close),
    Keys.newPage: () => liveKey(ref, page, SiteKey.newPage),
  };
}

/// Runs [doing] on the view, reporting what fails.
void quietly(Future<void>? done, String doing) {
  if (done == null) return;
  unawaited(
    done.catchError(
      (Object error, StackTrace stack) => FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      ),
    ),
  );
}

/// The head's keys while the app has the focus by [page] ([liveBindings]).
class LiveShortcuts extends ConsumerWidget {
  const LiveShortcuts({super.key, required this.page, required this.child});

  final LivePage? page;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final page = this.page;
    if (page == null) return child;
    return CallbackShortcuts(bindings: liveBindings(ref, page), child: child);
  }
}

/// How long the band over a page that slept shows, its time running while
/// the pointer isn't on it (live.md, *Round 2*; the owner's n12: "just hide
/// the band after 3-5 seconds").
const sleptBandStays = Duration(seconds: 4);

/// The band over a page that woke from its address (design page 50's
/// `.nw`): its moon, when it fell asleep, a way to pin it, and ✕, which
/// puts it away. It floats over the page, taking no room, so nothing moves
/// under the pointer as it comes and goes, and goes by itself
/// [sleptBandStays] after the page wakes, held while the pointer rests on
/// it (live.md, *Round 2*).
class _SleptBand extends ConsumerWidget {
  const _SleptBand({super.key, required this.page, required this.since});

  final LivePage page;
  final DateTime since;

  /// How far it stands from the page's top and sides.
  static const inset = 10.0;

  /// The band over [page], when it woke from its address, or nothing: it
  /// rises in and fades out where it stands, as a notification does
  /// (motion.md, *Toast*).
  static Widget over(LivePage? page) {
    final showing = switch (page) {
      LivePage(:final id, :final woke?) => ValueKey(('slept', id, woke)),
      _ => null,
    };
    return ToastSwitcher(
      showing: showing,
      child: switch (page) {
        LivePage(:final woke?) => _SleptBand(
          key: showing,
          page: page,
          since: woke,
        ),
        _ => const SizedBox.shrink(),
      },
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final live = ref.read(livePagesProvider.notifier);
    final now = ref.watch(clockProvider).now();
    final style = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return ToastStay(
      shown: (page.id, since),
      stays: sleptBandStays,
      onGone: () => live.putLineAway(page.id),
      child: Container(
        padding: const EdgeInsets.fromLTRB(14, 8, 10, 8),
        decoration: BoxDecoration(
          color: palette.page,
          borderRadius: BorderRadius.circular(Radii.card),
          border: PixelBorder.allOf(context, color: palette.line),
          boxShadow: Shadows.float(Theme.of(context).brightness),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [
            Glyph(Glyphs.moon, size: 14, color: palette.ink4),
            Flexible(
              child: Text.rich(
                TextSpan(
                  text:
                      'Asleep since ${stampLabel(since, now)}, so it opened '
                      'again from its address. ',
                  children: [
                    WidgetSpan(
                      alignment: PlaceholderAlignment.baseline,
                      baseline: TextBaseline.alphabetic,
                      child: _LineLink(
                        label: 'Pin it',
                        style: style,
                        onTap: () {
                          live.pin(page.id, pinned: true);
                          live.putLineAway(page.id);
                        },
                      ),
                    ),
                    const TextSpan(text: ' to keep it awake.'),
                  ],
                ),
                style: style,
              ),
            ),
            IconButtonGhost(
              glyph: Glyphs.x,
              label: 'Close the line',
              color: palette.ink4,
              onPressed: () => live.putLineAway(page.id),
            ),
          ],
        ),
      ),
    );
  }
}

/// A link in a line's words (design page 19's `.wl a`): in ink, underlined
/// in the accent.
class _LineLink extends StatelessWidget {
  const _LineLink({
    required this.label,
    required this.style,
    required this.onTap,
  });

  final String label;
  final TextStyle style;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Semantics(
      link: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        child: GestureDetector(
          onTap: onTap,
          child: Text(
            label,
            style: style.copyWith(
              color: palette.ink,
              decoration: TextDecoration.underline,
              decorationColor: palette.accent,
            ),
          ),
        ),
      ),
    );
  }
}

/// A live page's head, the panel's (live.md, *Its head*; design page 19's
/// `.wh`): ‹ to the chat's pages when it has them to go back to; the page's
/// title, the site's icon and the site, or, with more pages open in the
/// chat, its tabs; its address in their place while you type one, or a new
/// page's field while you ask for one ([NewPageAsked]); then
/// Back, dimmed with nowhere to go, Reload and ⋯ for the rest, and what
/// [trailing] holds, as the panel's Expand and ✕. A new page asked for
/// alone ([alone]) has its field, and Back and Reload dimmed, with no page
/// under it to take them.
class LiveHead extends ConsumerWidget {
  const LiveHead({
    super.key,
    required this.chat,
    required this.onPages,
    required this.trailing,
    this.alone = false,
  });

  final ChatId? chat;

  /// Back to the chat's pages; null for none.
  final VoidCallback? onPages;

  final List<Widget> trailing;

  /// Whether it holds a new page asked for alone in [chat], none of the
  /// chat's live pages under it ([SidePanel.newPageOf]).
  final bool alone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(livePagesProvider);
    final page = alone ? null : pages.currentOf(chat);
    final editing = ref.watch(liveAddressProvider);
    final asked = ref.watch(liveNewPageProvider);
    SiteSurface? surface() => page == null
        ? null
        : ref.read(livePagesProvider.notifier).surfaceOf(page.id);
    return LiveShortcuts(
      page: page,
      child: Row(
        spacing: 4,
        children: [
          if (onPages case final onPages?)
            _HeadButton(Glyphs.back, 'Back to Pages', onPages),
          Expanded(
            child: alone || (asked != null && asked.chat == chat)
                ? NewPageField(key: ValueKey(('new', chat)), chat: chat)
                : page != null && editing == page.id
                ? LiveAddressField(key: ValueKey(page.id), page: page)
                : _Tabs(pages: pages.of(chat), current: page?.id, chat: chat),
          ),
          _HeadButton(
            Glyphs.left,
            'Back',
            keys: Keys.back,
            page?.canBack ?? false
                ? () => quietly(surface()?.back(), 'while going back')
                : null,
            small: true,
          ),
          _HeadButton(
            Glyphs.reload,
            'Reload',
            keys: Keys.reload,
            page == null
                ? null
                : () => quietly(
                    surface()?.reload(),
                    'while loading a web page again',
                  ),
            small: true,
          ),
          if (page != null) LiveMore(page: page),
          ...trailing,
        ],
      ),
    );
  }
}

/// An icon button of the head, with its tip.
class _HeadButton extends StatelessWidget {
  const _HeadButton(
    this.glyph,
    this.label,
    this.onPressed, {
    this.small = false,
    this.keys,
  });

  final GlyphData glyph;
  final String label;
  final VoidCallback? onPressed;
  final bool small;

  /// The key that does what it does, which its tip names.
  final SingleActivator? keys;

  @override
  Widget build(BuildContext context) => IconButtonGhost(
    glyph: glyph,
    label: label,
    keys: keys,
    small: small,
    onPressed: onPressed,
  );
}

/// ⋯ in a live page's head and what it holds (design page 19's `.wm`):
/// Forward, the address, copying it, opening it in your browser, pinning
/// it or letting it sleep, and closing it, each with its key where it has
/// one. In the phone's app bar ([appBar]), which has no room for them, the
/// site's Back and Reload stand at its top (A93).
class LiveMore extends ConsumerWidget {
  const LiveMore({super.key, required this.page, this.appBar = false})
    : openOn = null,
      onShow = null;

  /// Its menu alone, with no ⋯, under the pointer as [openOn] changes, as a
  /// right-click on the page's row in its chat's Pages opens it, and on the
  /// phone a long press there or in its open pages' sheet, holding what its
  /// head's ⋯ holds on that device, the site's Back and Reload first on the
  /// phone (navigation.md, *Doors, menus and keys*, rule 2): Address… shows
  /// the page first ([onShow]), its field being in the page's head.
  const LiveMore.onRow({
    super.key,
    required this.page,
    required Object this.openOn,
    required VoidCallback this.onShow,
  }) : appBar = false;

  final LivePage page;

  /// Whether it is in the phone's app bar, at the bar's buttons' size.
  final bool appBar;

  /// What opens it from the page's row, as it changes; null for ⋯'s.
  final Object? openOn;

  /// Shows the page, from its row.
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // The phone's app bar's ⋯ holds the site's Back and Reload, which its
    // head has no room for.
    final phone = FormFactor.of(context) == FormFactor.phone;
    return openOn == null
        ? Popover(
            toEnd: true,
            anchor: (context, toggle) =>
                _HeadButton(Glyphs.more, 'More', toggle, small: !appBar),
            panel: (context, close) =>
                _MoreMenu(id: page.id, siteButtons: appBar, close: close),
          )
        : Popover(
            gap: 0,
            openOn: openOn,
            anchor: (context, toggle) => const SizedBox.shrink(),
            panel: (context, close) => _MoreMenu(
              id: page.id,
              siteButtons: phone,
              close: close,
              onShow: onShow,
            ),
          );
  }
}

/// What ⋯ holds, the site's Back and Reload first when [siteButtons]. On
/// the phone, with no keys to name, it names none, and the page opens in
/// Chrome's tab, which has your sign-ins, where the desktop's opens in
/// your browser (live/p4 B).
class _MoreMenu extends ConsumerWidget {
  const _MoreMenu({
    required this.id,
    required this.siteButtons,
    required this.close,
    this.onShow,
  });

  final int id;
  final bool siteButtons;
  final VoidCallback close;

  /// Shows the page before Address… opens its field, from its row; null in
  /// its head, where it shows.
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(livePagesProvider);
    final page = pages.byId(id);
    if (page == null) return const MenuPanel(children: []);
    final live = ref.read(livePagesProvider.notifier);
    final phone = ref.watch(onPhoneProvider);
    VoidCallback then(void Function() does) => () {
      close();
      does();
    };
    final canPin =
        page.pinned || pages.pinned < ref.watch(liveLimitsProvider).pinned;
    return MenuPanel(
      width: 250,
      children: [
        if (siteButtons) ...[
          MenuItem(
            glyph: Glyphs.left,
            label: 'Back',
            onTap: page.canBack
                ? then(
                    () =>
                        quietly(live.surfaceOf(id)?.back(), 'while going back'),
                  )
                : null,
          ),
          MenuItem(
            glyph: Glyphs.reload,
            label: 'Reload',
            onTap: then(
              () => quietly(
                live.surfaceOf(id)?.reload(),
                'while loading a web page again',
              ),
            ),
          ),
        ],
        MenuItem(
          glyph: Glyphs.right,
          label: 'Forward',
          keys: Keys.forward,
          onTap: page.canForward
              ? then(
                  () => quietly(
                    live.surfaceOf(id)?.forward(),
                    'while going forward',
                  ),
                )
              : null,
        ),
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.address,
          label: 'Address…',
          keys: Keys.address,
          onTap: then(() {
            onShow?.call();
            ref.read(liveAddressProvider.notifier).edit(id);
          }),
        ),
        MenuItem(
          glyph: Glyphs.copy,
          label: 'Copy the address',
          onTap: then(
            () => quietly(
              Clipboard.setData(ClipboardData(text: '${page.url}')),
              'while copying the address',
            ),
          ),
        ),
        MenuItem(
          glyph: Glyphs.pop,
          label: phone ? 'Open in Chrome' : 'Open in your browser',
          onTap: then(
            () => quietly(
              ref.read(launchLinkProvider)(
                page.url,
                mode: phone
                    ? LaunchMode.inAppBrowserView
                    : LaunchMode.externalApplication,
              ),
              'while opening a web page in the browser',
            ),
          ),
        ),
        const MenuDivider(),
        MenuItem(
          glyph: page.pinned ? Glyphs.pinned : Glyphs.pin,
          label: page.pinned
              ? 'Unpin: let it sleep when away'
              : 'Pin: keep it awake when away',
          onTap: canPin ? then(() => live.pin(id, pinned: !page.pinned)) : null,
        ),
        MenuItem(
          glyph: Glyphs.x,
          label: 'Close the page',
          keys: Keys.close,
          onTap: then(() => live.close(id)),
        ),
      ],
    );
  }
}

/// The site's icon (design page 19's `.fav`), [size] px, 16 unless given,
/// or the web's glyph while the page named none, or it can't be had;
/// dimmed and grey while the page is [asleep].
class SiteIcon extends StatelessWidget {
  const SiteIcon({
    super.key,
    required this.icon,
    this.asleep = false,
    this.size = 16,
  });

  final Uri? icon;
  final bool asleep;
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final glyph = Center(
      child: Glyph(Glyphs.web, size: size - 2, color: palette.ink3),
    );
    Widget shown = switch (icon) {
      final icon? when icon.isScheme('http') || icon.isScheme('https') =>
        ClipRRect(
          borderRadius: BorderRadius.circular(4),
          child: Image.network(
            '$icon',
            width: size,
            height: size,
            fit: BoxFit.contain,
            errorBuilder: (context, error, stack) => glyph,
          ),
        ),
      _ => glyph,
    };
    if (asleep) {
      shown = Opacity(
        opacity: .4,
        child: ColorFiltered(
          colorFilter: const ColorFilter.matrix([
            .2126, .7152, .0722, 0, 0, //
            .2126, .7152, .0722, 0, 0, //
            .2126, .7152, .0722, 0, 0, //
            0, 0, 0, 1, 0,
          ]),
          child: shown,
        ),
      );
    }
    return SizedBox.square(dimension: size, child: shown);
  }
}

/// A chat's live pages in the head (live.md, *Tabs*; live/p1 A): with one,
/// its title, the site's icon and the site; with more, each a tab where the
/// title was, the one on screen on a soft ground, pinned ones first, each
/// with its pin, an asleep one dimmed with its moon. A tab's ✕ shows while
/// the pointer rests on it. Many narrow, the rest folding under "N more".
/// The one title turns into the first tab where it stands, its ground
/// fading in at Motion.short, as the new tab opens in at Motion.medium;
/// one that closes folds away.
class _Tabs extends ConsumerStatefulWidget {
  const _Tabs({required this.pages, required this.current, required this.chat});

  final List<LivePage> pages;
  final int? current;

  /// The chat whose pages they are, which + asks a new page in.
  final ChatId? chat;

  /// How narrow a tab gets before the rest fold under "N more": to the
  /// site's icon and a few letters, as page 19's docked tabs do (its
  /// `Ret…`), so that a panel docked as wide as it opens, its head beside
  /// the window's buttons, shows three.
  static const narrowest = 52.0;

  /// How wide a tab is at least for its ✕ to keep its room while the
  /// pointer is away; narrower, it shows over the end of the title.
  static const roomForClose = 110.0;

  /// How wide a tab is at most, and the one on screen.
  static const widest = 150.0;
  static const widestCurrent = 170.0;

  /// The room "N more" takes, and + with the room after it.
  static const moreWidth = 72.0;
  static const addWidth = 32.0;

  @override
  ConsumerState<_Tabs> createState() => _TabsState();
}

class _TabsState extends ConsumerState<_Tabs> {
  /// The tabs on show: the pages', and those folding away.
  late var _shown = [...widget.pages];
  final _leaving = <int>{};
  late final _first = {for (final page in widget.pages) page.id};

  @override
  void didUpdateWidget(_Tabs oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final page in widget.pages) page.id};
    final kept = [
      for (final page in _shown)
        if (!ids.contains(page.id)) page,
    ];
    _leaving
      ..retainWhere((id) => kept.any((page) => page.id == id))
      ..addAll(kept.map((page) => page.id));
    // The leaving stay where they stood, as they fold away.
    final next = [...widget.pages];
    for (final page in kept) {
      final at = _shown.indexOf(page).clamp(0, next.length);
      next.insert(at, page);
    }
    _shown = next;
  }

  void _gone(int id) {
    if (!mounted) return;
    setState(() {
      _leaving.remove(id);
      _shown = [..._shown.where((page) => page.id != id)];
    });
  }

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final pages = widget.pages;
      final alone = pages.length <= 1;
      // + takes its room from the tabs, which are cut a little past their
      // least for it rather than fold sooner.
      final fits = alone || pages.length * _Tabs.narrowest <= room.maxWidth;
      // Those that fit, the one on screen among them, and the rest under
      // "N more".
      var shown = _shown;
      var rest = const <LivePage>[];
      if (!fits) {
        final space = room.maxWidth - _Tabs.moreWidth - _Tabs.addWidth;
        final count = (space / _Tabs.narrowest).floor().clamp(1, pages.length);
        final kept = pages.take(count).toList();
        if (!kept.any((page) => page.id == widget.current)) {
          final current = pages.where((page) => page.id == widget.current);
          if (current.isNotEmpty) kept[count - 1] = current.first;
        }
        shown = kept;
        rest = [...pages.where((page) => !kept.contains(page))];
      }
      // + where the head has room for it beside a tab and "N more"; in
      // less, Ctrl+T and New page in the list still ask for one.
      final adds =
          !alone &&
          room.maxWidth >=
              _Tabs.narrowest +
                  _Tabs.addWidth +
                  (rest.isEmpty ? 0 : _Tabs.moreWidth);
      // Each takes its share of the room, no wider than a tab is.
      return Row(
        children: [
          Expanded(
            child: Row(
              children: [
                for (final page in shown)
                  Flexible(
                    key: ValueKey(page.id),
                    child: _TabSlot(
                      opens: !_first.contains(page.id),
                      leaving: _leaving.contains(page.id),
                      onGone: () => _gone(page.id),
                      child: ConstrainedBox(
                        constraints: BoxConstraints(
                          maxWidth: alone
                              ? double.infinity
                              : page.id == widget.current
                              ? _Tabs.widestCurrent
                              : _Tabs.widest,
                        ),
                        child: alone
                            // The title alone opens the chat's open pages,
                            // with New page under them (page 19's `sw`).
                            ? Popover(
                                anchor: (context, toggle) => _Tab(
                                  page: page,
                                  alone: true,
                                  current: page.id == widget.current,
                                  onTap: toggle,
                                ),
                                panel: (context, close) => _OpenPagesList(
                                  ids: [page.id],
                                  chat: widget.chat,
                                  close: close,
                                ),
                              )
                            : _Tab(
                                page: page,
                                alone: false,
                                current: page.id == widget.current,
                              ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
          if (rest.isNotEmpty) _MoreTabs(pages: rest, chat: widget.chat),
          // + at the strip's end asks for a new page (page 19's `.add`).
          if (adds)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: _HeadButton(
                Glyphs.plus,
                'New page',
                () => ref.read(liveNewPageProvider.notifier).open(widget.chat),
                small: true,
                keys: Keys.newPage,
              ),
            ),
        ],
      );
    },
  );
}

/// A tab's place in the strip, which opens in as its page comes, unless it
/// was there as the strip came, and folds away as it [leaving] goes,
/// telling [onGone] once it has.
class _TabSlot extends StatefulWidget {
  const _TabSlot({
    required this.opens,
    required this.leaving,
    required this.onGone,
    required this.child,
  });

  final bool opens;
  final bool leaving;
  final VoidCallback onGone;
  final Widget child;

  @override
  State<_TabSlot> createState() => _TabSlotState();
}

class _TabSlotState extends State<_TabSlot>
    with SingleTickerProviderStateMixin {
  late final _size = AnimationController(
    vsync: this,
    value: widget.opens ? 0 : 1,
  );
  late final _curve = Motion.curved(_size);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _size.duration = Motion.of(context).medium;
    if (widget.opens && _size.isDismissed && !widget.leaving) {
      unawaited(_size.forward());
    }
  }

  @override
  void didUpdateWidget(_TabSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.leaving && !oldWidget.leaving) {
      unawaited(_size.reverse().then((_) => widget.onGone()));
    } else if (!widget.leaving && oldWidget.leaving) {
      unawaited(_size.forward());
    }
  }

  @override
  void dispose() {
    _curve.dispose();
    _size.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => IgnorePointer(
    ignoring: widget.leaving,
    child: SizeTransition(
      sizeFactor: _curve,
      axis: Axis.horizontal,
      alignment: AlignmentDirectional.centerStart,
      child: FadeTransition(
        opacity: _curve,
        // Given less room than a tab's least, as the head comes in, it is
        // cut rather than squeezed.
        child: ClipRect(
          child: LayoutBuilder(
            builder: (context, room) => OverflowBox(
              fit: OverflowBoxFit.deferToChild,
              alignment: AlignmentDirectional.centerStart,
              minWidth: 0,
              maxWidth: math.max(room.maxWidth, _Tabs.narrowest),
              child: widget.child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A live page's tab (design page 19's `.wh .wt .tab`): the site's icon,
/// its title, its pin or its moon, and ✕ while the pointer rests on it; the
/// one on screen on the soft ground. [alone], it is the head's title
/// instead, with the site after it, on no ground.
class _Tab extends HookConsumerWidget {
  const _Tab({
    required this.page,
    required this.alone,
    required this.current,
    this.onTap,
  });

  final LivePage page;
  final bool alone;
  final bool current;

  /// What a click on it does [alone]: open the chat's pages.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final hovered = useState(false);
    final live = ref.read(livePagesProvider.notifier);
    final ground = current && !alone;
    final title = Text(
      page.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: alone
          ? TextStyle(
              fontSize: FontSizes.m,
              fontWeight: FontWeight.w600,
              color: palette.ink,
            )
          : TextStyle(
              fontSize: FontSizes.s,
              fontWeight: current ? FontWeight.w500 : null,
              color: page.asleep
                  ? palette.ink3
                  : current
                  ? palette.ink
                  : palette.ink2,
            ),
    );
    return Semantics(
      button: !alone,
      selected: current && !alone,
      label: alone ? null : page.label,
      excludeSemantics: !alone,
      child: MouseRegion(
        cursor: alone && onTap == null
            ? MouseCursor.defer
            : SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: alone
              ? onTap
              : current
              ? null
              : () => live.show(page.id),
          child: TweenAnimationBuilder<double>(
            tween: Tween(end: ground ? 1 : 0),
            duration: motion.short,
            curve: Motion.curve,
            builder: (context, t, row) => Container(
              height: 28,
              padding: EdgeInsets.fromLTRB(8, 0, alone ? 8 : 6, 0),
              decoration: BoxDecoration(
                color: palette.hover.withValues(alpha: palette.hover.a * t),
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: row,
            ),
            child: LayoutBuilder(
              builder: (context, room) => _row(
                palette,
                title: title,
                hovered: hovered.value,
                roomy: room.maxWidth >= _Tabs.roomForClose,
                onClose: () => live.close(page.id),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// What the tab holds: narrowed past [roomy], its icon and the start of
  /// its title, its ✕ over the title's end while the pointer rests on it,
  /// with no pin or moon.
  Widget _row(
    Palette palette, {
    required Widget title,
    required bool hovered,
    required bool roomy,
    required VoidCallback onClose,
  }) => Row(
    mainAxisSize: MainAxisSize.min,
    spacing: alone
        ? 8
        : roomy
        ? 7
        : 5,
    children: [
      SiteIcon(icon: page.icon, asleep: page.asleep),
      if (alone) ...[
        Flexible(flex: 2, child: title),
        // Its site, which its title, while it has none, says.
        if (page.title.isNotEmpty)
          Flexible(
            child: Text(
              siteOf(page.url),
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            ),
          ),
      ] else ...[
        Flexible(child: title),
        if (roomy && page.pinned)
          Glyph(Glyphs.pinned, size: 12, color: palette.ink3)
        else if (roomy && page.asleep)
          Glyph(Glyphs.moon, size: 12, color: palette.ink4),
        // Its ✕ while the pointer rests on it (live/p1 A).
        if (roomy)
          Visibility.maintain(
            visible: hovered,
            child: _TabClose(onTap: onClose, keys: current ? Keys.close : null),
          )
        else if (hovered)
          _TabClose(onTap: onClose, keys: current ? Keys.close : null),
      ],
    ],
  );
}

/// A tab's ✕ (design page 19's `.tab .x`), which closes its page.
class _TabClose extends StatelessWidget {
  const _TabClose({required this.onTap, this.keys});

  final VoidCallback onTap;

  /// The key that closes it too, for the page that shows, which its tip
  /// names.
  final SingleActivator? keys;

  static const label = 'Close the page';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Tip(
      tip: label,
      keys: keys,
      child: Semantics(
        button: true,
        label: label,
        child: TouchTarget(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: SizedBox.square(
                dimension: 16,
                child: Center(
                  child: Glyph(Glyphs.x, size: 10, color: palette.ink4),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// "N more" at the strip's end (design page 19's `.wt .more`): the chat's
/// pages that don't fit, listed under it as its open pages are (the
/// drawing's `sw`), each with its pin or whether it's awake or asleep, and
/// its address, ✕ on a row closing it; at the foot, how many are awake
/// across your chats.
class _MoreTabs extends ConsumerWidget {
  const _MoreTabs({required this.pages, required this.chat});

  final List<LivePage> pages;
  final ChatId? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return Popover(
      toEnd: true,
      anchor: (context, toggle) => Semantics(
        button: true,
        child: TouchTarget(
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: toggle,
              child: Container(
                height: 28,
                padding: const EdgeInsets.symmetric(horizontal: 6),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: 4,
                  children: [
                    Text(
                      '${pages.length} more',
                      style: TextStyle(
                        fontSize: FontSizes.s,
                        color: palette.ink3,
                      ),
                    ),
                    Glyph(Glyphs.chevronDown, size: 12, color: palette.ink3),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      panel: (context, close) => _OpenPagesList(
        ids: [for (final page in pages) page.id],
        chat: chat,
        close: close,
      ),
    );
  }
}

/// A chat's open pages, under its title alone or "N more" (page 19's
/// `sw`), each its row, ✕ on a row closing it; New page, Ctrl+T beside it;
/// and how many are awake across your chats.
class _OpenPagesList extends ConsumerWidget {
  const _OpenPagesList({
    required this.ids,
    required this.chat,
    required this.close,
  });

  final List<int> ids;
  final ChatId? chat;
  final VoidCallback close;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final pages = ref.watch(livePagesProvider);
    final live = ref.read(livePagesProvider.notifier);
    final listed = [...ids.map(pages.byId).nonNulls];
    final pinned = pages.pinned;
    return MenuPanel(
      width: 330,
      children: [
        for (final page in listed)
          LivePageRow(
            key: ValueKey(page.id),
            page: page,
            onTap: () {
              close();
              live.show(page.id);
            },
            onClose: () => live.close(page.id),
          ),
        const MenuDivider(),
        MenuItem(
          glyph: Glyphs.search,
          label: 'New page: search or an address…',
          keys: Keys.newPage,
          onTap: () {
            close();
            ref.read(liveNewPageProvider.notifier).open(chat);
          },
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
          child: Text(
            'Awake across your chats: ${pages.awake} of '
            '${ref.watch(liveLimitsProvider).awake}'
            '${pinned == 0 ? '' : ', $pinned of them pinned'}',
            style: TextStyle(fontSize: 11.5, color: palette.ink3),
          ),
        ),
      ],
    );
  }
}

/// A live page's row, in "N more" and in the chat's Pages (design page
/// 19's `.op` and `.pl-r`): the site's icon, its title, pinned, awake or
/// asleep, and its address under them; ✕ while the pointer rests on it,
/// when it can be closed there. In the phone's sheet of the chat's open
/// pages ([sheet]; its `.psheet .op`), it is larger, its pin at its end in
/// its place of awake, an asleep one's title not bold, and the one on
/// screen ([current]) on the page's ground (A93).
class LivePageRow extends StatelessWidget {
  const LivePageRow({
    super.key,
    required this.page,
    required this.onTap,
    this.onClose,
    this.padding = ListedRow.room,
    this.sheet = false,
    this.current = false,
  });

  final LivePage page;
  final VoidCallback onTap;
  final VoidCallback? onClose;

  /// The room inside it, as the page rows' beside it.
  final EdgeInsets padding;

  final bool sheet;
  final bool current;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final mark = TextStyle(
      fontSize: FontSizes.xs,
      fontWeight: FontWeight.w500,
      color: palette.ink3,
    );
    final pinnedAtEnd = sheet && page.pinned;
    return ListedRow(
      leading: SiteIcon(
        icon: page.icon,
        asleep: page.asleep,
        size: sheet ? ListedRow.largeLeading : 16,
      ),
      title: page.label,
      meta: page.pinned && !pinnedAtEnd ? 'pinned' : null,
      titleColor: page.asleep ? palette.ink2 : null,
      titleWeight: sheet && page.asleep ? FontWeight.w400 : null,
      large: sheet,
      ground: sheet && current ? palette.page : null,
      end: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 4,
        children: [
          if (pinnedAtEnd)
            Glyph(Glyphs.pinned, size: 12, color: palette.ink3)
          else if (page.asleep)
            Glyph(Glyphs.moon, size: 12, color: palette.ink3)
          else
            DecoratedBox(
              decoration: BoxDecoration(
                color: palette.positive,
                shape: BoxShape.circle,
              ),
              child: const SizedBox.square(dimension: 6),
            ),
          Text(
            pinnedAtEnd
                ? 'pinned'
                : page.asleep
                ? 'asleep'
                : 'awake',
            style: mark,
          ),
        ],
      ),
      onHover: switch (onClose) {
        final onClose? => _TabClose(onTap: onClose),
        null => null,
      },
      under: addressShownOf(page.url),
      padding: padding,
      onTap: onTap,
    );
  }
}

/// [url] as a live page's address says it: whole, but for `https://`.
String addressShownOf(Uri url) {
  final whole = '$url';
  return whole.startsWith('https://') ? whole.substring(8) : whole;
}

/// The page on the web [typed] names, as the address field takes it: over
/// https when it names no scheme; null for none.
Uri? typedAddressOf(String typed) {
  final address = typed.trim();
  if (address.isEmpty) return null;
  return webAddressOf(address.contains('://') ? address : 'https://$address');
}

/// A live page's address in place of its title (design page 19's `.wh
/// .addr`), as Ctrl+L or Address… asks: selected, on the page's ground in
/// the accent's ring, in the mono type. Enter goes to what you typed there,
/// or to an address that names no page, nowhere; Escape, or leaving it,
/// gives the title back. In the panel's head, and in the phone's app bar
/// (A93).
class LiveAddressField extends HookConsumerWidget {
  const LiveAddressField({super.key, required this.page});

  final LivePage page;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final address = useTextEditingController(text: addressShownOf(page.url));
    final typing = useFocusNode(debugLabel: 'The web page address');
    final editing = ref.read(liveAddressProvider.notifier);
    useEffect(() {
      address.selection = TextSelection(
        baseOffset: 0,
        extentOffset: address.text.length,
      );
      typing.requestFocus();
      void left() {
        if (!typing.hasFocus) editing.edit(null);
      }

      typing.addListener(left);
      return () => typing.removeListener(left);
    }, const []);
    void go() {
      final typed = typedAddressOf(address.text);
      editing.edit(null);
      if (typed == null) return;
      final surface = ref.read(livePagesProvider.notifier).surfaceOf(page.id);
      if (typed == page.url) {
        quietly(surface?.reload(), 'while loading a web page again');
      } else {
        quietly(surface?.load(typed), 'while loading a web page');
      }
    }

    final ring = BorderRadius.circular(Radii.control);
    return LayoutBuilder(
      builder: (context, room) {
        final roomy = room.maxWidth >= 320;
        return CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                editing.edit(null),
          },
          child: Container(
            height: 30,
            margin: const EdgeInsets.only(right: 6),
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(color: palette.page, borderRadius: ring),
            foregroundDecoration: BoxDecoration(
              borderRadius: ring,
              border: Border.all(color: palette.accent, width: 1.5),
            ),
            child: Row(
              spacing: 8,
              children: [
                SiteIcon(icon: page.icon),
                Expanded(
                  child: Material(
                    type: MaterialType.transparency,
                    child: TextField(
                      controller: address,
                      focusNode: typing,
                      maxLines: 1,
                      keyboardType: TextInputType.url,
                      textInputAction: TextInputAction.go,
                      autocorrect: false,
                      enableSuggestions: false,
                      onSubmitted: (_) => go(),
                      cursorColor: palette.ink2,
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 12.5,
                        height: 1.2,
                        color: palette.ink,
                      ),
                      decoration: const InputDecoration.collapsed(
                        hintText: null,
                      ).copyWith(isDense: true),
                    ),
                  ),
                ),
                // Where the head has room for it beside the address.
                if (roomy)
                  Text(
                    'Enter to go · Esc',
                    style: TextStyle(fontSize: 11, color: palette.ink3),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

/// What a new page's field and its options tap within, and, while it
/// stands alone, the panel's Expand or Collapse: a tap anywhere else gives
/// the head its title back, and the panel a new page alone took.
const newPageGroup = NewPageAsked;

/// A new page's field in place of the head's title (design page 19's `.wh
/// .fld`; live.md, *A new page*), and of the phone's app bar's (A114): the
/// search glyph and what you type, words or an address, on the page's
/// ground in the accent's ring. Enter opens it; Escape, or a tap away from
/// it and its options, gives the title back.
class NewPageField extends HookConsumerWidget {
  const NewPageField({super.key, required this.chat});

  final ChatId? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final asked = ref.read(liveNewPageProvider.notifier);
    final typed = useTextEditingController(
      text: ref.read(liveNewPageProvider)?.typed ?? '',
    );
    final typing = useFocusNode(debugLabel: 'A new page');
    useEffect(() {
      typing.requestFocus();
      return null;
    }, const []);
    // It holds what the ask does: a new one, as when one is asked for again
    // while a new page alone slides out, starts it again, the keys in it.
    ref.listen(liveNewPageProvider, (was, now) {
      if (now == null || now.chat != chat) return;
      if (now.typed != typed.text) typed.text = now.typed;
      if (was == null) typing.requestFocus();
    });
    final ring = BorderRadius.circular(Radii.control);
    return TapRegion(
      groupId: newPageGroup,
      onTapOutside: (_) => asked.close(),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): asked.close,
        },
        child: Container(
          height: 30,
          margin: const EdgeInsets.only(right: 6),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: palette.page, borderRadius: ring),
          foregroundDecoration: BoxDecoration(
            borderRadius: ring,
            border: Border.all(color: palette.accent, width: 1.5),
          ),
          child: Row(
            spacing: 8,
            children: [
              Glyph(Glyphs.search, size: 14, color: palette.ink3),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: TextField(
                    controller: typed,
                    focusNode: typing,
                    groupId: newPageGroup,
                    maxLines: 1,
                    keyboardType: TextInputType.url,
                    textInputAction: TextInputAction.go,
                    autocorrect: false,
                    enableSuggestions: false,
                    onChanged: asked.type,
                    onSubmitted: (_) => asked.go(),
                    cursorColor: palette.ink,
                    style: TextStyle(
                      fontSize: FontSizes.m,
                      height: 1.2,
                      color: palette.ink,
                    ),
                    decoration: InputDecoration.collapsed(
                      hintText: 'Search or an address',
                      hintStyle: TextStyle(color: palette.ink4),
                    ).copyWith(isDense: true),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// What a new page's field opens, over the page (design page 19's `.np`):
/// the address you typed, or a search for your words, Enter beside it;
/// under it this chat's links that match what you typed, from the list its
/// Pages shows ([linksMatching]; L118), a click going there; and at its
/// foot how it takes them, with your search engine to choose.
class _NewPageOptions extends ConsumerWidget {
  const _NewPageOptions({required this.asked});

  final NewPageAsked asked;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final typed = asked.typed.trim();
    final address = newPageAddressOf(typed);
    // This chat's links that match, from its Pages' one list (L118).
    final chat = asked.chat;
    final matches = chat == null
        ? const <ChatLink>[]
        : linksMatching(ref.watch(chatLinksProvider(chat)).links, typed);
    final now = ref.watch(clockProvider).now();
    final small = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final words = TextStyle(fontSize: FontSizes.m, color: palette.ink);
    return TapRegion(
      groupId: newPageGroup,
      child: ColoredBox(
        color: palette.page,
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (typed.isNotEmpty)
                Semantics(
                  button: true,
                  child: MouseRegion(
                    cursor: SystemMouseCursors.click,
                    child: GestureDetector(
                      behavior: HitTestBehavior.opaque,
                      onTap: ref.read(liveNewPageProvider.notifier).go,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 9,
                        ),
                        decoration: BoxDecoration(
                          color: palette.hover,
                          borderRadius: BorderRadius.circular(Radii.control),
                        ),
                        child: Row(
                          spacing: 10,
                          children: [
                            Glyph(
                              address == null ? Glyphs.search : Glyphs.web,
                              size: 14,
                              color: palette.ink3,
                            ),
                            Expanded(
                              child: Text.rich(
                                address == null
                                    ? TextSpan(
                                        text: 'Search for ',
                                        children: [
                                          TextSpan(
                                            text: typed,
                                            style: const TextStyle(
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                        ],
                                      )
                                    : TextSpan(
                                        text: addressShownOf(address),
                                        style: const TextStyle(
                                          fontFamily: Fonts.mono,
                                          fontSize: 12.5,
                                        ),
                                      ),
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: words,
                              ),
                            ),
                            Text('Enter', style: small),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              if (matches.isNotEmpty) ...[
                const ListSection(
                  "In this chat's links",
                  null,
                  padding: EdgeInsets.fromLTRB(8, 10, 8, 4),
                ),
                for (final link in matches)
                  LinkRow(
                    link: link,
                    named: true,
                    now: now,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 9,
                    ),
                    onTap: () {
                      if (webAddressOf(link.url) case final url?) {
                        ref.read(liveNewPageProvider.notifier).goTo(url);
                      }
                    },
                  ),
              ],
              Container(
                margin: const EdgeInsets.only(top: 4),
                padding: const EdgeInsets.fromLTRB(8, 8, 8, 6),
                decoration: BoxDecoration(
                  border: PixelBorder.of(
                    context,
                    top: BorderSide(color: palette.line),
                  ),
                ),
                // Page 19's words until you choose an engine; chosen, the
                // chip names it, and the clause about Google goes.
                child: Text.rich(
                  TextSpan(
                    text: 'Words search with ',
                    children: [
                      const WidgetSpan(
                        alignment: PlaceholderAlignment.middle,
                        child: _EngineChip(),
                      ),
                      TextSpan(
                        text: ref.watch(searchEngineProvider) == null
                            ? ', Google unless you choose another; an '
                                  'address goes straight there.'
                            : '; an address goes straight there.',
                      ),
                    ],
                  ),
                  style: small,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// "your search engine" in a new page's foot line (live.md, *A new page*;
/// L119), or the one you chose by its name: a chip whose menu chooses among
/// the engines, the one you search with marked, kept on this machine.
class _EngineChip extends ConsumerWidget {
  const _EngineChip();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chosen = ref.watch(searchEngineProvider);
    final engine = searchingWith(chosen);
    return Popover(
      anchor: (context, toggle) => HeaderChip(
        label: chosen?.label ?? 'your search engine',
        ground: palette.hover,
        onTap: toggle,
      ),
      panel: (context, close) => TapRegion(
        groupId: newPageGroup,
        child: MenuPanel(
          width: 200,
          children: [
            for (final each in SearchEngine.values)
              MenuItem(
                label: each.label,
                chosen: each == engine,
                onTap: () {
                  close();
                  ref.read(searchEngineProvider.notifier).choose(each);
                },
              ),
          ],
        ),
      ),
    );
  }
}

/// Why a site's page didn't load, as its place says it (L256; loading.md,
/// *Out of reach*): that it couldn't open the site, by its address's name,
/// and why, in words of the web view's reason, the words the button that
/// tries [again]; null for [failure] none.
ViewWait? siteFailedWait(LoadFailed? failure, {required VoidCallback again}) =>
    switch (failure) {
      null => null,
      LoadFailed(:final url, :final reason) => ViewFailed(
        "Couldn't open ${url.host.isEmpty ? '$url' : url.host}",
        why: reason,
        again: again,
      ),
    };
