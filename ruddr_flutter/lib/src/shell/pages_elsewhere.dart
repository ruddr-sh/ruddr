import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:url_launcher/url_launcher.dart' show LaunchMode;

import '../backend/backend.dart' show backendProvider;
import '../model/chat.dart' show Chat;
import '../model/page.dart' show AgentPageView, PageId;
import '../theme/palette.dart';
import '../widgets/window_focus.dart';
import 'linux_web_kit.dart';
import 'message_text.dart' show launchLinkProvider;
import 'on_its_way.dart' show ViewElsewhere, WaitsFor;
import 'page_web.dart' show pageWebProvider;
import 'pages_state.dart' show pageViewProvider;
import 'web_page_pane.dart' show quietly;

// Where a page goes on a Linux that has the app draw none (A485;
// linux_web_kit.dart): to your browser, once, as you click it, never by
// itself as you come back to where it would stand, which says why.

/// Opens the page [at] gives in your browser, as you clicked it, where the
/// app draws none here, then does what's due [once] it opened; nothing where
/// it draws them.
void openElsewhere(
  T Function<T>(ProviderListenable<T> provider) read,
  FutureOr<Uri?> Function() at, {
  Future<void> Function()? once,
}) {
  final webKit = read(linuxWebKitProvider);
  if (webKit == null) return;
  final launch = read(launchLinkProvider);
  Future<void> opened() async {
    if (await webKit.answer == null) return;
    if (await at() case final url?) {
      if (await launch(url, mode: LaunchMode.externalApplication)) {
        await once?.call();
      }
    }
  }

  quietly(opened(), 'while opening a page in the browser');
}

/// Opens page [page]'s latest version in your browser, once its view has
/// come, as [openElsewhere] does; that version is seen as it opens, since
/// that's where it's read.
void openPageElsewhere(ProviderContainer container, PageId page) {
  int? version;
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
        version = view.version;
        return await container
            .read(pageWebProvider)
            .urlOf(page, view.version, view.file);
      } finally {
        heard.close();
      }
    },
    once: () =>
        container.read(backendProvider).seeAgentPage(page, version: version),
  );
}

/// Over the place of a page the app draws none of here: a still face, under
/// it [words], the button that [open]s the page in your browser, and why, with
/// the command that has it draw here, where there's one (loading.md). As the
/// window comes to the front while it stands, WebKit is tried again, so that
/// a page draws in its place once you ran that; nothing where pages draw.
class PagesElsewhere extends HookConsumerWidget {
  const PagesElsewhere({
    super.key,
    required this.open,
    required this.ground,
    this.words = opened,
    this.chat,
  });

  /// What it says of a page that went to your browser as you clicked it.
  static const opened = 'Opened in your browser';

  /// And of one that waits for your click, as a file you read in Files.
  static const opens = 'Open in your browser';

  final VoidCallback open;
  final Color ground;
  final String words;
  final Chat? chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final refused = ref.watch(pagesRefusedProvider);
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
