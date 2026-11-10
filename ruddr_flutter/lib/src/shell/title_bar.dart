import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/whole_pixels.dart';
import 'empty_states.dart';
import 'needs_you.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'window_frame.dart';

/// The window's own title bar, as the page draws it: the app's mark, the open
/// chat or the new one with its project, or the open project's view, the
/// app's name, and the window's buttons. The mark's dot turns amber while
/// Needs you holds anything, and takes the colour of its r again once Needs
/// you is empty (brand.md). Dragging it moves the window, and a double click
/// maximizes or restores it.
class TitleBar extends ConsumerWidget {
  const TitleBar({super.key, required this.frame});

  final WindowFrame frame;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = ref.watch(newChatProvider);
    final page = ref.watch(openPageProvider);
    final keys = ref.watch(chatKeysProvider);
    final chat =
        draft?.chat ?? (page == null ? ref.watch(openChatProvider) : null);
    final waits = ref.watch(
      chatsProvider.select(
        (chats) => needsOf(chats.value ?? const <Chat>[]).isNotEmpty,
      ),
    );
    return Container(
      // Ending on a whole pixel of the screen, so that what's under it
      // starts on one under the desktop's zoom.
      height: onWholePixels(32, MediaQuery.devicePixelRatioOf(context)),
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => frame.startDragging(),
                onDoubleTap: frame.toggleMaximized,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      StateFade(
                        on: waits,
                        builder: (context, t, _) => Glyph(
                          Glyphs.mark,
                          color: palette.ink,
                          ground: palette.page,
                          accent: Color.lerp(palette.page, palette.accent, t),
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: AnimatedSwitcher(
                          duration: Motion.of(context).short,
                          switchInCurve: Motion.curve,
                          switchOutCurve: Motion.reverseCurve,
                          layoutBuilder: (current, previous) => Stack(
                            alignment: Alignment.centerLeft,
                            children: [...previous, ?current],
                          ),
                          child: switch ((chat, page)) {
                            // A new chat's title carries on once it starts,
                            // as its chat does.
                            (final chat?, _) => _Title(
                              key: ValueKey<Object?>(
                                draft?.key ?? keys[chat.id] ?? chat.id,
                              ),
                              title: [
                                chat.name,
                                if (chat.project.isNotEmpty) chat.project,
                              ].join(' · '),
                            ),
                            (null, (final project, final page)?) => _Title(
                              key: ValueKey((project.id, page)),
                              title: switch (page) {
                                ProjectPage.overview => project.name,
                                ProjectPage.notes => '${project.name} · Notes',
                              },
                            ),
                            (null, null) => KeyedSubtree(
                              key: const ValueKey<ChatId?>(null),
                              child: EmptyStates.title(context),
                            ),
                          },
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            _WindowButton(Glyphs.minimize, onTap: frame.minimize),
            _WindowButton(Glyphs.maximize, onTap: frame.toggleMaximized),
            _WindowButton(Glyphs.close, onTap: frame.close),
          ],
        ),
      ),
    );
  }
}

/// What the window shows, as the open chat and its project, or the open
/// project's view, then the app's name.
class _Title extends StatelessWidget {
  const _Title({super.key, required this.title});

  final String title;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Flexible(
          child: Text(
            title,
            style: TextStyle(
              fontWeight: FontWeight.w600,
              color: Palette.of(context).ink,
            ),
          ),
        ),
        const SizedBox(width: 8),
        const Text(appName),
      ],
    );
  }
}

/// One of the window's buttons, 46 px wide as on Windows.
class _WindowButton extends StatelessWidget {
  const _WindowButton(this.glyph, {required this.onTap});

  final GlyphData glyph;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: SizedBox(
        width: 46,
        child: Center(child: Glyph(glyph, color: Palette.of(context).ink2)),
      ),
    );
  }
}
