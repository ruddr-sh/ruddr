import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/line_box.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'composer_text.dart';

/// What each chat's composer holds, by the key its chat is drawn with: each
/// chat keeps its own, while it is closed too.
final composerDraftsProvider =
    NotifierProvider<ComposerDrafts, Map<Object?, String>>(ComposerDrafts.new);

class ComposerDrafts extends Notifier<Map<Object?, String>> {
  @override
  Map<Object?, String> build() => const {};

  /// Keeps [text] as what [chat]'s composer holds.
  void write(Object? chat, String text) {
    if ((state[chat] ?? '') == text) return;
    state = {...state, chat: text};
  }

  /// Puts [failed], a message that didn't go, back into [chat]'s composer,
  /// ahead of what you wrote since, with a blank line between.
  void restore(Object? chat, String failed) {
    final since = state[chat] ?? '';
    write(chat, since.isEmpty ? failed : '$failed\n\n$since');
  }
}

/// The composer under a chat's thread (app.css's `.composer`): what you
/// write, and Send as an icon (shell.md, *The composer*). Enter sends,
/// Shift+Enter starts a new line, and Ctrl+Enter interrupts and sends
/// (chat.md, *Ctrl+Enter interrupts and sends*).
class Composer extends HookConsumerWidget {
  const Composer({
    super.key,
    required this.draft,
    required this.hint,
    required this.onSend,
    this.ready,
    this.interrupt,
    this.queued,
    this.status,
    this.beside,
    this.autofocus = false,
  });

  /// What the chat it writes to is known by, which keeps what it holds in
  /// [composerDraftsProvider].
  final Object? draft;

  /// What the empty field says.
  final String hint;

  /// Sends what you wrote, which leaves the field at once and comes back if
  /// sending fails, so nothing you wrote is lost.
  final Future<void> Function(String text) onSend;

  /// Whether what you wrote can go now. When it can't, it stays, as while a
  /// new chat asks for its folder.
  final bool Function()? ready;

  /// Presses the stop key of the agent it writes to, as Interrupt and send
  /// does, so that what you queued goes in as its next turn: null while the
  /// agent isn't working, or is pausing, when Ctrl+Enter sends as Enter does.
  final Future<void> Function()? interrupt;

  /// Whether anything you sent waits in the agent's queue, which Ctrl+Enter
  /// sends with nothing written. What the server keeps until an agent is up
  /// isn't in it.
  final bool Function()? queued;

  /// What the agent says it is doing while it works, where a spinner would
  /// be (SPEC §9.6, *Between blocks*). It changes in place, and the line
  /// opens and folds as the work starts and ends.
  final String? status;

  /// What sits before Send, as the context donut does (the shell page's
  /// compaction state).
  final Widget? beside;

  final bool autofocus;

  /// The room inside the composer's edge.
  static const _padding = EdgeInsets.fromLTRB(13, 9, 10, 9);

  /// The room between what you write and Send.
  static const _gap = 6.0;

  /// How tall Send is (`.ico.s`).
  static const _send = 28.0;

  /// How tall the composer is at the least, at [context]'s sizes: its edge,
  /// what the agent is doing, which it may show at any time, and Send, with
  /// no room left for what you write, which then scrolls inside itself.
  static double least(BuildContext context) =>
      Sizes.of(context).composerMargin.vertical +
      _padding.vertical +
      _StatusLine.height +
      _gap +
      _send;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final drafts = ref.read(composerDraftsProvider.notifier);
    final controller = useComposerText(
      text: ref.read(composerDraftsProvider)[draft] ?? '',
    );
    final focus = useFocusNode();
    final focused = useListenable(focus).hasFocus;

    // What you write is the chat's, and what comes back to the chat, such
    // as a message that didn't go, comes into the field.
    useEffect(() {
      void wrote() => drafts.write(draft, controller.text);
      controller.addListener(wrote);
      return () => controller.removeListener(wrote);
    }, [controller, draft]);
    ref.listen(composerDraftsProvider.select((all) => all[draft] ?? ''), (
      _,
      text,
    ) {
      if (text == controller.text) return;
      controller.value = TextEditingValue(
        text: text,
        selection: TextSelection.collapsed(offset: text.length),
      );
    });

    // What you typed goes as you typed it, since its spaces and line breaks
    // can be its Markdown (shell.md, *Formatted messages*); spaces alone
    // don't go. Whether it went.
    Future<bool> send() async {
      final text = controller.text;
      if (text.trim().isEmpty || !(ready?.call() ?? true)) return false;
      // The chat the message is from, whichever is open when it fails.
      final from = draft;
      controller.clear();
      try {
        await onSend(text);
        return true;
      } catch (error, stack) {
        drafts.restore(from, text);
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while sending a message'),
          ),
        );
        return false;
      }
    }

    // Ctrl+Enter: what you wrote goes as Enter sends it, and once it is
    // through, the stop key, so that the agent takes it as its next turn;
    // with nothing written, the stop key alone, if anything you sent waits
    // in its queue. To an agent not at work, it sends as Enter does.
    Future<void> interruptAndSend() async {
      final interrupt = this.interrupt;
      if (interrupt == null) {
        await send();
      } else if (controller.text.trim().isNotEmpty) {
        if (await send()) await interrupt();
      } else if (queued?.call() ?? false) {
        await interrupt();
      }
    }

    final margin = Sizes.of(context).composerMargin;
    return Padding(
      padding: EdgeInsets.only(top: margin.top, bottom: margin.bottom),
      child: ComposerColumn(
        child: GestureDetector(
          // The whole box is the field's.
          onTap: focus.requestFocus,
          child: StateFade(
            on: focused,
            builder: (context, t, column) => Container(
              padding: _padding,
              decoration: BoxDecoration(
                color: palette.well,
                borderRadius: BorderRadius.circular(14),
              ),
              // app.css's `.composer.focus`: a line inside its edge, drawn
              // over it as an inset shadow is, so it takes no room.
              foregroundDecoration: BoxDecoration(
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: palette.line2.withValues(alpha: palette.line2.a * t),
                ),
              ),
              // What you write takes the room the composer is given over
              // Send, which stays whole under it.
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Flexible(child: ComposerMarks(child: column!)),
                  const SizedBox(height: _gap),
                  Row(
                    children: [
                      const Spacer(),
                      // What sits before Send fades in once there is
                      // something, and out once there isn't (motion.md).
                      AnimatedSwitcher(
                        duration: Motion.of(context).short,
                        switchInCurve: Motion.curve,
                        switchOutCurve: Motion.reverseCurve,
                        child: switch (beside) {
                          final beside? => Padding(
                            padding: const EdgeInsetsDirectional.only(end: 8),
                            child: beside,
                          ),
                          null => null,
                        },
                      ),
                      SendButton(
                        onPressed: () => unawaited(send()),
                        size: _send,
                      ),
                    ],
                  ),
                ],
              ),
            ),
            child: _FieldColumn(
              children: [
                Fold(
                  child: switch (status) {
                    final status? => _StatusLine(status: status),
                    null => null,
                  },
                ),
                Focus(
                  canRequestFocus: false,
                  skipTraversal: true,
                  onKeyEvent: (node, event) {
                    final enter =
                        event.logicalKey == LogicalKeyboardKey.enter ||
                        event.logicalKey == LogicalKeyboardKey.numpadEnter;
                    if (event is KeyUpEvent ||
                        !enter ||
                        HardwareKeyboard.instance.isShiftPressed ||
                        // Enter that ends a word an input method is
                        // composing isn't a send.
                        controller.value.composing.isValid) {
                      return KeyEventResult.ignored;
                    }
                    unawaited(
                      HardwareKeyboard.instance.isControlPressed
                          ? interruptAndSend()
                          : send(),
                    );
                    return KeyEventResult.handled;
                  },
                  // Material's field asks for a Material over it; the
                  // composer draws its own ground.
                  child: Material(
                    type: MaterialType.transparency,
                    child: TextField(
                      controller: controller,
                      focusNode: focus,
                      autofocus: autofocus,
                      minLines: 1,
                      maxLines: 10,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      cursorColor: palette.ink,
                      cursorWidth: 1.5,
                      cursorHeight: 17,
                      // Material's field starts from its own type, so
                      // the window's is set again in full.
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w400,
                        letterSpacing: 0,
                        height: Fonts.height,
                        leadingDistribution: TextLeadingDistribution.even,
                        color: palette.ink,
                      ),
                      // No label, so nothing floats as it takes the
                      // focus, and the hint goes as a page's placeholder
                      // does, at the first key.
                      decoration: InputDecoration(
                        isCollapsed: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        floatingLabelBehavior: FloatingLabelBehavior.never,
                        hintText: hint,
                        hintStyle: TextStyle(color: palette.ink3),
                        hintFadeDuration: Duration.zero,
                      ),
                    ),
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

/// Where the composer stands across the chat: inside its margin's sides, as
/// wide as it may be (app.css's `.composer`), centred under the thread's
/// column on whole pixels as that is. What floats at its edge, as the button
/// to the latest does, stands in it too, so that their edges meet.
class ComposerColumn extends StatelessWidget {
  const ComposerColumn({super.key, required this.child});

  /// What takes its whole width.
  final Widget child;

  /// How wide the composer is at the most.
  static const _width = 760.0;

  @override
  Widget build(BuildContext context) {
    final margin = Sizes.of(context).composerMargin;
    return Padding(
      padding: EdgeInsets.only(left: margin.left, right: margin.right),
      child: WholePixelAlign(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: _width),
          child: child,
        ),
      ),
    );
  }
}

/// What the agent is doing over what you write, the last of [children],
/// which takes the room left under it, and scrolls inside itself when that
/// is less than it needs.
class _FieldColumn extends StatelessWidget {
  const _FieldColumn({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      ...children.take(children.length - 1),
      Flexible(child: children.last),
    ],
  );
}

/// The agent's status in the composer (app.css's `.cmp-status`): a dot,
/// then what it says it is doing, muted, above the field.
class _StatusLine extends StatelessWidget {
  const _StatusLine({required this.status});

  final String status;

  /// The room under it, over what you write.
  static const _under = 6.0;

  /// How tall it is: its line, and the room under it.
  static const height = FontSizes.s * Fonts.height + _under;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: _under),
      child: Row(
        children: [
          Container(
            width: 6,
            height: 6,
            decoration: BoxDecoration(
              color: palette.ink4,
              shape: BoxShape.circle,
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: LineBox(
              fontSize: FontSizes.s,
              child: Text(
                status,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// Send: the icon alone, drawn in ink, the page's ground under it (the chat
/// page's `.btn.primary.send`), so gold stays for the other actions.
class SendButton extends HookWidget {
  const SendButton({super.key, required this.onPressed, this.size = 28});

  final VoidCallback onPressed;

  /// Its width and height: 28 px with the small icon (`.ico.s`), or larger
  /// with the regular one (`.ico`), as where you type to an agent's screen
  /// on the phone draws it, 40 px.
  final double size;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        label: 'Send',
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            onTap: onPressed,
            child: StateFade(
              on: hovered.value,
              builder: (context, t, glyph) => Container(
                width: size,
                height: size,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  // The page mixes in 14% of the page's ground on hover.
                  color: Color.lerp(palette.ink, palette.page, .14 * t),
                  shape: BoxShape.circle,
                ),
                child: glyph,
              ),
              child: Glyph(
                Glyphs.send,
                size: size > 28 ? 16 : 14,
                color: palette.page,
              ),
            ),
          ),
        ),
      ),
    );
  }
}
