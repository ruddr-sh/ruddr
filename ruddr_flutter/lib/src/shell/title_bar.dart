import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../app.dart';
import '../model/chat.dart';
import '../shell.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/zoom.dart';
import 'chat_area.dart';
import 'empty_states.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'rail_state.dart';
import 'reopen.dart';
import 'window_bar.dart';
import 'window_frame.dart';

/// The window's own title bar, over the phone's layout in a desktop's
/// window narrow enough for it: the app's mark, the open chat or the new
/// one with its project, or the open project's view, the app's name, and
/// the window's buttons, with Reopen before them once another build is
/// installed; on a Mac, macOS's own lights are before the mark instead. The
/// mark's dot is live ([LiveMark]). Dragging it moves the window, and a
/// double click does what one on a head does
/// ([WindowFrame.doubleClickHead]). A wider window has no title bar: its
/// rows are its bar ([WindowBody]).
class TitleBar extends ConsumerWidget {
  const TitleBar({super.key, required this.frame});

  final WindowFrame frame;

  /// How tall [frame]'s window has it, over its line, in the window's own
  /// pixels: as the buttons the app draws there, or on a Mac as the head
  /// that macOS centres its lights on.
  static double heightIn(WindowFrame frame) => frame.lights == null
      ? WindowButtons.size.height
      : (ChatArea.header - const BorderSide().width) * Shell.zoom;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final draft = ref.watch(newChatProvider);
    final page = ref.watch(openPageProvider);
    final keys = ref.watch(chatKeysProvider);
    // What it says of the chat, which its agent's news doesn't change.
    ({ChatId id, String name, String project}) titled(Chat chat) =>
        (id: chat.id, name: chat.name, project: chat.project);
    final chat = switch (draft?.chat) {
      final chat? => titled(chat),
      null when page == null => ref.watch(
        openChatProvider.select((chat) => chat == null ? null : titled(chat)),
      ),
      null => null,
    };
    final line = PixelBorder.of(
      context,
      bottom: BorderSide(color: palette.line),
    );
    return Container(
      // Its line under it, ending on a whole pixel of the screen, so that
      // what's under it starts on one.
      height:
          onWholePixels(
            heightIn(frame) / Zoom.factorOf(context),
            MediaQuery.devicePixelRatioOf(context),
          ) +
          line.dimensions.vertical,
      decoration: BoxDecoration(color: palette.surface, border: line),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        child: Row(
          children: [
            Expanded(
              child: GestureDetector(
                excludeFromSemantics: true,
                behavior: HitTestBehavior.opaque,
                onPanStart: (_) => frame.startDragging(),
                onDoubleTap: frame.doubleClickHead,
                child: Padding(
                  padding: const EdgeInsets.only(left: 12),
                  child: Row(
                    children: [
                      const LightsRoom(),
                      const LiveMark(),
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
                                ProjectPage.decisions =>
                                  '${project.name} · Decisions',
                                ProjectPage.pages => '${project.name} · Pages',
                                ProjectPage.notes => '${project.name} · Notes',
                                ProjectPage.issues =>
                                  '${project.name} · Issues',
                                ProjectPage.pullRequests =>
                                  '${project.name} · PRs',
                                ProjectPage.code => '${project.name} · Code',
                                ProjectPage.terminals =>
                                  '${project.name} · Terminals',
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
            // Reopen opens in before the window's buttons once another
            // build is installed.
            Fold(
              axis: Axis.horizontal,
              child: ref.watch(newBuildProvider) ? const ReopenButton() : null,
            ),
            // At the top of the bar, at their own size.
            if (frame.lights == null)
              Align(
                alignment: Alignment.topCenter,
                widthFactor: 1,
                child: WindowButtons(frame: frame),
              ),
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
