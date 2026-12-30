import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart' show backendProvider;
import '../model/chat.dart' show ChatId;
import '../model/page.dart' show AgentPageView, PageId;
import '../theme/palette.dart';
import '../widgets/reported.dart';
import '../widgets/window_focus.dart';
import 'linux_web_kit.dart';
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart' show ViewElsewhere, WaitsFor;
import 'page_texts.dart' show markdownDrawnAs;
import 'page_web.dart' show PageRoot, PageWeb, pageWebProvider;
import 'pages_state.dart' show pageViewProvider;

// Where a page goes on a Linux that has the app draw none (A485;
// linux_web_kit.dart): to your browser, once, as you click it, never by
// itself, as you come back to where it would stand or as the panel goes to
// it past what you answered (A491). Its place says which, and why.

/// Opens the page [at] gives in your browser, as you clicked it, where the
/// app draws none here, [then] does what's due, whether it [opened] there or
/// not, as where it draws them; nothing on any other system.
void openElsewhere(
  T Function<T>(ProviderListenable<T> provider) read,
  FutureOr<Uri?> Function() at, {
  FutureOr<void> Function({required bool opened})? then,
}) {
  final webKit = read(linuxWebKitProvider);
  if (webKit == null) return;
  final launch = read(launchLinkProvider);
  Future<void> goes() async {
    var opened = false;
    try {
      if (await webKit.answer == null) return;
      if (await at() case final url?) {
        opened = await launch(url, mode: LaunchMode.externalApplication);
      }
    } finally {
      await then?.call(opened: opened);
    }
  }

  quietly(goes(), 'while opening a page in the browser');
}

/// The pages you had go to your browser in this window ([openPageElsewhere]),
/// which their places say; one that no browser took isn't among them.
final pagesThereProvider = NotifierProvider<PagesThere, Set<PageId>>(
  PagesThere.new,
);

class PagesThere extends Notifier<Set<PageId>> {
  @override
  Set<PageId> build() => const {};

  /// What serves each to your browser, which tells nobody as you close its tab
  /// there: for as long as the app serves pages ([PageWeb.dispose]).
  final _roots = <PageId, ({PageWeb web, PageRoot root})>{};

  PageRoot _rootOf(PageId page) {
    final web = ref.read(pageWebProvider);
    final had = _roots[page];
    if (had != null && identical(had.web, web)) return had.root;
    final root = web.pageRoot(page);
    _roots[page] = (web: web, root: root);
    return root;
  }

  void _goes(PageId page) => state = {...state, page};

  void _stays(PageId page) => state = {...state}..remove(page);
}

/// Opens page [page]'s latest version in your browser, once its view has
/// come, as [openElsewhere] does, its place saying so from your click on
/// ([pagesThereProvider]); that version is seen as it opens, since that's
/// where it's read. A Markdown one, which the app draws itself where you read it
/// (A756), only goes there as you [asked] its place, where you edit it.
void openPageElsewhere(
  ProviderContainer container,
  PageId page, {
  bool asked = false,
}) {
  if (container.read(linuxWebKitProvider) == null) return;
  final there = container.read(pagesThereProvider.notifier).._goes(page);
  int? version;
  int? upTo;
  openElsewhere(
    container.read,
    () async {
      final come = Completer<AgentPageView?>();
      final heard = container.listen(pageViewProvider(page), (_, view) {
        if (come.isCompleted || view.isLoading && !view.hasValue) return;
        come.complete(view.value);
      }, fireImmediately: true);
      try {
        final view = await come.future;
        if (view == null) return null;
        if (!asked && markdownDrawnAs(view.file) != null) return null;
        version = view.version;
        upTo = view.lastEntry;
        return await there._rootOf(page).urlOf(view.version, view.file);
      } finally {
        heard.close();
      }
    },
    then: ({required opened}) => opened
        ? container
              .read(backendProvider)
              .seeAgentPage(page, version: version, upTo: upTo)
        : there._stays(page),
  );
}

/// Over the place of a page the app draws none of here: a still face, under
/// it its [words], the button that [open]s the page in your browser, and why,
/// with the command that has it draw here, where there's one (loading.md). As
/// the window comes to the front while it stands, WebKit is tried again, so
/// that a page draws in its place once you ran that; nothing where pages draw.
class PagesElsewhere extends HookConsumerWidget {
  const PagesElsewhere({
    super.key,
    required this.open,
    required this.ground,
    this.words = opened,
    this.page,
    this.chat,
  });

  /// What it says of a page that went to your browser as you clicked it.
  static const opened = 'Opened in your browser';

  /// And of one that waits for your click, as a file you read in Files, or
  /// one the panel went to by itself.
  static const opens = 'Open in your browser';

  final VoidCallback open;
  final Color ground;
  final String words;

  /// The page of Ruddr's it stands for, whose words are by whether it went to
  /// your browser ([pagesThereProvider]); null for any other.
  final PageId? page;
  final ChatId? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refused = ref.watch(pagesRefusedProvider);
    final words = switch (page) {
      final page? =>
        ref.watch(pagesThereProvider.select((there) => there.contains(page)))
            ? opened
            : opens,
      null => this.words,
    };
    final focused = WindowFocus.of(context);
    final palette = Palette.of(context);
    useEffect(() {
      if (focused && refused != null) {
        quietly(ref.read(linuxWebKitProvider)?.tried(), 'while trying WebKit');
      }
      return null;
    }, [focused]);
    return IgnorePointer(
      ignoring: refused == null,
      child: WaitsFor(
        wait: refused == null
            ? null
            : ViewElsewhere(
                words,
                open: open,
                again: words == opened,
                why: refused.words,
                command: refused.command,
                // Over a ground that is a well's own, it stands on the page's.
                well: ground == palette.well ? palette.page : palette.well,
              ),
        frame: (face) => ColoredBox(color: ground, child: face),
        chat: chat,
        builder: (_) => const SizedBox(),
      ),
    );
  }
}
