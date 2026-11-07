import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../shell/new_chat.dart';
import '../shell/open_chat.dart';
import '../shell/thread_state.dart';
import '../shell/title_bar.dart';
import '../shell/window_frame.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import 'chat_screen.dart';
import 'emergency_screen.dart';
import 'home.dart';
import 'phone_page.dart';

/// The window's content on the phone: Home, and the chat open over it, between
/// Android's status and navigation bars, on the page's ground, which runs
/// under the bars, whose icons take the theme's contrast. A desktop window as
/// narrow as a phone keeps its title bar above them.
///
/// Each screen spans the whole screen, bars and all, and keeps what it shows
/// between them (a [_Screen]), so a menu's sheet over it spans the screen
/// too: its scrim under the status bar, its ground under the navigation bar.
///
/// What is open pushes its screen: a chat whose row you tap, or the new chat
/// that + opens, and over a chat its agent's screen, from Open screen on its
/// card. Back, from the app bar's ← or Android's, takes the top one off and
/// closes it.
class PhoneShell extends ConsumerStatefulWidget {
  const PhoneShell({super.key});

  @override
  ConsumerState<PhoneShell> createState() => _PhoneShellState();
}

class _PhoneShellState extends ConsumerState<PhoneShell> {
  final _navigator = GlobalKey<NavigatorState>();

  static const _home = ValueKey(Home);

  /// The agent's screen over its chat: one at most, as on the desktop.
  static const _screen = ValueKey(EmergencyScreen);

  @override
  Widget build(BuildContext context) {
    final frame = ref.watch(windowFrameProvider);
    // Each chat's Allow?s and stops are kept from the start, whether or not
    // its chat is open as they come and go.
    ref.listen(attentionsProvider, (_, _) {});
    final draft = ref.watch(newChatProvider);
    final chat = ref.watch(openChatProvider);
    final keys = ref.watch(chatKeysProvider);
    final screen = ref.watch(openScreenProvider);
    final palette = Palette.of(context);
    final icons = switch (Theme.of(context).brightness) {
      Brightness.light => Brightness.dark,
      Brightness.dark => Brightness.light,
    };
    // A new chat keeps its key once it starts, so its chat carries on in
    // the screen it opened in.
    final open = switch ((draft, chat)) {
      (final draft?, _) => (
        known: draft.key,
        screen: ChatScreen(known: draft.key, chat: draft.chat, draft: draft),
      ),
      (null, final chat?) => (
        known: keys[chat.id] ?? chat.id,
        screen: ChatScreen(known: keys[chat.id] ?? chat.id, chat: chat),
      ),
      (null, null) => null,
    };
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle(
        statusBarColor: const Color(0x00000000),
        statusBarIconBrightness: icons,
        systemNavigationBarColor: palette.page,
        systemNavigationBarIconBrightness: icons,
      ),
      child: ColoredBox(
        color: palette.page,
        child: DefaultTextStyle(
          style: Theme.of(context).textTheme.bodyMedium!,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (frame != null) TitleBar(frame: frame),
              Expanded(
                child: NavigatorPopHandler<void>(
                  onPopWithResult: (_) => _navigator.currentState?.maybePop(),
                  child: Navigator(
                    key: _navigator,
                    pages: [
                      const PhonePage(
                        key: _home,
                        child: _Screen(child: Home()),
                      ),
                      if (open != null)
                        PhonePage(
                          key: ValueKey<Object?>(open.known),
                          duration: Motion.of(context).long,
                          child: _Screen(child: open.screen),
                        ),
                      if ((draft, chat) case (
                        null,
                        final chat?,
                      ) when screen == chat.id)
                        PhonePage(
                          key: _screen,
                          duration: Motion.of(context).long,
                          child: _Screen(child: EmergencyScreen(chat: chat)),
                        ),
                    ],
                    onDidRemovePage: _closed,
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Back took [page] off: what it showed closes, the agent's screen back to
  /// its chat, and a chat so that Home holds none open.
  void _closed(Page<Object?> page) {
    if (page.key == _home) return;
    if (page.key == _screen) {
      ref.read(openScreenProvider.notifier).close();
    } else if (ref.read(newChatProvider) != null) {
      ref.read(newChatProvider.notifier).leave();
    } else {
      ref.read(openChatIdProvider.notifier).close();
    }
  }
}

/// A screen in the phone's stack: the page's ground under the whole screen,
/// which slides with it, and what it shows between Android's bars. Unlike a
/// SafeArea, it leaves the bars' room in what the widgets under it know of
/// the screen, for a menu's sheet, which spans the screen over it, to keep
/// its menu out from under the bars.
class _Screen extends StatelessWidget {
  const _Screen({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return ColoredBox(
      color: Palette.of(context).page,
      child: Padding(padding: MediaQuery.paddingOf(context), child: child),
    );
  }
}
