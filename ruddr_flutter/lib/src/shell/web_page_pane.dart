import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle, lerpDouble;

import 'package:flutter/foundation.dart'
    show
        TargetPlatform,
        clampDouble,
        defaultTargetPlatform,
        listEquals,
        precisionErrorTolerance;
import 'package:flutter/material.dart'
    show InputDecoration, Material, MaterialType, TextField, Theme;
import 'package:flutter/rendering.dart' show OverflowBoxFit;
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';

import '../model/chat.dart';
import '../model/links.dart';
import '../model/page.dart' show PageId;
import '../model/thread.dart';
import '../model/web_address.dart' show sameAddress;
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/among_words.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/field_drag.dart';
import '../widgets/labeled_field.dart';
import '../widgets/own_menu.dart';
import '../widgets/reported.dart';
import '../widgets/toast.dart' show ToastStay, ToastSwitcher;
import '../widgets/folding_row.dart' show RowFolds;
import '../widgets/glyph.dart';
import '../widgets/head_tab.dart';
import '../widgets/menu_keys.dart' show MenuEntry;
import '../widgets/popover.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'bar_panel.dart' show PanelBack;
import 'chat_links.dart';
import 'chat_pages.dart' show ListedRow;
import 'decisions_state.dart';
import 'list_groups.dart' show ListSection;
import 'live_glance.dart';
import 'live_pages.dart';
import 'on_its_way.dart' show OnItsWayFace, ViewFailed, ViewReading, ViewWait;
import 'message_text.dart';
import 'page_life.dart' show PageAway, SiteLife;
import 'page_pane.dart'
    show
        PageEditsRoomAs,
        PageEditsStand,
        PageHeadBack,
        PageHeadButtons,
        PageHeadChanges,
        PageHeadEdits,
        PageHeadLeast,
        PageHeadMode,
        PageHeadRoom,
        PageHeadTitle;
import 'page_web.dart';
import 'pages_elsewhere.dart';
import 'pages_state.dart' show agentPageProvider;
import 'phone_line.dart';
import 'search_engine.dart';
import 'side_panel.dart';
import 'time.dart';
import 'trail.dart';
import 'window_bar.dart' show CutRow, WindowFrameRegion;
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
    this.options = true,
  });

  /// The chat whose live page it shows, its current one.
  final ChatId? chat;

  /// Whether it has the whole window.
  final bool expanded;

  /// Whether it holds a new page asked for alone in [chat], its options on
  /// the page's ground with none of the chat's live pages under them
  /// ([SidePanel.newPageOf]).
  final bool alone;

  /// Whether a new page's options stand over it, as on the phone; the side
  /// panel stands them over the page of Ruddr's and its sites alike.
  final bool options;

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
      if (!mounted || widget.alone) return;
      final page = ref.read(livePagesProvider).currentOf(widget.chat);
      final glance = ref.read(liveGlanceProvider);
      // A Glance's keys are its own ([LiveGlanceOver]), opening as a tab too.
      if (page?.id == id && glance?.id != id) liveKey(ref, page!, key);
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
    // A Glance opened as a tab is on screen at once, while the Glance
    // widens over the page it was asked from, which stays under it until
    // it hands its view to its tab (live.md, *Round 2*). One asked from a
    // page of Ruddr's has no tab under it: it stands over the page itself.
    final (:widens, :under) = ref.watch(
      liveGlanceProvider.select(
        (glance) => glance != null && glance.id == page?.id
            ? (widens: true, under: glance.from)
            : (widens: false, under: null),
      ),
    );
    final life = page == null || widens && under == null
        ? null
        : ref.read(livePagesProvider.notifier).lifeOf(under ?? page.id);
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
                              final life? => LiveSiteView(
                                life: life,
                                url: page!.url,
                                chat: page.chat,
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
                      // A link Shift+clicked in the site, over it, the
                      // page dimmed (live.md, *Round 2*).
                      if (!widget.alone) LiveGlanceOver(chat: widget.chat),
                      if (newing && widget.options)
                        NewPageOptions(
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

/// A site's view, as its [life] has it: as it was left, what the window
/// drew of it standing in its place until it paints, and a new one once its
/// renderer went (A93), at 100% (L189); and why its page didn't load, over
/// what its view shows of that (L256), in its [chat]'s words, or that it
/// waits for the PC, on a phone that hasn't heard from it yet (L696). The panel's
/// site's and a Glance's alike. Its view goes while its panel is kept out
/// of sight, for the chat's preview to show, and comes back with it, the
/// rest standing as it was ([PageAway]; A283). On a Linux that has the app
/// draw none, [url] opened in your browser, and its place says so
/// ([PagesElsewhere]; A485).
class LiveSiteView extends ConsumerWidget {
  const LiveSiteView({
    super.key,
    required this.life,
    required this.url,
    required this.chat,
  });

  final SiteLife life;
  final Uri url;
  final ChatId? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // A page of the PC's loads by itself once the PC has said how the phone
    // reaches it ([PageWeb.localhost]): its view has nothing to show until
    // then.
    final unrouted =
        onPcAlone(url, phone: ref.watch(onPhoneProvider)) &&
        ref.watch(localhostProxyProvider.select((proxy) => proxy.isLoading));
    return ValueListenableBuilder(
      valueListenable: PageAway.of(context),
      builder: (_, away, view) => away ? const SizedBox.shrink() : view!,
      child: ListenableBuilder(
        listenable: life,
        builder: (context, _) => life.view(
          key: ObjectKey(life),
          over: [
            if (siteFailedWait(life.failure, again: life.again) ??
                    (unrouted ? ViewReading('Opening ${siteOf(url)}') : null)
                case final wait?)
              Positioned.fill(
                child: ColoredBox(
                  color: Palette.of(context).page,
                  child: OnItsWayFace(wait: wait, chat: chat),
                ),
              ),
            Positioned.fill(
              child: PagesElsewhere(
                open: () => openElsewhere(ref.read, () => url),
                ground: Palette.of(context).page,
                chat: chat,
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
  const NewPageAsked(this.chat, [this.typed = '']);

  final ChatId? chat;
  final String typed;

  @override
  bool operator ==(Object other) =>
      other is NewPageAsked && other.chat == chat && other.typed == typed;

  @override
  int get hashCode => Object.hash(chat, typed);
}

/// The new page asked for, whose field takes the head's title's place, and
/// whose options stand over the page; null for none.
final liveNewPageProvider = NotifierProvider<LiveNewPage, NewPageAsked?>(
  LiveNewPage.new,
);

class LiveNewPage extends Notifier<NewPageAsked?> {
  @override
  NewPageAsked? build() => null;

  /// Asks for a new page in [chat]'s head, as a live page's Ctrl+T, + in
  /// its strip and New page do, in place of an address typed there; one
  /// asked for alone before it is put away first.
  void open(ChatId? chat) {
    _putAway(state);
    ref.read(liveAddressProvider.notifier).edit(null);
    state = NewPageAsked(chat);
  }

  /// Asks for a new page from anywhere in [chat], as Ctrl+T there and + in
  /// the head of its Pages do (live.md, *A new page*): in the panel's head
  /// while Pages holds the page of Ruddr's or [chat]'s sites, its tab right
  /// after the one on screen ([open]; live.md, *Round 2: the head beside the
  /// page*), Pages showing again if another kind did; else alone under
  /// Pages, in place of what the panel held, the panel opening on it if it
  /// was closed ([SidePanelNotifier.askNewPage]). Closing it goes back to
  /// what the panel showed.
  void ask(ChatId chat) {
    final shown = ref.read(sidePanelProvider);
    final page = shown.agentPage;
    final head =
        shown.newPageOf ??
        (page == null && shown.webPage == null
            ? null
            : sitesChatOf(
                shown,
                ref.read(panelOwnerProvider),
                pageChat: page == null
                    ? null
                    : ref.read(agentPageProvider(page))?.chat,
              ));
    final there = head == chat;
    // Its field is there already, with what you typed in it.
    if (there && shown.shows == PanelKind.pages && state?.chat == chat) return;
    open(chat);
    if (there) {
      if (shown.shows != PanelKind.pages) {
        ref.read(sidePanelProvider.notifier).choose(PanelKind.pages);
      }
      return;
    }
    ref.read(sidePanelProvider.notifier).askNewPage(chat);
  }

  /// What its field holds now.
  void type(String typed) {
    final asked = state;
    if (asked != null) {
      state = NewPageAsked(asked.chat, typed);
    }
  }

  /// Gives the head its title back, and puts one asked for alone away.
  void close() {
    final asked = state;
    state = null;
    _putAway(asked);
  }

  /// Leaves it as the phone's Back takes its screen off, what it stood over
  /// Back's to show ([PhoneLine.back]).
  void leave() => state = null;

  /// Puts [asked] away where it was asked for alone: its chat's panel, shown
  /// or not, goes back to what it was asked over, as the phone does to the
  /// screen under it.
  void _putAway(NewPageAsked? asked) {
    final chat = asked?.chat;
    if (chat == null) return;
    final shows = ref.read(sidePanelProvider).newPageOf == chat;
    if (shows && ref.backOnPhone()) return;
    ref.read(sidePanelsProvider.notifier).putNewPageAway(chat);
  }

  /// Opens what its field took, and gives the head its title back
  /// ([openNewPage]); with nothing in it, closes as Escape does.
  void go() {
    final asked = state;
    if (asked == null) return;
    if (asked.typed.trim().isEmpty) return close();
    state = null;
    openNewPage(ref.read, asked.typed, chat: asked.chat);
  }

  /// Opens [url], one of the chat's links its field lists, as Enter on its
  /// address would, and gives the head its title back.
  void goTo(Uri url) {
    final asked = state;
    if (asked == null) return;
    state = null;
    openLivePage(ref.read, url, from: asked.chat, next: true);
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
  SiteKey.newPage when keyWorks(ref, Keys.newPage) =>
    ref.read(liveNewPageProvider.notifier).open(page.chat),
  _ => windowKey(ref, key),
};

/// Does what [key], pressed in a Glance's view, asks: Ctrl+W closes it, as
/// what's on screen; Ctrl+L, with no address of its own to edit, nothing;
/// the window's keys as anywhere, Escape closing it first ([EscapeOrder]).
void glanceKey(WidgetRef ref, SiteKey key) => switch (key) {
  SiteKey.close => ref.read(livePagesProvider.notifier).closeGlance(),
  SiteKey.address => null,
  _ => windowKey(ref, key),
};

/// [page]'s head's keys (live.md, *Its head*): Alt+← and Alt+→, Ctrl+R,
/// Ctrl+L, Ctrl+W and Ctrl+T. They work wherever the focus is in the
/// window while it shows in the panel ([WindowKeys]; navigation.md, *Doors,
/// menus and keys*, rule 5), and in its pane on the phone
/// ([LiveShortcuts]). In the page's own view, WebView2 takes the first
/// three, and the page hands the app the others ([handedKeys]). In the
/// phone's frame, Alt+← goes back from the page once it's at its first, as
/// the phone's Back does there ([backHere]; A660).
Map<ShortcutActivator, VoidCallback> liveBindings(
  WidgetRef ref,
  LivePage page,
) {
  SiteSurface? surface() =>
      ref.read(livePagesProvider.notifier).surfaceOf(page.id);
  return {
    Keys.back: () => !page.canBack && ref.read(phoneFrameProvider).stands
        ? backHere(ref)
        : quietly(surface()?.back(), 'while going back'),
    Keys.forward: () => quietly(surface()?.forward(), 'while going forward'),
    Keys.reload: () =>
        quietly(surface()?.reload(), 'while loading a web page again'),
    Keys.address: () => liveKey(ref, page, SiteKey.address),
    Keys.close: () => liveKey(ref, page, SiteKey.close),
    if (keyWorks(ref, Keys.newPage))
      Keys.newPage: () => liveKey(ref, page, SiteKey.newPage),
  };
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
    final hours = Hours.of(context);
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
                      'Reloaded, as it was asleep since '
                      '${stampLabel(since, now, hours)}. ',
                  children: [
                    AmongWords(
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
              label: 'Close',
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
    return TouchTarget.heard(
      child: Semantics(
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
      ),
    );
  }
}

/// The panel's head while Pages holds the page of Ruddr's or its chat's
/// sites (live.md, *Round 2: the head beside the page*; design page 50's
/// `.nh`; web-nav/p1 A, p2 D), one row:
/// - the panel's ‹ first ([PanelBack]; L370): with the page on screen,
///   back to where it was opened from ([BackTip.backTipOf]); with a site on
///   screen, the site's own, walking its history alone, dimmed at its first;
/// - the page's title whole ([PageHeadTitle]), with its own × while a site
///   is open, and the line between it and the sites while both stand;
/// - the sites as tabs, the globe + after the last ([_Sites]), a new site's
///   field among them while you ask for one ([NewPageAsked]), or the site's
///   address in their place while you type one;
/// - what's on screen brings its tools to its end: the page's changes with
///   Seen, its notes' switch, Send notes, Threads and Note; the site's
///   Reload and ⋯, Forward in it;
/// - and [trailing], the panel's ⤢ and ✕.
///
/// With no site open, it is the page's bar as it was, ‹ Pages, its title,
/// then + after it, and no line. In a narrow panel, the sites fold to their
/// icons first, then + and Reload into ⋯; the page's title keeps its size,
/// cut only past that ([PageHeadTitle.least]), its version and its × whole.
/// At its least, nothing is drawn cut: + goes
/// into the page's ⋯, then the tabs under "N more", then the sites into ⋯
/// too (L361), then a Markdown page's Discard; then its switch stands as its
/// three icons, and goes there too past those (A767). A new
/// page asked for alone ([alone]) has its field, with no page or site
/// under it.
class LiveHead extends HookConsumerWidget {
  const LiveHead({
    super.key,
    required this.chat,
    required this.trailing,
    this.page,
    this.siteShows = false,
    this.owner,
    this.expanded = false,
    this.alone = false,
  });

  /// The chat whose sites stand in it ([sitesChatOf]).
  final ChatId? chat;

  /// The page of Ruddr's at its left ([SidePanel.agentPage]); null for none.
  final PageId? page;

  /// Whether a site is on screen ([SidePanel.webShown]), not the page.
  final bool siteShows;

  /// What the panel belongs to, whose pane of [page] it reads.
  final Object? owner;

  /// Whether the panel has the window.
  final bool expanded;

  final List<Widget> trailing;

  /// Whether it holds a new page asked for alone in [chat], none of the
  /// chat's live pages under it ([SidePanel.newPageOf]).
  final bool alone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Its chat's sites alone, and whether a new one is asked for there,
    // not what's typed for it.
    final held = ref.watch(
      livePagesProvider.select(
        (pages) => _ChatSites(pages.of(chat), pages.currentOf(chat)),
      ),
    );
    final live = ref.read(livePagesProvider.notifier);
    final panel = ref.read(sidePanelProvider.notifier);
    final sites = alone ? const <LivePage>[] : held.sites;
    final site = siteShows && !alone ? held.current : null;
    final page = alone ? null : this.page;
    final editing = ref.watch(liveAddressProvider);
    final asking =
        alone ||
        ref.watch(
          liveNewPageProvider.select(
            (asked) => asked != null && asked.chat == chat,
          ),
        );
    final opened = sites.isNotEmpty;
    SiteSurface? surface() => site == null ? null : live.surfaceOf(site.id);
    // What folds into ⋯ in a narrow panel, as the sites last laid out.
    final folded = HeadFolds();
    // The page's tools at its end, what they folded, and how wide they
    // stand whole and as their icons, as the head last laid them out: +
    // gives way to the title beside them whole, their words to the title,
    // and the title to them as icons (L452); null before they have.
    final toolFolds = useMemoized(RowFolds.new);
    final tools = useState<_ToolsWidth?>(null);
    final pageShows = page != null && site == null;
    // A Markdown page's switch after its +, while it shows (A268).
    final modes =
        pageShows &&
        PageHeadMode.takes(
          page == null ? null : ref.watch(agentPageProvider(page)),
        );
    final modeWidth = modes ? PageHeadMode.widthIn(context) : 0.0;
    final modeIcons = modes ? PageHeadMode.widthIn(context, iconed: true) : 0.0;
    Widget head(PageHeadRoom? takes) => LiveShortcuts(
      page: site,
      child: LayoutBuilder(
        builder: (context, box) {
          // What a narrow head folds into ⋯, so that nothing in it is drawn
          // cut (L361; A767).
          final narrow = _headFoldsIn(
            box.maxWidth,
            count: sites.length,
            asking: asking,
            back: pageShows || opened,
            page: takes,
            pageShows: pageShows,
            tools: pageShows || site != null,
            toolsWhole: pageShows ? tools.value?.most : null,
            ends: trailing.length,
            mode: modeWidth,
            modeIcons: modeIcons,
          );
          List<Widget> foldedItems(VoidCallback close) => [
            if (narrow.adds)
              MenuItem(
                glyph: Glyphs.webPlus,
                label: 'New page',
                keys: Keys.newPage,
                onTap: () {
                  close();
                  ref.read(liveNewPageProvider.notifier).open(chat);
                },
              ),
            if (narrow.sites) ...siteRowsOf(ref, sites, close: close),
          ];
          final strip = site != null && editing == site.id
              ? LiveAddressField(key: ValueKey(site.id), page: site)
              : _Sites(
                  sites: narrow.sites ? const [] : sites,
                  current: site?.id,
                  chat: chat,
                  asking: asking,
                  pageShows: pageShows,
                  foldsAdd: narrow.adds,
                  onReload: site == null
                      ? null
                      : () => quietly(
                          surface()?.reload(),
                          'while loading a web page again',
                        ),
                  folded: folded,
                  after: narrow.mode > 0 && page != null
                      ? PageHeadMode(
                          page: page,
                          owner: owner,
                          iconed: narrow.iconed,
                        )
                      : null,
                  afterWidth: narrow.mode,
                );
          return CustomMultiChildLayout(
            delegate: _HeadLayout(
              gap: _headGap,
              stripLeast: narrow.least,
              titleLeast: narrow.titleLeast,
              titleWhole: takes?.titleWhole ?? 0,
              editsLeast: takes?.edits.leastAs(narrow.edits) ?? 0,
              toolsFold: narrow.pastTools,
              tools: pageShows ? tools.value : null,
              toolFolds: pageShows ? toolFolds : null,
              onTools: (laid) {
                if (context.mounted) tools.value = laid;
              },
            ),
            children: [
              // One ‹ at its start, the panel's (L370): the page's, while the
              // page is on screen; else the site's (p1 A), dimmed with nowhere
              // to go.
              if (page case final page? when pageShows)
                LayoutId(
                  id: _HeadPart.back,
                  child: PageHeadBack(page: page, owner: owner),
                )
              else if (opened)
                LayoutId(
                  id: _HeadPart.back,
                  child: PanelBack(
                    keys: Keys.back,
                    onPressed: site?.canBack ?? false
                        ? () => quietly(surface()?.back(), 'while going back')
                        : null,
                  ),
                ),
              if (page case final page?)
                LayoutId(
                  id: _HeadPart.title,
                  child: PageHeadTitle(
                    page: page,
                    owner: owner,
                    expanded: expanded,
                    placed: !narrow.pastTools,
                    onShow: site == null
                        ? null
                        : () {
                            panel.showPage();
                            openPageElsewhere(
                              ProviderScope.containerOf(context, listen: false),
                              page,
                            );
                          },
                    onClose: opened
                        ? () {
                            final shown =
                                ref.read(livePagesProvider).currentOf(chat) ??
                                sites.first;
                            live.show(shown.id);
                            panel.closePage(site: shown.url, from: chat);
                          }
                        : null,
                  ),
                ),
              // One line between the page and its sites, only while a site is
              // open: they're different things (page 50's rule 21). With the
              // sites folded into ⋯, none stand beside it, and its room is
              // the title's (L452).
              if (page != null && opened && !narrow.sites)
                LayoutId(id: _HeadPart.line, child: const PageSitesLine()),
              LayoutId(id: _HeadPart.strip, child: strip),
              if (page case final page? when site == null) ...[
                LayoutId(
                  id: _HeadPart.changes,
                  child: PageHeadChanges(page: page, owner: owner),
                ),
                LayoutId(
                  id: _HeadPart.edits,
                  child: PageHeadEdits(
                    page: page,
                    owner: owner,
                    discards: !narrow.discards,
                    stand: narrow.edits,
                  ),
                ),
                LayoutId(
                  id: _HeadPart.tools,
                  child: PageHeadButtons(
                    page: page,
                    owner: owner,
                    expanded: expanded,
                    headFolds: narrow.adds || narrow.sites ? foldedItems : null,
                    discards: narrow.discards,
                    modes: narrow.modes,
                    folds: toolFolds,
                  ),
                ),
              ] else if (site != null)
                LayoutId(
                  id: _HeadPart.tools,
                  child: LiveMore(
                    page: site,
                    folded: folded,
                    sites: narrow.sites ? sites : const [],
                  ),
                ),
              LayoutId(
                id: _HeadPart.ends,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: _headGap,
                  children: trailing,
                ),
              ),
            ],
          );
        },
      ),
    );
    // The page's title keeps its version whole, as its bar names it once
    // (page-bar/p1 A), and its × while it carries one.
    return switch (page) {
      final page? => PageHeadLeast(
        page: page,
        owner: owner,
        closes: opened,
        expanded: expanded,
        builder: (context, takes) => head(takes),
      ),
      null => head(null),
    };
  }
}

/// A chat's sites, as its tabs stand, and the one its panel shows: equal
/// while each of them is, so that what another chat's sites do builds no
/// head of this one's.
@immutable
class _ChatSites {
  const _ChatSites(this.sites, this.current);

  final List<LivePage> sites;
  final LivePage? current;

  @override
  bool operator ==(Object other) =>
      other is _ChatSites &&
      listEquals(other.sites, sites) &&
      other.current == current;

  @override
  int get hashCode => Object.hash(Object.hashAll(sites), current);
}

/// The line between the page of Ruddr's and its sites in the panel's head
/// (design page 50's `.nsep`), only while a site is open: they're
/// different things (rule 21).
class PageSitesLine extends StatelessWidget {
  const PageSitesLine({super.key});

  /// How wide it stands, with the room before it.
  static const width = 7.0;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: width - 1),
    child: SizedBox(
      width: 1,
      height: 18,
      child: ColoredBox(color: Palette.of(context).line),
    ),
  );
}

/// What a narrow panel's head folds into ⋯, as its sites last laid out:
/// + and Reload. ⋯ reads it as it opens.
class HeadFolds {
  var adds = false;
  var reloads = false;
}

/// The parts of the panel's head, as [_HeadLayout] places them.
enum _HeadPart { back, title, line, strip, changes, edits, tools, ends }

/// The room between the parts of the panel's head, and between its ends.
const _headGap = 4.0;

/// How a panel's head stands, as [_headFoldsIn] says: whether + ([adds]) and
/// the [sites] went into ⋯, and past its tools a Markdown page's Discard;
/// whether its switch stands as its icons ([iconed]) or went there too
/// ([modes]), and how wide it stands, [mode]; how much your changes say,
/// [edits]; and the least its strip and its title then take.
typedef _HeadFolds = ({
  bool adds,
  bool sites,
  bool discards,
  bool iconed,
  bool modes,
  double mode,
  PageEditsStand edits,
  double least,
  double titleLeast,
});

extension on _HeadFolds {
  /// Whether something that leaves after the page's tools has, so that they
  /// all stand in ⋯.
  bool get pastTools => discards || iconed || modes;
}

/// What a panel's head [width] wide folds, so that nothing in it is drawn cut
/// (L361; A767), its strip holding its [count] sites, + and a Markdown page's
/// switch, [mode] wide, or [modeIcons] as its icons. With every other part at
/// its least: its ‹, [back] (L370), the title of its [page], the line between
/// it and the sites, the changes since you looked cut to nothing while it
/// [pageShows], your own changes with their words and Save, its [tools] folded
/// to ⋯ alone, and its [ends], each a small icon button.
///
/// One order, whatever it's short by, each only once the one before it went:
/// 1. + goes into ⋯, while the page is on screen, ⋯ taking it already beside a
///    site, as soon as the title has no room for its words whole beside it and
///    the tools whole as they last stood, [toolsWhole]: the title and the
///    tools' words keep their room before + stands (page-bar/p1 A; L452).
/// 2. The tabs go under "N more", down to "N more" alone, or one tab's icon
///    while it's the only site; then the sites into ⋯ too, one row each.
/// 3. A Markdown page's Discard goes into ⋯, while changes of yours wait.
/// 4. Its switch stands as its icons; then it goes into ⋯, whole.
///
/// Past that, what your changes say beyond how many there are is cut
/// ([_HeadLayout]); then the title gives its words, down to its first letter
/// and its ellipsis, its version whole; and then your changes say less, their
/// words first, then Save's ([PageEditsStand]), the room that leaves the
/// title's.
///
/// While a new site is asked for ([asking]), its field takes the strip, the
/// sites beside it as they fit, and + stands no more.
_HeadFolds _headFoldsIn(
  double width, {
  required int count,
  required bool asking,
  required bool back,
  required PageHeadRoom? page,
  required bool pageShows,
  required bool tools,
  required double? toolsWhole,
  required int ends,
  required double mode,
  required double modeIcons,
}) {
  final opened = count > 0;
  final button = IconButtonGhost.sideOf(small: true);
  final titleLeast = page?.titleLeast ?? 0;
  final edits = pageShows ? page?.edits : null;
  var room = width + precisionErrorTolerance;
  for (final (stands, least) in [
    (back, PanelBack.side),
    (page != null, titleLeast),
    (edits != null && edits.whole > 0, edits?.whole ?? 0),
    (tools, button),
    (true, ends * button + math.max(0, ends - 1) * _headGap),
  ]) {
    if (stands) room -= least + _headGap;
  }
  final line = page != null && opened ? PageSitesLine.width + _headGap : 0;
  final discard = edits?.discard ?? 0;
  // What the sites and + have left with Discard and the switch whole beside
  // them.
  final fits = room - line - discard - mode;
  const icon = _Sites.iconWidth + _Sites.tabGap;
  final tabs = !opened ? 0.0 : icon + (count > 1 ? _Sites.moreWidth : 0);
  final whole = asking
      ? _Sites.fieldLeast
      : tabs + (pageShows ? _Sites.addWidth : 0);
  final least = asking
      ? _Sites.fieldLeast
      : !opened
      ? 0.0
      : (count > 1 ? _Sites.moreWidth : icon);
  // What the title's words take whole, beyond its least, and what the tools
  // take whole beyond ⋯ alone, as they last stood.
  final words = page == null ? 0.0 : page.titleWhole - titleLeast;
  final laid = tools ? math.max(0.0, (toolsWhole ?? button) - button) : 0.0;
  final stands = fits - (asking ? 0 : words + laid) >= whole;
  if (stands || fits >= least) {
    return (
      adds: !stands && pageShows,
      sites: false,
      discards: false,
      iconed: false,
      modes: false,
      mode: mode,
      edits: PageEditsStand.whole,
      least: (stands ? whole : (fits >= tabs ? tabs : least)) + mode,
      titleLeast: titleLeast,
    );
  }
  // The sites go into ⋯, their line with them; a new one's field stays.
  final field = asking ? _Sites.fieldLeast : 0.0;
  final left = room - (asking ? line : 0) - field;
  final discards = discard > 0 && left < discard + mode;
  final iconed = left >= modeIcons && left < mode;
  final stood = iconed
      ? modeIcons
      : left < mode
      ? 0.0
      : mode;
  final strip = field + stood;
  // What it's short by, to the point: with nothing in the strip, no gap stands
  // beside it.
  final past =
      stood - (left - precisionErrorTolerance) - (strip == 0 ? _headGap : 0);
  double spared(PageEditsStand stand) =>
      edits == null ? 0 : edits.whole - edits.leastAs(stand);
  final letter = titleLeast - (page?.titleLetter ?? 0);
  final says = PageEditsStand.values.firstWhere(
    (stand) => past <= spared(stand) + letter + precisionErrorTolerance,
    orElse: () => PageEditsStand.short,
  );
  return (
    adds: pageShows && !asking,
    sites: opened && !asking,
    discards: discards,
    iconed: iconed,
    modes: mode > 0 && stood == 0,
    mode: stood,
    edits: says,
    least: strip,
    titleLeast:
        titleLeast -
        clampDouble(
          past - spared(says),
          0,
          titleLeast - (page?.titleAround ?? 0),
        ),
  );
}

/// The rows of [sites] in a menu, "N more" or a ⋯ a narrow head folded
/// them into (L361), each showing its site, given what closes the menu.
List<Widget> siteRowsOf(
  WidgetRef ref,
  List<LivePage> sites, {
  required VoidCallback close,
}) => [
  for (final page in sites)
    LivePageRow.item(
      key: ValueKey(page.id),
      page: page,
      // As its tab would, beside the page of Ruddr's too.
      onTap: () {
        close();
        showSite(ref, page);
      },
      onClose: () => ref.read(livePagesProvider.notifier).close(page.id),
    ),
];

/// Lays the panel's head out as a row [gap] apart: the ‹, the
/// page's title and the line at its start, the page's changes, your own to
/// it, its tools and the ends at its end, whole; the sites in the room
/// between. Your own changes are cut only at their words' end, past what the
/// title's least, [titleLeast], the sites' and ⋯ leave them, down to
/// [editsLeast], their buttons whole (A767). The
/// tools take what the title whole, [titleWhole], and the sites' least,
/// [stripLeast], leave them, their words folding to their icons; past
/// that, as their icons, what the title's least leaves them, folding into
/// ⋯, never past ⋯ alone: in live.md's order, the tools' words give way to
/// the title's, which give way to the tools as icons (p2 D; L452). They
/// tell how wide they stand whole and as icons ([onTools]), as their row
/// last laid them out; ⋯ alone while what leaves after them has gone into it
/// ([toolsFold]), its room the title's. The title keeps its size while the
/// sites have their least: past that the changes are cut, then the title, to
/// its least. What the sites' least can't hold folds into ⋯
/// ([_headFoldsIn]).
class _HeadLayout extends MultiChildLayoutDelegate {
  _HeadLayout({
    required this.gap,
    required this.stripLeast,
    required this.titleLeast,
    required this.titleWhole,
    required this.editsLeast,
    required this.toolsFold,
    required this.tools,
    required this.toolFolds,
    required this.onTools,
  });

  final double gap;
  final double stripLeast;

  /// The least the page's title takes ([_headFoldsIn]).
  final double titleLeast;

  /// The least your changes to the page take, their words cut to how many
  /// there are, or none.
  final double editsLeast;

  /// Whether the tools stand as ⋯ alone, whatever room there is.
  final bool toolsFold;

  /// What the page's title takes with its words whole
  /// ([PageHeadTitle.whole]).
  final double titleWhole;

  /// How wide the page's tools stand whole and as their icons, as their
  /// row, [toolFolds], last laid out, and what it tells as that changes,
  /// after the frame; none beside a site.
  final _ToolsWidth? tools;
  final RowFolds? toolFolds;
  final ValueChanged<_ToolsWidth> onTools;

  @override
  void performLayout(Size size) {
    final loose = BoxConstraints(maxHeight: size.height);
    Offset centred(Size child, double left) =>
        Offset(left, (size.height - child.height) / 2);
    // Each part that stands takes its width and the gap after it, the last
    // one's given back here; one that stands empty, as the changes while
    // none came, takes no gap either, its room the title's (L452).
    double room = size.width + gap;
    void take(Size? part) {
      if (part != null && part.width > 0) room -= part.width + gap;
    }

    Size? whole(_HeadPart part) =>
        hasChild(part) ? layoutChild(part, loose) : null;
    // What stands whole: the ←, the line and the ends.
    final back = whole(_HeadPart.back);
    final line = whole(_HeadPart.line);
    final ends = whole(_HeadPart.ends);
    [back, line, ends].forEach(take);
    // What the sites' least keeps of the room, with their gap.
    final strip = stripLeast > 0 ? stripLeast + gap : 0.0;
    final more = IconButtonGhost.sideOf(small: true);
    // The tools take what the title whole, the sites' least and the gaps
    // between leave them: past that, Note's and Seen's words fold to their
    // icons, as Threads stands docked; then they keep their icons' room
    // while the title is cut, to its least; past that, they fold into ⋯,
    // so that the page's version, the sites' least and the ends stay whole
    // (page-bar/p1 A; L361; L452); never less than ⋯ alone.
    final titled = hasChild(_HeadPart.title);
    double beside(double title) =>
        room - gap - (titled ? title + gap : 0) - strip;
    // Your changes to a Markdown page (A268), before ⋯.
    final edits = hasChild(_HeadPart.edits)
        ? layoutChild(
            _HeadPart.edits,
            loose.copyWith(
              maxWidth: math.max(editsLeast, beside(titleLeast) - more - gap),
            ),
          )
        : null;
    take(edits);
    final icons = tools?.least;
    final toolsLaid = hasChild(_HeadPart.tools)
        ? layoutChild(
            _HeadPart.tools,
            loose.copyWith(
              maxWidth: toolsFold
                  ? more
                  : math.max(
                      more,
                      icons == null
                          ? beside(titleLeast)
                          : math.min(
                              math.max(icons, beside(titleWhole)),
                              beside(titleLeast),
                            ),
                    ),
            ),
          )
        : null;
    take(toolsLaid);
    if (toolFolds case final folds?) {
      final stood = (most: folds.most, least: folds.least);
      if (stood != tools) {
        SchedulerBinding.instance.addPostFrameCallback((_) => onTools(stood));
      }
    }
    // The title keeps its size, then the changes, while the sites keep
    // their least; never less than its own least, its × whole, which the
    // sites give up before it, cut at their end.
    Size? cut(_HeadPart part, double most) {
      if (!hasChild(part)) return null;
      final size = layoutChild(
        part,
        loose.copyWith(maxWidth: math.max(0, most)),
      );
      take(size);
      return size;
    }

    // The changes take their room after the title, nothing of theirs the
    // title's: none of the head's end past its edge (L361).
    final title = cut(
      _HeadPart.title,
      math.max(titleLeast, room - gap - strip),
    );
    final changes = cut(_HeadPart.changes, room - gap - strip);
    final sites = layoutChild(
      _HeadPart.strip,
      BoxConstraints.tightFor(
        width: math.max(0, room - gap),
      ).copyWith(maxHeight: size.height),
    );
    var x = 0.0;
    void place(List<(_HeadPart, Size?)> parts) {
      for (final (part, laid) in parts) {
        if (laid == null) continue;
        positionChild(part, centred(laid, x));
        if (laid.width > 0) x += laid.width + gap;
      }
    }

    place([
      (_HeadPart.back, back),
      (_HeadPart.title, title),
      (_HeadPart.line, line),
      (_HeadPart.strip, sites),
    ]);
    // Its end stands against the head's own: a title cut at its ellipsis is
    // narrower than its room, and with no sites after it nothing else takes what
    // it leaves.
    final end = [
      (_HeadPart.changes, changes),
      (_HeadPart.edits, edits),
      (_HeadPart.tools, toolsLaid),
      (_HeadPart.ends, ends),
    ];
    var from = size.width + gap;
    for (final (_, laid) in end) {
      if (laid != null && laid.width > 0) from -= laid.width + gap;
    }
    x = math.max(x, from);
    place(end);
  }

  @override
  bool shouldRelayout(_HeadLayout oldDelegate) =>
      oldDelegate.gap != gap ||
      oldDelegate.stripLeast != stripLeast ||
      oldDelegate.titleLeast != titleLeast ||
      oldDelegate.titleWhole != titleWhole ||
      oldDelegate.editsLeast != editsLeast ||
      oldDelegate.toolsFold != toolsFold ||
      oldDelegate.tools != tools;
}

/// How wide the page's tools stand whole and as their icons, nothing of
/// theirs in ⋯ ([RowFolds.most], [RowFolds.least]).
typedef _ToolsWidth = ({double most, double least});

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
/// site's Back and Reload stand at its top (A93); in a narrow panel's head,
/// Reload and New page, once they fold into it ([folded]; page 50's rule
/// 17).
class LiveMore extends ConsumerWidget {
  const LiveMore({
    super.key,
    required this.page,
    this.appBar = false,
    this.folded,
    this.sites = const [],
  }) : openOn = null,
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
  }) : appBar = false,
       folded = null,
       sites = const [];

  final LivePage page;

  /// What the head folded into it, as its sites last laid out.
  final HeadFolds? folded;

  /// The sites a narrow head folded into it, one row each (L361).
  final List<LivePage> sites;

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
            panel: (context, close) => _MoreMenu(
              id: page.id,
              siteButtons: appBar,
              close: close,
              reloads: folded?.reloads ?? false,
              adds: folded?.adds ?? false,
              sites: sites,
            ),
          )
        : Popover(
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
class _MoreMenu extends HookConsumerWidget {
  const _MoreMenu({
    required this.id,
    required this.siteButtons,
    required this.close,
    this.onShow,
    this.reloads = false,
    this.adds = false,
    this.sites = const [],
  });

  final int id;
  final bool siteButtons;
  final VoidCallback close;

  /// Whether it holds Reload and New page, folded into it from a narrow
  /// panel's head.
  final bool reloads;
  final bool adds;

  /// The sites folded into it from a narrow panel's head, under New page,
  /// one row each (L361).
  final List<LivePage> sites;

  /// Shows the page before Address… opens its field, from its row; null in
  /// its head, where it shows.
  final VoidCallback? onShow;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final pages = ref.watch(livePagesProvider);
    final open = pages.byId(id);
    final page = useAsItStood(open, leaving: open == null);
    if (page == null) return const MenuPanel(children: []);
    final live = ref.read(livePagesProvider.notifier);
    final phone = ref.watch(onPhoneProvider);
    // The phone's Chrome would look for it on the phone.
    final pcAlone = onPcAlone(page.url, phone: phone);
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
        if (reloads && !siteButtons)
          MenuItem(
            glyph: Glyphs.reload,
            label: 'Reload',
            keys: Keys.reload,
            onTap: then(
              () => quietly(
                live.surfaceOf(id)?.reload(),
                'while loading a web page again',
              ),
            ),
          ),
        if (adds)
          MenuItem(
            glyph: Glyphs.webPlus,
            label: 'New page',
            keys: Keys.newPage,
            onTap: then(
              () => ref.read(liveNewPageProvider.notifier).open(page.chat),
            ),
          ),
        if (sites.isNotEmpty) ...[
          ...siteRowsOf(ref, sites, close: close),
          const MenuDivider(),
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
          label: switch (defaultTargetPlatform) {
            // Safari's own view, over Ruddr.
            TargetPlatform.iOS when phone => 'Open in Safari',
            _ when phone => 'Open in Chrome',
            _ => 'Open in your browser',
          },
          detail: pcAlone ? 'Only Ruddr reaches this page on your PC' : null,
          onTap: pcAlone
              ? null
              : then(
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
          // A site's icon takes 3/14 of its side (look.md, *Corners*).
          borderRadius: BorderRadius.circular(Radii.control(size)),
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

/// Shows [site], one of its chat's, on screen in the panel, as a click on
/// its tab or on its row in the chat's Pages does: beside the page of
/// Ruddr's, which stays at the head's left (live.md, *Round 2: the head
/// beside the page*). Escape goes back to [place], the list its row is in,
/// or for a tab, where what it took the place of would. On a Linux that has
/// the app draw none, one that wasn't
/// on screen already opens in your browser too ([openElsewhere]; A485).
void showSite(WidgetRef ref, LivePage site, {Place? place}) {
  final stood = ref.read(livePagesProvider).onScreen == site.id;
  ref.read(livePagesProvider.notifier).show(site.id);
  ref
      .read(sidePanelProvider.notifier)
      .openWeb(site.url, from: site.chat, place: place);
  if (!stood) openElsewhere(ref.read, () => site.url);
}

/// A chat's sites in the panel's head (live.md, *Round 2: the head beside
/// the page*; design page 50's `.ns`): each a tab, the one on screen on its
/// ground, pinned ones first, each with its pin, an asleep one dimmed with
/// its moon, its × while the pointer rests on it ([_Tab]); then the globe +
/// after the last, whatever their count, which asks for a new site; and,
/// with a site on screen, its Reload at the end ([onReload]). In a narrow
/// panel, the tabs fold to their icons first, then + and Reload into ⋯
/// ([folded]), and the rest under "N more" past that.
///
/// A new site's field stands as a tab right after the one on screen, or
/// the first after the pinned ones while the page of Ruddr's shows
/// ([pageShows]), as its site will: it widens over the others as they fold
/// to their icons, and gives them their room back as it goes, both at
/// Motion.medium. A tab opens in at Motion.medium, and folds away as it
/// closes.
class _Sites extends ConsumerStatefulWidget {
  const _Sites({
    required this.sites,
    required this.current,
    required this.chat,
    required this.asking,
    required this.pageShows,
    required this.foldsAdd,
    required this.onReload,
    required this.folded,
    this.after,
    this.afterWidth = 0,
  });

  final List<LivePage> sites;

  /// What stands after its +, [afterWidth] wide: a Markdown page's switch
  /// (A268; design page 73's `.pmode`).
  final Widget? after;
  final double afterWidth;

  /// The site on screen; null while the page of Ruddr's is, or none.
  final int? current;

  /// The chat whose sites they are, which + asks a new site in.
  final ChatId? chat;

  /// Whether a new site's field stands among them.
  final bool asking;

  /// Whether the page of Ruddr's shows beside them.
  final bool pageShows;

  /// Whether a narrow head folded + into the page's ⋯ (L361).
  final bool foldsAdd;

  /// Reloads the site on screen; null for no Reload, with none.
  final VoidCallback? onReload;

  final HeadFolds folded;

  /// How narrow a tab gets with its words: to the site's icon and a few
  /// letters, as page 19's docked tabs do (its `Ret…`).
  static const narrowest = 52.0;

  /// How wide a tab folded to its icon is (page 50's `.nt.ic`).
  static const iconWidth = 30.0;

  /// How wide a tab is at least for its ✕ to keep its room while the
  /// pointer is away; narrower, it shows over the end of the title.
  static const roomForClose = 110.0;

  /// How wide a tab is at most, and the one on screen.
  static const widest = 150.0;
  static const widestCurrent = 170.0;

  /// The room after each tab.
  static const tabGap = 2.0;

  /// The room "N more" takes, + with the room after it, and Reload with
  /// the room before it.
  static const moreWidth = 72.0;
  static const addWidth = 28.0;
  static const reloadWidth = 28.0;

  /// How wide a new site's field is at least.
  static const fieldLeast = 160.0;

  @override
  ConsumerState<_Sites> createState() => _SitesState();
}

/// How a strip of [count] sites lays out in some room: each tab's width,
/// how many show before "N more", the field's width, and whether + and
/// Reload stand.
typedef _StripPlan = ({
  List<double> tabs,
  int shown,
  double field,
  bool adds,
  bool reloads,
});

class _SitesState extends ConsumerState<_Sites>
    with SingleTickerProviderStateMixin {
  /// The tabs on show: the sites', and those folding away.
  late var _shown = [...widget.sites];
  final _leaving = <int>{};
  late final _first = {for (final site in widget.sites) site.id};

  /// The tabs the strip laid out last, those folding away among them.
  var _inStrip = <int>{};

  /// How far a new site's field has widened over the tabs.
  late final _ask = AnimationController(
    vsync: this,
    value: widget.asking ? 1 : 0,
  );
  late final _asked = Motion.curved(_ask);

  /// Where the field stands among the tabs, kept as it narrows away.
  var _fieldAt = 0;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _ask.duration = Motion.of(context).medium;
  }

  @override
  void didUpdateWidget(_Sites oldWidget) {
    super.didUpdateWidget(oldWidget);
    final ids = {for (final site in widget.sites) site.id};
    // Only a tab that stood in the strip folds away; one under "N more"
    // goes at once.
    final kept = [
      for (final site in _shown)
        if (!ids.contains(site.id) && _inStrip.contains(site.id)) site,
    ];
    _leaving
      ..retainWhere((id) => kept.any((site) => site.id == id))
      ..addAll(kept.map((site) => site.id));
    // The leaving stay where they stood, as they fold away.
    final next = [...widget.sites];
    for (final site in kept) {
      final at = _shown.indexOf(site).clamp(0, next.length);
      next.insert(at, site);
    }
    _shown = next;
    if (widget.asking != oldWidget.asking) {
      unawaited(widget.asking ? _ask.forward() : _ask.reverse());
    }
  }

  @override
  void dispose() {
    _asked.dispose();
    _ask.dispose();
    super.dispose();
  }

  void _gone(int id) {
    if (!mounted) return;
    setState(() {
      _leaving.remove(id);
      _shown = [..._shown.where((site) => site.id != id)];
    });
  }

  /// Where a new site's field stands among [sites]: right after the one on
  /// screen, else the first after the pinned ones.
  int _fieldPlace(List<LivePage> sites) {
    final current = sites.indexWhere((site) => site.id == widget.current);
    if (current >= 0 && !sites[current].pinned) return current + 1;
    final first = sites.indexWhere((site) => !site.pinned);
    return first < 0 ? sites.length : first;
  }

  /// How [count] tabs lay out in [room], [asking] or not, each in a slot
  /// [_Sites.tabGap] wider than the tab.
  _StripPlan _plan(double room, int count, {required bool asking}) {
    final reload = widget.onReload == null ? 0.0 : _Sites.reloadWidth;
    // + folded into the page's ⋯ takes no room here (L361).
    final add = widget.foldsAdd ? 0.0 : _Sites.addWidth;
    const icon = _Sites.iconWidth + _Sites.tabGap;
    List<double> each(double width) => List.filled(count, width);
    if (asking) {
      // The field takes what the tabs leave as their icons, Reload going
      // into ⋯ before the tabs go under "N more".
      for (final reloads in [true, false]) {
        final field = room - count * icon - (reloads ? reload : 0);
        if (field >= _Sites.fieldLeast || count == 0) {
          return (
            tabs: each(icon),
            shown: count,
            field: math.max(0, field),
            adds: false,
            reloads: reloads,
          );
        }
      }
      final shown = ((room - _Sites.fieldLeast - _Sites.moreWidth) / icon)
          .floor()
          .clamp(0, count);
      return (
        tabs: each(icon),
        shown: shown,
        field: math.max(0, room - shown * icon - _Sites.moreWidth),
        adds: false,
        reloads: false,
      );
    }
    // Their words while each has a few letters' room, then their icons,
    // then + and Reload into ⋯, then the rest under "N more".
    const letters = _Sites.narrowest + _Sites.tabGap;
    if (count * letters + add + reload <= room) {
      final share = count == 0 ? 0.0 : (room - add - reload) / count;
      return (
        tabs: [
          for (final site in widget.sites)
            math.min(
              share,
              (site.id == widget.current
                      ? _Sites.widestCurrent
                      : _Sites.widest) +
                  _Sites.tabGap,
            ),
        ],
        shown: count,
        field: 0,
        adds: !widget.foldsAdd,
        reloads: true,
      );
    }
    if (count * icon + add + reload <= room) {
      return (
        tabs: each(icon),
        shown: count,
        field: 0,
        adds: !widget.foldsAdd,
        reloads: true,
      );
    }
    // With the page on screen, + stays, the tabs going under "N more"
    // first, until the head folds it into the page's ⋯ (L361).
    final keepsAdd = widget.pageShows && !widget.foldsAdd;
    if (count * icon + (keepsAdd ? add : 0) <= room) {
      return (
        tabs: each(icon),
        shown: count,
        field: 0,
        adds: keepsAdd,
        reloads: false,
      );
    }
    // Down to "N more" alone; one site keeps its icon, which the head
    // folds into ⋯ before it's cut.
    final shown = ((room - _Sites.moreWidth - (keepsAdd ? add : 0)) / icon)
        .floor()
        .clamp(count == 1 ? 1 : 0, count)
        .toInt();
    return (
      tabs: each(icon),
      shown: shown,
      field: 0,
      adds: keepsAdd,
      reloads: false,
    );
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _asked,
    builder: (context, _) => LayoutBuilder(
      builder: (context, room) {
        final sites = widget.sites;
        final t = _asked.value;
        final asking = widget.asking || !_ask.isDismissed;
        if (widget.asking) _fieldAt = _fieldPlace(sites);
        final width = math.max(0.0, room.maxWidth - widget.afterWidth);
        final at = _plan(width, sites.length, asking: false);
        final wide = _plan(width, sites.length, asking: true);
        final plan = t >= .5 ? wide : at;
        widget.folded
          ..adds = !plan.adds
          ..reloads = widget.onReload != null && !plan.reloads;
        // The one on screen among those that show.
        final shown = sites.take(plan.shown).toList();
        if (plan.shown < sites.length &&
            !shown.any((site) => site.id == widget.current)) {
          final current = sites.where((site) => site.id == widget.current);
          if (current.isNotEmpty && shown.isNotEmpty) {
            shown[shown.length - 1] = current.first;
          }
        }
        final rest = [...sites.where((site) => !shown.contains(site))];
        // Each slot's width, the most its tab and the room after it take.
        double slotOf(LivePage site) {
          final index = sites.indexOf(site);
          if (index < 0) return _Sites.iconWidth + _Sites.tabGap;
          return lerpDouble(at.tabs[index], wide.tabs[index], t)!;
        }

        final field = asking
            ? SizedBox(
                key: const ValueKey(NewPageField),
                width: lerpDouble(0, wide.field, t),
                child: ClipRect(
                  child: OverflowBox(
                    alignment: AlignmentDirectional.centerStart,
                    minWidth: 0,
                    maxWidth: math.max(wide.field, _Sites.fieldLeast),
                    child: Padding(
                      padding: const EdgeInsets.only(right: _Sites.tabGap),
                      child: widget.asking
                          ? NewPageField(
                              key: ValueKey(('new', widget.chat)),
                              chat: widget.chat,
                              inStrip: true,
                            )
                          : const _FieldLeaving(),
                    ),
                  ),
                ),
              )
            : null;
        final inStrip = [
          for (final site in _shown)
            if (shown.contains(site) || _leaving.contains(site.id)) site,
        ];
        _inStrip = {for (final site in inStrip) site.id};
        final tabs = <Widget>[
          for (final site in inStrip)
            _TabSlot(
              key: ValueKey(site.id),
              opens: !_first.contains(site.id),
              leaving: _leaving.contains(site.id),
              onGone: () => _gone(site.id),
              // As wide as its words, up to its slot, so its ✕ stands at
              // its end.
              child: ConstrainedBox(
                constraints: BoxConstraints(maxWidth: slotOf(site)),
                child: Padding(
                  padding: const EdgeInsets.only(right: _Sites.tabGap),
                  child: _Tab(
                    page: site,
                    current: site.id == widget.current,
                    icon: slotOf(site) - _Sites.tabGap < _Sites.narrowest,
                  ),
                ),
              ),
            ),
        ];
        if (field != null) {
          // Right after the one on screen, as its site will open.
          final before = sites.take(_fieldAt).map((site) => site.id).toSet();
          final index = tabs.lastIndexWhere(
            (tab) => before.contains((tab.key! as ValueKey<int>).value),
          );
          tabs.insert(index + 1, field);
        }
        final adds = lerpDouble(at.adds ? 1 : 0, 0, t)!;
        final reload = widget.onReload;
        final reloads = (widget.asking ? wide : at).reloads;
        return Stack(
          children: [
            // What doesn't fit, as a tab opens before another folds away,
            // or as the last one goes into ⋯, is cut at the end of the
            // sites' own part: what stands after them never is (A767).
            Positioned.fill(
              right: reload != null && reloads ? _Sites.reloadWidth : 0,
              child: Row(
                children: [
                  Flexible(
                    child: CutRow(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        ...tabs,
                        if (rest.isNotEmpty)
                          _MoreTabs(pages: rest, chat: widget.chat),
                        // The globe + after the last site, whatever their
                        // count (page 50's `.nadd`), going as a new site's
                        // field widens.
                        if (adds > 0)
                          SizedBox(
                            width: _Sites.addWidth * adds,
                            child: ClipRect(
                              child: OverflowBox(
                                alignment: AlignmentDirectional.centerStart,
                                minWidth: 0,
                                maxWidth: _Sites.addWidth,
                                child: Opacity(
                                  opacity: adds,
                                  child: _HeadButton(
                                    Glyphs.webPlus,
                                    'New page',
                                    () => ref
                                        .read(liveNewPageProvider.notifier)
                                        .open(widget.chat),
                                    small: true,
                                    keys: Keys.newPage,
                                  ),
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  ?widget.after,
                ],
              ),
            ),
            if (reload != null && reloads)
              Positioned(
                right: 0,
                top: 0,
                bottom: 0,
                child: Center(
                  child: _HeadButton(
                    Glyphs.reload,
                    'Reload',
                    widget.asking ? null : reload,
                    keys: Keys.reload,
                    small: true,
                  ),
                ),
              ),
          ],
        );
      },
    ),
  );
}

/// A tab's place in the strip, which opens in as its page comes, unless it
/// was there as the strip came, and folds away as it [leaving] goes,
/// telling [onGone] once it has.
class _TabSlot extends StatefulWidget {
  const _TabSlot({
    super.key,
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
              maxWidth: math.max(room.maxWidth, _Sites.narrowest),
              child: widget.child,
            ),
          ),
        ),
      ),
    ),
  );
}

/// A site's tab (design page 19's `.wh .wt .tab`; page 50's `.nt`): the
/// site's icon, its title, its pin or its moon, and ✕ while the pointer
/// rests on it; the one on screen on the tab's ground ([_tabGround]). Folded
/// to its [icon] in a narrow panel (page 50's `.nt.ic`), it holds that
/// alone. A click on it shows its site ([showSite]), and a middle click
/// closes it (live.md, *Round 2*), as every head's tab does ([HeadTab]).
class _Tab extends ConsumerWidget {
  const _Tab({required this.page, required this.current, this.icon = false});

  final LivePage page;
  final bool current;
  final bool icon;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final live = ref.read(livePagesProvider.notifier);
    final title = Text(
      page.label,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FontSizes.s,
        fontWeight: current ? FontWeight.w500 : null,
        color: page.asleep
            ? palette.ink3
            : current
            ? palette.ink
            : palette.ink2,
      ),
    );
    return HeadTab(
      current: current,
      label: page.label,
      onShow: () => showSite(ref, page),
      onClose: () => live.close(page.id),
      builder: (context, t, hovered) => Container(
        height: 28,
        padding: icon ? EdgeInsets.zero : const EdgeInsets.fromLTRB(8, 0, 6, 0),
        alignment: icon ? Alignment.center : null,
        decoration: _tabGround(palette, t),
        child: icon
            ? SiteIcon(icon: page.icon, asleep: page.asleep)
            : LayoutBuilder(
                builder: (context, room) => _row(
                  palette,
                  title: ExcludeSemantics(child: title),
                  hovered: hovered,
                  roomy: room.maxWidth >= _Sites.roomForClose,
                  onClose: () => live.close(page.id),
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
    spacing: roomy ? 7 : 5,
    children: [
      SiteIcon(icon: page.icon, asleep: page.asleep),
      Flexible(child: title),
      if (roomy && page.pinned)
        Glyph(Glyphs.pinned, size: 12, color: palette.ink3)
      else if (roomy && page.asleep)
        Glyph(Glyphs.moon, size: 12, color: palette.ink4),
      // Its ✕ while the pointer rests on it (live/p1 A).
      if (roomy)
        Visibility.maintain(
          visible: hovered,
          child: _tabClose(onTap: onClose, keys: current ? Keys.close : null),
        )
      else if (hovered)
        _tabClose(onTap: onClose, keys: current ? Keys.close : null),
    ],
  );
}

/// The ground of the tab on screen in the panel's head (design page 50's
/// `.nt.cur`): the page's, raised, as far as [t] has come. The page of
/// Ruddr's beside the tabs never takes it (rule 30).
BoxDecoration _tabGround(Palette palette, double t) => BoxDecoration(
  color: palette.page.withValues(alpha: palette.page.a * t),
  borderRadius: BorderRadius.circular(Radii.control(28)),
  boxShadow: [
    for (final shadow in palette.shadow1)
      shadow.copyWith(
        color: shadow.color.withValues(alpha: shadow.color.a * t),
      ),
  ],
);

/// A tab's ✕ (design page 19's `.tab .x`), which closes its page: the
/// discreet ghost button a page's head closes it with too (L322), [keys]
/// the key that closes it too, for the page that shows, which its tip
/// names.
Widget _tabClose({required VoidCallback onTap, SingleActivator? keys}) =>
    IconButtonGhost(
      glyph: Glyphs.x,
      label: PageHeadTitle.closeLabel,
      keys: keys,
      least: true,
      onPressed: onTap,
    );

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
      anchor: (context, toggle) => TouchTarget(
        child: Semantics(
          button: true,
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
    final listed = [...ids.map(pages.byId).nonNulls];
    final pinned = pages.pinned;
    return MenuPanel(
      width: 330,
      children: [
        ...siteRowsOf(ref, listed, close: close),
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

  /// The same in a menu or a sheet, one of its items for the keyboard
  /// ([MenuEntry]), which presses it as [onTap] does.
  static Widget item({
    Key? key,
    required LivePage page,
    required VoidCallback onTap,
    VoidCallback? onClose,
    EdgeInsets padding = ListedRow.room,
    bool sheet = false,
    bool current = false,
  }) => MenuEntry(
    key: key,
    label: page.label,
    onPress: onTap,
    child: LivePageRow(
      page: page,
      onTap: onTap,
      onClose: onClose,
      padding: padding,
      sheet: sheet,
      current: current,
    ),
  );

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
        final onClose? => _tabClose(onTap: onClose),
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
      if (sameAddress(typed, page.url)) {
        quietly(surface?.reload(), 'while loading a web page again');
      } else {
        quietly(surface?.load(typed), 'while loading a web page');
      }
    }

    final ring = BorderRadius.circular(Radii.control(30));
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
                    child: LabeledField(
                      label: 'Address',
                      child: FieldDrag(
                        child: TextField(
                          controller: address,
                          focusNode: typing,
                          selectionWidthStyle: BoxWidthStyle.tight,
                          contextMenuBuilder: fieldMenu,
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

/// A new page's field, as a tab right after the one on screen in the
/// panel's head ([_Sites]; live.md, *Round 2: the head beside the page*),
/// and in place of the phone's app bar's title (A114): the search glyph and
/// what you type, words or an address, its caret at its start, on the
/// page's ground in an ink ring, white on dark (page 50's rule 7). Enter
/// opens it; Escape, or a tap away from it and its options, gives the tabs
/// their room back.
class NewPageField extends HookConsumerWidget {
  const NewPageField({super.key, required this.chat, this.inStrip = false});

  final ChatId? chat;

  /// Whether it stands as a tab among the sites, which keep their own room
  /// after it.
  final bool inStrip;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 30);
    final asked = ref.read(liveNewPageProvider.notifier);
    final typed = useTextEditingController(
      text: ref.read(liveNewPageProvider)?.typed ?? '',
    );
    final hasText = useListenableSelector(typed, () => typed.text.isNotEmpty);
    const hint = 'Search or an address';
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
    final ring = BorderRadius.circular(Radii.control(tall));
    return TapRegion(
      groupId: newPageGroup,
      onTapOutside: WindowFrameRegion.elsewhere(asked.close),
      child: CallbackShortcuts(
        bindings: {
          const SingleActivator(LogicalKeyboardKey.escape): asked.close,
        },
        child: Container(
          height: tall,
          margin: EdgeInsets.only(right: inStrip ? 0 : 6),
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(color: palette.page, borderRadius: ring),
          // Its ring is ink, white on dark: gold stays for actions
          // (page 50's rule 7).
          foregroundDecoration: BoxDecoration(
            borderRadius: ring,
            border: Border.all(color: palette.ink, width: 1.5),
          ),
          child: Row(
            spacing: 8,
            children: [
              Glyph(Glyphs.search, size: 14, color: palette.ink3),
              Expanded(
                child: Material(
                  type: MaterialType.transparency,
                  child: Semantics(
                    label: hasText ? hint : null,
                    child: FieldDrag(
                      child: TextField(
                        controller: typed,
                        focusNode: typing,
                        selectionWidthStyle: BoxWidthStyle.tight,
                        contextMenuBuilder: fieldMenu,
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
                          hintText: hint,
                          hintStyle: TextStyle(color: palette.ink4),
                        ).copyWith(isDense: true),
                      ),
                    ),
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

/// A new site's field in the panel's head as it narrows away, once
/// Escape or Enter gave the tabs their room back: its ring alone.
class _FieldLeaving extends StatelessWidget {
  const _FieldLeaving();

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ring = BorderRadius.circular(Radii.control(30));
    return Container(
      height: 30,
      decoration: BoxDecoration(color: palette.page, borderRadius: ring),
      foregroundDecoration: BoxDecoration(
        borderRadius: ring,
        border: Border.all(color: palette.ink, width: 1.5),
      ),
    );
  }
}

/// What a new page's field opens, over the page (design page 19's `.np`):
/// the address you typed, or a search for your words, Enter beside it;
/// under it this chat's links that match what you typed, from the list its
/// Pages shows ([linksMatching]; L118), a click going there; and at its
/// foot how it takes them, with your search engine to choose.
class NewPageOptions extends ConsumerWidget {
  const NewPageOptions({super.key, required this.asked});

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
                TouchTarget.heard(
                  child: Semantics(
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
                          decoration: ControlDecoration(color: palette.hover),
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
                      AmongWords(
                        alignment: PlaceholderAlignment.middle,
                        child: const _EngineChip(),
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
/// tries [again], unless trying again can't change it; null for [failure]
/// none.
ViewWait? siteFailedWait(LoadFailed? failure, {required VoidCallback again}) =>
    switch (failure) {
      null => null,
      LoadFailed(:final url, :final reason, :final lasting) => ViewFailed(
        "Couldn't open ${url.host.isEmpty ? '$url' : url.host}",
        why: reason,
        again: lasting ? null : again,
      ),
    };
