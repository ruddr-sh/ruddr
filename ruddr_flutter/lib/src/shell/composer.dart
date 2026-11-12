import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'composer_images.dart';
import 'composer_text.dart';
import 'draft_sync.dart';
import 'image_marks.dart';
import 'time.dart';
import 'window_frame.dart';

/// What each chat's composer holds, by the key its chat is drawn with: each
/// chat keeps its own, while it is closed too.
final composerDraftsProvider =
    NotifierProvider<ComposerDrafts, Map<Object?, String>>(ComposerDrafts.new);

class ComposerDrafts extends Notifier<Map<Object?, String>> {
  @override
  Map<Object?, String> build() => const {};

  /// Keeps [text] as what [chat]'s composer holds, as you typed it, which
  /// goes to the server once you pause (chat.md, *Your draft follows you*).
  void write(Object? chat, String text) {
    if ((state[chat] ?? '') == text) return;
    ref.read(composerImagesProvider.notifier).bind(chat, text);
    state = {...state, chat: text};
    ref.read(draftSyncProvider).typed(chat);
  }

  /// Puts [text], what the server keeps as [chat]'s draft, in its composer,
  /// which doesn't write it back. The images whose markers its words held
  /// wait on after them, loose (A66).
  void take(Object? chat, String text) {
    final had = state[chat] ?? '';
    if (had == text) return;
    ref.read(composerImagesProvider.notifier).loosen(chat, had, text);
    state = {...state, chat: text};
  }

  /// Empties [chat]'s composer, whose text went as a message, which the
  /// server clears its draft for.
  void sent(Object? chat) {
    ref.read(draftSyncProvider).sent(chat);
    take(chat, '');
  }

  /// Puts [back], what you sent that comes back to you, with the [images]
  /// it carried, into [chat]'s composer, ahead of what you wrote since, with
  /// a blank line between: a message that didn't go, or what Up pulled back
  /// from the agent's queue. Each image waits again where its token stood
  /// in the words, and one no token names after them (A66).
  void restore(Object? chat, String back, {List<YourImage> images = const []}) {
    final words = back.trim().isEmpty ? '' : back;
    final field = ref
        .read(composerImagesProvider.notifier)
        .placeBack(chat, words, images);
    if (field.isEmpty) return;
    final since = state[chat] ?? '';
    write(chat, since.isEmpty ? field : '$field\n\n$since');
  }
}

/// The composer under a chat's thread (app.css's `.composer`): what you
/// write, and Send as an icon (shell.md, *The composer*). On the desktop,
/// Enter sends and Shift+Enter starts a new line; on the phone, the
/// keyboard's Enter starts a new line. Ctrl+Enter sends too, or, with
/// nothing written, interrupts and sends what you queued (chat.md, *Enter
/// sends on the desktop, Shift+Enter writes*). On the desktop, Up with
/// nothing written takes what you queued back to edit (shell.md, *Up takes
/// the queue back*).
///
/// Images wait over what you write as chips, each its picture, its number
/// and × to drop it (the shell page's chat drawing, A66), and where you put
/// them in the words as a marker with the same number: Ctrl+V pastes the
/// clipboard's, with no legend to say so, the clip before Send picks image
/// files, and the phone's keyboard inserts its own, each where you write.
/// The numbers follow the markers' order in the words; × takes the marker
/// away, and deleting the marker drops the image. A draft from another
/// device that takes the words leaves their images waiting, loose, after
/// the words, until your × drops one. Send takes them with your words, each
/// marker its token, or alone, and Up brings back those of what you queued
/// with its words, each where its token stood. They come and go at once.
class Composer extends HookConsumerWidget {
  const Composer({
    super.key,
    required this.draft,
    required this.hint,
    required this.onSend,
    this.ready,
    this.interrupt,
    this.queued,
    this.pull,
    this.beside,
    this.autofocus = false,
    this.typeIn,
  });

  /// What the chat it writes to is known by, which keeps what it holds in
  /// [composerDraftsProvider].
  final Object? draft;

  /// What the empty field says.
  final String hint;

  /// Sends what you wrote, with the images waiting, which leave the field at
  /// once and come back if sending fails, so nothing you wrote is lost.
  final Future<void> Function(String text, List<YourImage> images) onSend;

  /// Whether what you wrote can go now. When it can't, it stays, as while a
  /// new chat asks for its folder.
  final bool Function()? ready;

  /// Presses the stop key of the agent it writes to, as Interrupt and send
  /// does, so that what you queued goes in as its next turn, for Ctrl+Enter
  /// with nothing written: null while the agent isn't working, or is
  /// pausing.
  final Future<void> Function()? interrupt;

  /// Whether anything you sent waits in the agent's queue, which Ctrl+Enter
  /// sends with nothing written. What the server keeps until an agent is up
  /// isn't in it.
  final bool Function()? queued;

  /// Pulls what you sent back out of the agent's queue, as Up does in
  /// Claude's own box, and answers with its words and its images, or null
  /// when none came back, for Up with nothing written while [queued] says
  /// something waits: null where nothing can wait, as in a new chat.
  final Future<PulledBack?> Function()? pull;

  /// What sits before Send, as the context donut does (the shell page's
  /// compaction state).
  final Widget? beside;

  final bool autofocus;

  /// An ask to put you in the field, as opening its chat from the rail on
  /// the desktop makes (`typeInProvider`): the one it's built with, and each
  /// other one after it, takes the keys.
  final Object? typeIn;

  /// The room inside the composer's edge.
  static const _padding = EdgeInsets.fromLTRB(13, 9, 10, 9);

  /// The room between what you write and Send.
  static const _gap = 6.0;

  /// How tall Send is (`.ico.s`).
  static const _send = 28.0;

  /// How tall the composer is at the least, at [context]'s sizes: its edge
  /// and Send, with no room left for what you write, which then scrolls
  /// inside itself. It holds only what you write: what the agent does is the
  /// thread's last line (chat.md, *Thinking*).
  static double least(BuildContext context) =>
      Sizes.of(context).composerMargin.vertical +
      _padding.vertical +
      _gap +
      _send;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final drafts = ref.read(composerDraftsProvider.notifier);
    final controller = useComposerText(
      text: ref.read(composerDraftsProvider)[draft] ?? '',
    );
    final images = ref.read(composerImagesProvider.notifier);
    // The images whose marks the words hold, in their order there, then
    // the loose ones.
    ref.watch(composerImagesProvider.select((all) => all[draft]));
    useListenableSelector(controller, () => _marksIn(controller.text));
    final waiting = images.waiting(draft, controller.text);
    final focus = useFocusNode();
    final focused = useListenable(focus).hasFocus;
    // Each ask puts you in the field, the one it's built with too, which
    // takes the keys once the field is in the tree.
    useEffect(() {
      if (typeIn != null) focus.requestFocus();
      return null;
    }, [typeIn]);
    // Enter sends only from a desktop's keyboard (chat.md, *Enter sends on
    // the desktop, Shift+Enter writes*).
    final desktop = ref.watch(windowFrameProvider) != null;

    // What you write is the chat's, and what comes back to the chat, such
    // as a message that didn't go, comes into the field.
    // A mark of no image of the composer's, or one again, as a copy and a
    // paste of its marker make, goes as it comes (A66).
    useEffect(() {
      void wrote() {
        final value = controller.value;
        if (!value.composing.isValid) {
          final seen = <String>{};
          final stray = <int>{
            for (final (index, unit) in value.text.codeUnits.indexed)
              if (isImageMark(unit) &&
                  (!seen.add(String.fromCharCode(unit)) ||
                      !images.marks(draft, String.fromCharCode(unit))))
                index,
          };
          if (stray.isNotEmpty) {
            controller.value = _without(value, stray);
            return;
          }
        }
        drafts.write(draft, controller.text);
      }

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

    // Whether anything waits to go: words, or an image.
    bool written() =>
        withoutImageMarks(controller.text).trim().isNotEmpty ||
        images.waiting(draft, controller.text).isNotEmpty;

    // What you typed goes as you typed it, since its spaces and line breaks
    // can be its Markdown (shell.md, *Formatted messages*), each image's
    // marker its token (A66); spaces alone don't go, and images go alone
    // without them. Whether it went.
    Future<bool> send() async {
      if (!written() || !(ready?.call() ?? true)) return false;
      // The chat the message is from, whichever is open when it fails.
      final from = draft;
      final (:text, images: going) = images.take(from, controller.text);
      drafts.sent(from);
      controller.clear();
      try {
        await onSend(text, going);
        return true;
      } catch (error, stack) {
        drafts.restore(from, text, images: going);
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

    // Ctrl+Enter: what you wrote goes, to wait for the agent's next step
    // while it works; with nothing written, the stop key, if anything you
    // sent waits in its queue, so that the agent takes it as its next turn.
    Future<void> ctrlEnter() async {
      if (written()) {
        await send();
      } else if (queued?.call() ?? false) {
        await interrupt?.call();
      }
    }

    // An image that couldn't be read is reported; nothing waits for it.
    void reportImageError(Object error, StackTrace stack, String doing) =>
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription(doing),
          ),
        );

    // The images that come in wait in the composer of the chat they came
    // to, whichever is open once they are read, their markers where you
    // write, in place of what you selected, or after the words when the
    // composer is gone.
    void place(Object? to, List<YourImage> came) {
      final marks = [for (final image in images.mark(to, came)) image.mark];
      if (marks.isEmpty) return;
      if (!context.mounted || to != draft) {
        final had = ref.read(composerDraftsProvider)[to] ?? '';
        drafts.write(to, '$had${marks.join()}');
        return;
      }
      final value = controller.value;
      final selection = value.selection;
      final (start, end) = selection.isValid
          ? (selection.start, selection.end)
          : (value.text.length, value.text.length);
      controller.value = TextEditingValue(
        text: value.text.replaceRange(start, end, marks.join()),
        selection: TextSelection.collapsed(offset: start + marks.length),
      );
    }

    // An image's ×: its marker leaves the words, with a space beside it
    // that would be left doubled, and the image with it; a loose one
    // leaves.
    void drop(MarkedImage image) {
      images.drop(draft, image);
      final value = controller.value;
      final at = value.text.indexOf(image.mark);
      if (at < 0) return;
      final before = at > 0 ? value.text[at - 1] : null;
      final after = at + 1 < value.text.length ? value.text[at + 1] : null;
      controller.value = _without(value, {
        at,
        if (after == ' ' && (before == null || before == ' ')) at + 1,
      });
    }

    // Copy and Cut put what you selected on the clipboard with each image's
    // token in place of its marker, readable anywhere, Cut taking it out of
    // the words (A66's review).
    void clip({required bool cut}) {
      final value = controller.value;
      final selection = value.selection;
      if (!selection.isValid || selection.isCollapsed) return;
      unawaited(
        Clipboard.setData(
          ClipboardData(
            text: images.clip(
              draft,
              value.text,
              selection.textInside(value.text),
            ),
          ),
        ),
      );
      if (!cut) return;
      controller.value = TextEditingValue(
        text:
            selection.textBefore(value.text) + selection.textAfter(value.text),
        selection: TextSelection.collapsed(offset: selection.start),
      );
    }

    // Pasted back here, the tokens Copy or Cut put on the clipboard from
    // this composer become the markers of their images again, those whose
    // markers aren't in the words; else the field pastes the text as it is.
    // Whether it pasted.
    Future<bool> pasteTokens() async {
      final to = draft;
      final pasted = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (pasted == null || !context.mounted || to != draft) return false;
      final value = controller.value;
      final selection = value.selection.isValid
          ? value.selection
          : TextSelection.collapsed(offset: value.text.length);
      // The words as they will stand around what it pastes: a marker in
      // what it replaces leaves them, its image free to come back.
      final back = images.unclip(
        to,
        selection.textBefore(value.text) + selection.textAfter(value.text),
        pasted,
      );
      if (back == pasted) return false;
      controller.value = TextEditingValue(
        text: value.text.replaceRange(selection.start, selection.end, back),
        selection: TextSelection.collapsed(
          offset: selection.start + back.length,
        ),
      );
      return true;
    }

    // Ctrl+V's image is named by the time it came; with none, or one the
    // clipboard can't give, the field pastes the clipboard's text, with
    // the images' tokens it copied from here as their markers again.
    Future<bool> pasteImage() async {
      final to = draft;
      final Uint8List? bytes;
      try {
        bytes = await ref.read(imageSourcesProvider).pasted();
      } catch (error, stack) {
        reportImageError(error, stack, 'while pasting an image');
        return false;
      }
      if (bytes == null) return pasteTokens();
      final at = ref.read(clockProvider).now();
      place(to, [YourImage(name: pastedImageName(at, bytes), bytes: bytes)]);
      return true;
    }

    // The clip's files, by their own names.
    Future<void> pickImages() async {
      final to = draft;
      try {
        place(to, await ref.read(imageSourcesProvider).picked());
      } catch (error, stack) {
        reportImageError(error, stack, 'while picking images');
      }
    }

    // An image the phone's keyboard inserts, named as a pasted one.
    void inserted(KeyboardInsertedContent content) {
      final bytes = content.data;
      if (bytes == null || imageExtensionOf(bytes) == null) return;
      final at = ref.read(clockProvider).now();
      place(draft, [YourImage(name: pastedImageName(at, bytes), bytes: bytes)]);
    }

    // What Up pulls back comes into the composer of the chat it was pulled
    // from, ahead of anything written or added since, as a message that
    // didn't go does: its words in the field, and its images as chips
    // again. Images alone bring no words back. A pull refused, as for a
    // Codex agent, or one that found nothing, leaves the composer as it was.
    Future<void> pullBack() async {
      final from = draft;
      try {
        if (await pull!() case (:final text, images: final back)?) {
          drafts.restore(from, text, images: back);
        }
      } on Refused {
        // Nothing came back.
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while pulling back the queue'),
          ),
        );
      }
    }

    // Up on the desktop, with nothing written while something you sent
    // waits in the agent's queue, pulls it back to edit (shell.md, *Up
    // takes the queue back*); else it moves the caret, as it does.
    KeyEventResult up(KeyEvent event) {
      if (event is! KeyDownEvent ||
          !desktop ||
          pull == null ||
          controller.text.isNotEmpty ||
          !(queued?.call() ?? false)) {
        return KeyEventResult.ignored;
      }
      unawaited(pullBack());
      return KeyEventResult.handled;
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
                border: PixelBorder.allOf(
                  context,
                  color: palette.line2.withValues(alpha: palette.line2.a * t),
                ),
              ),
              // What you write takes the room the composer is given over
              // Send, which stays whole under it, under the images waiting.
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (waiting.isNotEmpty) ...[
                    ImageChips(images: waiting, onDrop: drop),
                    const SizedBox(height: _gap),
                  ],
                  Flexible(child: ComposerMarks(child: column!)),
                  const SizedBox(height: _gap),
                  Row(
                    children: [
                      // The clip, which picks image files (the shell page's
                      // `.btn.sm.icon.ghost`).
                      IconButtonGhost(
                        glyph: Glyphs.clip,
                        label: 'Attach an image',
                        onPressed: () => unawaited(pickImages()),
                      ),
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
                      // On a whole pixel of the screen, as the composer
                      // is, under the desktop's zoom too.
                      WholePixelAlign(
                        widthFactor: 1,
                        heightFactor: 1,
                        child: SendButton(
                          onPressed: () => unawaited(send()),
                          size: _send,
                          // Out to the composer's edges beside and below it.
                          reach: EdgeInsets.only(
                            right: _padding.right,
                            bottom: _padding.bottom,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            child: Focus(
              canRequestFocus: false,
              skipTraversal: true,
              onKeyEvent: (node, event) {
                if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
                  return up(event);
                }
                final enter =
                    event.logicalKey == LogicalKeyboardKey.enter ||
                    event.logicalKey == LogicalKeyboardKey.numpadEnter;
                final keys = HardwareKeyboard.instance;
                // Shift+Enter goes on to the field, which starts a new line
                // with it, and so does Enter alone on the phone.
                if (event is KeyUpEvent ||
                    !enter ||
                    keys.isShiftPressed ||
                    (!desktop && !keys.isControlPressed) ||
                    // Enter that ends a word an input method is
                    // composing isn't a send.
                    controller.value.composing.isValid) {
                  return KeyEventResult.ignored;
                }
                // Enter alone sends what you wrote, and with nothing
                // written does nothing, a new line included.
                unawaited(keys.isControlPressed ? ctrlEnter() : send());
                return KeyEventResult.handled;
              },
              // A touch on the field stays its own, in Send's touch too.
              child: TouchTarget.only(
                // Material's field asks for a Material over it; the
                // composer draws its own ground.
                child: Material(
                  type: MaterialType.transparency,
                  child: Actions(
                    actions: {
                      PasteTextIntent: PasteImageAction(pasteImage),
                      CopySelectionTextIntent: ClipAction(clip),
                    },
                    child: TextField(
                      controller: controller,
                      focusNode: focus,
                      autofocus: autofocus,
                      // Its menu's Copy, Cut and Paste, a long press's on
                      // the phone, carry the images' tokens as the keys do.
                      contextMenuBuilder: (context, field) =>
                          AdaptiveTextSelectionToolbar.buttonItems(
                            anchors: field.contextMenuAnchors,
                            buttonItems: [
                              for (final item in field.contextMenuButtonItems)
                                switch (item.type) {
                                  ContextMenuButtonType.copy ||
                                  ContextMenuButtonType.cut => item.copyWith(
                                    onPressed: () {
                                      clip(
                                        cut:
                                            item.type ==
                                            ContextMenuButtonType.cut,
                                      );
                                      field.hideToolbar();
                                    },
                                  ),
                                  ContextMenuButtonType.paste => item.copyWith(
                                    onPressed: () async {
                                      field.hideToolbar();
                                      if (!await pasteTokens()) {
                                        field.pasteText(
                                          SelectionChangedCause.toolbar,
                                        );
                                      }
                                    },
                                  ),
                                  _ => item,
                                },
                            ],
                          ),
                      minLines: 1,
                      maxLines: 10,
                      keyboardType: TextInputType.multiline,
                      textInputAction: TextInputAction.newline,
                      contentInsertionConfiguration:
                          ContentInsertionConfiguration(
                            onContentInserted: inserted,
                            allowedMimeTypes: keyboardImageTypes,
                          ),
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
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The marks of images [text] holds, in their order there.
String _marksIn(String text) =>
    String.fromCharCodes(text.codeUnits.where(isImageMark));

/// [value] without the characters at [indexes], its selection where it
/// was among those that stay.
TextEditingValue _without(TextEditingValue value, Set<int> indexes) {
  int moved(int offset) =>
      offset - indexes.where((index) => index < offset).length;
  final text = StringBuffer();
  for (final (index, unit) in value.text.codeUnits.indexed) {
    if (!indexes.contains(index)) text.writeCharCode(unit);
  }
  final selection = value.selection;
  return TextEditingValue(
    text: text.toString(),
    selection: selection.isValid
        ? selection.copyWith(
            baseOffset: moved(selection.baseOffset),
            extentOffset: moved(selection.extentOffset),
          )
        : selection,
  );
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

/// Send: the icon alone, drawn in ink, the page's ground under it (the chat
/// page's `.btn.primary.send`), so gold stays for the other actions.
class SendButton extends HookWidget {
  const SendButton({
    super.key,
    required this.onPressed,
    this.size = 28,
    this.reach = EdgeInsets.zero,
  });

  final VoidCallback onPressed;

  /// Its width and height: 28 px with the small icon (`.ico.s`), or larger
  /// with the regular one (`.ico`), as where you type to an agent's screen
  /// on the phone draws it, 40 px.
  final double size;

  /// How far its touch on the phone reaches past it, out to the edges of
  /// what it sits in, as the composer's (TouchTarget.reach).
  final EdgeInsets reach;

  /// What it takes of touch on the phone at least, across and down, and
  /// how far past its circle a click on the desktop takes it: Send is the
  /// control you hit most, so it takes more than the rest (the owner,
  /// 2026-11-09: "it is a bit hard to hit right now").
  static const touch = 56.0, near = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      least: touch,
      reach: reach,
      near: near,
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
