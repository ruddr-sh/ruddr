import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/foundation.dart'
    show clampDouble, precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/scheduler.dart' show SchedulerBinding;
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/note_words.dart' show placeAfter;

import '../backend/backend.dart';
import '../material.dart';
import '../model/shortcuts.dart';
import '../model/thread.dart';
import '../theme/form_factor.dart' show onPhoneProvider;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/field_drag.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart' show BoxSends;
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/keys_ask.dart';
import '../widgets/labeled_field.dart';
import '../widgets/least_height.dart' show FootRoom, GiveWay, RenderLeastHeight;
import '../widgets/own_menu.dart';
import '../widgets/reported.dart';
import '../widgets/sentence_input.dart';
import '../widgets/pointer_gate.dart';
import '../widgets/state_fade.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_or_none.dart' show WholeOrElse;
import '../widgets/whole_pixels.dart';
import 'box_lists.dart';
import 'composer_images.dart';
import 'composer_text.dart';
import 'draft_sync.dart' hide BoxSends;
import 'image_marks.dart';
import 'kept_box_draft.dart' show KeptWhy;
import 'kept_boxes.dart';
import 'kept_sends.dart' show keptSendsProvider;
import 'keys_place.dart';
import 'mentions.dart';
import 'open_chat.dart';
import 'queue_back.dart' show QueuedIn, pullBackInto, waitsIn;
import 'search_engine.dart';
import 'staged.dart';
import 'system_drops.dart';
import 'time.dart';
import 'window_frame.dart';
import 'window_keys.dart' show Keys;
import 'wsl.dart' show wslDistroProvider, wslProvider;
import '../widgets/primary_key.dart';
import '../widgets/said_aloud.dart' show SaidAloud;

/// What each chat's composer holds, by the key its chat is drawn with: each
/// chat keeps its own, while it is closed too. The other message boxes keep
/// theirs here too, by the key their place is known by ([KeptBox]), such as a
/// page's note's reply. What you've begun in any of them is the server's
/// ([DraftSync]; S748). One that was never written in has none, which an
/// ask's box starts from its own words by.
final composerDraftsProvider =
    NotifierProvider<ComposerDrafts, Map<Object?, String>>(ComposerDrafts.new);

class ComposerDrafts extends Notifier<Map<Object?, String>> {
  @override
  Map<Object?, String> build() => const {};

  /// What came back to each box, as it was put at its top, with when you sent
  /// it, the first you sent on top ([restore]).
  final _cameBack = <Object?, List<({DateTime at, String words})>>{};

  /// What [chat]'s composer holds; none for one nothing was written in.
  String wordsIn(Object? chat) => state[chat] ?? '';

  /// Keeps [text] as what [chat]'s composer holds, as you typed it, which
  /// goes to the server once you pause (chat.md, *Your draft follows you*).
  /// A box that starts [from] words of the app's own, as an ask's or Post's
  /// summary does, holds nothing of yours while it holds just those, and
  /// none once you emptied it.
  void write(Object? chat, String text, {String from = ''}) {
    if ((state[chat] ?? from) == text) return;
    if (from.isNotEmpty && text == from) {
      take(chat, '');
    } else {
      ref.read(composerImagesProvider.notifier).bind(chat, text);
      state = {...state, chat: text};
    }
    ref.read(draftSyncProvider).typed(chat);
  }

  /// Puts [text], what the server keeps as [chat]'s draft, in its composer,
  /// which doesn't write it back. The images whose markers its words held
  /// wait on after them, loose (A66).
  void take(Object? chat, String text) {
    final had = state[chat] ?? '';
    if (had == text && (text.isNotEmpty || !state.containsKey(chat))) return;
    ref.read(composerImagesProvider.notifier).loosen(chat, had, text);
    state = text.isNotEmpty
        ? {...state, chat: text}
        : {
            for (final MapEntry(:key, :value) in state.entries)
              if (key != chat) key: value,
          };
  }

  /// Empties [chat]'s composer, whose text went as a message, which the
  /// server clears its draft for; why what came back to it before didn't
  /// go folds away ([composerNotSentProvider]), and it counts as one more
  /// sent from there ([boxSendsProvider]), but for an [answer] to a decision,
  /// which shows over its question, whatever of its thread is in sight.
  void sent(Object? chat, {bool answer = false}) {
    if (!answer) ref.read(boxSendsProvider.notifier).sent(chat);
    ref.read(draftSyncProvider).sent(chat);
    ref.read(composerNotSentProvider.notifier).sent(chat);
    take(chat, '');
  }

  /// [words] went from [chat]'s box, which held them until they did, as an
  /// ask's does: it empties, as [sent] says, unless you wrote in it since;
  /// whether it did.
  bool went(Object? chat, String words) {
    if ((state[chat] ?? words) != words) return false;
    sent(chat);
    return true;
  }

  /// Puts [back], what you sent that comes back to you, with the [images]
  /// it carried, into [chat]'s composer, ahead of what you wrote since, with
  /// a blank line between: a message that didn't go, with [why] when it
  /// says, or what Up pulled back from the agent's queue. One you sent [at]
  /// that time stands under those you sent before it that came back too, so
  /// that several read in the order you wrote them (A635). Each image waits
  /// again where its token stood in the words, and one no token names after
  /// them (A66).
  void restore(
    Object? chat,
    String back, {
    List<YourImage> images = const [],
    String? why,
    DateTime? at,
  }) {
    final words = back.trim().isEmpty ? '' : back;
    final field = ref
        .read(composerImagesProvider.notifier)
        .placeBack(chat, words, images);
    if (field.isEmpty) return;
    final holds = state[chat] ?? '';
    final stood = _backIn(chat, holds);
    final before = at == null
        ? 0
        : stood.takeWhile((each) => !each.at.isAfter(at)).length;
    final over = [for (final each in stood.take(before)) each.words];
    final top = over.fold(0, (end, words) => end + words.length + _gap.length);
    write(
      chat,
      [...over, field, if (top < holds.length) holds.substring(top)].join(_gap),
    );
    _cameBack[chat] = at == null
        ? const []
        : [
            ...stood.take(before),
            (at: at, words: field),
            ...stood.skip(before),
          ];
    if (why != null) notSent(chat, why);
  }

  /// What parts the words that came back from what stands under them.
  static const _gap = '\n\n';

  /// Those of what came back to [chat]'s box that still stand at the top of
  /// what it [holds], as they came.
  List<({DateTime at, String words})> _backIn(Object? chat, String holds) {
    final standing = <({DateTime at, String words})>[];
    var top = 0;
    for (final each
        in _cameBack[chat] ?? const <({DateTime at, String words})>[]) {
      final end = top + each.words.length;
      if (top > holds.length ||
          !holds.startsWith(each.words, top) ||
          end < holds.length && !holds.startsWith(_gap, end)) {
        break;
      }
      standing.add(each);
      top = end + _gap.length;
    }
    return standing;
  }

  /// Says why what you sent from [chat]'s composer didn't go, [why]: the
  /// server's reason as it refuses, or that it didn't take it, which its
  /// box shows under itself until you send from it again or clear it
  /// ([MessageBox]; A228, A499), wherever the refusal comes from, its send
  /// or the copy the server kept for its agent.
  void notSent(Object? chat, String why) =>
      ref.read(composerNotSentProvider.notifier).say(chat, why);
}

/// How many times your words went from each message box, by the key its
/// place is known by, in this window: each time, the thread they go to takes
/// its view to them ([sendsFrom]; A579).
final boxSendsProvider = NotifierProvider<BoxesSent, Map<Object?, int>>(
  BoxesSent.new,
);

class BoxesSent extends Notifier<Map<Object?, int>> {
  @override
  Map<Object?, int> build() => const {};

  /// Your words went from [box].
  void sent(Object? box) => state = {...state, box: (state[box] ?? 0) + 1};
}

/// How many times a draft came to each box, by its key, with the very words it
/// has and picks in them: another device picked what this one has as words, so
/// its field reads them again (A698).
final boxPicksComeProvider = NotifierProvider<BoxPicksCome, Map<Object?, int>>(
  BoxPicksCome.new,
);

class BoxPicksCome extends Notifier<Map<Object?, int>> {
  @override
  Map<Object?, int> build() => const {};

  void came(Object? box) => state = {...state, box: (state[box] ?? 0) + 1};
}

/// What you sent from [box], for its thread's view ([FollowsFoot.sends]).
BoxSends sendsFrom(WidgetRef ref, Object? box) => (
  box: box,
  times: ref.watch(boxSendsProvider.select((all) => all[box] ?? 0)),
);

/// Why what came back to each message box didn't go, by the key its place
/// is known by, as [ComposerDrafts.notSent] says, until you send from it
/// again or clear it: what every box shows under itself ([MessageBox];
/// A228, A499), kept with its words while its place is closed, and by this
/// device over a restart (A592).
final composerNotSentProvider =
    NotifierProvider<ComposerNotSent, Map<Object?, String>>(
      ComposerNotSent.new,
    );

class ComposerNotSent extends Notifier<Map<Object?, String>> {
  @override
  Map<Object?, String> build() => const {};

  /// [chat]'s composer says [why] what came back to it didn't go.
  void say(Object? chat, String why) {
    state = {...state, chat: why};
    _keeps(chat, why);
  }

  /// [box]'s words, as you wrote them on, go to the server: why they didn't
  /// go stands with them.
  void wrote(Object? box) {
    if (state[box] case final why?) _keeps(box, why);
  }

  /// [box] holds what the server or this device kept of it: why it didn't go
  /// stands with it still, as this device kept it over a restart.
  void heard(Object? box) {
    if (state.containsKey(box)) return;
    final sync = ref.read(draftSyncProvider);
    final place = sync.placeOf(box);
    if (place == null) return;
    final why = ref.read(keptSendsProvider).whyOf(place, sync.holds(box).text);
    if (why != null) state = {...state, box: why};
  }

  /// This device keeps [why] while [box] holds words of yours.
  void _keeps(Object? box, String why) {
    final sync = ref.read(draftSyncProvider);
    final words = sync.holds(box).text;
    final place = sync.placeOf(box);
    if (place == null || words.trim().isEmpty) return;
    ref
        .read(keptSendsProvider)
        .keepWhy(
          KeptWhy(place: place, digest: KeptWhy.digestOf(words), why: why),
        );
  }

  /// [chat]'s composer sent again, or you cleared it: why the last didn't
  /// go folds away.
  void sent(Object? chat) {
    if (!state.containsKey(chat)) return;
    if (ref.read(draftSyncProvider).placeOf(chat) case final place?) {
      ref.read(keptSendsProvider).letWhyGo(place);
    }
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != chat) key: value,
    };
  }
}

/// Why those of [images], a box's, that the server refused never go, as the
/// box's clip says why any can't be attached ([notAttached]), until you take
/// them out (A585); null with none.
String? refusedAmong(Iterable<YourImage> images) {
  final whys = [for (final image in images) ?image.refused];
  return whys.isEmpty
      ? null
      : notAttached(FormatException(whys.first), count: whys.length);
}

/// Why the pictures waiting in the box known by its key never go
/// ([refusedAmong]).
final refusedPicturesProvider = Provider.autoDispose.family<String?, Object?>((
  ref,
  box,
) {
  final words = ref.watch(
    composerDraftsProvider.select((all) => all[box] ?? ''),
  );
  final images = ref.watch(
    composerImagesProvider.select((all) => all[box] ?? const []),
  );
  return refusedAmong([
    for (final picture in waitingIn(words, images)) picture.image,
  ]);
});

/// The composer under a chat's thread (app.css's `.composer`): the chat's
/// message box ([MessageBox]), in its look, as wide as the thread's column
/// at the most (shell.md, *The composer*). On the desktop, Enter sends and
/// Shift+Enter starts a new line; on the phone, the keyboard's Enter starts
/// a new line. Ctrl+Enter sends too, or, with nothing written, interrupts
/// and sends what you queued (chat.md, *Enter sends on the desktop,
/// Shift+Enter writes*). On the desktop, Up with nothing written takes what
/// you queued back to edit (shell.md, *Up takes the queue back*). A
/// right-click on Send, a long press on it on the phone, or Ctrl+S stages
/// what you wrote, and Ctrl+S with no words brings the newest staged back
/// (chat.md, *Stage a message, send another, bring it back*).
class Composer extends StatelessWidget {
  const Composer({
    super.key,
    required this.draft,
    required this.hint,
    required this.onSend,
    this.ready,
    this.interrupt,
    this.queued,
    this.pullsFrom,
    this.stage,
    this.bringBack,
    this.beside,
    this.over,
    this.tools,
    this.autofocus = false,
    this.typeIn,
    this.floats = false,
    this.lists,
    this.onEdited,
  });

  /// What the chat it writes to is known by, which keeps what it holds in
  /// [composerDraftsProvider].
  final Object? draft;

  /// What the empty field says.
  final String hint;

  /// Sends what you wrote, with the images waiting and the chips you
  /// picked in it ([MessageBox.onSend]).
  final Future<void> Function(
    String text,
    List<YourImage> images,
    List<MessageChip> chips,
  )
  onSend;

  /// What its `$`, `/` and `#` list ([MessageBox.lists]).
  final BoxLists? lists;

  /// Each edit you make in it ([MessageBox.onEdited]).
  final VoidCallback? onEdited;

  /// Whether what you wrote can go now. When it can't, it stays.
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

  /// Whose words Up takes back into the box from its agent's queue, as it does
  /// in Claude's own ([pullBackInto]), with nothing written while any of them
  /// waits: those queued in this box, and null where nothing can wait, as in a
  /// new chat.
  final QueuedIn? pullsFrom;

  /// Stages what you wrote on the chat's staged list (S118): null where
  /// nothing stages, as in a new chat before its agent starts.
  final VoidCallback? stage;

  /// Brings the newest staged message back into the box.
  final VoidCallback? bringBack;

  /// What sits before Send, as the context donut does (the shell page's
  /// compaction state).
  final Widget? beside;

  /// What stands over the words, as Pause all's line does while it holds
  /// the chat (the shell page's `.cmp-status`), and the strip of its goal
  /// or loop (design page 96's `.glstrip`).
  final Widget? over;

  /// What stands after the clip ([MessageBox.tools]).
  final Widget? tools;

  final bool autofocus;

  /// An ask to put you in the field, as opening its chat from the rail on
  /// the desktop makes (`typeInProvider`): the one it's built with, and each
  /// other one after it, takes the keys, once each ([useKeysAsk]).
  final KeysAsk? typeIn;

  /// Whether it floats over what's under it ([MessageBox.floats]).
  final bool floats;

  /// How tall the composer is at the least, at [context]'s sizes: its edge,
  /// Send, and a line of what you write, the rest of which then scrolls
  /// inside itself. It holds only what you write: what the agent does is the
  /// thread's last line (chat.md, *Thinking*). [close], the line is as tall
  /// as its caret, without the room a line keeps over its letters.
  static double least(BuildContext context) =>
      Sizes.of(context).composerMargin.vertical +
      BoxLook.chat.holdingALine(context);

  @override
  Widget build(BuildContext context) {
    final margin = Sizes.of(context).composerMargin;
    return Padding(
      padding: EdgeInsets.only(top: margin.top, bottom: margin.bottom),
      child: ComposerColumn(
        child: MessageBox(
          draft: switch (draft) {
            final known? => ChatBox(known),
            null => null,
          },
          hint: hint,
          takesArea: true,
          onSend: onSend,
          ready: ready,
          interrupt: interrupt,
          queued: queued,
          pullsFrom: pullsFrom,
          onStage: stage,
          onBringBack: bringBack,
          beside: beside,
          over: over,
          tools: tools,
          autofocus: autofocus,
          typeIn: typeIn,
          floats: floats,
          lists: lists,
          onEdited: onEdited,
        ),
      ),
    );
  }
}

/// How a message box is drawn in its place (A70: one box, sized to its
/// place): the chat's, its words over a row with the clip, what sits beside
/// Send and Send (app.css's `.composer`), or a thread's, one row of the
/// clip, what leads, the words, and Send or what stands for it (design page
/// 9's `.fld`, the decisions page's `.dfield` and its phone's); the images
/// waiting over the words in either.
@immutable
class BoxLook {
  const BoxLook({
    required this.padding,
    required this.radius,
    required this.fontSize,
    required this.lines,
    this.least = 0,
    this.rows = false,
    this.line = BoxLine.none,
    this.send = 24,
    this.words = const EdgeInsets.symmetric(horizontal: 2, vertical: 3),
    this.wordsFoot = 0,
    this.sendFoot = 0,
    this.clipFoot = 0,
    this.cursorHeight,
    this.lineHeight,
    this.muted = false,
    this.wordsAtTop = false,
    this.wordsWhole = false,
    this.foot = 0,
  });

  /// Words edited where they stand (L727), in their place's own type,
  /// [style]: on its ground, with no edge and no room round them, each line
  /// breaking where it broke, growing as long as you write; its [foot] kept
  /// in sight under the caret's line.
  BoxLook.inPlace(TextStyle style, {required double foot})
    : this(
        padding: EdgeInsets.zero,
        radius: 0,
        fontSize: style.fontSize ?? FontSizes.m,
        lines: null,
        words: EdgeInsets.zero,
        lineHeight: style.height,
        wordsAtTop: true,
        wordsWhole: true,
        foot: foot,
      );

  /// The chat's (app.css's `.composer`): its words over its row, with no
  /// edge, as you write in it too (the owner, 2026-11-14).
  static const chat = BoxLook(
    padding: EdgeInsets.fromLTRB(13, 9, 10, 9),
    radius: Radii.card,
    fontSize: 14,
    lines: 10,
    rows: true,
    send: 28,
    words: EdgeInsets.zero,
    cursorHeight: 17,
  );

  /// A card's in a page's margin, or on its sheet (design page 9's
  /// `.fld`): its edge drawn while it holds words, and Send's arrow then.
  static const card = BoxLook(
    padding: EdgeInsets.fromLTRB(11, 5, 5, 5),
    radius: Radii.ofHeight * 32,
    least: 32,
    fontSize: 13,
    lines: 6,
    line: BoxLine.written,
    wordsFoot: 2,
  );

  /// A decision's, at its foot (the decisions page's `.dfield`).
  static const decision = BoxLook(
    padding: EdgeInsets.fromLTRB(9, 8, 7, 7),
    radius: Radii.ofHeight * 41,
    least: 41,
    fontSize: FontSizes.m,
    lines: 6,
    send: 26,
    wordsFoot: 1,
    clipFoot: 1,
  );

  /// The phone's decision's, round and larger (the decisions page's phone,
  /// `.phone input.dinp`).
  static const phone = BoxLook(
    padding: EdgeInsets.fromLTRB(14, 6, 4, 6),
    radius: Radii.ofHeight * 44,
    least: 44,
    fontSize: FontSizes.l,
    lines: 6,
    send: 28,
    wordsFoot: 4,
    sendFoot: 4,
    clipFoot: 4,
  );

  /// A note's text in Notes (app.css's `.note`), under its title: its words
  /// on the note's own ground, muted, with no edge of their own, growing as
  /// long as you write.
  static const note = BoxLook(
    padding: EdgeInsets.zero,
    radius: 0,
    fontSize: FontSizes.s,
    lines: null,
    words: EdgeInsets.zero,
    lineHeight: 1.5,
    muted: true,
  );

  /// A review's note card's (page 93's `.rc`; review.md, *Round 6*'s *A
  /// note's card*): its words at its top, over its foot's tools and
  /// buttons ([MessageBox.foot]), on the well's ground in a card's corners.
  static const noteCard = BoxLook(
    padding: EdgeInsets.fromLTRB(12, 8, 8, 8),
    radius: Radii.card,
    least: 36,
    fontSize: 13,
    lines: 8,
    wordsAtTop: true,
  );

  /// The note dialog's (design page 20's `.qbox`): on the page's ground,
  /// its edge always drawn, room for three lines at the least, its words at
  /// its top until they fill it; past that it grows up, as at a chat's foot,
  /// to the chat's most lines.
  static const quickNote = BoxLook(
    padding: EdgeInsets.fromLTRB(11, 9, 11, 9),
    radius: Radii.card,
    least: 76,
    fontSize: 14,
    lines: 10,
    line: BoxLine.always,
    words: EdgeInsets.zero,
    lineHeight: 1.5,
    wordsAtTop: true,
  );

  /// The Text of Post as an issue (design page 25's `.postsh .in`): on the
  /// well, as its Title is, room for four lines at the least, its words at its
  /// top.
  static const issueText = BoxLook(
    padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
    radius: Radii.card,
    least: 4 * 1.55 * FontSizes.s + 16,
    fontSize: FontSizes.s,
    lines: 10,
    words: EdgeInsets.zero,
    lineHeight: 1.55,
    wordsAtTop: true,
  );

  /// The line that goes after your notes, under an ask's words in its box
  /// (A675): a second field there, with no edge and no ground of its own.
  static const underAsk = BoxLook(
    padding: EdgeInsets.zero,
    radius: 0,
    fontSize: FontSizes.s,
    lines: 6,
    words: EdgeInsets.zero,
    lineHeight: 1.45,
  );

  /// This look with its words muted, as those of the app's own.
  BoxLook get dimmed => _with(muted: true);

  /// The room inside its edge.
  final EdgeInsets padding;

  /// How round its corners are.
  final double radius;

  /// How tall it is at the least, its edge included.
  final double least;

  /// The size of the words you write.
  final double fontSize;

  /// How many lines it grows to as you write, at rest, past which what you
  /// write scrolls inside it; none where it grows as long as you write, as
  /// a note's text in Notes, or a box its place's scroll carries
  /// ([carriedIn]). With the caret it grows further, to half its place
  /// ([linesWithCaretIn]).
  final int? lines;

  /// Whether its words stand over a row of their own, the chat's, rather
  /// than in one row with Send.
  final bool rows;

  /// When its edge is drawn.
  final BoxLine line;

  /// How large Send is.
  final double send;

  /// The room around the words, inside the field.
  final EdgeInsets words;

  /// How far the words, Send and the clip stand above the row's foot, so
  /// that on one line they share its middle.
  final double wordsFoot;
  final double sendFoot;
  final double clipFoot;

  /// How tall the caret is; the type's own when null.
  final double? cursorHeight;

  /// How tall its lines are, of its words' size; the window's when null.
  final double? lineHeight;

  /// Whether its words are muted, and its hint more so, as a note's text
  /// under its title.
  final bool muted;

  /// Whether its words stand at its top while they leave room in its least
  /// height, whichever way it grows past it, as the note dialog's do.
  final bool wordsAtTop;

  /// Whether its words have the whole width, as the same words drawn there
  /// do, the caret's room past their end outside it.
  final bool wordsWhole;

  /// How much of what stands under its words comes into sight with the
  /// caret's line, past the room a field keeps round it.
  final double foot;

  /// The room between the words and the row under them, in the chat's.
  double get gap => 6;

  /// How tall it stands under [context] holding one line, with nothing over
  /// its words nor under them; [close], one as tall as its caret alone.
  double holdingALine(BuildContext context) {
    // No more than it's laid out as, on whole pixels.
    final line = TextSize.line(
      context,
      fontSize,
      height: lineHeight ?? Fonts.height,
    ).floorToDouble();
    final held = line + words.vertical;
    return math.max(
      least,
      padding.vertical +
          (rows
              ? held + gap + send
              : math.max(held + wordsFoot, send + sendFoot)),
    );
  }

  /// This look with its words at [fontSize], as a place's type asks.
  BoxLook at(double fontSize) => _with(fontSize: fontSize);

  /// This look as it stands in [context]: where the scroll round it carries
  /// its box ([BoxesWhole]), as tall as its words, at rest too, [foot], what
  /// stands under them, coming into sight with the caret's line; itself
  /// anywhere else.
  BoxLook carriedIn(BuildContext context, {required double foot}) =>
      BoxesWhole.of(context)
      ? _with(whole: true, foot: foot + padding.bottom)
      : this;

  /// This look growing to [lines] at the most, as a place with room for
  /// fewer than its own asks.
  BoxLook upTo(int lines) => _with(lines: lines);

  /// This look as tall as one line while it holds no more, whatever room it
  /// keeps at the least elsewhere, as a word with what you do asks.
  BoxLook get fromOneLine => _with(least: 0);

  /// How many lines fit in [room], what a place that holds fewer than it
  /// shows leaves for its words once the rest of the box is taken out, its
  /// edge, its row, and what stands over its words, as the images waiting
  /// there ([BoxInRoom]), its lines [line] tall as its field draws them:
  /// as many as fit round its words' own room, one at the least.
  int linesFitIn(double room, double line) =>
      // A hair over, so that lines that fit exactly aren't lost to rounding.
      math.max(1, ((room - words.vertical + .01) / line).floor());

  /// Whether [room], as [linesFitIn] takes it, holds one of its lines.
  bool holdsALineIn(double room, double line) =>
      room - words.vertical + .01 >= line;

  /// How many lines it shows while it has the caret (polish.md, *4*), its
  /// lines [line] tall as its field draws them, in [room]: what's left for
  /// its words in half its place once the rest of the box is taken out, its
  /// edge, its row, and what stands over its words. As many as fit there,
  /// round its words' own room, and never fewer than its own at rest; none
  /// where it grows as long as you write.
  int? linesWithCaretIn(double room, double line) {
    final most = lines;
    if (most == null) return null;
    // A hair over, so that lines that fit exactly aren't lost to rounding.
    final fit = ((room - words.vertical + .01) / line).floor();
    return math.max(most, fit);
  }

  BoxLook _with({
    double? fontSize,
    int? lines,
    double? least,
    bool whole = false,
    bool? muted,
    double? foot,
  }) => BoxLook(
    padding: padding,
    radius: radius,
    fontSize: fontSize ?? this.fontSize,
    lines: whole ? null : lines ?? this.lines,
    least: least ?? this.least,
    rows: rows,
    line: line,
    send: send,
    words: words,
    wordsFoot: wordsFoot,
    sendFoot: sendFoot,
    clipFoot: clipFoot,
    cursorHeight: cursorHeight,
    lineHeight: lineHeight,
    muted: muted ?? this.muted,
    wordsAtTop: wordsAtTop,
    wordsWhole: wordsWhole,
    foot: foot ?? this.foot,
  );
}

/// The message boxes [child] stands in its scroll are carried by it: each
/// that asks its look here ([BoxLook.carriedIn]) is as tall as its words, with
/// no scroll of its own (A708; the owner, 2026-12-29: "It does not need to be
/// bounded, as the page can scroll"), as those under a review's lines and in
/// a pull request's Conversation.
class BoxesWhole extends InheritedWidget {
  const BoxesWhole({super.key, required super.child});

  static bool of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<BoxesWhole>() != null;

  @override
  bool updateShouldNotify(BoxesWhole oldWidget) => false;
}

/// When a box's edge is drawn: never, as the chat's, while it holds words,
/// as a card's, or always, in the line's own ink, as the note dialog's.
enum BoxLine { none, written, always }

/// The place the message boxes in [child] stand in, as tall as the room it
/// is given, half of which a box grows to while it has the caret (polish.md,
/// *4*; [BoxLook.linesWithCaretIn]): the chat under its header for the
/// chat's box, a page's margin or its sheet on the phone for its threads'
/// boxes, and a decision's screen on the phone for its own. A box in no place,
/// or in one with no end, keeps its look's lines with the caret too, but one
/// its scroll carries, which has no most ([BoxesWhole]).
///
/// It's read as it's laid out, in the same frame as the boxes in it, so a
/// box takes a new size of its place, a new text size, or the images that
/// come over its words, in that frame.
class BoxPlace extends SingleChildRenderObjectWidget {
  const BoxPlace({super.key, required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBoxPlace();
}

class _RenderBoxPlace extends RenderProxyBox {
  /// How tall it's laid out to be at the most: null with no end.
  double? height;

  /// The boxes in it, laid out again as its height changes.
  final boxes = <_RenderBoxFit>{};

  @override
  void performLayout() {
    final room = constraints.maxHeight;
    final now = room.isFinite ? room : null;
    if (now != height) {
      height = now;
      invokeLayoutCallback<BoxConstraints>((_) {
        for (final box in boxes) {
          box.markNeedsLayout();
        }
      });
    }
    super.performLayout();
  }
}

/// What a box's parts share as it lays out (polish.md, *4*): how many lines
/// its field shows at the most, how tall they are, and how tall its words
/// stand in it.
class _Words {
  /// How many lines its field shows at the most: none where it grows as
  /// long as you write.
  int? lines;

  /// How tall its field's lines are, as it last laid them out.
  double line = 0;

  /// How tall its words stand in the box, as they last glided there.
  double height = 0;

  /// How tall the box stands within its edge, how much of that is empty, to
  /// its look's least height ([BoxLook.least]), and the most of that least
  /// its room holds ([_BoxLeast]; L647): all of it for null.
  double edge = 0;
  double empty = 0;
  double? leastMost;

  /// Its edge, which lays out again as [leastMost] changes.
  RenderObject? least;

  /// Its field's room, which lays out again as [lines] change.
  RenderObject? field;

  /// Brings the caret's line into sight as it shows fewer lines.
  VoidCallback? onFewer;
}

/// A message box, [child], that shows its look's lines, and while it has
/// the [caret] in a place, as many as fill half of it (polish.md, *4*;
/// [BoxLook.linesWithCaretIn]), the rest of the box measured as it lays out.
class _BoxFit extends SingleChildRenderObjectWidget {
  const _BoxFit({
    required this.look,
    required this.caret,
    required this.words,
    required super.child,
  });

  final BoxLook look;
  final bool caret;
  final _Words words;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBoxFit(look, caret, words);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderBoxFit)
      ..look = look
      ..caret = caret
      ..words = words;
  }
}

class _RenderBoxFit extends RenderProxyBox {
  _RenderBoxFit(this._look, this._caret, this.words);

  BoxLook _look;
  set look(BoxLook value) {
    if (value == _look) return;
    _look = value;
    markNeedsLayout();
  }

  bool _caret;
  set caret(bool value) {
    if (value == _caret) return;
    _caret = value;
    markNeedsLayout();
  }

  _Words words;

  /// The place it stands in, the nearest.
  _RenderBoxPlace? _place;

  /// The room it stands in, the nearest, where its place gives it one.
  _RoomOfBox? _room;

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (var above = parent; above != null; above = above.parent) {
      if (above is _RoomOfBox && _room == null && _place == null) {
        _room = above..boxes.add(this);
      }
      if (above is _RenderBoxPlace) {
        _place = above..boxes.add(this);
        break;
      }
    }
  }

  @override
  void detach() {
    _place?.boxes.remove(this);
    _place = null;
    _room?.boxes.remove(this);
    _room = null;
    super.detach();
  }

  /// Shows [lines] at the most from its field's next layout.
  void _show(int? lines) {
    final was = words.lines;
    if (lines == was) return;
    words.lines = lines;
    if (was != null && lines != null && lines < was) words.onFewer?.call();
    final field = words.field;
    if (field != null) {
      invokeLayoutCallback<BoxConstraints>((_) => field.markNeedsLayout());
    }
  }

  /// Its edge's least height gives way to [most] from its next layout.
  void _leastIn(double? most) {
    if (most == words.leastMost) return;
    words.leastMost = most;
    final least = words.least;
    if (least != null) {
      invokeLayoutCallback<BoxConstraints>((_) => least.markNeedsLayout());
    }
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    // The rest of it round its words, the room it keeps empty aside.
    double around() => child.size.height - words.height - words.empty;
    final rest = _look.lines;
    final height = _place?.height;
    final grows = _caret && height != null && rest != null;
    // In a room that holds fewer lines than it shows, as many as fit there
    // once the rest of it is taken out, as last measured (L122).
    final room = _room?.room;
    int? fit() => room == null || words.line <= 0 || !child.hasSize
        ? null
        : _look.linesFitIn(room - around(), words.line);
    var most = fit();
    int? within(int? lines) =>
        most == null ? lines : math.min(lines ?? most, most);
    // Without the caret, at its lines at rest; with it, as last measured,
    // then measured again.
    _show(within(grows ? words.lines ?? rest : rest));
    child.layout(constraints, parentUsesSize: true);
    if (grows && words.line > 0) {
      _show(within(_look.linesWithCaretIn(height / 2 - around(), words.line)));
      // Again only where its field's lines changed.
      child.layout(constraints, parentUsesSize: true);
    }
    // Measured again where the rest of it grew past the room, as the
    // images' row opens in over its words.
    if (room != null && child.size.height > room + .01) {
      most = fit();
      _show(within(words.lines));
      child.layout(constraints, parentUsesSize: true);
    }
    // What it keeps empty gives way to its room, as a line's box does.
    _leastIn(
      room == null
          ? null
          : math.min(
              _look.least,
              math.max(0, room - (child.size.height - words.edge)),
            ),
    );
    child.layout(constraints, parentUsesSize: true);
    _room
      ?..short =
          room != null &&
          words.line > 0 &&
          !_look.holdsALineIn(room - around(), words.line)
      ..boxLeast = around() + _look.words.vertical + words.line
      ..tall = child.size.height;
    size = child.size;
  }
}

/// A box within its edge, [child], [least] tall at the least, or as much of
/// that as its room holds ([_Words.leastMost]), which tells how much of it
/// stands empty.
class _BoxLeast extends SingleChildRenderObjectWidget {
  const _BoxLeast({
    required this.words,
    required this.least,
    required super.child,
  });

  final _Words words;
  final double least;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBoxLeast(words, least);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderBoxLeast)
      ..words = words
      ..least = least;
  }
}

class _RenderBoxLeast extends RenderProxyBox {
  _RenderBoxLeast(this._words, this._least) {
    _words.least = this;
  }

  _Words _words;
  set words(_Words value) {
    if (identical(value, _words)) return;
    _words = value..least = this;
    markNeedsLayout();
  }

  double _least;
  set least(double value) {
    if (value == _least) return;
    _least = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final least = math.min(_least, _words.leastMost ?? _least);
    // As tall as what it holds first, where nothing bounds it, so that what
    // stands empty is known.
    double? own;
    if (!constraints.hasBoundedHeight) {
      child.layout(constraints, parentUsesSize: true);
      own = child.size.height;
    }
    if (own == null || own < least) {
      child.layout(
        constraints.enforce(BoxConstraints(minHeight: least)),
        parentUsesSize: true,
      );
    }
    size = child.size;
    _words
      ..edge = size.height
      ..empty = own == null ? 0 : size.height - own;
  }
}

/// How wide a box's caret is, and the room a field keeps for it past the end
/// of a line, which its words never take: a pixel before it, and itself.
const _caretWidth = 1.5;
const _caretRoom = 1 + _caretWidth;

/// The room a field keeps round its caret's line as it brings it into sight:
/// Flutter's own.
const _caretInSight = EdgeInsets.all(20);

/// A box's field, [child], as tall as [_Words.lines] of its lines at the
/// most, round its words' own room ([BoxLook.words]).
class _FieldRoom extends SingleChildRenderObjectWidget {
  const _FieldRoom({
    required this.words,
    required this.round,
    required this.past,
    required super.child,
  });

  final _Words words;

  /// How far past its width the field goes ([BoxLook.wordsWhole]).
  final double past;

  /// The room round its words, inside it.
  final double round;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderFieldRoom(words, round, past);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) {
    (renderObject as _RenderFieldRoom)
      ..words = words
      ..round = round
      ..past = past;
  }
}

class _RenderFieldRoom extends RenderProxyBox {
  _RenderFieldRoom(this._words, this._round, this._past) {
    _words.field = this;
  }

  _Words _words;
  set words(_Words value) {
    if (identical(value, _words)) return;
    _words = value..field = this;
    markNeedsLayout();
  }

  double _round;
  set round(double value) {
    if (value == _round) return;
    _round = value;
    markNeedsLayout();
  }

  double _past;
  set past(double value) {
    if (value == _past) return;
    _past = value;
    markNeedsLayout();
  }

  /// The field's own text, whose lines it counts.
  RenderEditable? get _editable {
    RenderEditable? found;
    void look(RenderObject child) {
      if (found != null) return;
      if (child is RenderEditable) {
        found = child;
      } else {
        child.visitChildren(look);
      }
    }

    visitChildren(look);
    return found;
  }

  @override
  void performLayout() {
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    final line = _editable?.preferredLineHeight ?? 0;
    _words.line = line;
    final lines = _words.lines;
    final most = lines == null || line == 0
        ? constraints.maxHeight
        // A hair over, so that whole lines aren't cut by rounding.
        : math.min(constraints.maxHeight, _round + lines * line + .01);
    child.layout(
      constraints.copyWith(
        minWidth: constraints.minWidth + _past,
        maxWidth: constraints.maxWidth + _past,
        maxHeight: most,
      ),
      parentUsesSize: true,
    );
    size = constraints.constrain(child.size);
  }
}

/// How tall the words stand in a box, [child], as they glide there, which
/// the box measures the rest of itself by ([_Words.height]).
class _WordsHeight extends SingleChildRenderObjectWidget {
  const _WordsHeight({required this.words, required super.child});

  final _Words words;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderWordsHeight(words);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderWordsHeight).words = words;
}

class _RenderWordsHeight extends RenderProxyBox {
  _RenderWordsHeight(this.words);

  _Words words;

  @override
  void performLayout() {
    super.performLayout();
    words.height = size.height;
  }
}

/// The scroll of a message box's field, which brings the caret's line into
/// sight as the box goes back to fewer lines, as the caret leaves it
/// (polish.md, *4*): in the layout that shrinks it, so that no frame shows
/// it elsewhere. With the caret, the field keeps it in sight itself.
class _FieldScroll extends ScrollController {
  /// Asks the field's next layout to bring the caret's line into sight.
  void keepCaret() {
    for (final position in positions) {
      if (position is _FieldPosition) position.keepCaret = true;
    }
  }

  @override
  ScrollPosition createScrollPosition(
    ScrollPhysics physics,
    ScrollContext context,
    ScrollPosition? oldPosition,
  ) => _FieldPosition(
    physics: physics,
    context: context,
    oldPosition: oldPosition,
  );
}

class _FieldPosition extends ScrollPositionWithSingleContext {
  _FieldPosition({
    required super.physics,
    required super.context,
    super.oldPosition,
  });

  /// Whether its next layout brings the caret's line into sight.
  var keepCaret = false;

  /// Whether its room shrank since its field set out to show the caret, to
  /// where it stood in the room it had then.
  var _shrank = false;

  /// Whether its room grew since its words were last measured in it.
  var _grew = false;

  /// Its place gives it less room, as a phone turned sideways over its
  /// keyboard, or a head that comes back: the line you write stays in sight,
  /// in the same layout.
  @override
  bool applyViewportDimension(double viewportDimension) {
    if (hasViewportDimension) {
      if (viewportDimension > this.viewportDimension) _grew = true;
      if (viewportDimension < this.viewportDimension &&
          (context.storageContext
                  .findAncestorStateOfType<EditableTextState>()
                  ?.widget
                  .focusNode
                  .hasFocus ??
              false)) {
        keepCaret = true;
        _shrank = true;
      }
    }
    return super.applyViewportDimension(viewportDimension);
  }

  @override
  Future<void> animateTo(
    double to, {
    required Duration duration,
    required Curve curve,
  }) {
    _shrank = false;
    return super.animateTo(_toCaret(to), duration: duration, curve: curve);
  }

  @override
  void jumpTo(double value) => super.jumpTo(_toCaret(value));

  /// Where its field scrolls to show the caret, [to] by its own count: in a
  /// room no taller than a line, that count goes the other way, to the top
  /// of the words (`_getOffsetToRevealCaret` of Flutter's [EditableText]),
  /// and the caret's line stands with its foot at the foot of the room.
  double _toCaret(double to) {
    final field = context.storageContext
        .findAncestorStateOfType<EditableTextState>();
    if (field == null ||
        !field.widget.focusNode.hasFocus ||
        viewportDimension > field.renderEditable.preferredLineHeight) {
      return to;
    }
    final off = _caretOff();
    return off == null
        ? to
        : clampDouble(pixels + off.foot, minScrollExtent, maxScrollExtent);
  }

  /// On its way to show the caret, it goes no further from the caret's line
  /// than its room now lets it.
  @override
  double setPixels(double newPixels) {
    if (!_shrank || activity is! DrivenScrollActivity) {
      return super.setPixels(newPixels);
    }
    final off = _caretOff();
    return super.setPixels(
      off == null
          ? newPixels
          : clampDouble(newPixels, pixels + off.foot, pixels + off.top),
    );
  }

  /// How far it's to scroll for the caret's line to stand with its foot at
  /// the foot of its room, and with its top at the top; null with no caret.
  /// Read as the field draws it now, without the screen, which layout can't
  /// reach yet.
  ({double foot, double top})? _caretOff() {
    final field = context.storageContext
        .findAncestorStateOfType<EditableTextState>()
        ?.renderEditable;
    final selection = field?.selection;
    if (field == null || selection == null || !selection.isValid) return null;
    final foot = field
        .getEndpointsForSelection(
          TextSelection.collapsed(
            offset: selection.extentOffset,
            affinity: selection.affinity,
          ),
        )
        .first
        .point
        .dy;
    // In a room under a line, its foot.
    final low = foot - viewportDimension;
    return (foot: low, top: math.max(low, foot - field.preferredLineHeight));
  }

  @override
  bool applyContentDimensions(double minScrollExtent, double maxScrollExtent) {
    // In more room, as the keyboard goes, its last line stands at the foot at
    // once: left past its end, it would glide back there, and end short of
    // the line you write once its room shrinks again on the way.
    if (_grew && hasPixels && pixels > maxScrollExtent) {
      correctPixels(maxScrollExtent);
    }
    _grew = false;
    final applied = super.applyContentDimensions(
      minScrollExtent,
      maxScrollExtent,
    );
    if (!keepCaret) return applied;
    keepCaret = false;
    final off = _caretOff();
    if (off == null) return applied;
    final by = clampDouble(0, off.foot, off.top);
    if (by == 0) return applied;
    correctPixels((pixels + by).clamp(minScrollExtent, maxScrollExtent));
    return applied;
  }
}

/// When a box shows Send: always, while it holds words, or never, where
/// its place's own buttons give what it holds, as a decision's do once you
/// picked an option.
enum BoxSend { always, whileWritten, none }

/// One of a place's calls a box's words go through, as [MessageBox.onSend]
/// takes them: its words, the images they carry and the chips you picked.
typedef BoxSendVia =
    Future<void> Function(
      String text,
      List<YourImage> images,
      List<MessageChip> chips,
    );

/// A field that held [had] as it takes [text], which you didn't type there, as
/// another device's words: while you're in it, its caret stays after the words
/// before it, where they still stand, and is else at the end.
TextEditingValue takenIn(
  TextEditingValue had,
  String text, {
  required FocusNode focus,
}) {
  final caret = had.selection.extentOffset;
  final isWithin = focus.hasFocus && caret >= 0 && caret < had.text.length;
  return TextEditingValue(
    text: text,
    selection: TextSelection.collapsed(
      offset: isWithin
          ? placeAfter(had.text.substring(0, caret), text)
          : text.length,
    ),
  );
}

/// Takes the caret in [from]'s field on to [to]'s, whose first line follows
/// its last, or with [down] false whose last line comes before its first, as
/// Down and Up go from line to line within one field: as far across as it
/// stood. Whether it did: not with words selected, nor while [from] has
/// another line that way.
bool caretGoesOn(FocusNode from, FocusNode to, {required bool down}) {
  EditableTextState? fieldOf(FocusNode focus) => switch (focus.context) {
    final context? when context.mounted =>
      context.findAncestorStateOfType<EditableTextState>(),
    _ => null,
  };
  final (leaves, takes) = (fieldOf(from), fieldOf(to));
  if (leaves == null || takes == null) return false;
  final selection = leaves.textEditingValue.selection;
  if (!selection.isValid || !selection.isCollapsed) return false;
  final caret = selection.extent;
  final lines = leaves.renderEditable.startVerticalCaretMovement(caret);
  if (down ? lines.moveNext() : lines.movePrevious()) return false;
  final stood = leaves.renderEditable.localToGlobal(
    leaves.renderEditable.getLocalRectForCaret(caret).center,
  );
  final value = takes.textEditingValue;
  final words = takes.renderEditable;
  final line = words.getLocalRectForCaret(
    TextPosition(offset: down ? 0 : value.text.length),
  );
  final at = words.getPositionForPoint(
    words.localToGlobal(Offset(words.globalToLocal(stood).dx, line.center.dy)),
  );
  to.requestFocus();
  takes.userUpdateTextEditingValue(
    value.copyWith(selection: TextSelection.fromPosition(at)),
    SelectionChangedCause.keyboard,
  );
  return true;
}

/// What a box lends its foot ([MessageBox.foot]): its clip's pick, a block
/// put in at its caret, its send through another of its place's calls,
/// whether it holds anything to send, and its words.
@immutable
class BoxTools {
  const BoxTools({
    required this.pick,
    required this.refused,
    required this.insert,
    required this.send,
    required this.written,
    required this.words,
  });

  /// Picks image files into it, as its own clip does.
  final VoidCallback pick;

  /// Why its last [pick] attached nothing, for its clip to say
  /// ([AttachButton]).
  final String? refused;

  /// Puts a block in at its caret, on lines of its own, the caret then
  /// `caretAt` into it, else at its end.
  final void Function(String block, {int? caretAt}) insert;

  /// Sends what it holds through `via`, as Send sends it through its
  /// [MessageBox.onSend], what didn't go coming back to it; with `blank`,
  /// with no words too, as Draft comment asks.
  final void Function(BoxSendVia via, {bool blank}) send;

  /// Whether it holds words or images.
  final bool written;

  /// Where it keeps its words.
  final BoxWords words;
}

/// Where a box reads what you write in it: by default with every chat's, in
/// [composerDraftsProvider], by the key its place is known by; an ask's too,
/// which starts from its own words.
abstract interface class BoxWords {
  /// What it holds now.
  String read(WidgetRef ref);

  /// Keeps [text] as what you wrote.
  void write(WidgetRef ref, String text);

  /// What it holds, as it changes from elsewhere.
  ProviderListenable<String> get kept;
}

/// Whether the box known by [draft] holds words or images, as it stands
/// ([BoxTools.written]).
bool boxHolds(WidgetRef ref, Object draft) => holdsWords(ref.read, draft);

/// [boxHolds], as anything that reads a provider asks it, a notifier's [read]
/// too.
bool holdsWords(
  T Function<T>(ProviderListenable<T> provider) read,
  Object draft,
) {
  final words = read(composerDraftsProvider)[draft] ?? '';
  return withoutImageMarks(words).trim().isNotEmpty ||
      read(composerImagesProvider.notifier).waiting(draft, words).isNotEmpty;
}

/// What a box known by [key] holds, among the chats' composers' drafts: what
/// you wrote there, or, until you do, the words of the app's own it starts
/// [from], as Post's summary does from the one drafted.
class DraftWords implements BoxWords {
  const DraftWords(this.key, {this.from = ''});

  final Object? key;
  final String from;

  @override
  String read(WidgetRef ref) => ref.read(composerDraftsProvider)[key] ?? from;

  @override
  void write(WidgetRef ref, String text) =>
      ref.read(composerDraftsProvider.notifier).write(key, text, from: from);

  @override
  ProviderListenable<String> get kept =>
      composerDraftsProvider.select((all) => all[key] ?? from);
}

/// A message box, [child], where its place gives it less room than its
/// lines take, as a window shortened or a phone's sheet over its keyboard
/// does: it grows a line at a time as it does anywhere, up to as many as
/// that room holds once the rest of the box is measured, the images
/// waiting over its words among it, and what you write scrolls inside it
/// past them, the line you write whole at its foot, as every box's does
/// (L122; [BoxLook.linesFitIn]). Given fewer, it glides to them as it does
/// to any change of its lines, cut at the room's foot meanwhile. Where the
/// room holds its lines, it is as tall as they are, never as the room. At a
/// [GiveWay]'s foot, as a thread's box is, what stands over that foot has
/// its room first, so that a thread's Resolve stays in sight, while the box
/// holds a line ([FootRoom]; L647); and so has what stands beside it in
/// its room, [leaves] tall, as the rows under Ask an agent's box.
///
/// In a scroll, the box you write in stays whole in sight (L647), its room no
/// taller than the scroll's view: as its room or its lines change, as when
/// the phone turns or its keyboard goes, and as its caret asks to be seen.
/// Once you scroll it out of sight, or press in it where its view cuts it,
/// it stays where it is, and its caret is shown as in any field, so that
/// nothing moves under what you read or your pointer. The keyboard coming up
/// for it, or words you write out of sight, bring it back whole.
///
/// It's read as it's laid out, in the same frame as the box in it, as a
/// box's place is ([BoxPlace]).
class BoxInRoom extends StatefulWidget {
  const BoxInRoom({super.key, this.leaves = 0, required this.child});

  /// How much of its room it leaves to what stands beside it, while it holds
  /// a line.
  final double leaves;

  final Widget child;

  @override
  State<BoxInRoom> createState() => _BoxInRoomState();
}

/// Tells its room what you scroll, and that the keyboard comes up.
class _BoxInRoomState extends State<BoxInRoom> with WidgetsBindingObserver {
  ScrollPosition? _scroll;
  var _keyboard = 0.0;

  _RenderBoxRoom? get _room => context.findRenderObject() as _RenderBoxRoom?;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _keyboard = View.of(context).viewInsets.bottom;
    final scroll = Scrollable.maybeOf(context, axis: Axis.vertical)?.position;
    if (scroll == _scroll) return;
    _scroll?.removeListener(_scrolled);
    _scroll = scroll?..addListener(_scrolled);
  }

  @override
  void dispose() {
    _scroll?.removeListener(_scrolled);
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  void _scrolled() => _room?.scrolled();

  @override
  void didChangeMetrics() {
    final was = _keyboard;
    _keyboard = View.of(context).viewInsets.bottom;
    if (was == 0 && _keyboard > 0) _room?.keyboardComes();
  }

  @override
  Widget build(BuildContext context) =>
      _BoxRoom(leaves: widget.leaves, scroll: _scroll, child: widget.child);
}

class _BoxRoom extends SingleChildRenderObjectWidget {
  const _BoxRoom({
    required this.leaves,
    required this.scroll,
    required Widget super.child,
  });

  final double leaves;
  final ScrollPosition? scroll;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBoxRoom(leaves, scroll);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderBoxRoom)
        ..leaves = leaves
        ..scroll = scroll;
}

/// The room a message box stands in, which hears of the box in it as it's
/// laid out, and tells the nearest [BoxRoomsShort] whether it holds it.
mixin _RoomOfBox on RenderBox {
  /// How tall the box in it may be at the most: null with no end.
  double? get room => null;

  /// The boxes in it, laid out again as its room changes.
  final boxes = <_RenderBoxFit>{};

  /// Whether its room holds less than the box's least, one of its lines
  /// with the rest of it, as its box last measured it.
  bool short = false;

  /// How tall its box is at the least, and stands, as it last measured it.
  double boxLeast = 0;
  double tall = 0;

  /// What it tells whether it is [short], the nearest.
  _RenderBoxRoomsShort? _watch;

  void _tell() => _watch?.tell(this, short: short);

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    for (var above = parent; above != null; above = above.parent) {
      if (above is _RenderBoxRoomsShort) {
        _watch = above;
        break;
      }
    }
  }

  @override
  void detach() {
    _watch?.tell(this, short: false);
    _watch = null;
    super.detach();
  }
}

/// A box that stands on the foot of the room it is given, as a chat's does
/// on its keyboard, as tall as it needs up to that room. Given less than its
/// least, one of its lines with the rest of it, it keeps that, standing on
/// the room's foot, and its top goes out of sight: what stands over its words
/// goes before they do, and Send after them (phone.md; A418). Before any of
/// it does, the room its place keeps under it gives way ([under]).
///
/// It [leaves] that much of its room to what stands over it, as the last line
/// of the thread you answer: its own lines give way to it, down to one, and
/// short of room for both, it says it's short ([BoxRoomsShort]; A649).
class BoxAtFoot extends SingleChildRenderObjectWidget {
  const BoxAtFoot({
    super.key,
    this.under = 0,
    this.leaves = 0,
    required Widget super.child,
  });

  /// How tall the room its place keeps under it is.
  final double under;

  /// How much of its room it leaves to what stands over it.
  final double leaves;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBoxAtFoot(under, leaves);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderBoxAtFoot)
        ..under = under
        ..leaves = leaves;
}

class _RenderBoxAtFoot extends RenderLeastHeight with _RoomOfBox {
  _RenderBoxAtFoot(double under, double leaves)
    : super(0, alignment: Alignment.bottomCenter, under: under, leaves: leaves);

  /// The box's least, with the room round the box in it.
  @override
  double get measured =>
      boxes.isEmpty ? 0 : boxLeast + child!.size.height - tall;

  @override
  void performLayout() {
    super.performLayout();
    short = constraints.maxHeight + precisionErrorTolerance < least + leaves;
    _tell();
  }
}

class _RenderBoxRoom extends RenderProxyBox with FootRoom, _RoomOfBox {
  _RenderBoxRoom(this._leaves, this.scroll);

  /// The scroll it's in, up and down.
  ScrollPosition? scroll;

  double _leaves;
  set leaves(double value) {
    if (value == _leaves) return;
    _leaves = value;
    markNeedsLayout();
  }

  @override
  double? room;

  /// The room and the size it was last laid out in and at.
  ({double most, Size size})? _stood;

  /// Whether it's to be shown once the frame ends.
  var _shows = false;

  /// Whether it's kept whole in sight: until you scroll it out of it, or
  /// press in it cut.
  var _kept = true;

  /// Whether a pointer is down in it.
  var _pressed = false;

  /// Whether it's being shown whole, by its own scroll.
  var _showing = false;

  /// Its field's words, as its caret last asked to be seen, or as you
  /// pressed in it.
  String? _words;

  final _clip = LayerHandle<ClipRectLayer>();

  @override
  void performLayout() {
    final most = constraints.maxHeight;
    // What stands over it, and beside it, stays in sight while its box holds
    // a line (L647).
    final now = most.isFinite ? math.max(0.0, most - overFoot - _leaves) : null;
    if (now != room) {
      room = now;
      invokeLayoutCallback<BoxConstraints>((_) {
        for (final box in boxes) {
          box.markNeedsLayout();
        }
      });
    }
    final child = this.child;
    if (child == null) {
      size = constraints.smallest;
      return;
    }
    child.layout(
      constraints.copyWith(minHeight: 0, maxHeight: double.infinity),
      parentUsesSize: true,
    );
    size = constraints.constrain(
      now == null
          ? child.size
          : Size(
              child.size.width,
              math.min(child.size.height, math.max(now, boxLeast)),
            ),
    );
    _tell();
    final stands = (most: most, size: size);
    if (_stood != null && _stood != stands) _showAfterFrame();
    _stood = stands;
  }

  /// The field in it that has the cursor.
  EditableTextState? get _field {
    final focused = FocusManager.instance.primaryFocus?.context;
    if (focused == null || !focused.mounted) return null;
    RenderObject? at = focused.findRenderObject();
    while (at != null && at != this) {
      at = at.parent;
    }
    return at == null
        ? null
        : focused.findAncestorStateOfType<EditableTextState>();
  }

  /// Whether [rect] of it stands whole in its scroll's view, as far as it's
  /// scrolled now; so it does in none.
  bool _inSight(Rect rect) {
    var viewport = RenderAbstractViewport.maybeOf(this);
    while (viewport is RenderViewportBase && viewport.axis == Axis.horizontal) {
      viewport = RenderAbstractViewport.maybeOf(viewport.parent);
    }
    final scroll = this.scroll;
    if (viewport == null || scroll == null || !scroll.hasPixels) return true;
    double to(double edge) =>
        viewport!.getOffsetToReveal(this, edge, rect: rect).offset;
    return to(1) <= scroll.pixels + precisionErrorTolerance &&
        scroll.pixels <= to(0) + precisionErrorTolerance;
  }

  /// Its scroll moved: by anything but itself, it's kept where it still
  /// stands whole.
  void scrolled() {
    if (!_showing && hasSize) _kept = _inSight(Offset.zero & size);
  }

  /// The keyboard comes up: for the box with the cursor, which you write in.
  void keyboardComes() {
    if (_field != null) _kept = true;
  }

  @override
  void handleEvent(PointerEvent event, covariant BoxHitTestEntry entry) {
    if (event is PointerUpEvent || event is PointerCancelEvent) {
      _pressed = false;
    }
    if (event is! PointerDownEvent) return;
    _pressed = true;
    _kept = _inSight(Offset.zero & size);
    _words = _field?.textEditingValue.text;
  }

  void _showAfterFrame() {
    if (_shows || room == null) return;
    _shows = true;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      _shows = false;
      if (attached && _kept && _field != null) _showWhole();
    });
  }

  void _showWhole() {
    _kept = true;
    _showing = true;
    super.showOnScreen(rect: Offset.zero & size);
    _showing = false;
  }

  /// Whether the line [field]'s caret is on stands in sight, with no room
  /// asked for round it.
  bool _caretInSight(EditableTextState field) {
    final editable = field.renderEditable;
    return _inSight(
      MatrixUtils.transformRect(
        editable.getTransformTo(this),
        editable.getLocalRectForCaret(field.textEditingValue.selection.extent),
      ),
    );
  }

  /// Shows it whole, whatever in it asks, while it's kept so, as its field's
  /// caret does with room round it that can go past the box, and as you write
  /// in it out of sight. Else, and under a pointer that selects, a caret in
  /// sight moves nothing, and what else asks is shown as it asks.
  @override
  void showOnScreen({
    RenderObject? descendant,
    Rect? rect,
    Duration duration = Duration.zero,
    Curve curve = Curves.ease,
  }) {
    if (room != null) {
      final field = _field;
      final words = field?.textEditingValue.text;
      final wrote = _words != null && words != null && words != _words;
      _words = words;
      final still =
          field != null &&
          descendant == field.renderEditable &&
          _caretInSight(field);
      if (_kept && !_pressed || wrote && !still) return _showWhole();
      if (still) return;
    }
    super.showOnScreen(
      descendant: descendant,
      rect: rect,
      duration: duration,
      curve: curve,
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    final child = this.child;
    if (child == null) return;
    if (child.size.height <= size.height) {
      _clip.layer = null;
      context.paintChild(child, offset);
      return;
    }
    _clip.layer = context.pushClipRect(
      needsCompositing,
      offset,
      Offset.zero & size,
      super.paint,
      oldLayer: _clip.layer,
    );
  }

  @override
  void dispose() {
    _clip.layer = null;
    super.dispose();
  }
}

/// Tells [onShort] whether a box in [child] stands in a room that holds
/// less than its least, one of its lines with the rest of it ([BoxInRoom]),
/// as a phone's sheet turned sideways over its keyboard can: told once the
/// frame that measured it ends, and again only as that changes.
class BoxRoomsShort extends SingleChildRenderObjectWidget {
  const BoxRoomsShort({
    super.key,
    required this.onShort,
    required Widget super.child,
  });

  final ValueChanged<bool> onShort;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderBoxRoomsShort(onShort);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderBoxRoomsShort).onShort = onShort;
}

class _RenderBoxRoomsShort extends RenderProxyBox {
  _RenderBoxRoomsShort(this.onShort);

  ValueChanged<bool> onShort;

  /// The rooms in it that are short.
  final _short = <_RoomOfBox>{};

  /// Whether it last told that one was, or will.
  var _told = false;

  /// Takes whether [room] is [short], and tells [onShort] as that changes
  /// for the rooms in it, once the frame ends.
  void tell(_RoomOfBox room, {required bool short}) {
    if (short) {
      _short.add(room);
    } else {
      _short.remove(room);
    }
    final now = _short.isNotEmpty;
    if (now == _told) return;
    _told = now;
    SchedulerBinding.instance.addPostFrameCallback((_) {
      if (attached && _told == now) onShort(now);
    });
  }
}

/// The one box a message is written in, everywhere one is (A70; the owner,
/// 2026-11-12: "All message boxes in this app should use the same
/// component and have the same possibilities"): a chat's composer, a
/// thread's reply on a page's card or a decision, a new note on a page, a
/// decision's note and answer, a question on a block of a chat's state,
/// each in its place's [look]. What you write keeps as you go elsewhere
/// ([words]), styled as you type ([ComposerText]), and grows the box a line
/// at a time up to its look's lines, then scrolls inside it, the caret's
/// line whole at its foot; its free edge glides there, the words still
/// against the edge that stays ([growsUp]). On the desktop, Enter sends and
/// Shift+Enter starts a new line; on the phone, the keyboard's Enter starts
/// a new line; Ctrl+Enter sends on both (chat.md, *Enter sends on the
/// desktop, Shift+Enter writes*). On the phone, Send puts the keyboard away
/// once what you wrote goes (phone.md, *Send puts the keyboard away*; L129).
///
/// Where its place takes images ([takesImages]), they wait over what you write as chips,
/// each its picture, its number and × to drop it (the shell page's chat
/// drawing, A66), and where you put them in the words as a marker with the
/// same number: Ctrl+V pastes the clipboard's, with no legend to say so,
/// the clip picks image files, and the phone's keyboard inserts its own,
/// each where you write. The numbers follow the markers' order in the
/// words; × takes the marker away, and deleting the marker drops the image.
/// A draft from another device that takes the words leaves their images
/// waiting, loose, after the words, until your × drops one. Send takes them
/// with your words, each marker its token, or alone, and Up brings back
/// those of what you queued with its words, each where its token stood.
/// They come and go at once, but in a box of one row, as a note's, where
/// their row opens in over the words and folds away (L114). Where it
/// doesn't, there is no clip, and an image pasted does nothing. Where it does
/// but takes none now ([noImages]), one pasted, dropped or inserted stays
/// out, why said under the box, and those that wait in it stay.
///
/// What you sent that comes back says why under the box, in the server's
/// words, `Not sent · The chat is archived.`, or as its place calls it
/// ([notSentLabel]), until you send from it again or clear it (A228, A499):
/// the box's own line, so that no place can forget it, the same whether its
/// send was refused or its place says so
/// ([ComposerDrafts.notSent]). In a room that leaves little, the box gives
/// way to it, as to a keyboard: what you write scrolls inside it then.
class MessageBox extends HookConsumerWidget {
  const MessageBox({
    super.key,
    required KeptBox? draft,
    required this.hint,
    this.shortHint,
    this.label,
    this.look = BoxLook.chat,
    this.words,
    this.onSend,
    this.onCtrlEnter,
    this.onEnter,
    this.notSentLabel = 'Not sent',
    this.takesImages = true,
    this.noImages,
    this.takesArea = false,
    this.clip = true,
    this.pick,
    this.onRefused,
    this.chips = true,
    this.send = BoxSend.always,
    this.lead,
    this.ground,
    this.floats = false,
    this.growsUp = true,
    this.focus,
    this.ready,
    this.interrupt,
    this.queued,
    this.pullsFrom,
    this.onStage,
    this.onBringBack,
    this.beside,
    this.over,
    this.tools,
    this.autofocus = false,
    this.typeIn,
    this.enterSends = true,
    this.still = false,
    this.cursor,
    this.lists,
    this.onEdited,
    this.foot,
    this.footAtRest = false,
    this.footGone = false,
    this.above,
    this.below,
    this.preview,
  }) : box = draft;

  /// Its place, which keeps what you've begun in it (A533): its images, and
  /// its words unless [words] keeps them.
  final KeptBox? box;

  /// What its place is known by among the boxes' words.
  Object? get draft => box?.known;

  /// What the empty field says.
  final String hint;

  /// What it says instead where [hint] has no room on its one line, whole
  /// ([WholeOrElse]); none to cut [hint] short there.
  final String? shortHint;

  /// What screen readers hear the field is for, where its [hint] doesn't say
  /// it.
  final String? label;

  final BoxLook look;

  /// How far what [context] draws, inside a box, stands under the box's top
  /// edge, as laid out now: what a menu from it reaches past to stand over
  /// the box, as the ◎'s does (design page 96's `.glmenu`); null outside
  /// a box.
  static double? underTopOf(BuildContext context) {
    final box = context.findAncestorRenderObjectOfType<_RenderBoxFit>();
    final drawn = context.findRenderObject();
    if (box == null || drawn is! RenderBox || !drawn.hasSize) return null;
    return drawn.localToGlobal(Offset.zero, ancestor: box).dy;
  }

  /// Where what you write keeps: [DraftWords] of [draft] when null.
  final BoxWords? words;

  /// Sends what you wrote, with the images waiting, which leave the box at
  /// once and come back if sending fails, so nothing you wrote is lost:
  /// null where its place gives what it holds itself ([onEnter]). Each pick
  /// goes as you'd type it, `$test` (A175), and with it its chip, where
  /// the agent the words are for lists it, which the server writes in the
  /// agent's own form; one it doesn't list goes as its words alone.
  final Future<void> Function(
    String text,
    List<YourImage> images,
    List<MessageChip> chips,
  )?
  onSend;

  /// What Ctrl+Enter sends what you wrote through, where Enter and [onSend] keep
  /// it for later, as an issue's box on Comment, which posts it at once (A804);
  /// [onSend] for null.
  final BoxSendVia? onCtrlEnter;

  /// What Enter, Ctrl+Enter and Send do where its place gives what it holds
  /// itself, as a decision's buttons do, with no [onSend]; null while there
  /// is nothing to give, when they do nothing, a new line included.
  final VoidCallback? onEnter;

  /// What it calls what came back to it, before why it didn't go: `Not
  /// sent`, or `Not saved` for an edit of words sent already.
  final String notSentLabel;

  /// What says that what you gave didn't go, for [why], as every box says
  /// it under itself, and what has no box, as a check's card, under its
  /// foot.
  static String notSentWords(String why, {String label = 'Not sent'}) =>
      '$label · $why';

  /// Whether its place takes images (A66; S84 for a thread's).
  final bool takesImages;

  /// Why it takes no image now, where its place takes them ([takesImages]),
  /// as a review's box on Comment, whose words go to GitHub alone (L735);
  /// null while it takes them.
  final String? noImages;

  /// Whether what's dropped anywhere on its place goes in it too, as on a
  /// chat ([DropArea]): what's dropped on it does wherever it takes images
  /// (A541).
  final bool takesArea;

  /// Whether it shows its own clip, where it takes images. A place that
  /// puts its clip elsewhere, as the note dialog's foot does (design page
  /// 20), asks it to pick with [pick].
  final bool clip;

  /// An ask to pick image files into it, as its own clip does, from a clip
  /// its place puts elsewhere ([clip]): each new one opens the picker, the
  /// one it's built with none.
  final Object? pick;

  /// Why its last [pick] attached nothing, for that clip to say
  /// ([AttachButton]), and null as you write.
  final ValueChanged<String?>? onRefused;

  /// Whether the images waiting show as chips over its words; a note at
  /// rest shows them under them, as a message does (L114).
  final bool chips;

  /// When it shows Send.
  final BoxSend send;

  /// What leads its words in a thread's row, as a decision's pin.
  final Widget? lead;

  /// Its ground, the well's when null.
  final Color? ground;

  /// Whether it floats over what's under it, with the shadow of what
  /// floats (`--shadow-2`), as the chat's box slid up over its agent's
  /// terminal (`.composer.up`).
  final bool floats;

  /// Whether it grows upward, its foot standing where it is, as at a
  /// chat's or a decision's foot, or downward, its top standing, as in a
  /// card.
  final bool growsUp;

  /// Its field's focus, which its place asks for the keys with; its own
  /// when null.
  final FocusNode? focus;

  /// Whether what you wrote can go now. When it can't, it stays.
  final bool Function()? ready;

  /// Presses the stop key of the agent it writes to, for Ctrl+Enter with
  /// nothing written while something you sent waits ([Composer.interrupt]).
  final Future<void> Function()? interrupt;

  /// Whether anything you sent waits in the agent's queue
  /// ([Composer.queued]).
  final bool Function()? queued;

  /// Whose queued words Up takes back into the box, with nothing written
  /// ([Composer.pullsFrom]).
  final QueuedIn? pullsFrom;

  /// Stages what you wrote, for a right-click on Send, a long press on it on
  /// the phone, or Ctrl+S, while it holds words or an image
  /// ([Composer.stage]); its words then leave the box downward, as the staged
  /// tab rises (design page 22; motion.md). Null where nothing stages.
  final VoidCallback? onStage;

  /// Brings the newest staged message back, for Ctrl+S in an empty box
  /// ([Composer.bringBack]); brought back, its words rise into the box.
  final VoidCallback? onBringBack;

  /// What sits before Send: in the chat's row, and in a thread's after
  /// its words, as a GitHub thread's switch (page 88's `.gsw`; A339).
  final Widget? beside;

  /// What stands over the chat's words, under the box's edge, opening in
  /// and folding away there (motion.md), as Pause all's line does, and the
  /// strip of the chat's goal or loop (design page 96, rule 3). Open, it
  /// draws whole, past its edges where it reaches out to the box's. In a
  /// box of one row it stands over the words the same way, as the agent,
  /// model and time over an answer Send feedback quotes (design page 77's
  /// `.fb-quote`; A403).
  final Widget? over;

  /// What stands after the clip in the chat's row, as the ◎ that sets a
  /// goal or a loop, and its chip (design page 96, rules 1 and 2).
  final Widget? tools;

  final bool autofocus;

  /// An ask to put you in the field ([Composer.typeIn]).
  final KeysAsk? typeIn;

  /// Whether Enter alone gives what it holds, on the desktop. Where it
  /// doesn't, as in a note, Enter starts a new line there too, and Ctrl+Enter
  /// alone gives it.
  final bool enterSends;

  /// Whether it takes no words, as what it holds is on its way from a place
  /// that goes with it, and would keep nothing you'd add (A613).
  final bool still;

  /// The pointer's look over its words; the text's when null.
  final MouseCursor? cursor;

  /// What its `$`, `/` and `#` list, and for whom (A175; shortcuts.md,
  /// *Whose lists*): by where it is when null ([listsHere]; L640), so that
  /// a box has them with nothing said. A place says so where another reads
  /// its words, as a sheet that asks whom to send them to, or
  /// [BoxLists.none], with why, where no agent does. While its words start
  /// with a command the agent's terminal keeps,
  /// typed whole, Enter and Send send nothing, Send faded; /model and
  /// /effort open the agent's card instead, and the box empties.
  final BoxLists? lists;

  /// What stands under its words, inside its edge, in a box of one row,
  /// built with what the box lends it ([BoxTools]): a review's card's tools
  /// and buttons (review.md, *Round 6*'s *A note's card*). It opens in once
  /// you're in the box, its caret or what it holds, and folds away as you
  /// leave it empty (motion.md), unless [footAtRest]. While it shows, the
  /// clip is the one it holds, the box's own giving way.
  final Widget Function(BoxTools tools)? foot;

  /// Whether [foot] stands while you're not in the box, as a new note's
  /// card's does.
  final bool footAtRest;

  /// Whether [foot] is put away, wherever the caret is: it folds as that
  /// comes, and opens in as it ends (motion.md).
  final bool footGone;

  /// The fields that stand over it and under it in one box, as an ask's and
  /// the line after its notes (A675): Up from its first line goes on to the
  /// one [above], and Down from its last to the one [below]. None for null.
  final FocusNode? above;
  final FocusNode? below;

  /// What stands in its words' place while you see them as they'll be
  /// drawn, Preview's (review.md, *A note's card*); the field keeps your
  /// words and their images, out of sight, meanwhile.
  final Widget? preview;

  /// Each edit you make in it, as you make it: a key, a paste, a cut, a
  /// pick from its list, an image you paste, pick or a phone's keyboard
  /// inserts, or one × drops. Never what the app writes in it: words it
  /// puts back or restores, a draft from elsewhere, or the box emptied as
  /// what you wrote goes (A206's ruling, where a new chat's row reads when
  /// you last wrote in it).
  final VoidCallback? onEdited;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final words = this.words ?? DraftWords(draft);
    // Each mention and each pick is a chip in the field, and written out
    // wherever its words go from it: to its place, the agent, the
    // clipboard and Search (A85, A175).
    final mentions = ref.read(mentionMarksProvider);
    final said = this.lists ?? listsHere(context, ref);
    final lists = identical(said, BoxLists.none) ? null : said;
    final listsFor = lists?.agent;
    final shortcuts = listsFor == null
        ? null
        : ref.watch(shortcutsProvider(listsFor));
    // The names a chat is written out by are its own whoever the words
    // are for; a pick comes back as its chip as the agent lists it. Only
    // words that come into the field are marked with its lists, since a
    // name marked is one you picked from then on: one you type out whole
    // stays your words.
    String marked(String text, {bool comes = true}) => mentions.markedIn(
      text,
      ref.read(mentionTargetsProvider(null)),
      lists: comes ? shortcuts?.value : null,
    );
    final controller = useComposerText(
      text: () => marked(words.read(ref)),
      mentions: mentions,
    );
    final images = ref.read(composerImagesProvider.notifier);
    // The images whose marks the words hold, in their order there, then
    // the loose ones.
    ref.watch(composerImagesProvider.select((all) => all[draft]));
    useListenableSelector(controller, () => _marksIn(controller.text));
    final waiting = images.waiting(draft, controller.text);
    final typing = useListenableSelector(
      controller,
      () => controller.text.isNotEmpty,
    );
    final ownFocus = useFocusNode();
    final focus = this.focus ?? ownFocus;
    useKeysBox(ref, draft: draft, focus: focus, words: controller);
    // Whether [text] in it leaves anything waiting to go: words, or an
    // image.
    bool holds(String text) =>
        withoutImageMarks(text).trim().isNotEmpty ||
        images.waiting(draft, text).isNotEmpty;
    bool written() => holds(controller.text);
    // Why what came back to it didn't go goes with what came back: as you
    // clear it, as it does as you send from it again.
    final whys = ref.read(composerNotSentProvider.notifier);
    final why = ref.watch(composerNotSentProvider.select((all) => all[draft]));
    final held = useRef(false);
    void clears() {
      final had = held.value;
      held.value = written();
      if (had && !held.value) whys.sent(draft);
    }

    // Why the clip's last press attached nothing, by the box it was in,
    // until you press it again or write.
    final refused = useState<({Object? box, String why})?>(null);
    void refuse(String? why) {
      refused.value = why == null ? null : (box: draft, why: why);
      onRefused?.call(why);
    }

    // [count] images that came while it takes none ([noImages]) stay out,
    // [why] said.
    void keepOut(String why, {int count = 1}) =>
        refuse(notAttached(FormatException(why), count: count));

    // What was said of images on one side of its place is no word of the
    // other.
    useEffect(() {
      if (refused.value != null) refused.value = null;
      return null;
    }, [noImages]);

    // Your edits come here, and only yours: the field's own, and the box's
    // own Cut, Paste, picks and images, which the field doesn't see.
    void edited() {
      clears();
      refuse(null);
      onEdited?.call();
    }

    final picker = useBoxPicker(
      context,
      ref,
      controller,
      focus,
      lists: lists,
      edited: edited,
    );
    bool? listed(ShortcutChip pick, String before) =>
        chipListed(pick, lists, shortcuts, before);
    controller.listed = listed;
    controller.project = lists?.files?.project;
    // Whether a chip in it waits for its agent's lists to say if it goes as
    // its chip: Send waits with it, as for a note's chat to answer.
    bool waitsForLists() {
      final text = controller.text;
      for (var i = 0; i < text.length; i++) {
        if (mentions.chipOf(text.codeUnitAt(i)) case final ShortcutChip pick
            when listed(pick, text.substring(0, i)) == null) {
          return true;
        }
      }
      return false;
    }

    // The command the words start with, whole, that the agent's terminal
    // keeps (shortcuts/p2 A): Send sends nothing while it does, and the
    // agent's card opens for one the card does (n2).
    String? keeps() => lists?.commands ?? false
        ? keptCommandIn(mentions.writtenOut(controller.text), shortcuts?.value)
        : null;
    bool opensCard(String? kept) =>
        lists?.openCard != null &&
        cardCommandsOf(shortcuts?.value).contains(kept);
    final kept = useListenableSelector(controller, keeps);
    final cardOpens = opensCard(kept);
    final scroll = useMemoized(_FieldScroll.new);
    useEffect(() => scroll.dispose, [scroll]);
    final fit = useMemoized(_Words.new);
    // The field's menu, one for as long as the box stands: given another, the
    // field puts its handles up again, and in a sheet that builds the box
    // again, which gave it another, on every frame.
    final menuNow = useRef<EditableTextContextMenuBuilder?>(null);
    final fieldMenu = useCallback<EditableTextContextMenuBuilder>(
      (context, field) =>
          MenuFrom(place: field.context, child: menuNow.value!(context, field)),
      const [],
    );
    fit.onFewer = scroll.keepCaret;
    useKeysAsk(typeIn, focus);
    // Enter sends only from a desktop's keyboard (chat.md, *Enter sends on
    // the desktop, Shift+Enter writes*).
    final desktop = ref.watch(windowFrameProvider) != null;

    // What you write is its place's, and what comes back to the place, such
    // as a message that didn't go, comes into the field.
    // A mark of no image of the box's, or one again, as a copy and a paste
    // of its marker make, goes as it comes (A66). It's its place's words as
    // they stand by then, which can take none for a while, as an issue on its
    // way does.
    final wordsNow = useRef(words)..value = words;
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
            controller.value = withoutChips(value, stray);
            return;
          }
        }
        clears();
        // What its place keeps comes into the field with its chips' edges
        // ([chipsApart]): those alone are no write of yours.
        final words = wordsNow.value;
        if (chipsApartIn(marked(words.read(ref), comes: false)) ==
            controller.text) {
          return;
        }
        words.write(ref, mentions.writtenOut(controller.text));
      }

      held.value = holds(words.read(ref));
      controller.addListener(wrote);
      return () => controller.removeListener(wrote);
    }, [controller, draft]);
    // What comes back that the field holds already, but for its chips'
    // edges ([chipsApart]), leaves the field as it is.
    void comesIn(String text) {
      final field = chipsApartIn(marked(text));
      if (field == controller.text) return;
      controller.value = takenIn(controller.value, field, focus: focus);
    }

    ref.listen(words.kept, (_, text) {
      if (text != mentions.writtenOut(controller.text)) comesIn(text);
    });
    ref.listen(boxPicksComeProvider.select((all) => all[draft]), (_, _) {
      final text = words.read(ref);
      if (text == mentions.writtenOut(controller.text)) comesIn(text);
    });

    // Stage (design page 22, 1): what the box holds goes onto the chat's
    // staged list while it holds what can be sent, words or an image, the
    // box emptying and keeping its focus; Ctrl+S in an empty box brings the
    // newest back (page 22, 2).
    final onStage = this.onStage;

    // The box's words move as they're staged or brought back (page 22;
    // motion.md): down out of it, fading, as the tab rises, and up into it,
    // fading in, as they come back. A move from before it was built stays
    // still.
    final move = ref.watch(boxMovesProvider.select((all) => all[draft]));
    final motion = Motion.of(context);
    final moves = useAnimationController(
      duration: motion.medium,
      initialValue: 1,
    );
    moves.duration = motion.medium;
    final movedLast = useRef(move?.serial);
    useEffect(() {
      if (move != null && move.serial != movedLast.value) {
        movedLast.value = move.serial;
        moves.forward(from: 0);
      }
      return null;
    }, [move?.serial]);

    // What you typed goes as you typed it, since its spaces and line breaks
    // can be its Markdown (shell.md, *Formatted messages*), each image's
    // marker its token (A66); spaces alone don't go, and images go alone
    // without them. Whether it went.
    // On the phone, Send's [putAway] takes the keyboard down as it goes.
    // Through [via], another of its place's calls, as its foot's buttons
    // send ([BoxTools.send]), with no words too where it takes [blank].
    Future<bool> sendIt({
      bool putAway = false,
      BoxSendVia? via,
      bool blank = false,
    }) async {
      final onSend = via ?? this.onSend;
      if (onSend == null ||
          (!blank && !written()) ||
          !(ready?.call() ?? true) ||
          waitsForLists()) {
        return false;
      }
      // /model and /effort typed whole open the agent's card, which does
      // what they do, and the box empties as a sent message's does; another
      // command the agent's terminal keeps sends nothing (n2).
      // It goes by the words as they stand, drawn yet or not (L699).
      final kept = keeps();
      if (kept != null) {
        if (!opensCard(kept)) return false;
        lists!.openCard!();
        controller.clear();
        return true;
      }
      final drafts = ref.read(composerDraftsProvider.notifier);
      // The place the message is from, whichever is open when it fails.
      final from = draft;
      final taken = images.take(
        from,
        mentions.writtenOut(controller.text, picks: false),
      );
      final going = taken.images;
      final (:text, :chips) = mentions.chipsOut(
        taken.text,
        listed: (pick, before) => listed(pick, before) ?? false,
      );
      final at = ref.read(clockProvider).now();
      drafts.sent(from);
      // What it said of an image that stayed out was said before this.
      if (noImages != null) refused.value = null;
      controller.clear();
      if (putAway) focus.unfocus();
      try {
        await onSend(text, going, chips);
        return true;
      } catch (error, stack) {
        drafts.restore(from, text, images: going, at: at);
        drafts.notSent(from, whyNotSent(error));
        if (error is Refused) return false;
        reportError(error, stack, 'while sending a message');
        return false;
      }
    }

    // Enter, and Send: what you wrote goes, or its place gives what it
    // holds.
    void give() => onSend == null ? onEnter?.call() : unawaited(sendIt());

    // Send: as Enter, and on the phone the keyboard goes once it sends.
    void sendPressed() =>
        onSend == null ? onEnter?.call() : unawaited(sendIt(putAway: !desktop));

    // Ctrl+Enter: what you wrote goes, to wait for the agent's next step
    // while it works; with nothing written, the stop key, if anything you
    // sent waits in its queue, so that the agent takes it as its next turn.
    Future<void> ctrlEnter() async {
      if (onSend == null) {
        onEnter?.call();
      } else if (written()) {
        await sendIt(via: onCtrlEnter);
      } else if (queued?.call() ?? false) {
        await interrupt?.call();
      }
    }

    // The images that come in wait in the box they came to, whichever is
    // open once they are read, their markers where you write, in place of
    // what you selected, or after the words when the box is gone, a space
    // between them and a word there, and one after the last, the caret past
    // it, as after a pick ([putIn]).
    void put(Object? to, List<String> marks) {
      if (marks.isEmpty) return;
      // Words among them, as a link's, stand apart too ([wordsApart]).
      if (!context.mounted || to != draft) {
        final had = ref.read(composerDraftsProvider)[to] ?? '';
        final came = chipsSpaced(
          putIn(
            TextEditingValue(text: had),
            TextRange.collapsed(had.length),
            wordsApart(had, marks),
          ),
          mentions,
        );
        ref
            .read(composerDraftsProvider.notifier)
            .write(to, mentions.writtenOut(came.text));
        return;
      }
      final value = controller.value;
      final at = whereYouWrite(value);
      controller.value = putIn(
        value,
        at,
        wordsApart(at.textBefore(value.text), marks),
      );
      edited();
    }

    List<String> marksOf(Object? to, List<YourImage> came) => [
      for (final image in images.mark(to, came)) image.mark,
    ];
    void place(Object? to, List<YourImage> came) => put(to, marksOf(to, came));

    // The pictures that came for [to] wait in it, and why any of them can't
    // is said by the clip, as they come and not once they're sent.
    void came(Object? to, CameImages all) {
      place(to, all.images);
      final refused = all.refused;
      if (refused.isEmpty || !context.mounted || to != draft) return;
      refuse(notAttached(refused.first, count: refused.length));
    }

    // An image's ×: its marker leaves the words, with the space beside it
    // that would be left doubled, or alone at its line's start, and the
    // image with it ([chipTaken]); a loose one leaves.
    void drop(MarkedImage image) {
      images.drop(draft, image);
      edited();
      final value = controller.value;
      final at = value.text.indexOf(image.mark);
      if (at < 0) return;
      controller.value = chipTaken(value, at);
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
              mentions.writtenOut(selection.textInside(value.text)),
            ),
          ),
        ),
      );
      if (!cut || still) return;
      controller.value = TextEditingValue(
        text:
            selection.textBefore(value.text) + selection.textAfter(value.text),
        selection: TextSelection.collapsed(offset: selection.start),
      );
      edited();
    }

    // Pasted back here, the tokens Copy or Cut put on the clipboard from
    // this box become the markers of their images again, those whose
    // markers aren't in the words, and in any box a mention written out its
    // chip; else the field pastes the text as it is. Whether it pasted.
    Future<bool> pasteTokens() async {
      if (still) return true;
      final to = draft;
      final pasted = (await Clipboard.getData(Clipboard.kTextPlain))?.text;
      if (pasted == null || !context.mounted || to != draft) return false;
      final value = controller.value;
      final at = whereYouWrite(value);
      // The words as they will stand around what it pastes: a marker in
      // what it replaces leaves them, its image free to come back.
      final back = marked(
        images.unclip(
          to,
          at.textBefore(value.text) + at.textAfter(value.text),
          pasted,
        ),
      );
      if (back == pasted) return false;
      controller.value = putIn(value, at, back);
      edited();
      return true;
    }

    // The clipboard's pictures; with none, or one it can't give, the
    // field pastes the clipboard's text, with the images' tokens it copied
    // from here as their markers again.
    Future<bool> pasteImage() async {
      final to = draft;
      final CameImages pasted;
      try {
        pasted = await ref
            .read(imageSourcesProvider)
            .pasted(ref.read(clockProvider).now());
      } catch (error, stack) {
        reportError(error, stack, 'while pasting an image');
        return false;
      }
      final many = pasted.images.length + pasted.refused.length;
      if (many == 0) return pasteTokens();
      if (noImages case final why?) {
        if (context.mounted && to == draft) keepOut(why, count: many);
        return true;
      }
      came(to, pasted);
      return true;
    }

    // The clip's files, by their own names; what keeps them from coming is
    // said by the clip.
    Future<void> pickImages() async {
      final to = draft;
      try {
        came(to, await ref.read(imageSourcesProvider).picked());
      } catch (error, stack) {
        reportError(error, stack, 'while picking images');
        if (context.mounted && to == draft) refuse(notAttached(error));
      }
    }

    void attach() {
      refuse(null);
      unawaited(pickImages());
    }

    // What you dropped here, in its order (A541): each picture its marker,
    // any other file its path's chip, and an address that gives no picture
    // its words. What can't be read is said as the clip's is. All of it is
    // read before any of it is marked: a marker goes in the box and in its
    // words in one step, so that a message sent meanwhile takes neither.
    Future<void> dropped(List<String> what) async {
      final to = draft;
      final sources = ref.read(imageSourcesProvider);
      final wsl = ref.read(wslProvider);
      final distro = ref.read(wslDistroProvider);
      refuse(null);
      focus.requestFocus();
      final came = <List<String> Function()>[];
      final failures = <Object>[];
      for (final each in what) {
        try {
          final picture = await sources.dropped(each);
          if (picture != null) {
            if (noImages case final why?) {
              failures.add(FormatException(why));
              continue;
            }
            came.add(() => marksOf(to, [picture]));
          } else if (isAddress(each)) {
            came.add(() => [each]);
          } else {
            final path = await pathForAgents(each, wsl: wsl, distro: distro);
            came.add(
              () => [mentions.markOf(ShortcutChip(ChipKind.file, path))],
            );
          }
        } catch (error, stack) {
          reportError(error, stack, 'while reading what was dropped');
          failures.add(error);
        }
      }
      put(to, [for (final marks in came) ...marks()]);
      if (failures.isNotEmpty && context.mounted && to == draft) {
        refuse(notAttached(failures.first, count: failures.length));
      }
    }

    // It takes what's dropped on it, and on its place where it's the one
    // box there ([takesArea]).
    final onDropped = useRef(dropped)..value = dropped;
    final own = useMemoized(DropPlace.new);
    final area = takesArea ? DropArea.boxOf(context) : null;
    useEffect(() {
      if (!takesImages) return null;
      void takes(List<String> what) => unawaited(onDropped.value(what));
      own.takes = takes;
      area?.takes = takes;
      return () {
        own.takes = null;
        if (area?.takes == takes) area?.takes = null;
      };
    }, [takesImages, own, area]);
    final drags = useMemoized(() => Listenable.merge([own.over, area?.over]), [
      own,
      area,
    ]);
    final draggedOver = useListenableSelector(
      drags,
      () => own.over.value || (area?.over.value ?? false),
    );

    // Whether the clipboard holds a picture for the box's menu to paste.
    Future<bool> pictureCopied() async {
      try {
        return await ref.read(imageSourcesProvider).holdsPicture();
      } catch (error, stack) {
        reportError(error, stack, 'while asking what the clipboard holds');
        return false;
      }
    }

    // Its Copy, Cut and Paste, a long press's on the phone, do as the keys
    // do: a copy carries the images' tokens, and a paste is the field's own
    // Ctrl+V, a picture's too ([PasteImageAction]).
    Widget menu(
      BuildContext context,
      EditableTextState field, {
      required bool picture,
    }) {
      void paste() {
        field.hideToolbar();
        Actions.invoke(
          focus.context!,
          const PasteTextIntent(SelectionChangedCause.toolbar),
        );
      }

      final own = field.contextMenuButtonItems;
      // Until the field knows whether there's text to paste, it has no items.
      final known = field.clipboardStatus.value != ClipboardStatus.unknown;
      final items = [
        for (final item
            in picture && known ? withPaste(own, onPaste: paste) : own)
          switch (item.type) {
            ContextMenuButtonType.copy ||
            ContextMenuButtonType.cut => item.copyWith(
              onPressed: () {
                clip(cut: item.type == ContextMenuButtonType.cut);
                field.hideToolbar();
              },
            ),
            ContextMenuButtonType.paste => item.copyWith(onPressed: paste),
            _ => item,
          },
      ];
      // Search for the words selected (L119): beside Copy on
      // the desktop, after the app's other items on the phone.
      String wordsIn(TextEditingValue value) => withoutImageMarks(
        mentions.writtenOut(value.selection.textInside(value.text)),
      );
      final selected = wordsIn(field.textEditingValue);
      void search() {
        field.hideToolbar();
        searchSelected(
          context,
          ref,
          wordsIn(controller.value),
          chat: ref.read(openChatProvider)?.id,
        );
      }

      if (ref.read(onPhoneProvider)) {
        return phoneFieldToolbar(
          context,
          field,
          ownMenuItems(
            items,
            last: [?searchItem(selected: selected, onSearch: search)],
          ),
        );
      }
      return AdaptiveTextSelectionToolbar.buttonItems(
        anchors: field.contextMenuAnchors,
        buttonItems: withSearch(items, selected: selected, onSearch: search),
      );
    }

    // Words copied offer Paste by themselves, with nothing to ask.
    menuNow.value = (context, field) =>
        takesImages &&
            noImages == null &&
            field.clipboardStatus.value != ClipboardStatus.pasteable
        ? _MenuOnceKnown(
            asks: pictureCopied,
            menu: (context, {required picture}) =>
                menu(context, field, picture: picture),
          )
        : menu(context, field, picture: false);
    // Its place's clip asks it to pick: each new ask once, never the one it
    // was built with.
    final picked = useRef(pick);
    useEffect(() {
      if (pick != null && !identical(pick, picked.value)) {
        picked.value = pick;
        unawaited(pickImages());
      }
      return null;
    }, [pick]);

    // An image the phone's keyboard inserts, named as a pasted one.
    Future<void> inserted(KeyboardInsertedContent content) async {
      final to = draft;
      final bytes = content.data;
      if (bytes == null || imageExtensionOf(bytes) == null) return;
      if (noImages case final why?) return keepOut(why);
      final name = pastedImageName(ref.read(clockProvider).now(), bytes);
      try {
        final image = await yourImageOf(bytes, name: name, named: false);
        place(to, [?image]);
      } on FormatException catch (why) {
        if (context.mounted && to == draft) refuse(notAttached(why));
      }
    }

    // Up on the desktop, with nothing written while something you sent from
    // this box waits in the agent's queue, pulls it back to edit (shell.md,
    // *Up takes the queue back*); else it moves the caret, as it does.
    KeyEventResult up(KeyEvent event) {
      final from = pullsFrom;
      if (event is! KeyDownEvent ||
          !desktop ||
          from == null ||
          controller.text.isNotEmpty ||
          !waitsIn(ref, from)) {
        return KeyEventResult.ignored;
      }
      unawaited(pullBackInto(ref, draft, from));
      return KeyEventResult.handled;
    }

    // Up from its first line and Down from its last go on to the field of the
    // same box there, [to], if any; else they move the caret, as they do.
    KeyEventResult goesOn(KeyEvent event, FocusNode? to, {required bool down}) {
      final keys = HardwareKeyboard.instance;
      if (to == null ||
          event is KeyUpEvent ||
          keys.isShiftPressed ||
          keys.isAltPressed ||
          keys.isControlPressed ||
          keys.isMetaPressed ||
          controller.value.composing.isValid) {
        return KeyEventResult.ignored;
      }
      return caretGoesOn(focus, to, down: down)
          ? KeyEventResult.handled
          : KeyEventResult.ignored;
    }

    final wordsStyle = TextStyle(
      fontSize: look.fontSize,
      fontWeight: FontWeight.w400,
      letterSpacing: 0,
      height: look.lineHeight ?? Fonts.height,
      leadingDistribution: TextLeadingDistribution.even,
      color: look.muted ? palette.ink3 : palette.ink,
    );
    final shortHint = this.shortHint;
    final hintStyle = wordsStyle.copyWith(
      color: look.muted ? palette.ink4 : palette.ink3,
    );
    // A hint longer than a thread's field is cut short on one line, but where
    // the phone's text is larger.
    final hintLines = look.rows || TextSize.larger(context) ? null : 1;
    final field = Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        // While the list @ opens shows, its keys are its own (A85).
        if (picker.key(event) case final taken?) return taken;
        if (event.logicalKey == LogicalKeyboardKey.arrowUp) {
          return switch (up(event)) {
            KeyEventResult.ignored => goesOn(event, above, down: false),
            final taken => taken,
          };
        }
        if (event.logicalKey == LogicalKeyboardKey.arrowDown) {
          return goesOn(event, below, down: true);
        }
        // Its key ([Keys.stage]), Ctrl+S or ⌘S on macOS, stages what you
        // wrote, and in an empty box brings the newest staged back (page 22,
        // 1 and 2).
        final stage = Keys.stage;
        if (onStage != null &&
            event.logicalKey == stage.trigger &&
            heldAsIn(stage) &&
            !controller.value.composing.isValid) {
          if (event is KeyUpEvent) return KeyEventResult.ignored;
          if (event is KeyDownEvent) {
            written() ? onStage() : onBringBack?.call();
          }
          return KeyEventResult.handled;
        }
        final enter =
            event.logicalKey == LogicalKeyboardKey.enter ||
            event.logicalKey == LogicalKeyboardKey.numpadEnter;
        final keys = HardwareKeyboard.instance;
        // Shift+Enter goes on to the field, which starts a new line with
        // it, and so does Enter alone on the phone, and where Enter doesn't
        // send.
        if (event is KeyUpEvent ||
            !enter ||
            keys.isShiftPressed ||
            ((!desktop || !enterSends) && !primaryHeld(keys)) ||
            // Enter that ends a word an input method is composing isn't a
            // send.
            controller.value.composing.isValid) {
          return KeyEventResult.ignored;
        }
        // Enter alone sends what you wrote, and with nothing written does
        // nothing, a new line included.
        if (primaryHeld(keys)) {
          unawaited(ctrlEnter());
        } else {
          give();
        }
        return KeyEventResult.handled;
      },
      // A touch on the field stays its own, in Send's touch too.
      child: TouchTarget.only(
        // Material's field asks for a Material over it; the box draws its
        // own ground.
        child: Material(
          type: MaterialType.transparency,
          child: Actions(
            actions: {
              // Every box pastes a mention written out as its chip, and one
              // that takes images an image too.
              PasteTextIntent: PasteImageAction(
                takesImages ? pasteImage : pasteTokens,
              ),
              CopySelectionTextIntent: ClipAction(clip),
            },
            child: _FieldRoom(
              words: fit,
              round: look.words.vertical,
              past: look.wordsWhole ? _caretRoom : 0,
              child: LabeledField(
                label: label ?? (typing ? hint : null),
                child: FieldDrag(
                  child: TextField(
                    textCapitalization: sentenceCapitalization,
                    controller: controller,
                    focusNode: focus,
                    readOnly: still,
                    autofocus: autofocus,
                    // A key, a paste or a cut of yours, never a write of the
                    // app's to the controller.
                    onChanged: (_) => edited(),
                    contextMenuBuilder: fieldMenu,
                    scrollController: scroll,
                    minLines: 1,
                    // As many as its room holds ([_FieldRoom]).
                    maxLines: null,
                    keyboardType: TextInputType.multiline,
                    textInputAction: TextInputAction.newline,
                    contentInsertionConfiguration: takesImages
                        ? ContentInsertionConfiguration(
                            onContentInserted: inserted,
                            allowedMimeTypes: keyboardImageTypes,
                          )
                        : null,
                    cursorColor: palette.ink,
                    cursorWidth: _caretWidth,
                    scrollPadding:
                        _caretInSight + EdgeInsets.only(bottom: look.foot),
                    // A selection paints the text it holds on each line, its
                    // line's end included, as a bubble's does, never on to the
                    // widest line or the box's edge: Flutter's own on the
                    // desktop paints a line out to the widest (L367).
                    selectionWidthStyle: BoxWidthStyle.tight,
                    cursorHeight: look.cursorHeight,
                    mouseCursor: cursor,
                    // Material's field starts from its own type, so the window's
                    // is set again in full.
                    style: wordsStyle,
                    // No label, so nothing floats as it takes the focus, and the
                    // hint goes as a page's placeholder does, at the first key.
                    decoration: InputDecoration(
                      isCollapsed: true,
                      contentPadding: look.words,
                      border: InputBorder.none,
                      floatingLabelBehavior: FloatingLabelBehavior.never,
                      hint: switch (shortHint) {
                        final short? => WholeOrElse(
                          between: false,
                          whole: Text(hint, maxLines: 1, style: hintStyle),
                          instead: Text(
                            short,
                            maxLines: hintLines,
                            // With no limit of lines, an … would cut it on
                            // its first, where its words can wrap.
                            overflow: hintLines == null
                                ? null
                                : TextOverflow.ellipsis,
                            style: hintStyle,
                          ),
                        ),
                        null => null,
                      },
                      hintText: shortHint == null ? hint : null,
                      hintMaxLines: hintLines,
                      hintStyle: hintStyle,
                      hintFadeDuration: Duration.zero,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    // Told apart from a key's step ([ComposerText.pressed]): a mouse puts the
    // caret as it goes down, a finger as it lifts, in what comes right after
    // the field hears it.
    final pressed = ThreadKeyboard.composer(
      child: Listener(
        onPointerDown: (_) => controller.pressed = true,
        onPointerUp: (_) => scheduleMicrotask(() => controller.pressed = false),
        onPointerCancel: (_) => controller.pressed = false,
        child: field,
      ),
    );

    final sends =
        send == BoxSend.always || (send == BoxSend.whileWritten && typing);
    // The words staged leave from where they stood, down out of the field,
    // and those brought back rise into it, cut at its edges while they
    // move; the field itself stays where it is in the tree, so it keeps its
    // focus.
    final line = look.fontSize * (look.lineHeight ?? Fonts.height);
    Widget moving(Widget field) => AnimatedBuilder(
      animation: moves,
      child: field,
      builder: (context, field) {
        final going = move != null && !moves.isCompleted;
        final t = going ? Motion.curve.transform(moves.value) : 1.0;
        final back = going && !move.staged;
        return ClipRect(
          clipBehavior: going ? Clip.hardEdge : Clip.none,
          child: Stack(
            children: [
              Opacity(
                opacity: back ? t : 1,
                child: Transform.translate(
                  offset: Offset(0, back ? line * (1 - t) : 0),
                  child: field,
                ),
              ),
              if (going && move.staged)
                Positioned(
                  left: look.words.left,
                  right: look.words.right,
                  bottom: look.words.bottom,
                  child: IgnorePointer(
                    child: Opacity(
                      opacity: 1 - t,
                      child: Transform.translate(
                        offset: Offset(0, line * t),
                        child: Text(move.words, style: wordsStyle),
                      ),
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );

    // What you write grows the box a line at a time, its free edge gliding
    // there, the words still against the edge that stays (motion.md), with
    // [room] after them, inside the glide.
    Widget grownWith({double room = 0}) => ComposerMarks(
      child: _WordsHeight(
        words: fit,
        child: GlideSize(
          alignment: growsUp ? Alignment.bottomLeft : Alignment.topLeft,
          child: Padding(
            padding: EdgeInsets.only(right: room),
            // Preview stands in the words' place, the field kept out of
            // sight, so that it keeps its words, its images and its place
            // in the tree.
            child: Stack(
              children: [
                Offstage(offstage: preview != null, child: moving(pressed)),
                ?preview,
              ],
            ),
          ),
        ),
      ),
    );
    // On a whole pixel of the screen, as the box is, under the desktop's
    // zoom too.
    final sendControl = SendButton(
      // Faded while the words start with a command the agent's terminal
      // keeps, which it sends nothing for, and, where its place gives what it
      // holds, while it holds nothing, as a decision's ↑.
      onPressed: kept != null && !cardOpens || onSend == null && !written()
          ? null
          : sendPressed,
      // A right-click stages on the desktop, a long press on the phone,
      // with its short tick (page 22, 1 and 6).
      onSecondaryTap: onStage != null && desktop
          ? () {
              if (written()) onStage();
            }
          : null,
      onLongPress: onStage != null && !desktop
          ? () {
              if (!written()) return;
              unawaited(HapticFeedback.selectionClick());
              onStage();
            }
          : null,
      size: look.send,
      // Out to the box's edges beside and below it.
      reach: EdgeInsets.only(
        right: look.padding.right,
        bottom: look.padding.bottom,
      ),
    );
    final sendButton = WholePixelAlign(
      widthFactor: 1,
      heightFactor: 1,
      // Its tip names how to stage (page 22, 1), where it stages.
      child: onStage != null && desktop
          ? Tip(
              tip: 'Send · a right-click stages it',
              keys: Keys.stage,
              child: sendControl,
            )
          : sendControl,
    );
    // The clip, which picks image files (the shell page's
    // `.btn.sm.icon.ghost`).
    final whyRefused = refused.value?.box == draft
        ? refused.value?.why
        : ref.watch(refusedPicturesProvider(draft));
    final clipButton = AttachButton(onPressed: attach, refused: whyRefused);
    final keptOut = noImages != null && refused.value?.box == draft
        ? refused.value?.why
        : null;
    final notSent = why == null ? null : notSentWords(why, label: notSentLabel);
    // None while it takes no image ([noImages]).
    final clips = takesImages && noImages == null && this.clip;
    final chips = waiting.isEmpty || !this.chips
        ? null
        : ImageChips(images: waiting, onDrop: drop);

    // A block put in at the caret, on lines of its own, as a suggestion
    // is (review.md, *A note's card*), the caret then [caretAt] into it,
    // else at its end; with no caret, after the words.
    void insert(String block, {int? caretAt}) {
      final value = controller.value;
      final at = whereYouWrite(value);
      final before = at.textBefore(value.text);
      final after = at.textAfter(value.text);
      final lead = before.isEmpty || before.endsWith('\n') ? '' : '\n';
      final trail = after.isEmpty || after.startsWith('\n') ? '' : '\n';
      controller.value = TextEditingValue(
        text: '$before$lead$block$trail$after',
        selection: TextSelection.collapsed(
          offset: at.start + lead.length + (caretAt ?? block.length),
        ),
      );
      edited();
      focus.requestFocus();
    }

    // Its place's tools and buttons under its words, once you're in it,
    // the clip among them ([foot]).
    final foot = this.foot;
    bool footShows() =>
        foot != null &&
        !footGone &&
        (footAtRest || focus.hasFocus || written());
    final Widget? ownClip;
    if (clips) {
      final clip = Padding(
        padding: EdgeInsets.only(right: 4, bottom: look.clipFoot),
        child: clipButton,
      );
      ownClip = foot == null
          ? clip
          : ListenableBuilder(
              listenable: focus,
              child: clip,
              builder: (context, child) =>
                  footShows() ? const SizedBox.shrink() : child!,
            );
    } else {
      ownClip = null;
    }
    final footed = foot == null
        ? null
        : ListenableBuilder(
            listenable: focus,
            builder: (context, _) => Fold(
              child: footShows()
                  ? Padding(
                      padding: const EdgeInsets.only(top: 8),
                      // Its clicks are the field's, which keeps the caret.
                      child: TextFieldTapRegion(
                        child: foot(
                          BoxTools(
                            pick: attach,
                            refused: whyRefused,
                            insert: insert,
                            send: (via, {blank = false}) =>
                                // A press, as Send's: on the phone the
                                // keyboard goes once it sends.
                                unawaited(
                                  sendIt(
                                    via: via,
                                    blank: blank,
                                    putAway: !desktop,
                                  ),
                                ),
                            written: written(),
                            words: words,
                          ),
                        ),
                      ),
                    )
                  : null,
            ),
          );

    final Widget inside;
    if (look.rows) {
      // What you write takes the room the box is given over Send, which
      // stays whole under it, under the images waiting.
      inside = Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Fold(
            fades: true,
            cutsOpen: false,
            child: switch (over) {
              final over? => Padding(
                padding: EdgeInsets.only(bottom: look.gap),
                child: over,
              ),
              null => null,
            },
          ),
          if (chips != null) ...[chips, SizedBox(height: look.gap)],
          Flexible(child: grownWith()),
          SizedBox(height: look.gap),
          Row(
            children: [
              if (clips) clipButton,
              if (tools case final tools?) ...[
                if (clips) const SizedBox(width: 8),
                tools,
              ],
              const Spacer(),
              // What sits before Send fades in once there is something,
              // and out once there isn't (motion.md).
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
              if (sends) sendButton,
            ],
          ),
        ],
      );
    } else {
      // Each part stands on the words' last line, and on one line they
      // share its middle; nothing after the words, they keep the room
      // before them after them too. Send stands over the end of the words'
      // room, which keeps room for it inside their glide while it shows:
      // coming as you start to write, it narrows the words as the glide
      // runs, and the box's first lines glide as the rest do (A70's
      // review). One its place gives or takes, as a decision's field on
      // the phone does between its question's page, where it sends a note,
      // and an option's, where Answer gives what it holds, opens in over
      // that room and folds away from it as the room glides (motion.md;
      // A373), and folding away it takes no tap: a press under way on it
      // comes to nothing, as it did when Send went at once.
      // What sits before Send stands after the words, Send after it,
      // whose coming and going glides the words' room as it does over
      // them.
      final beside = this.beside;
      final alone = send == BoxSend.none && beside == null;
      final sendsHere = sends && beside == null;
      final without = alone ? look.padding.left - look.padding.right : 0.0;
      final words = TweenAnimationBuilder<double>(
        tween: Tween(end: sendsHere ? 1 : 0),
        duration: send == BoxSend.whileWritten
            ? Duration.zero
            : Motion.of(context).medium,
        curve: Motion.curve,
        // How much of Send shows, from none to whole.
        builder: (context, shown, _) => Stack(
          alignment: AlignmentDirectional.bottomStart,
          children: [
            Padding(
              padding: EdgeInsets.only(bottom: look.wordsFoot),
              child: grownWith(
                room: without + (look.send + 8 - without) * shown,
              ),
            ),
            if (shown > 0)
              Positioned(
                right: 0,
                bottom: look.sendFoot,
                child: TapsWhileShown(
                  shown: sendsHere,
                  child: ClipRect(
                    child: Align(
                      alignment: AlignmentDirectional.centerStart,
                      widthFactor: shown,
                      child: sendButton,
                    ),
                  ),
                ),
              ),
          ],
        ),
      );
      final row = Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          ?ownClip,
          ?lead,
          Expanded(
            // As tall as Send at the least, where it can show.
            child: ConstrainedBox(
              constraints: BoxConstraints(
                minHeight: send == BoxSend.none ? 0 : look.send + look.sendFoot,
              ),
              child: words,
            ),
          ),
          if (beside != null) ...[
            const SizedBox(width: 8),
            Padding(
              padding: EdgeInsets.only(bottom: look.sendFoot),
              child: beside,
            ),
            GlideSize(
              alignment: Alignment.bottomRight,
              child: sends
                  ? Padding(
                      padding: EdgeInsets.only(left: 8, bottom: look.sendFoot),
                      child: sendButton,
                    )
                  : const SizedBox(height: 0),
            ),
          ],
        ],
      );
      // The images' row opens in over the words and folds away as they
      // come and go, or as its place shows them elsewhere ([chips]), the
      // words gliding under it (L114).
      inside = !takesImages && footed == null && over == null
          ? row
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Fold(
                  fades: true,
                  cutsOpen: false,
                  child: switch (over) {
                    final over? => Padding(
                      padding: EdgeInsets.only(bottom: look.gap),
                      child: over,
                    ),
                    null => null,
                  },
                ),
                if (takesImages)
                  Fold(
                    child: chips == null
                        ? null
                        : Padding(
                            padding: const EdgeInsets.only(top: 2, bottom: 6),
                            child: chips,
                          ),
                  ),
                row,
                ?footed,
              ],
            );
    }

    // The list @ opens stands over the box (A85).
    return picker.around(
      context,
      // With the caret, it grows to half its place, then what you write
      // scrolls inside it; as the caret leaves, it goes back to its
      // lines at rest, keeping what you wrote, and the line you were on
      // in sight (polish.md, *4*).
      ListenableBuilder(
        listenable: focus,
        builder: (context, child) => _BoxFit(
          look: look,
          caret: focus.hasFocus,
          words: fit,
          child: child!,
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Flexible(
              child: _TakingBox(
                place: own,
                over: draggedOver,
                radius: look.radius,
                // The whole box is the field's.
                onTap: focus.requestFocus,
                child: StateFade(
                  on: switch (look.line) {
                    BoxLine.none => false,
                    BoxLine.written => typing,
                    BoxLine.always => true,
                  },
                  builder: (context, t, inside) => _BoxLeast(
                    words: fit,
                    least: look.least,
                    child: Container(
                      padding: look.padding,
                      // Against the edge that stays, so that the words stay
                      // still as the box grows past its least height
                      // (motion.md).
                      alignment: look.rows
                          ? null
                          : growsUp && !look.wordsAtTop
                          ? Alignment.bottomLeft
                          : Alignment.topLeft,
                      decoration: BoxDecoration(
                        color: ground ?? palette.well,
                        borderRadius: BorderRadius.circular(look.radius),
                        boxShadow: floats ? palette.shadow2 : null,
                      ),
                      // A line inside its edge, drawn over it as an inset shadow
                      // is, so it takes no room.
                      foregroundDecoration: look.line == BoxLine.none
                          ? null
                          : BoxDecoration(
                              borderRadius: BorderRadius.circular(look.radius),
                              border: PixelBorder.allOf(
                                context,
                                color: switch (look.line) {
                                  BoxLine.always => palette.line,
                                  _ => palette.line2.withValues(
                                    alpha: palette.line2.a * t,
                                  ),
                                },
                              ),
                            ),
                      child: inside,
                    ),
                  ),
                  child: inside,
                ),
              ),
            ),
            // Why an image stayed out, where no clip stands to say it
            // ([noImages]), until you write; or why what came back to it
            // didn't go opens in under it, and folds away as you send again
            // or clear it.
            Fold(
              child: switch (keptOut ?? notSent) {
                final said? => Padding(
                  padding: const EdgeInsets.only(top: 4),
                  child: SaidAloud(
                    words: said,
                    asks: true,
                    child: Text(
                      said,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        height: 1.35,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                ),
                null => null,
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A box's [menu], drawn once it's known whether the clipboard holds a picture
/// for it to paste, which each opening [asks]: Paste comes with the rest,
/// never after it.
class _MenuOnceKnown extends HookWidget {
  const _MenuOnceKnown({required this.asks, required this.menu});

  final Future<bool> Function() asks;

  final Widget Function(BuildContext context, {required bool picture}) menu;

  @override
  Widget build(BuildContext context) {
    final picture = useFuture(useMemoized(asks)).data;
    return picture == null
        ? const SizedBox.shrink()
        : menu(context, picture: picture);
  }
}

/// The box's frame, [child]: a click anywhere on it is the field's ([onTap]),
/// and it's [place], which takes what's dropped on it (A541). While something
/// is dragged [over] it, a line around it says that it takes it, as around an
/// agent that takes another (Bring in): over the box, so nothing moves.
class _TakingBox extends StatelessWidget {
  const _TakingBox({
    required this.place,
    required this.over,
    required this.radius,
    required this.onTap,
    required this.child,
  });

  final DropPlace place;
  final bool over;
  final double radius;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final accent = Palette.of(context).accent;
    return DropArea(
      place: place,
      child: StateFade(
        on: over,
        builder: (context, t, child) => DecoratedBox(
          position: DecorationPosition.foreground,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            border: t == 0
                ? null
                : Border.all(
                    color: accent.withValues(alpha: accent.a * t),
                    width: 1.5,
                  ),
          ),
          child: child,
        ),
        child: GestureDetector(
          // The field already offers the same action to a screen reader.
          excludeFromSemantics: true,
          onTap: onTap,
          child: child,
        ),
      ),
    );
  }
}

/// Why what never reached the server didn't go, and what to do.
const neverReached = "It didn't reach your PC. Send it again.";

/// Why words of yours that failed with [error] didn't go, as their box says
/// it ([ComposerDrafts.notSent]): the server's reason as it refused them,
/// else that they never reached it.
String whyNotSent(Object error) => switch (error) {
  Refused(:final reason) => reason,
  _ => neverReached,
};

/// The marks of images [text] holds, in their order there.
String _marksIn(String text) =>
    String.fromCharCodes(text.codeUnits.where(isImageMark));

/// Where the composer stands across the chat: inside its margin's sides, as
/// wide as the thread's column ([Sizes.threadColumn]; app.css's `.composer`),
/// centred under it on whole pixels as that is, and as wide as the chat where
/// the thread has none, as on a phone turned sideways (A655). What floats at
/// its edge, as the button to the latest does, stands in it too, so that their
/// edges meet.
class ComposerColumn extends StatelessWidget {
  const ComposerColumn({super.key, required this.child});

  /// What takes its whole width.
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final sizes = Sizes.of(context);
    final margin = sizes.composerMargin;
    return Padding(
      padding: EdgeInsets.only(left: margin.left, right: margin.right),
      child: WholePixelAlign(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: BoxConstraints(
            maxWidth: sizes.threadColumn ?? double.infinity,
          ),
          child: child,
        ),
      ),
    );
  }
}

/// Send: the icon alone, drawn in ink, the page's ground under it (the chat
/// page's `.btn.primary.send`), as every action on your own time is
/// ([InkIconButton]), and gold stays for what waits on you.
class SendButton extends StatelessWidget {
  const SendButton({
    super.key,
    required this.onPressed,
    this.onSecondaryTap,
    this.onLongPress,
    this.size = 28,
    this.reach = EdgeInsets.zero,
  });

  /// What a click on it does; faded, doing nothing, while it's null, as
  /// while the words start with a command the agent's terminal keeps
  /// (A175).
  final VoidCallback? onPressed;

  /// What a right-click on it does, as staging what you wrote (design page
  /// 22, 1); and a long press, on the phone (6).
  final VoidCallback? onSecondaryTap;
  final VoidCallback? onLongPress;

  /// Its width and height: 28 px with the small icon (`.ico.s`), or larger
  /// with the regular one (`.ico`), as where you type to an agent's screen
  /// on the phone draws it, 40 px, or smaller with a smaller icon, as a
  /// card's field draws it, 24 px (design page 9's `.fld .snd`).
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
  Widget build(BuildContext context) => InkIconButton(
    glyph: Glyphs.send,
    label: 'Send',
    onPressed: onPressed,
    onSecondaryTap: onSecondaryTap,
    onLongPress: onLongPress,
    size: size,
    least: touch,
    reach: reach,
    near: near,
  );
}
