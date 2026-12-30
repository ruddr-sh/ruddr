import 'dart:async';
import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/foundation.dart'
    show listEquals, precisionErrorTolerance;
import 'package:flutter/material.dart' show Theme, TooltipVisibility;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/decision.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/coming_picture.dart';
import '../widgets/control.dart';
import '../widgets/fold.dart';
import '../widgets/follows_foot.dart';
import '../widgets/least_height.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/glide_column.dart';
import '../widgets/flash.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/in_column.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/state_fade.dart';
import '../widgets/still_list.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_or_none.dart';
import '../widgets/whole_pixels.dart';
import 'bar_panel.dart' show PanelBack;
import 'copy_button.dart';
import 'composer.dart' show BoxPlace, sendsFrom;
import 'decision_card.dart';
import 'decision_field.dart';
import 'decision_text.dart';
import 'message_images.dart' show WholePicture, openImagesWhole;
import 'message_text.dart';
import 'named_files.dart' show SaidIn, saidIn;
import 'decision_thread.dart';
import 'decisions_state.dart';
import 'open_item.dart';
import 'option_picture.dart';
import 'pages_state.dart' show topicCalled;
import 'side_panel.dart';
import 'margin.dart' show useUnreadMarks;
import 'thread_landing.dart';
import 'time.dart';
import 'on_its_way.dart';
import 'decision_seen.dart' show useDrawnAlone;
import 'sent_once.dart' show Going;
import '../widgets/unselected.dart';
import '../widgets/view_swap.dart';
import '../widgets/thread_keyboard.dart';
import '../widgets/tip.dart';
import '../widgets/whole_line.dart';
import 'trail.dart';

/// A decision as the side panel shows it (the decisions page's card,
/// several, embeds, thread, goes, settled and built states): its header,
/// with its code, topic and version and where it stands, then a band for an
/// agent that goes on meanwhile or a settle, its question, its context, the
/// capture bar, its options, which you pick while it is open, once settled
/// its commits, and its thread; and at its foot, while it is open, its one
/// field. [expanded], it has the whole window, with its options side by
/// side, a column each, the bar above them, and its thread as a column on
/// its right that its header's Thread opens (the expanded state). Its
/// captures are read as it opens, so that the bar switches them all at once.
/// Its header's History shows its history in its place, and Copy copies its
/// id. With a [version], it is that older version, which Show opens from the
/// history, read-only (the history state, How it behaves 3): its words as
/// they were, nothing to pick, no captures, thread or field, and Back to
/// Decisions in its header ([trailBackOf]). [onPage], it is a page's
/// question in the column beside the drawing, with Back to the page's list,
/// and the option you picked that's drawn where the page stands,
/// [pageStandsAt], reads On the page (asks/p1 A). The panel gives it what
/// it shows of the decision whole, so that it stays as it was as the panel
/// slides out.
///
/// It is the one view of a decision, on the phone's own screen of it too,
/// whose frame lays its pages out with a [pager] (A434): what differs from
/// place to place is its [DecisionLayout] alone.
class DecisionPane extends HookConsumerWidget {
  const DecisionPane({
    super.key,
    required this.id,
    this.expanded = false,
    this.version,
    this.threadOpen = false,
    this.seenAtOpen,
    this.onPage = false,
    this.pageStandsAt,
    this.threadFrom,
    this.above,
    this.inset = false,
    this.bar = true,
    this.owner,
    this.pager,
    this.whenGiven,
  });

  /// How the phone's screen of it lays out its pages, the question's and one
  /// for each option ([DecisionLayout.pages]); null everywhere else, where it
  /// stands down a column.
  final DecisionPager? pager;

  /// Asked as an answer goes, for where it passes on
  /// ([DecisionFoot.whenGiven]); null for the panel, which passes on.
  final PassOn Function(Decision decision)? whenGiven;

  /// Whether it has its header: none as an older version on the phone's
  /// screen, whose app bar says which (A114).
  final bool bar;

  /// What the panel it stands in belongs to ([panelOwnerProvider]'s), whose
  /// way back its ‹ says ([trailBackOf]).
  final Object? owner;

  /// Whether, unexpanded, it stands inset on the ground it is on, as a
  /// page's question in the phone's sheet does (phone/p2 B; L128): its head,
  /// and what stands [above] it, on that ground, and the rest on the
  /// decision's own ground in a shape with rounded corners.
  final bool inset;

  /// The corners of its own ground, [inset]: a box in the page's
  /// (look.md, *Corners*).
  static const insetRadius = Radii.card;

  final DecisionId id;

  final bool expanded;

  /// The older version it shows, read-only; null for the decision as it is.
  final int? version;

  /// Whether, [expanded], its thread's column is open.
  final bool threadOpen;

  /// The newest version of it you had seen as the panel opened it, as the
  /// panel keeps it: what a patch after it changed stays marked. Null while
  /// the window didn't know.
  final int? seenAtOpen;

  /// Whether it is a page's question beside the drawing (the decisions
  /// page's next version state): its header, under the margin's head that
  /// goes back (A78), has no ‹ of its own and nothing after its pill.
  final bool onPage;

  /// The state the page beside it stands at, [onPage], as `#a-optb`: the
  /// option you picked that's drawn there reads On the page (asks/p1 A).
  final String? pageStandsAt;

  /// The line its thread starts with, as a page's question has the note it
  /// came from.
  final Widget? threadFrom;

  /// What stands above its head, unexpanded, as the head of a page's sheet
  /// does over a question in it: it goes out of sight first, as its body
  /// has given way, in less room than they and its box take (L122).
  final Widget? above;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final decision = ref.watch(
      decisionsProvider.select(
        (decisions) =>
            decisions.value?.where((each) => each.id == id).firstOrNull,
      ),
    );
    final version = this.version;
    final readOnly = version != null;
    final viewRead = ref.watch(
      readOnly
          ? decisionVersionProvider((id, version))
          : decisionViewProvider(id),
    );
    final view = viewRead.value;
    // Alone, it waits until it's known whether it has a page to go to.
    final drawn = onPage || readOnly || useDrawnAlone(ref, id);
    final unread = _useNewReplies(id, decision, view);
    // The decision is its box's place, half of which the box grows to
    // with the caret (polish.md, *4*).
    return BoxPlace(
      // Until it's in, Ruddr's face once it has been on its way a while, on
      // its ground, and it fades in as the face goes (loading.md).
      child: WaitsFor(
        placed: !onPage,
        wait: decision != null && view != null && drawn
            ? null
            : waitOf(
                    viewRead,
                    reading: 'Reading the decision',
                    failed: "Couldn't read the decision",
                    again: () => ref.invalidate(
                      readOnly
                          ? decisionVersionProvider((id, version))
                          : decisionViewProvider(id),
                    ),
                  ) ??
                  const ViewReading('Reading the decision'),
        frame: inset
            ? null
            : (face) => ColoredBox(color: palette.page, child: face),
        builder: (_) => _Decision(
          pane: this,
          decision: decision!,
          view: view!,
          unread: unread,
        ),
      ),
    );
  }

  /// The replies its thread marks as ones you hadn't read, by the rule a
  /// page's note's and a chat's thread's cards mark theirs by
  /// ([useUnreadMarks]), kept while it shows. That one is unseen is told of
  /// [decision] until it shows ([DecisionSeen]), which can be before its
  /// [view] comes.
  static Set<String> _useNewReplies(
    DecisionId id,
    Decision? decision,
    DecisionView? view,
  ) {
    final unseen = useRef<DecisionId?>(null);
    if (decision?.replyUnseen ?? false) unseen.value = id;
    final since = view?.repliesSinceYours ?? const <String>[];
    return useUnreadMarks(
      shows: unseen.value == id,
      unread: since,
      sinceYours: since,
    );
  }

  /// Whether the bar has anything to switch: a part with more than one
  /// value. One with a single value is left out (decisions-app.md, A36's
  /// answer 6).
  static bool _switches(CaptureParts parts) =>
      parts.states.length > 1 ||
      parts.widths.length > 1 ||
      parts.themes.length > 1;
}

/// How a decision is laid out where it stands, the one thing that differs
/// from place to place (the owner, 2026-12-22; A434): what it says is the
/// same in each.
enum DecisionLayout {
  /// Down one column: docked in the side panel, beside its page, in a page's
  /// sheet on the phone, and an older version anywhere.
  column,

  /// In the whole window, its options side by side.
  whole,

  /// On the phone's own screen of it: pages you swipe between, the
  /// question's, its options in brief, then one for each option.
  pages;

  /// The layout of a decision [expanded] to the window, or [paged] by the
  /// phone's screen of it.
  static DecisionLayout of({required bool expanded, required bool paged}) =>
      switch ((paged, expanded)) {
        (true, _) => pages,
        (_, true) => whole,
        _ => column,
      };
}

/// A type's size, and its line's height.
typedef _Size = ({double size, double? height});

/// How large a decision's words are where it stands ([DecisionLayout]): for
/// a pointer, or for touch, on the phone's screen of it (the decisions
/// page's `.pd-q`, `.pd-ctx`, `.pd-ot`, `.pd-od` and `.pd-o`).
class _Sizes {
  const _Sizes({
    required this.question,
    required this.context,
    required this.title,
    required this.words,
    required this.line,
  });

  /// Its question, its context, an option's title and words, and the line
  /// under them of what the option has.
  final _Size question;
  final _Size context;
  final _Size title;
  final _Size words;
  final _Size line;

  static _Sizes of(DecisionLayout layout) => switch (layout) {
    DecisionLayout.column => _column,
    DecisionLayout.whole => _whole,
    DecisionLayout.pages => _pages,
  };

  static const _column = _Sizes(
    question: (size: 16, height: 1.35),
    context: (size: 13, height: 1.5),
    title: (size: FontSizes.m, height: 20 / FontSizes.m),
    words: (size: FontSizes.s, height: 1.45),
    line: (size: FontSizes.xs, height: null),
  );

  static const _whole = _Sizes(
    question: (size: 16, height: 1.35),
    context: (size: 13, height: 1.5),
    title: (size: FontSizes.l, height: 20 / FontSizes.l),
    words: (size: FontSizes.m, height: 1.45),
    line: (size: FontSizes.xs, height: null),
  );

  static const _pages = _Sizes(
    question: (size: 20, height: 1.3),
    context: (size: 15, height: 1.5),
    title: (size: 17, height: null),
    words: (size: 14.5, height: 1.45),
    line: (size: 13.5, height: null),
  );
}

/// The pages of a decision on the phone's screen of it, whose frame lays
/// them out ([DecisionPane.pager]): the question's first, then one for each
/// of its [options].
@immutable
class DecisionPages {
  const DecisionPages({
    required this.decision,
    required this.options,
    required this.picked,
    required this.page,
    required this.foot,
  });

  final Decision decision;
  final List<DecisionBlock> options;

  /// The options you picked, by id ([picksOf]).
  final List<String> picked;

  /// The page at an index, the question's 0, whose options each go to theirs
  /// with [go].
  final Widget Function(int at, ValueChanged<int> go) page;

  /// The decision's one foot, under the page at an index: with what answers
  /// there.
  final Widget Function(int at) foot;
}

/// Lays out a decision's [pages] on the phone.
typedef DecisionPager = Widget Function(DecisionPages pages);

/// [decision], read as [view], as its [pane] shows it: every piece of it
/// drawn once, from its one [_Look], down a column, across the window or in
/// the phone's pages ([DecisionLayout]).
class _Decision extends HookConsumerWidget {
  const _Decision({
    required this.pane,
    required this.decision,
    required this.view,
    required this.unread,
  });

  final DecisionPane pane;
  final Decision decision;
  final DecisionView view;

  /// The replies its thread marks as new ([DecisionThread.unread]).
  final Set<String> unread;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final DecisionPane(
      :id,
      :expanded,
      :version,
      :threadOpen,
      :seenAtOpen,
      :onPage,
      :pageStandsAt,
      :threadFrom,
      :above,
      :inset,
      :bar,
      :owner,
      :pager,
    ) = pane;
    final layout = DecisionLayout.of(expanded: expanded, paged: pager != null);
    final palette = Palette.of(context);
    final readOnly = version != null;
    final chat = ref.watch(
      chatsProvider.select((chats) {
        final all = chats.value ?? const <Chat>[];
        final chat = all.where((each) => each.id == decision.chat).firstOrNull;
        return chat == null ? '' : listedChatOf(chat, all).name;
      }),
    );
    // An older version shows no captures: a capture replaces its name, so
    // the decision's are today's (decisions-app.md, A38's answers).
    final (:captures, :read, :parts, :shown, :shape) = watchCaptures(
      context,
      ref,
      id,
      view,
      none: readOnly,
    );
    final options = view.options;
    final wells = useRef(<String, GlobalKey>{}).value;
    // Each capture as it was last read, kept as they're all read again after
    // a patch: until then each stays in its place, opens as it did, and keeps
    // the keyboard, and one that comes the same stays as it is.
    final kept = useMemoized(() => <String, _Kept>{}, [id]);
    final reading = view.capturesReading;
    for (final MapEntry(key: name, value: bytes) in read.entries) {
      final before = kept[name];
      if (bytes == null || before?.checked == reading) continue;
      kept[name] = before != null && listEquals(before.bytes, bytes)
          ? (bytes: before.bytes, reading: before.reading, checked: reading)
          : (bytes: bytes, reading: reading, checked: reading);
    }
    final field = ref.read(decisionFieldProvider(id).notifier);
    final (:picked, :repicked) = ref.watch(
      decisionFieldProvider(
        id,
      ).select((field) => (picked: field.picked, repicked: field.repicked)),
    );
    final going = ref.watch(answersGoingProvider.select((going) => going[id]));
    // Asked to bring its thread's newest reply into sight (A236), its
    // thread goes to its foot, the decision's docked.
    final ask = readOnly
        ? (toFoot: null, onToFoot: null)
        : footAskOf(ref, decisionThread(id));
    // Its options take a pick while it is open, until your answer locks
    // them, and a check has none. Your answer that waits with its page's
    // notes leaves them yours, showing as their picks: another pick
    // replaces it (S136, L218).
    final picks =
        !readOnly &&
        decision.open &&
        (decision.answered == null || decision.answerWaits) &&
        decision.kind != DecisionKind.check;
    final yourPicks = picks
        ? picksOf(decision, picked: picked, repicked: repicked, going: going)
        : const <String>[];
    final agent = ref.watch(agentNameProvider(decision.chat));
    // Your latest answer, and what of yours its agent replied to last
    // (design page 2's round 2).
    // One on its way is none of its thread's yet.
    final answer = readOnly || going != null ? null : latestAnswer(view);
    final replied = readOnly ? null : repliedTo(decision, view);
    // Whether you gave the answer it waits on its agent with here, in this
    // app, rather than on your other device: the band that says so shows,
    // whatever the pointer rests on.
    final gave = useRef(false);
    gave.value = switch (going) {
      DecisionGiving(note: false) => true,
      _ => gave.value && decision.answered != null,
    };
    // Your notes count among its thread's as you send them, on their way.
    final goings = readOnly ? const <Going>[] : notesGoing(ref, id, view);
    final entries = view.thread.length + goings.length;
    final said = yoursIn(view, goings);
    final sends = readOnly ? null : sendsFrom(ref, decisionDraft(id));
    final yours = <Object>{
      if (gave.value && answer != null) DecisionEntryKind.answer,
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => answer == null ? null : answeredWhenChanges(answer.at, now),
    );
    // The version each block's newest patch made, once the blocks shown are
    // that version's: the server tells of a patch in the thread before the
    // version it made comes, read again (decisions.get). And the blocks a
    // patch changed since the newest version you had seen as it opened.
    final patched = {
      if (!readOnly)
        for (final entry in view.thread)
          if (entry case DecisionEntry(
            kind: DecisionEntryKind.patch,
            :final block?,
            :final version?,
          ) when version <= view.version)
            block: version,
    };
    final look = _Look(
      layout: layout,
      decision: decision,
      view: view,
      chat: chat,
      captures: captures,
      shown: shown,
      shape: shape,
      kept: kept,
      wells: wells,
      // On the phone's pages an option is ticked at its own page's foot.
      picked: layout == DecisionLayout.pages ? const [] : yourPicks,
      pageStandsAt: onPage ? pageStandsAt : null,
      onPick: picks ? (option) => field.pick(decision, option.id) : null,
      patched: patched,
      changed: {
        if (seenAtOpen != null)
          for (final MapEntry(key: block, value: version) in patched.entries)
            if (version > seenAtOpen) block,
      },
      readOnly: readOnly,
      agent: agent,
      answer: answer,
      answeredWhen: answer == null
          ? null
          : answeredWhen(answer.at, now, Hours.of(context)),
      replied: replied,
    );
    final sides = expanded ? 28.0 : 16.0;
    // Over its own band, what you answered as the panel passed on to it
    // (design page 2's round 2).
    final passed = ref.watch(passedOnProvider);
    final passedBand = !readOnly && passed != null && passed.to == id
        ? _PassedBand(passed: passed)
        : null;
    // Its own cross-fades as it comes to say something else, as what you
    // answered to how it was settled, its height gliding with it (A434).
    final ownBand = switch (readOnly ? null : _Band.of(look)) {
      final own? => SwapInPlace(
        child: KeyedSubtree(
          key: ValueKey((own.kind, decision.state)),
          child: own,
        ),
      ),
      null => null,
    };
    final band = switch ((passedBand, ownBand)) {
      (null, final own) => own,
      (final passing?, null) => passing,
      (final passing?, final own?) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 8,
        children: [passing, own],
      ),
    };
    // Where your answer passes on: its place's, or the panel's.
    PassOn whenGiven() {
      if (pane.whenGiven case final whenGiven?) return whenGiven(decision);
      final panel = ref.read(sidePanelProvider.notifier);
      return (answer, {required leaves}) =>
          context.mounted && panel.passOn(decision, answer, leaves: leaves);
    }

    // The phone's note goes on the question, so nothing there says where to
    // pin one, as its foot has no pin.
    final thread = DecisionThread(
      decision: decision,
      view: view,
      write: !readOnly && layout != DecisionLayout.pages,
      unread: unread,
      ruled: !expanded,
      from: threadFrom,
    );
    const threadBlock = ValueKey('thread');
    // What it holds down its column, or its question's page on the phone.
    // As it settles, its band opens in over the question and its commits
    // after the options, while the rest glides aside (motion.md); what you
    // read stays where it is (A434, A567).
    Widget down({ValueChanged<int>? go}) => GlideColumn(
      gap: 12,
      fades: true,
      still: true,
      children: [
        if (band != null)
          KeyedSubtree(key: const ValueKey('band'), child: band),
        KeyedSubtree(
          key: const ValueKey('question'),
          child: _PatchFlash(patched: look.patched['q'], child: _Asked(look)),
        ),
        if (view.context.isNotEmpty)
          KeyedSubtree(
            key: const ValueKey('context'),
            child: _PatchFlash(
              patched: look.patched['ctx'],
              child: _Context(look),
            ),
          ),
        // On the phone's pages it stands under each option's capture.
        if (go == null && DecisionPane._switches(parts))
          KeyedSubtree(
            key: const ValueKey('bar'),
            child: CaptureBar(id: id, parts: parts, shown: shown!),
          ),
        if (options.isNotEmpty)
          // Its own column, still too: another option's captures fold away
          // above the one you read as it settles.
          GlideColumn(
            key: const ValueKey('options'),
            gap: go == null ? 8 : 12,
            still: true,
            children: [
              for (final (index, option) in options.indexed)
                // Picked, it stands whole over the foot that grows for it,
                // scrolling as it grows (L607).
                KeptInSight(
                  key: ValueKey(option.id),
                  kept: look.picked.contains(option.id),
                  child: _Option(
                    look: look,
                    option: option,
                    onOpen: go == null ? null : () => go(index + 1),
                  ),
                ),
            ],
          ),
        if (!readOnly && _settled(decision))
          KeyedSubtree(
            key: const ValueKey('commits'),
            child: _Commits(id, view.commits),
          ),
        if (!readOnly) KeyedSubtree(key: threadBlock, child: thread),
      ],
    );
    if (pager != null) {
      return ColoredBox(
        color: palette.page,
        child: pager(
          DecisionPages(
            decision: decision,
            options: options,
            picked: yourPicks,
            page: (at, go) => at == 0
                // At its foot, its thread's, which stands well clear of its
                // box (L94), it follows what comes in (L69), and goes there
                // as you ask its newest reply into sight (A236).
                ? FollowsFoot(
                    key: const ValueKey('q'),
                    entries: entries,
                    calls: callsIn(view),
                    said: said,
                    sends: sends,
                    toFoot: ask.toFoot,
                    onToFoot: ask.onToFoot,
                    thread: threadBlock,
                    yours: yours,
                    padding: const EdgeInsets.fromLTRB(16, 6, 16, 18),
                    child: InColumn(child: down(go: go)),
                  )
                : _OptionPage(
                    key: ValueKey(options[at - 1].id),
                    look: look,
                    option: options[at - 1],
                    parts: parts,
                  ),
            foot: (at) => _PageFoot(
              look: look,
              option: at == 0 ? null : options[at - 1],
              whenGiven: whenGiven,
            ),
          ),
        ),
      );
    }
    // Every decision keeps its foot, the one it has everywhere (design page
    // 108; A424): a closed one's takes a note, which reopens it (A383). The
    // whole window's head says who waits for it.
    final foot = Fold(
      child: readOnly
          ? null
          : DecisionFoot(
              decision: decision,
              view: view,
              chat: expanded ? null : chat,
              shown: shown,
              expanded: expanded,
              answer: listAnswerOf(
                decision,
                view,
                picked: picked,
                repicked: repicked,
                going: going,
              ),
              whenGiven: whenGiven,
            ),
    );
    final head = !bar
        ? const SizedBox.shrink()
        : readOnly
        ? DecisionHeader(
            head: DecisionHead.older(ref, decision, version),
            expanded: expanded,
            back: trailBackOf(ref, owner, (PlaceKind.decision, id)),
          )
        : DecisionHeader(
            head: DecisionHead.of(
              context,
              ref,
              decision,
              view: view,
              onPage: onPage,
            ),
            expanded: expanded,
            // It goes back to where it was opened (navigation.md, *‹ goes
            // up one level*; A79, L175); on its page, the margin's head
            // goes back (A78).
            back: onPage
                ? null
                : trailBackOf(ref, owner, (PlaceKind.decision, id)),
            actions: [
              if (expanded && !onPage)
                Button(
                  label: 'Thread · ${view.talk}',
                  look: ButtonLook.ghost,
                  small: true,
                  onPressed: ref.read(sidePanelProvider.notifier).toggleThread,
                ),
              if (!onPage) const HistoryButton(),
              // Copy its id stays once it's expanded (navigation.md, *Doors,
              // menus and keys*).
              if (!onPage) CopyIdButton(decision: decision),
            ],
          );
    // Inset, its body and its foot stand on its own ground, rounded where
    // they end, on the ground it is on.
    final insetOn = inset && !expanded;
    Widget grounded(Widget part, BorderRadius corners) => insetOn
        ? ClipRRect(
            borderRadius: corners,
            child: ColoredBox(color: palette.page, child: part),
          )
        : part;
    const round = Radius.circular(DecisionPane.insetRadius);
    final drawn = expanded
        ? Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              head,
              Expanded(
                child: LayoutBuilder(
                  builder: (context, room) => Row(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: _LeastWidth(
                          // What the panel has yet to grow by to the
                          // window, which its columns are laid out with
                          // from the start of its motion (L71).
                          growing: math.max(
                            0,
                            (PanelWidths.of(context)?.whole ?? 0) -
                                room.maxWidth,
                          ),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [
                              Expanded(
                                child: DecisionSight(
                                  child: GlideScrollView(
                                    scrollbar: true,
                                    child: StillList.read(
                                      yours: yours,
                                      child: _Sides(
                                        look: look,
                                        band: band,
                                        parts: parts,
                                        sides: sides,
                                      ),
                                    ),
                                  ),
                                ),
                              ),
                              foot,
                            ],
                          ),
                        ),
                      ),
                      // The thread slides in from the window's right edge
                      // as the columns narrow, and back out (motion.md).
                      Fold(
                        axis: Axis.horizontal,
                        child: threadOpen && !readOnly
                            ? _ThreadColumn(
                                room: room.maxWidth,
                                entries: entries,
                                calls: callsIn(view),
                                said: said,
                                sends: sends,
                                toFoot: ask.toFoot,
                                onToFoot: ask.onToFoot,
                                child: thread,
                              )
                            : null,
                      ),
                    ],
                  ),
                ),
              ),
            ],
          )
        // Given less room than its head and its box take, as in a page's
        // sheet on a phone turned sideways, its body gives way first, and
        // then its top goes out of sight (L122).
        : GiveWay(
            top: switch (above) {
              final above? => Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [above, head],
              ),
              null => head,
            },
            body: grounded(
              // At its foot, its thread's, which stands well clear of its
              // box (L94), it follows what comes in (L69).
              DecisionSight(
                child: FollowsFoot(
                  entries: entries,
                  calls: callsIn(view),
                  said: said,
                  sends: sends,
                  toFoot: ask.toFoot,
                  onToFoot: ask.onToFoot,
                  thread: threadBlock,
                  yours: yours,
                  child: Padding(
                    padding: EdgeInsets.fromLTRB(sides, 14, sides, 26),
                    child: down(),
                  ),
                ),
              ),
              // With no field under it, as an old version, it ends rounded.
              !readOnly
                  ? const BorderRadius.vertical(top: round)
                  : const BorderRadius.all(round),
            ),
            foot: grounded(foot, const BorderRadius.vertical(bottom: round)),
          );
    return insetOn ? drawn : ColoredBox(color: palette.page, child: drawn);
  }
}

/// The expanded decision's thread, as a column on its right (the expanded
/// state, How it behaves 5): set off by a line on its left, it scrolls on
/// its own, beside the captures, [widest] wide or as wide as the room it
/// has, when less, following what comes in at its foot (L69).
class _ThreadColumn extends StatelessWidget {
  const _ThreadColumn({
    required this.room,
    required this.entries,
    required this.calls,
    required this.said,
    required this.sends,
    required this.toFoot,
    required this.onToFoot,
    required this.child,
  });

  /// The width of the room it is in, the decision's and its.
  final double room;

  /// How many entries the thread holds.
  final int entries;

  /// Those of them that call you ([FollowsFoot.calls]).
  final Set<Object> calls;

  /// Yours among them ([FollowsFoot.said]).
  final Set<Object> said;

  /// What you sent from its box ([FollowsFoot.sends]).
  final BoxSends? sends;

  /// The ask that waits to bring its newest reply into sight, and what
  /// serves it ([FollowsFoot.toFoot]).
  final int? toFoot;
  final ValueChanged<int>? onToFoot;

  final Widget child;

  /// Its width (`.dx-thr`).
  static const widest = 360.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: math.min(widest, room),
      // The decision's whole height, its thread from the top.
      height: double.infinity,
      decoration: BoxDecoration(
        color: palette.page,
        border: PixelBorder.of(context, left: BorderSide(color: palette.line)),
      ),
      child: ScrolledIn(
        view: ScrolledView.thread,
        child: FollowsFoot(
          entries: entries,
          calls: calls,
          said: said,
          sends: sends,
          toFoot: toFoot,
          onToFoot: onToFoot,
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 18),
          child: child,
        ),
      ),
    );
  }
}

/// The expanded decision beside its thread's column, laid out [least] wide
/// at the least, and cut where the column covers it: in a window too narrow
/// for both, so that nothing in it is squeezed past its room. While the
/// panel grows to the window, [growing] short of it, it is laid out as wide
/// as it will rest, and the motion uncovers it (L71): its option columns
/// lay out as they do at rest from its first frame.
class _LeastWidth extends StatelessWidget {
  const _LeastWidth({required this.growing, required this.child});

  /// The least width its capture bar, its option columns and its field
  /// take.
  static const least = 480.0;

  final double growing;
  final Widget child;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (context, room) {
      final width = math.max(least, room.maxWidth + growing);
      return ClipRect(
        clipBehavior: width > room.maxWidth ? Clip.hardEdge : Clip.none,
        child: OverflowBox(
          alignment: AlignmentDirectional.topStart,
          minWidth: width,
          maxWidth: width,
          child: child,
        ),
      );
    },
  );
}

/// The expanded decision's question, context, bar, option columns and
/// commits, the window's width less its [sides].
class _Sides extends StatelessWidget {
  const _Sides({
    required this.look,
    required this.band,
    required this.parts,
    required this.sides,
  });

  final _Look look;
  final Widget? band;
  final CaptureParts parts;
  final double sides;

  @override
  Widget build(BuildContext context) {
    final view = look.view;
    final decision = look.decision;
    final options = view.options;
    final band = this.band;
    final shown = look.shown;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: EdgeInsets.fromLTRB(sides, 16, sides, 10),
          // The band opens in over the question as the decision settles
          // (motion.md); each keeps its own width.
          child: GlideColumn(
            gap: 4,
            fades: true,
            still: true,
            children: [
              if (band != null)
                Padding(
                  key: const ValueKey('band'),
                  padding: const EdgeInsets.only(bottom: 8),
                  child: band,
                ),
              Align(
                key: const ValueKey('question'),
                alignment: AlignmentDirectional.topStart,
                child: _PatchFlash(
                  patched: look.patched['q'],
                  child: _Asked(look),
                ),
              ),
              if (view.context.isNotEmpty)
                Align(
                  key: const ValueKey('context'),
                  alignment: AlignmentDirectional.topStart,
                  child: _PatchFlash(
                    patched: look.patched['ctx'],
                    child: _Context(look, measure: true),
                  ),
                ),
            ],
          ),
        ),
        if (DecisionPane._switches(parts))
          Padding(
            padding: EdgeInsets.symmetric(horizontal: sides),
            child: StillItem(
              id: 'bar',
              child: CaptureBar(id: decision.id, parts: parts, shown: shown!),
            ),
          ),
        if (options.isNotEmpty)
          Padding(
            padding: EdgeInsets.fromLTRB(sides, 12, sides, 14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 16,
              children: [
                for (final option in options)
                  Expanded(
                    child: StillItem(
                      id: option.id,
                      child: _Option(look: look, option: option),
                    ),
                  ),
              ],
            ),
          ),
        // The commits open in as the decision settles.
        Fold(
          child: !look.readOnly && _settled(decision)
              ? Padding(
                  padding: EdgeInsets.fromLTRB(sides, 0, sides, 18),
                  child: StillItem(
                    id: 'commits',
                    child: _Commits(decision.id, view.commits),
                  ),
                )
              : null,
        ),
      ],
    );
  }
}

/// Whether [decision] is settled, built or not.
bool _settled(Decision decision) =>
    decision.state == DecisionState.settled ||
    decision.state == DecisionState.built;

/// A capture's [bytes], which reading of the captures brought them, and the
/// last that found them the same, [checked].
typedef _Kept = ({Uint8List bytes, (int, int) reading, (int, int) checked});

/// What a decision's parts draw from.
@immutable
class _Look {
  const _Look({
    required this.layout,
    required this.decision,
    required this.view,
    required this.chat,
    required this.captures,
    required this.shown,
    required this.shape,
    required this.kept,
    required this.wells,
    this.picked = const [],
    this.pageStandsAt,
    this.onPick,
    this.patched = const {},
    this.changed = const {},
    this.readOnly = false,
    this.agent = '',
    this.answer,
    this.answeredWhen,
    this.replied,
  });

  /// How it is laid out where it stands, and how large its words are there.
  final DecisionLayout layout;
  _Sizes get sizes => _Sizes.of(layout);

  /// Whose words its context and its options are, and since when.
  SaidIn get said => saidIn(decision.chat, at: decision.openedAt);

  final Decision decision;
  final DecisionView view;

  /// The name its agent goes by ([agentNameProvider]).
  final String agent;

  /// Your latest answer in its thread, while it is open; null for none, or
  /// while another is on its way.
  final DecisionEntry? answer;

  /// When [answer] went, as its option says it, `at 14:41`.
  final String? answeredWhen;

  /// What of yours its agent replied to last, `answer` or `note`, while
  /// that reply puts it back on you; null otherwise.
  final String? replied;

  /// Whether its options are locked: it waits on its agent with your
  /// answer, which takes no other until it replies (the owner's note n3).
  bool get locked => !readOnly && decision.locked;

  /// Whether it is an older version, which Show opens read-only: its words
  /// alone, nothing picked, chosen or counted.
  final bool readOnly;

  /// The version each patched block's newest patch made, by the block's id:
  /// a newer one flashes the block.
  final Map<String, int> patched;

  /// The blocks a patch changed since the newest version you had seen as
  /// the decision opened, by id, each marked as changed until you leave it.
  final Set<String> changed;

  /// Whether a mark stands over its context, a patch having changed it. It
  /// speaks for the question over it too, which then has none of its own
  /// (the owner, 2026-12-23).
  bool get contextMarked => changed.contains('ctx') && view.context.isNotEmpty;

  /// The options you picked, by id.
  final List<String> picked;

  /// The state the page beside it stands at, as a page's question; null
  /// for one with no page beside it.
  final String? pageStandsAt;

  /// Whether [option] is picked and drawn where the page beside it stands:
  /// it reads On the page (asks/p1 A).
  bool onThePage(DecisionBlock option) =>
      option.address != null &&
      option.address == pageStandsAt &&
      picked.contains(option.id);

  /// Picks an option, or unpicks it; null while none can be picked.
  final ValueChanged<DecisionBlock>? onPick;

  /// The name of the chat that lists its agent's.
  final String chat;

  final List<Capture> captures;

  /// What the capture bar shows, or null without captures.
  final CaptureShown? shown;

  /// The shape of a capture not made or not read yet.
  final Size shape;

  /// Each capture, by its name, once read, as last read: the one before
  /// while it's read again.
  final Map<String, _Kept> kept;

  /// How large the capture [name] is: as it was read, else as the server
  /// tells it before its picture comes, so that nothing moves as it does;
  /// else its well's shape.
  Size sizeOf(String? name) =>
      pngSizeOf(kept[name]?.bytes) ?? view.captureSizes[name] ?? shape;

  /// What draws each option's capture, by the option's id.
  final Map<String, GlobalKey> wells;

  GlobalKey wellOf(DecisionBlock option) =>
      wells.putIfAbsent(option.id, GlobalKey.new);

  /// [option]'s capture at the bar's choice, once read; null for one its
  /// agent didn't make, or that the settle deleted.
  Uint8List? _pictureOf(DecisionBlock option) {
    final name = shown?.nameOf(option.id);
    return view.captures.contains(name) ? kept[name]?.bytes : null;
  }

  /// Opens [option]'s capture over the whole window, from where it stands,
  /// and from it the other options', in their order, each named by its
  /// option; on the phone, in a page's sheet, that one alone, as in a chat.
  /// Null while there's none to open.
  VoidCallback? opens(BuildContext context, DecisionBlock option) {
    if (_pictureOf(option) == null) return null;
    final alone = FormFactor.of(context) == FormFactor.phone;
    return () {
      final pictured = [
        for (final each in alone ? [option] : view.options)
          if (_pictureOf(each) case final bytes?) (option: each, bytes: bytes),
      ];
      final at = pictured.indexWhere((each) => each.option.id == option.id);
      if (at < 0) return;
      unawaited(
        openImagesWhole(context, at: at, [
          for (final (:option, :bytes) in pictured)
            WholePicture(
              picture: (bytes: bytes, whole: null),
              label: [
                option.id,
                if (option.title case final title? when title.isNotEmpty)
                  messageWordsOf(title, inline: true),
              ].join(' · '),
              place: () =>
                  wellOf(option).currentContext?.findRenderObject()
                      as RenderBox?,
            ),
        ]),
      );
    };
  }

  /// How many captures [option] has.
  int capturesOf(DecisionBlock option) => captures
      .where((capture) => capture.option == option.id.toLowerCase())
      .length;
}

/// What a decision's head says and where its links go, the same wherever its
/// head stands (A503): the panel's header ([DecisionHeader]) and the phone's
/// app bar each lay it out.
@immutable
class DecisionHead {
  const DecisionHead._({
    required this.code,
    required this.topic,
    required this.version,
    required this.stands,
    this.builtIn,
    this.onAsked,
    this.onVersion,
    this.onBuiltIn,
  });

  /// [decision]'s, with what [view], once it's read, says built it. Its links
  /// (navigation.md, *A thing's head carries its links*): its code and topic
  /// go back to where it was asked, its card in the chat, or its page for a
  /// page's question; its version opens its history, as History does; and
  /// once built, Built in goes down to its commits. [onPage], it is where it
  /// was asked, and has no History.
  factory DecisionHead.of(
    BuildContext context,
    WidgetRef ref,
    Decision decision, {
    DecisionView? view,
    bool onPage = false,
  }) {
    final id = decision.id;
    final shows = DecisionShows.of(context, ref);
    final commits = view?.commits ?? const <DecisionCommit>[];
    return DecisionHead._(
      code: decision.codeLabel,
      topic: topicCalled(ref.watch, decision),
      version: 'v${decision.latestVersion}',
      stands: _standsNow(ref, decision),
      builtIn: decision.state == DecisionState.built && commits.isNotEmpty
          ? 'Built in ${commits.last.short}'
          : null,
      onAsked: onPage
          ? null
          : () => switch (ref.read(pageQuestionProvider(id))) {
              true => ref.read(sidePanelProvider.notifier).open(id),
              false => landOnCard(
                context,
                ref,
                decision.chat,
                decision: id,
                shows: shows,
              ),
            },
      onVersion: onPage ? null : ref.read(sidePanelProvider.notifier).history,
      onBuiltIn: () =>
          ref.read(footAsksProvider.notifier).ask(decisionCommits(id)),
    );
  }

  /// [decision]'s in its history, which its topic's place says: nothing in it
  /// is a link there.
  factory DecisionHead.history(WidgetRef ref, Decision decision) =>
      DecisionHead._(
        code: decision.codeLabel,
        topic: 'History',
        version: 'v${decision.latestVersion}',
        stands: _standsNow(ref, decision),
      );

  /// [decision]'s as its older [version] has it, which stands nowhere: nothing
  /// in it is a link either.
  factory DecisionHead.older(WidgetRef ref, Decision decision, int version) =>
      DecisionHead._(
        code: decision.codeLabel,
        topic: topicCalled(ref.watch, decision),
        version: 'v$version',
        stands: null,
      );

  static (String, DecisionStands) _standsNow(
    WidgetRef ref,
    Decision decision,
  ) => standsOf(
    decision,
    agent: ref.watch(agentNameProvider(decision.chat)),
    late: ref.watch(answerLateProvider(decision.id)),
  );

  /// Its code, as `P8`; and its topic, or History in its history.
  final String code;
  final String topic;

  /// Its version, as `v2`.
  final String version;

  /// Where it stands, and how the pill that says it looks ([standsOf]); null
  /// for an older version.
  final (String, DecisionStands)? stands;

  /// The newest commit that built it, as `Built in e2a7c13`; null until its
  /// code landed.
  final String? builtIn;

  /// What its code and topic do, as one link; null for plain words.
  final VoidCallback? onAsked;

  /// What its version does; null for plain words.
  final VoidCallback? onVersion;

  /// What Built in does.
  final VoidCallback? onBuiltIn;
}

/// The end of what a decision's [head] calls it by, wherever it stands: its
/// version, then what it was built in, each dotted under where it's a link
/// (design page 14's `.dec-h a.up`). Built in opens in after its version as
/// its code lands (motion.md), and is cut short where it has less room than
/// it takes.
class DecisionHeadMarks extends StatelessWidget {
  const DecisionHeadMarks(this.head, {super.key, this.showBuiltIn = true});

  final DecisionHead head;
  final bool showBuiltIn;

  /// The room between one and the next.
  static const gap = 8.0;

  static TextStyle _style(BuildContext context) => TextStyle(
    fontFamily: Fonts.mono,
    fontSize: FontSizes.xs,
    fontWeight: FontWeight.w500,
    height: 1,
    color: Palette.of(context).ink3,
  );

  /// The room these marks take before adding the gap between them.
  static double widthWithoutGap(BuildContext context, DecisionHead head) {
    final style = _style(context);
    final measuringStyle = MediaQuery.boldTextOf(context)
        ? style.copyWith(fontWeight: FontWeight.bold)
        : style;
    return lineWidthOf(context, head.version, style: measuringStyle) +
        switch (head.builtIn) {
          final built? => lineWidthOf(context, built, style: measuringStyle),
          null => 0,
        };
  }

  @override
  Widget build(BuildContext context) {
    final DecisionHead(:version, :builtIn, :onVersion, :onBuiltIn) = head;
    final style = _style(context);
    Widget mark(String words, {required String goes, VoidCallback? go}) {
      final text = Text(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      );
      if (go == null) return text;
      return TouchTarget(
        // The link in it is a screen reader's by itself.
        apart: false,
        child: HeadLink(
          label: goes,
          onPressed: go,
          child: DottedUnder(child: text),
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        mark(version, goes: 'Its history', go: onVersion),
        if (showBuiltIn)
          Flexible(
            child: Fold(
              axis: Axis.horizontal,
              fades: true,
              // Its ground under the pointer reaches past it.
              cutsOpen: false,
              child: builtIn == null
                  ? null
                  : Padding(
                      // Room for its dots as it opens.
                      padding: const EdgeInsets.fromLTRB(gap, 3, 0, 3),
                      child: mark(builtIn, goes: 'Its commits', go: onBuiltIn),
                    ),
            ),
          ),
      ],
    );
  }
}

/// The decision's header (the decisions page's `.dec-h`): [back] first,
/// when given; its [head]'s code, topic, version and what built it; then
/// where it stands, as a pill, unless the head has it stand nowhere; and its
/// [actions], such as Thread, expanded, which opens its thread's column,
/// History and Copy.
class DecisionHeader extends StatelessWidget {
  const DecisionHeader({
    super.key,
    required this.head,
    required this.expanded,
    this.back,
    this.actions = const [],
  });

  final DecisionHead head;
  final bool expanded;

  /// What goes back to where it came from, before its code.
  final Widget? back;

  /// What follows its pill.
  final List<Widget> actions;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // Back stands in the room before the code, as the page's `.dec-h`
    // draws it.
    final back = this.back;
    final start = expanded ? 26.0 : 16.0;
    final DecisionHead(:stands, :onAsked) = head;
    final codeText = Text(
      head.code,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        height: 1,
        color: palette.ink,
      ),
    );
    final topicText = Text(
      head.topic,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
    );
    return PanelBar(
      height: 40,
      child: Container(
        padding: EdgeInsets.only(
          left: back == null ? start : start - 6,
          right: expanded ? 28 : 16,
        ),
        decoration: BoxDecoration(
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
        ),
        // Where the head is narrower than its code, version, pill and
        // actions need, its topic cut to nothing first, the pill folds to
        // its dot (L95).
        child: _HeadRow(
          gap: 8,
          pill: stands != null,
          children: [
            Row(
              spacing: 8,
              children: [
                ?back,
                // Its code and topic, one link back to where it was asked,
                // the topic and the version dotted under (design page 14's
                // `.dec-h a.up`).
                if (onAsked != null)
                  Flexible(
                    child: HeadLink(
                      label: 'Where it was asked',
                      title: '${head.code} · ${head.topic}',
                      onPressed: onAsked,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          codeText,
                          Flexible(
                            child: _CutsFirst(
                              child: DottedUnder(child: topicText),
                            ),
                          ),
                        ],
                      ),
                    ),
                  )
                else ...[
                  codeText,
                  Flexible(child: _CutsFirst(child: topicText)),
                ],
                DecisionHeadMarks(head),
              ],
            ),
            if (stands case (final words, final look))
              DecisionPill(words: words, look: look, folds: true),
            ...actions,
          ],
        ),
      ),
    );
  }
}

/// A decision's head (L95): its code, topic and version first, taking the
/// room the rest leaves them, then its pill where [pill] says it has one,
/// and its actions, [gap] apart, all on the head's middle line. The pill
/// shows its words while the head holds them with the least of the first,
/// the topic cut to nothing ([_CutsFirst]); narrower, it folds to its dot
/// ([DecisionPill.folds]), and the code, version and actions keep their
/// place.
class _HeadRow extends MultiChildRenderObjectWidget {
  const _HeadRow({
    required this.gap,
    required this.pill,
    required super.children,
  });

  final double gap;
  final bool pill;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderHeadRow(gap, pill);

  @override
  void updateRenderObject(BuildContext context, _RenderHeadRow renderObject) =>
      renderObject
        ..gap = gap
        ..pill = pill;
}

class _HeadSlot extends ContainerBoxParentData<RenderBox> {}

class _RenderHeadRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _HeadSlot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _HeadSlot> {
  _RenderHeadRow(this._gap, this._pill);

  double _gap;
  set gap(double gap) {
    if (gap == _gap) return;
    _gap = gap;
    markNeedsLayout();
  }

  bool _pill;
  set pill(bool pill) {
    if (pill == _pill) return;
    _pill = pill;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _HeadSlot) child.parentData = _HeadSlot();
  }

  List<RenderBox> get _children => [
    for (var child = firstChild; child != null; child = childAfter(child))
      child,
  ];

  double get _gaps => _gap * math.max(0, childCount - 1);

  @override
  double computeMinIntrinsicWidth(double height) =>
      _children.fold(_gaps, (sum, child) {
        return sum + child.getMinIntrinsicWidth(height);
      });

  @override
  double computeMaxIntrinsicWidth(double height) =>
      _children.fold(_gaps, (sum, child) {
        return sum + child.getMaxIntrinsicWidth(height);
      });

  @override
  double computeMinIntrinsicHeight(double width) => _children.fold(
    0,
    (most, child) => math.max(most, child.getMinIntrinsicHeight(width)),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _children.fold(
    0,
    (most, child) => math.max(most, child.getMaxIntrinsicHeight(width)),
  );

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.constrain(
    Size(
      constraints.maxWidth,
      _children.fold(
        0,
        (most, child) => math.max(
          most,
          child
              .getDryLayout(BoxConstraints(maxHeight: constraints.maxHeight))
              .height,
        ),
      ),
    ),
  );

  @override
  void performLayout() {
    final children = _children;
    if (children.isEmpty) {
      size = constraints.smallest;
      return;
    }
    final room = constraints.maxWidth;
    final tall = BoxConstraints(maxHeight: constraints.maxHeight);
    final first = children.first;
    final pill = _pill && children.length > 1 ? children[1] : null;
    final actions = children.skip(pill == null ? 1 : 2).toList();
    var taken = _gaps;
    for (final action in actions) {
      action.layout(tall, parentUsesSize: true);
      taken += action.size.width;
    }
    if (pill != null) {
      final whole = pill.getMaxIntrinsicWidth(double.infinity);
      final least = first.getMinIntrinsicWidth(double.infinity);
      final holds = room - taken - least - whole >= -precisionErrorTolerance;
      pill.layout(
        tall.copyWith(
          maxWidth: holds ? whole : pill.getMinIntrinsicWidth(double.infinity),
        ),
        parentUsesSize: true,
      );
      taken += pill.size.width;
    }
    final firstWidth = math.max(0.0, room - taken);
    first.layout(
      tall.copyWith(minWidth: firstWidth, maxWidth: firstWidth),
      parentUsesSize: true,
    );
    final height = children.fold<double>(
      0,
      (most, child) => math.max(most, child.size.height),
    );
    size = constraints.constrain(Size(room, height));
    var x = 0.0;
    for (final child in children) {
      (child.parentData! as _HeadSlot).offset = Offset(
        x,
        (size.height - child.size.height) / 2,
      );
      x += child.size.width + _gap;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// [child], a decision's topic in its head, which the head cuts to nothing
/// first: its least width is none (L95).
class _CutsFirst extends SingleChildRenderObjectWidget {
  const _CutsFirst({required Widget super.child});

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderCutsFirst();
}

class _RenderCutsFirst extends RenderProxyBox {
  @override
  double computeMinIntrinsicWidth(double height) => 0;
}

/// The decision's History, in its header (the decisions page's `#i-hist`),
/// which shows its history in the panel in its place.
class HistoryButton extends ConsumerWidget {
  const HistoryButton({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) => IconButtonGhost(
    glyph: Glyphs.history,
    label: 'History',
    onPressed: ref.read(sidePanelProvider.notifier).history,
  );
}

/// Copy, in a decision's header, docked or expanded, in place of the page's
/// More (shell.md, *An item's actions are icons*; decisions-app.md, A38's
/// answer 5; navigation.md, *Doors, menus and keys*): it copies the
/// decision's id as its project knows it, as `shell/p8`.
class CopyIdButton extends StatelessWidget {
  const CopyIdButton({super.key, required this.decision});

  final Decision decision;

  @override
  Widget build(BuildContext context) =>
      CopyButton(text: decision.path, label: 'Copy its id');
}

/// Back, before a header's code: to the decision from its history, to the
/// history from one of its versions, and to its chat's decisions from the
/// decision (A79), its tip saying where: the panel's one ‹ ([PanelBack];
/// L370).
class BackButtonGhost extends ConsumerWidget {
  const BackButtonGhost({super.key, required this.label, this.onPressed});

  /// Where it goes back to, for screen readers and its tip.
  final String label;

  /// What it does; the panel's Back when none is given.
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context, WidgetRef ref) => PanelBack(
    label: label,
    onPressed: onPressed ?? ref.read(sidePanelProvider.notifier).back,
  );
}

/// A decision's ‹ in the side panel, in its header, its history's or a
/// version's, which leaves it from any of them for where it was opened
/// (navigation.md, *‹ goes up one level*; A79, L115, L175), its tip saying
/// where ([BackTip.backTipOf]): the chat's decisions it was picked from, or
/// else the chat or the project's view, the panel closing. Escape goes up
/// one level at a time. Given the window, it first brings the panel back to
/// its width, the decision still showing (L167). It says where decision
/// [thing], the decision, in the panel of what [owner] is goes back to; or
/// the file a name opened, by whose it is, in its path's bar (A529).
Widget trailBackOf(WidgetRef ref, Object? owner, Place thing) {
  return BackButtonGhost(
    label: ref.backTipOf(owner, thing),
    onPressed: ref.read(sidePanelProvider.notifier).goBack,
  );
}

/// Where a page's [question] stands, as its card in the page's margin and
/// its row in the page's list say it beside its title (design page 2's
/// round 2): answered, with its answer, as `Answered A`, and then whom it
/// waits on, its agent called [agent], after where it is on the page, or
/// that it's on its way, [late] ([answerLateProvider]); else as its pill,
/// with nothing after where it is.
({String stands, String? after}) pageStandsOf(
  Decision question,
  String agent, {
  bool late = false,
}) => switch (answerOf(question)) {
  final answer? when question.open && late => (
    stands: question.kind == DecisionKind.check ? answer : 'Answered $answer',
    after: 'on its way',
  ),
  final answer? when question.onAgent => (
    stands: question.kind == DecisionKind.check ? answer : 'Answered $answer',
    after: 'waits on $agent',
  ),
  // Your answer waits with the page's notes (S136).
  final answer? when question.answerWaits => (
    stands: question.kind == DecisionKind.check ? answer : 'Answered $answer',
    after: 'waits for Send notes',
  ),
  _ => (stands: standsOf(question, agent: agent).$1, after: null),
};

/// What a settled [decision]'s card says of it, in its pill (decisions.md,
/// *The agent settles*): where it stands ([settledStandsOf]), then the
/// option chosen's title ([settledTitleOf]), as `Settled · A · Docked, with
/// Expand`.
String settledWordsOf(Decision decision) => switch (settledTitleOf(decision)) {
  final title? => '${settledStandsOf(decision)} · $title',
  null => settledStandsOf(decision),
};

/// Where a settled [decision] stands, in short, as its card under a page's
/// Resolved says it beside its question (L135), as an open one says Waits
/// on you: Settled, or Built once a commit of it is on main, then the
/// option chosen, as `Settled · A`, several by their numbers, or none; a
/// check's answer given, Done or Approved; or Withdrawn, once its agent
/// withdrew it (S83).
String settledStandsOf(Decision decision) {
  if (decision.state == DecisionState.withdrawn) return 'Withdrawn';
  if (decision.kind == DecisionKind.check) return decision.checkAnswer.given;
  final stands = decision.state == DecisionState.built ? 'Built' : 'Settled';
  return switch (decision.chosen) {
    null => stands,
    [] => '$stands · none',
    final options =>
      '$stands · ${[for (final option in options) option.id].join(', ')}',
  };
}

/// The title of the one option a settled [decision] chose, as
/// `Docked, with Expand`; none for a check, a withdrawn one, or one that
/// chose none or several.
String? settledTitleOf(Decision decision) => switch (decision) {
  Decision(state: DecisionState.withdrawn) => null,
  Decision(kind: DecisionKind.check) => null,
  Decision(chosen: [final option]) => option.title,
  _ => null,
};

/// Where [decision] stands, as its pill says it, and how the pill looks:
/// its header's, and its card's and its row's beside a page (L47). Open, it
/// says whom it waits on (design page 2's round 2): you, or its agent,
/// called [agent], once you answer it or write to it; or, while your answer
/// waits with its page's notes, that it waits for Send notes (S136); or,
/// while your answer has been on its way past its wait, [late], its answer
/// lost, that it's on its way, as its card says it (A425's answer 2; A426).
(String, DecisionStands) standsOf(
  Decision decision, {
  String agent = '',
  bool late = false,
}) => switch (decision) {
  Decision(answered: _?, open: true, kind: DecisionKind.check) when late => (
    '${decision.checkAnswer.given} · on its way',
    DecisionStands.answered,
  ),
  Decision(answered: _?, open: true) when late => (
    'Answered · on its way',
    DecisionStands.answered,
  ),
  Decision(answerWaits: true, kind: DecisionKind.check) => (
    '${decision.checkAnswer.given} · waits for Send notes',
    DecisionStands.answered,
  ),
  Decision(answerWaits: true) => (
    'Answered · waits for Send notes',
    DecisionStands.answered,
  ),
  Decision(onAgent: true, kind: DecisionKind.check, answered: _?) => (
    '${decision.checkAnswer.given} · waits on $agent',
    DecisionStands.answered,
  ),
  Decision(onAgent: true, answered: _?) => (
    'Answered · waits on $agent',
    DecisionStands.answered,
  ),
  Decision(onAgent: true) => ('Waits on $agent', DecisionStands.answered),
  Decision(state: DecisionState.waiting) => (
    'Waits on you',
    DecisionStands.waits,
  ),
  Decision(state: DecisionState.notBlocking, :final goesOnWith?)
      when decision.kind != DecisionKind.check =>
    ('Goes on with $goesOnWith', DecisionStands.goes),
  Decision(state: DecisionState.notBlocking) => (
    'Not blocking',
    DecisionStands.goes,
  ),
  Decision(state: DecisionState.settled, kind: DecisionKind.check) => (
    decision.checkAnswer.given,
    DecisionStands.done,
  ),
  Decision(state: DecisionState.settled) => ('Settled', DecisionStands.done),
  Decision(state: DecisionState.built) => ('Built', DecisionStands.done),
  // Nobody answered it, so it takes no positive colour (S83).
  Decision(state: DecisionState.withdrawn) => (
    'Withdrawn',
    DecisionStands.answered,
  ),
};

/// How a decision's pill looks for where it stands.
enum DecisionStands {
  /// Its agent waits for it: on the accent.
  waits,

  /// Its agent goes on without it: an outline, with a hollow dot.
  goes,

  /// It waits on its agent, with your answer or your note: an outline, with
  /// a grey dot (design page 2's round 2, `.dst`).
  answered,

  /// It is settled: on the positive colour.
  done,
}

/// Where a decision stands, as its header's pill shows it, and its card's
/// once it settled (the decisions page's `.dst`): its words after a dot, on
/// one line, cut short where they don't fit. Where it [folds], as in its
/// header, its words go where they don't fit whole, its dot alone showing
/// with the words in its tip, as the chat's doors fold to their icons
/// (L95).
class DecisionPill extends StatefulWidget {
  const DecisionPill({
    super.key,
    required this.words,
    required this.look,
    this.folds = false,
  });

  final String words;
  final DecisionStands look;
  final bool folds;

  @override
  State<DecisionPill> createState() => _DecisionPillState();
}

class _DecisionPillState extends State<DecisionPill> {
  /// Whether its words show, as its fold last laid them out.
  bool _whole = true;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ground, dot, ring) = switch (widget.look) {
      DecisionStands.waits => (palette.accentSoft, palette.accent, null),
      DecisionStands.done => (palette.positiveSoft, palette.positive, null),
      DecisionStands.goes => (null, null, palette.line2),
      DecisionStands.answered => (null, palette.ink4, palette.line2),
    };
    final words = Padding(
      padding: const EdgeInsetsDirectional.only(start: 6),
      child: WholeLine(
        child: Text(
          widget.words,
          maxLines: 1,
          softWrap: false,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontSize: 11.5,
            fontWeight: FontWeight.w500,
            height: 1,
            color: ground == null ? palette.ink2 : palette.ink,
          ),
        ),
      ),
    );
    final pill = Container(
      height: TextSize.box(context, 22, fontSize: 11.5, height: 1),
      padding: const EdgeInsets.symmetric(horizontal: 9),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(Radii.round),
        border: ring == null ? null : PixelBorder.allOf(context, color: ring),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          // On the screen's pixels, as a browser snaps its box; the ring
          // keeps its 1.5, as the page's inset shadow does.
          WholePixelBox(
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: dot,
              border: dot == null
                  ? Border.all(color: palette.ink3, width: 1.5)
                  : null,
            ),
            child: const SizedBox.square(dimension: 7),
          ),
          Flexible(
            child: widget.folds
                ? WholeOrNone(
                    onShows: (whole) {
                      if (mounted) setState(() => _whole = whole);
                    },
                    child: words,
                  )
                : words,
          ),
        ],
      ),
    );
    if (!widget.folds) return pill;
    // One tree whether folded or not, so that the fold keeps its place.
    return TooltipVisibility(
      visible: !_whole,
      child: Tip(
        tip: widget.words,
        onPhone: true,
        excludeFromSemantics: _whole,
        child: pill,
      ),
    );
  }
}

/// The band over the question (the decisions page's `.dband`): the option
/// an agent that goes on meanwhile goes on with, or the settle, with its
/// time and, once built, its commits, or the withdraw, with its time and
/// its agent's reason (S83). Open, round 2's (design page 2): your
/// answer while it waits on its agent with it, its options locked, and its
/// agent's reply to your answer or note, which puts it back on you.
class _Band extends HookConsumerWidget {
  const _Band({required this.look, required this.kind});

  /// [look]'s band, or null for a decision with none to show.
  static _Band? of(_Look look) {
    final decision = look.decision;
    final kind = switch (decision) {
      Decision(state: DecisionState.settled || DecisionState.built)
          when look.view.settle != null =>
        _BandKind.settled,
      Decision(state: DecisionState.withdrawn) => _BandKind.withdrawn,
      Decision(onAgent: true, answered: _?) when look.answer != null =>
        _BandKind.answered,
      // A reply to your answer opens its options again (round 2's back
      // state); one to a note alone had nothing to open, and its thread
      // says it, so what you read stays where it was.
      Decision(onYou: true) when look.replied == 'answer' => _BandKind.back,
      Decision(state: DecisionState.notBlocking, goesOnWith: _?) =>
        _BandKind.goes,
      _ => null,
    };
    return kind == null ? null : _Band(look: look, kind: kind);
  }

  final _Look look;
  final _BandKind kind;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final decision = look.decision;
    final agent = look.agent;
    final settle = look.view.settle;
    final at = switch (kind) {
      _BandKind.settled => settle?.at,
      _BandKind.answered => look.answer?.at,
      _BandKind.withdrawn => decision.withdrawnAt ?? look.view.withdraw?.at,
      _ => null,
    };
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : _whenChanges(at, now),
    );
    final check = decision.kind == DecisionKind.check;
    // A withdraw's reason, as its agent wrote it, goes under it; its
    // page's drop gives none.
    final reason = kind == _BandKind.withdrawn
        ? withdrawnReasonOf(decision, look.view)
        : null;
    final words = switch (kind) {
      _BandKind.goes =>
        '${_goesOnMeanwhile(decision, look.chat, decision.goesOnWith!)}. '
            'Another answer redoes what it built on ${decision.goesOnWith}.',
      _BandKind.answered when check =>
        'You ${decision.checkAnswer.youGave} ${_when(at!, now, hours)}, so it '
            'waits on $agent until it settles it or replies. You can still add '
            'notes.',
      _BandKind.answered =>
        'You answered ${answerOf(decision)} ${_when(at!, now, hours)}, so its '
            'options are locked until $agent settles it or replies. You can '
            'still add notes.',
      _BandKind.back =>
        '$agent replied to your answer, so it waits on you again.',
      _BandKind.settled => _settledWords(decision, settle!, now, hours),
      _BandKind.withdrawn => [
        'Withdrawn',
        if (at != null) _when(at, now, hours),
        if (reason == null) 'with its page',
      ].join(' '),
    };
    final (ground, glyph, mark, ink) = switch (kind) {
      _BandKind.goes => (
        palette.hoverRaised,
        Glyphs.start,
        palette.ink3,
        palette.ink2,
      ),
      _BandKind.answered => (
        palette.hoverRaised,
        Glyphs.check,
        palette.ink3,
        palette.ink2,
      ),
      _BandKind.back => (
        palette.accentSoft,
        Glyphs.decide,
        palette.accent,
        palette.ink,
      ),
      _BandKind.settled => (
        palette.positiveSoft,
        Glyphs.check,
        palette.positive,
        palette.ink,
      ),
      _BandKind.withdrawn => (
        palette.hoverRaised,
        Glyphs.close,
        palette.ink3,
        palette.ink2,
      ),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ControlDecoration(color: ground),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Glyph(glyph, size: 14, color: mark),
          ),
          Expanded(
            child: DefaultTextStyle.merge(
              style: TextStyle(fontSize: FontSizes.s, height: 1.35, color: ink),
              child: reason == null
                  ? Text(words)
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(words),
                        DecisionText(
                          reason,
                          said: saidIn(decision.chat, at: at),
                        ),
                      ],
                    ),
            ),
          ),
        ],
      ),
    );
  }

  /// What a settle's band says: on what and when, as you answered when it
  /// settled on your last answer (design page 2's round 2), and once built,
  /// by how many commits.
  String _settledWords(
    Decision decision,
    DecisionEntry settle,
    DateTime now,
    Hours hours,
  ) {
    final when = _when(settle.at, now, hours);
    final answer = look.answer;
    final asYou =
        answer != null &&
        decision.kind != DecisionKind.check &&
        _sameOptions(answer.options, settle.options);
    final settled = decision.kind == DecisionKind.check
        ? '${decision.checkAnswer.given} $when'
        : 'Settled on ${settle.options.isEmpty ? 'none' : settle.options.join(', ')} '
              '$when${asYou ? ', as you answered' : ''}';
    final commits = look.view.commits.length;
    return decision.state == DecisionState.built
        ? '$settled, built by ${countLabel(commits, 'commit')}'
        : settled;
  }

  /// Whether [a] and [b] name the same options, whatever their case.
  static bool _sameOptions(List<String> a, List<String> b) =>
      a.length == b.length &&
      a
          .map((each) => each.toLowerCase())
          .toSet()
          .containsAll(b.map((each) => each.toLowerCase()));

  /// When [at] was, as a settle's band says it: `at 14:44` on its day, and
  /// `on Nov 5` after it.
  static String _when(DateTime at, DateTime now, Hours hours) {
    if (daysUntil(at, now) == 0) return 'at ${hourLabel(at, hours)}';
    return 'on ${dayLabel(at, now)}';
  }

  /// When [_when] of [at] next changes after [now]: at the midnight that
  /// ends its day, and on New Year's Day when its date takes the year.
  static DateTime? _whenChanges(DateTime at, DateTime now) {
    if (daysUntil(at, now) == 0) {
      final day = at.toLocal();
      return DateTime(day.year, day.month, day.day + 1);
    }
    return dayLabelChanges(at, now);
  }
}

/// The band over the decision the panel passed on to as you answered
/// another (design page 2's round 2, `.dband.ans`): what you answered,
/// with what, whom it waits on, and how many are left where you answered
/// it; with Open and its code, which brings it back in the same panel. On a
/// page, what you answered and how many of its questions are left.
class _PassedBand extends ConsumerWidget {
  const _PassedBand({required this.passed});

  final PassedOn passed;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final answered = passed.answered;
    final code = answered.codeLabel;
    final left = passed.left;
    // Your answer waits for Send notes with its page's notes (S136), else
    // on its agent, once the server has it (L607).
    final stands = switch (passed) {
      _ when ref.watch(answerLateProvider(answered.id)) => 'is on its way',
      PassedOn(withNotes: true) => 'waits for Send notes',
      _ => 'waits on ${ref.watch(agentNameProvider(answered.chat))}',
    };
    final words = switch (passed.refusal) {
      // Refused once it passed on (A425's answer 1): it says so where you
      // are, and takes you back with a click.
      final reason? => "$code wasn't answered · $reason",
      null when passed.onPage =>
        '$code answered with ${passed.answer}. Next here, '
            '${left == 1 ? 'the one left' : '1 of the $left left'}.',
      null =>
        '$code answered with ${passed.answer}, and it $stands. Next, '
            '${left == 1 ? 'the one left here' : 'the newest of the $left left here'}.',
    };
    // In the same panel, as passing on kept you where you answered it
    // (navigation.md, *Your answer passes on where you opened it*), going
    // back where it would have (L175).
    // On the phone, its own screen; on a page, its question there (A425).
    void openAnswered() {
      final phone = FormFactor.of(context) == FormFactor.phone;
      if (passed.onPage && !phone) {
        ref
            .read(sidePanelProvider.notifier)
            .showOnPage(PageQuestionShows(answered.id));
        return;
      }
      final here = ref.read(trailProvider.notifier).of(
        ref.read(panelOwnerProvider),
        (PlaceKind.decision, passed.to),
      );
      openDecisionHere(context, ref, answered.id, from: here.from);
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
      decoration: ControlDecoration(color: palette.hoverRaised),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        spacing: 8,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 1),
            child: Glyph(
              passed.refusal == null ? Glyphs.check : Glyphs.alert,
              size: 14,
              color: palette.ink3,
            ),
          ),
          Expanded(
            child: Text(
              words,
              style: TextStyle(
                fontSize: FontSizes.s,
                height: 1.35,
                color: palette.ink2,
              ),
            ),
          ),
          if (!passed.onPage || passed.refusal != null)
            TouchTarget.heard(
              child: MouseRegion(
                cursor: SystemMouseCursors.click,
                child: Unselected(
                  child: GestureDetector(
                    onTap: openAnswered,
                    child: Semantics(
                      link: true,
                      child: Text(
                        'Open $code',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          height: 1.35,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                          decoration: TextDecoration.underline,
                          decorationColor: palette.line2,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// When you answered, at [at], as a decision's band and your option say it
/// on [now]'s day: `at 14:41`, or the day it was.
String answeredWhen(DateTime at, DateTime now, Hours hours) =>
    _Band._when(at, now, hours);

/// When [answeredWhen] of [at] next changes after [now].
DateTime? answeredWhenChanges(DateTime at, DateTime now) =>
    _Band._whenChanges(at, now);

/// What a decision's band tells: what its agent goes on with, your answer
/// it waits on its agent with, its agent's reply that puts it back on you,
/// or its settle.
enum _BandKind { goes, answered, back, settled, withdrawn }

/// The question (the decisions page's `.dq`), over the decision and over
/// its history, as its bubble reads it (A69).
class DecisionQuestion extends StatelessWidget {
  const DecisionQuestion(
    this.question, {
    super.key,
    this.size = (size: 16, height: 1.35),
  });

  final String question;

  /// How large it is where it stands, its type's size and its line's height.
  final ({double size, double? height}) size;

  @override
  Widget build(BuildContext context) => MessageLine(
    question,
    style: TextStyle(
      fontSize: size.size,
      fontWeight: FontWeight.w600,
      height: size.height,
      color: Palette.of(context).ink,
    ),
  );
}

/// The question [look]'s decision asks, marked as changed until you leave it
/// once a patch rewrote it, after its words as an option's is after its
/// title; with its context changed too, the one mark under it says so.
class _Asked extends StatelessWidget {
  const _Asked(this.look);

  final _Look look;

  @override
  Widget build(BuildContext context) {
    final question = DecisionQuestion(
      look.view.question,
      size: look.sizes.question,
    );
    if (!look.changed.contains('q') || look.contextMarked) return question;
    return Wrap(
      spacing: 10,
      runSpacing: 4,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [question, const _Changed()],
    );
  }
}

/// [look]'s context, its embeds where the agent wrote them (the decisions
/// page's `.dctx` and `.embeds`), marked as changed over it until you leave
/// the decision once a patch rewrote it.
class _Context extends StatelessWidget {
  const _Context(this.look, {this.measure = false});

  final _Look look;

  /// Whether its lines keep a reading measure, 96 of its type's figures
  /// (the expanded decision's `.dctx`, `max-width: 96ch`).
  final bool measure;

  @override
  Widget build(BuildContext context) {
    final _Look(:view, :sizes) = look;
    final style = DefaultTextStyle.of(context).style.merge(
      TextStyle(
        fontSize: sizes.context.size,
        height: sizes.context.height,
        color: Palette.of(context).ink2,
      ),
    );
    Widget words = DefaultTextStyle(
      style: style,
      // The lines the server read of its code references.
      child: DecisionText(
        view.context,
        code: view.codeIn('ctx'),
        said: look.said,
      ),
    );
    if (look.contextMarked) {
      words = Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 6,
        children: [
          const Align(
            alignment: AlignmentDirectional.centerStart,
            child: _Changed(),
          ),
          words,
        ],
      );
    }
    if (!measure) return words;
    final figure = TextPainter(
      text: TextSpan(text: '0', style: style),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = figure.width * 96;
    figure.dispose();
    return ConstrainedBox(
      constraints: BoxConstraints(maxWidth: width),
      child: words,
    );
  }
}

/// The capture bar (the decisions page's `.capbar`): one switch for each
/// part of the captures' names with more than one value, the states, the
/// widths and the themes, which shows every option's capture at once. On
/// the phone (`.phone .capbar`), under each option's capture, it is
/// centred, with no Captures before it, and its switches are larger.
class CaptureBar extends ConsumerWidget {
  const CaptureBar({
    super.key,
    required this.id,
    required this.parts,
    required this.shown,
  });

  final DecisionId id;
  final CaptureParts parts;
  final CaptureShown shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final choose = ref.read(captureChoiceProvider(id).notifier);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Wrap(
      spacing: 6,
      runSpacing: 6,
      alignment: phone ? WrapAlignment.center : WrapAlignment.start,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        if (!phone)
          Padding(
            padding: const EdgeInsets.only(right: 2),
            child: Text(
              'Captures',
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ),
        if (parts.states.length > 1)
          _Switch<String>(
            values: parts.states,
            chosen: shown.state,
            large: phone,
            label: (state) => '${state[0].toUpperCase()}${state.substring(1)}',
            onChosen: choose.chooseState,
          ),
        if (parts.widths.length > 1)
          _Switch<int>(
            values: parts.widths,
            chosen: shown.width,
            large: phone,
            label: (width) => '$width',
            onChosen: choose.chooseWidth,
          ),
        if (parts.themes.length > 1)
          _Switch<String>(
            values: parts.themes,
            chosen: shown.theme,
            large: phone,
            label: (theme) => '${theme[0].toUpperCase()}${theme.substring(1)}',
            glyph: (theme) => switch (theme) {
              'light' => Glyphs.sun,
              'dark' => Glyphs.moon,
              _ => null,
            },
            onChosen: choose.chooseTheme,
          ),
      ],
    );
  }
}

/// One switch of the capture bar (app.css's `.tabs`, small as the bar's):
/// its values side by side, the chosen one raised on the page's ground, each
/// its words, or its icon, as the themes' sun and moon, named for screen
/// readers. [large], as on the phone, each is taller and wider, its words
/// larger.
class _Switch<T> extends StatelessWidget {
  const _Switch({
    required this.values,
    required this.chosen,
    required this.label,
    required this.onChosen,
    this.glyph,
    this.large = false,
  });

  final List<T> values;
  final T chosen;
  final String Function(T value) label;
  final GlyphData? Function(T value)? glyph;
  final ValueChanged<T> onChosen;
  final bool large;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final brightness = Theme.of(context).brightness;
    // Its well a control as tall as its tabs and the room around them, each
    // tab inside it, its corner the well's less that room (look.md,
    // *Corners*).
    final tall = large ? 26.0 : 22.0;
    final well = Radii.control(tall + 2 * 2);
    return Container(
      padding: const EdgeInsets.all(2),
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(well),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: 2,
        children: [
          for (final value in values)
            Control(
              says: ControlSays.label,
              label: label(value),
              selected: value == chosen,
              onTap: () => onChosen(value),
              words: ControlWords.apart,
              least: 0,
              child: StateFade(
                on: value == chosen,
                builder: (context, t, _) {
                  final icon = glyph?.call(value);
                  return Container(
                    height: tall,
                    width: icon == null ? null : (large ? 30 : 24),
                    padding: icon == null
                        ? EdgeInsets.symmetric(horizontal: large ? 9 : 8)
                        : null,
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: palette.page.withValues(alpha: t),
                      borderRadius: BorderRadius.circular(
                        Radii.inside(well, 2),
                      ),
                      boxShadow: [
                        for (final shadow in Shadows.raised(brightness))
                          BoxShadow(
                            color: shadow.color.withValues(
                              alpha: shadow.color.a * t,
                            ),
                            offset: shadow.offset,
                            blurRadius: shadow.blurRadius,
                          ),
                      ],
                    ),
                    child: icon != null
                        ? Glyph(
                            icon,
                            size: 13,
                            color: Color.lerp(palette.ink2, palette.ink, t),
                          )
                        : Text(
                            label(value),
                            style: TextStyle(
                              fontSize: large ? 12.5 : 11.5,
                              fontWeight: FontWeight.w500,
                              height: 1,
                              color: Color.lerp(palette.ink2, palette.ink, t),
                            ),
                          ),
                  );
                },
              ),
            ),
        ],
      ),
    );
  }
}

/// What an option says, wherever its decision stands: whether it was
/// chosen, is yours or was left out, and what it has.
@immutable
class _Says {
  const _Says(this.look, this.option);

  final _Look look;
  final DecisionBlock option;

  bool _in(List<String>? options) =>
      options?.any((each) => each.toLowerCase() == option.id.toLowerCase()) ??
      false;

  /// Whether its decision is settled, once its thread has the settle, which
  /// names the choice, however the decision's row and its thread come in. An
  /// older version, read-only, came before any settle.
  bool get settled =>
      !look.readOnly && _settled(look.decision) && look.view.settle != null;

  /// Whether the settle chose it, or another, which deletes its captures.
  bool get chosen => settled && _namedAtSettle;
  bool get gone => settled && !chosen;

  bool get _namedAtSettle => _in(look.view.settle?.options);

  /// Whether news of its settle came, its row's or its thread's, whichever
  /// is first: the server tells the two apart, and neither waits for the
  /// other. A note or an answer of yours after a settle opens it again.
  bool get settles =>
      !look.readOnly && (_settled(look.decision) || _threadSettles);
  bool get _threadSettles =>
      look.view.thread
          .where(
            (entry) => switch (entry.kind) {
              DecisionEntryKind.settle ||
              DecisionEntryKind.note ||
              DecisionEntryKind.answer => true,
              _ => false,
            },
          )
          .lastOrNull
          ?.kind ==
      DecisionEntryKind.settle;

  /// Whether that news leaves it out, as far as it has come: its row alone
  /// names no option.
  bool get leftOut => settles && !_namedAtSettle;

  /// Withdrawn, none was chosen, and none takes a pick (S83).
  bool get withdrawn =>
      !look.readOnly && look.decision.state == DecisionState.withdrawn;

  bool get picked => look.picked.contains(option.id);

  /// Whether your latest answer is of it, until its decision is settled:
  /// while it locks the options, as the decision has it, from the frame you
  /// give it, on its way too (L607).
  bool get yours =>
      !settled &&
      _in(switch (look.decision.answered) {
        final answered? when look.locked => [
          for (final option in answered) option.id,
        ],
        _ => look.answer?.options,
      });

  /// Whether it is ticked: chosen, or yours while your answer locks its
  /// options (design page 2's round 2).
  bool get ticked => chosen || (look.locked && yours);

  /// Whether, picked, the page beside it shows its state.
  bool get onThePage => !settled && look.onThePage(option);

  /// Its capture at the bar's choice; none without captures, or once the
  /// settle deleted them.
  String? get capture => gone ? null : look.shown?.nameOf(option.id);

  /// What it has, under its words: its captures, kept or deleted at the
  /// settle, or your answer in their place, whether its agent goes on with
  /// it, and the notes pinned to it or to its captures. Not how many
  /// captures where they aren't [counted], as where they show whole, until
  /// the settle freezes them.
  List<String> what({bool counted = true}) {
    final had = look.capturesOf(option);
    final notes = look.readOnly ? 0 : look.view.notesOn(option);
    final decision = look.decision;
    final goesOn =
        !look.readOnly &&
        decision.state == DecisionState.notBlocking &&
        decision.goesOnWith?.toLowerCase() == option.id.toLowerCase();
    return [
      if (gone && look.captures.isNotEmpty)
        'Its captures were deleted at settle'
      else if (yours)
        ['Your answer', ?look.answeredWhen].join(', ')
      else if (had > 0 && (counted || settled))
        '${countLabel(had, 'capture')}${settled ? ', frozen' : ''}',
      if (goesOn) _goesOnMeanwhile(decision, look.chat, 'this one'),
      if (notes > 0) countLabel(notes, 'note'),
    ];
  }

  /// Its title's ink, muted once it can't be chosen, and its words'.
  Color ink(Palette palette) => gone || withdrawn ? palette.ink3 : palette.ink;
  Color words(Palette palette) => gone ? palette.ink3 : palette.ink2;
}

/// That [chat] goes on with [option] of [decision], and, while you haven't
/// answered it, that it's until you do: the option needn't be the one its
/// agent recommends (the owner, 2026-12-28; L728).
String _goesOnMeanwhile(Decision decision, String chat, String option) =>
    '$chat goes on with $option'
    '${decision.answered == null ? ' until you answer' : ''}';

/// The tick of an option that is chosen, or yours ([_Says.ticked]).
class _Tick extends StatelessWidget {
  const _Tick({this.size = 14});

  final double size;

  @override
  Widget build(BuildContext context) =>
      Glyph(Glyphs.check, size: size, color: Palette.of(context).positive);
}

/// An option (the decisions page's `.dopt`, and `.dx-col` in the whole
/// window): a radio button, a checkbox, or, once settled, a tick for the
/// chosen one; its letter or number, its title with Recommended as a tag,
/// its words, its capture at the bar's choice, and what it has
/// ([_Says.what]); picked, a page's question's says On the page, with the
/// eye, while the page beside it shows its state (asks/p1 A). While the
/// decision is open, a click anywhere on it picks it, or unpicks it: its
/// ground takes the accent's tint as its radio button or checkbox fills
/// (motion.md, *A decision*).
///
/// On the phone's page of its question it is in brief (`.pd-o`): its
/// letter, its title, and what it has in one line under it, Recommended
/// first, a tap opening its own page ([onOpen]), as its chevron says. Once
/// it can't be chosen, it has none, and the ticked one its tick there
/// (design page 2's round 2, Answered, opened again).
class _Option extends StatefulWidget {
  const _Option({required this.look, required this.option, this.onOpen});

  final _Look look;
  final DecisionBlock option;

  /// Opens its own page, in brief; null where it stands whole.
  final VoidCallback? onOpen;

  @override
  State<_Option> createState() => _OptionState();
}

class _OptionState extends State<_Option> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final look = widget.look;
    final option = widget.option;
    final says = _Says(look, option);
    final onOpen = widget.onOpen;
    final onPick = look.onPick;
    void pick() => onPick?.call(option);
    final onTap = onOpen ?? (onPick == null ? null : pick);
    // Its card, a box in the page (look.md, *Corners*).
    final radius = BorderRadius.circular(Radii.card);
    final column = look.layout == DecisionLayout.whole;
    final padding = switch (look.layout) {
      DecisionLayout.pages => const EdgeInsets.symmetric(
        horizontal: 14,
        vertical: 12,
      ),
      DecisionLayout.whole => const EdgeInsets.fromLTRB(16, 14, 16, 16),
      DecisionLayout.column => const EdgeInsets.fromLTRB(12, 10, 12, 11),
    };
    // A radio button or a checkbox, picked or not, and once settled, the
    // choice made, with what it holds read after it; in brief, a button
    // that says it all, ticked or not once it can't be chosen.
    final brief = onOpen != null;
    return TouchTarget.heard(
      child: Semantics(
        explicitChildNodes: !brief,
        label: brief ? null : '${option.id}. ${option.title ?? ''}',
        button: brief ? true : null,
        selected: brief ? says.ticked || says.picked : null,
        checked: brief && !_locked ? null : says.ticked || says.picked,
        inMutuallyExclusiveGroup: brief
            ? null
            : look.decision.kind == DecisionKind.one,
        enabled: onTap != null,
        // In brief its own tap says it.
        onTap: brief ? null : onTap,
        child: MouseRegion(
          cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
          onEnter: (_) => setState(() => _hovered = true),
          onExit: (_) => setState(() => _hovered = false),
          child: Unselected(
            joins: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              excludeFromSemantics: !brief,
              // Its ground takes the raised hover's tint while the pointer is
              // on one that takes a pick, and the accent's once it is picked
              // (the page's `.dopt:hover` and `.dopt.on`), each as a small change
              // of state.
              child: _PatchFlash(
                patched: look.patched[option.id],
                radius: radius,
                child: StateFade(
                  on: _hovered && onPick != null,
                  builder: (context, hover, body) => StateFade(
                    on: says.picked,
                    builder: (context, on, body) => Container(
                      padding: padding,
                      decoration: BoxDecoration(
                        color: Color.lerp(
                          Color.lerp(
                            palette.surface,
                            palette.hoverRaised,
                            hover,
                          ),
                          palette.accentSoft,
                          on,
                        ),
                        borderRadius: radius,
                      ),
                      child: body,
                    ),
                    child: body,
                  ),
                  child: brief
                      ? _brief(palette, says)
                      : _whole(palette, says, column: column, padding: padding),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Whether it can't be chosen: your answer locks it, or its decision
  /// closed.
  bool get _locked => widget.look.locked || !widget.look.decision.open;

  /// It in brief, on the phone's page of its question.
  Widget _brief(Palette palette, _Says says) {
    final look = widget.look;
    final option = widget.option;
    final locked = _locked;
    final line = [
      if (option.recommended) 'Recommended',
      ...says.what(),
    ].join(' · ');
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 3,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            SizedBox(
              width: 20,
              child: Text(
                option.id,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  height: 1.4,
                  color: palette.ink2,
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Wrap(
                spacing: 10,
                runSpacing: 2,
                crossAxisAlignment: WrapCrossAlignment.center,
                children: [
                  MessageLine(
                    option.title ?? '',
                    style: TextStyle(
                      fontSize: FontSizes.l,
                      fontWeight: FontWeight.w600,
                      color: locked && !says.ticked
                          ? palette.ink3
                          : palette.ink,
                    ),
                  ),
                  if (look.changed.contains(option.id))
                    _Changed(picked: says.picked),
                ],
              ),
            ),
            if (!locked || says.ticked) ...[
              const SizedBox(width: 10),
              Glyph(
                says.ticked ? Glyphs.check : Glyphs.chevronRight,
                size: 16,
                color: palette.ink4,
              ),
            ],
          ],
        ),
        if (line.isNotEmpty)
          Padding(
            padding: const EdgeInsets.only(left: 30),
            child: Text(
              line,
              style: TextStyle(
                fontSize: look.sizes.line.size,
                color: palette.ink3,
              ),
            ),
          ),
      ],
    );
  }

  /// It whole, in the decision's one column, or a [column] of its own in the
  /// whole window, [padding] within its card.
  Widget _whole(
    Palette palette,
    _Says says, {
    required bool column,
    required EdgeInsets padding,
  }) {
    final look = widget.look;
    final option = widget.option;
    final sizes = look.sizes;
    final mark = Padding(
      padding: EdgeInsets.only(top: says.ticked ? 3 : 2),
      child: SizedBox.square(
        dimension: 16,
        child: says.ticked
            ? const _Tick()
            : says.settled || look.readOnly || says.withdrawn || look.locked
            ? null
            : ChoiceMark(
                several: look.decision.kind == DecisionKind.several,
                picked: says.picked,
              ),
      ),
    );
    final head = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        mark,
        const SizedBox(width: 8),
        // Its letter and title are its label already.
        SizedBox(
          width: 14,
          child: ExcludeSemantics(
            child: Text(
              option.id,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                height: 20 / 12,
                color: palette.ink2,
              ),
            ),
          ),
        ),
        const SizedBox(width: 8),
        Expanded(
          child: Wrap(
            spacing: 10,
            runSpacing: 2,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              ExcludeSemantics(child: _OptionTitle(says)),
              if (option.recommended) const Recommended(),
              if (look.changed.contains(option.id))
                _Changed(picked: says.picked),
            ],
          ),
        ),
      ],
    );
    // Under its title, in a column across its whole width.
    final indent = EdgeInsets.only(left: column ? 0 : 46);
    final what = says.what();
    final capture = says.capture;
    return GlideColumn(
      gap: column ? 8 : 5,
      children: [
        KeyedSubtree(key: const ValueKey('head'), child: head),
        if (option.text.isNotEmpty || capture != null)
          Padding(
            key: const ValueKey('words'),
            padding: indent,
            child: WordsAndPicture(
              words: option.text.isEmpty ? null : _OptionWords(says),
              own: look.sizeOf(capture),
              gap: column ? 8 : 5,
              // It folds away in place as the decision settles on another
              // (motion.md).
              picture: capture == null
                  ? null
                  : _capture(
                      look,
                      option,
                      capture,
                      key: look.wellOf(option),
                      onOpen: look.opens(context, option),
                      // A picture inside its option's card: the card's corner
                      // less the room around it.
                      radius: Radii.inside(
                        Radii.card,
                        padding.left + indent.left,
                      ),
                    ),
            ),
          ),
        if (what.isNotEmpty || says.onThePage)
          Padding(
            key: const ValueKey('what'),
            padding: indent,
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              children: [
                // Its state on the page beside it (the asks page's `.dm`).
                if (says.onThePage)
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Glyph(Glyphs.eye, size: 13, color: palette.accent),
                      Text(
                        'On the page',
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                      ),
                    ],
                  ),
                for (final words in what)
                  Text(
                    words,
                    style: TextStyle(
                      fontSize: sizes.line.size,
                      color: palette.ink3,
                    ),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// An option's title where it stands whole, on the phone its own page's.
class _OptionTitle extends StatelessWidget {
  const _OptionTitle(this.says);

  final _Says says;

  @override
  Widget build(BuildContext context) {
    final size = says.look.sizes.title;
    return MessageLine(
      says.option.title ?? '',
      style: TextStyle(
        fontSize: size.size,
        fontWeight: FontWeight.w600,
        height: size.height,
        color: says.ink(Palette.of(context)),
      ),
    );
  }
}

/// An option's words, its embeds where the agent wrote them.
class _OptionWords extends StatelessWidget {
  const _OptionWords(this.says);

  final _Says says;

  @override
  Widget build(BuildContext context) {
    final _Says(:look, :option) = says;
    final size = look.sizes.words;
    return DefaultTextStyle.merge(
      style: TextStyle(
        fontSize: size.size,
        height: size.height,
        color: says.words(Palette.of(context)),
      ),
      child: DecisionText(
        option.text,
        code: look.view.codeIn(option.id),
        said: look.said,
      ),
    );
  }
}

/// [option]'s capture [name], at the bar's choice, its corners [radius],
/// which a click opens whole where it has an [onOpen].
Widget _capture(
  _Look look,
  DecisionBlock option,
  String name, {
  Key? key,
  required double radius,
  VoidCallback? onOpen,
}) => CaptureWell(
  key: key,
  name: look.view.captures.contains(name) ? name : null,
  label:
      '${option.id}, ${look.shown!.state}, ${look.shown!.width}, '
      '${look.shown!.theme}',
  bytes: look.kept[name]?.bytes,
  read: look.kept[name]?.reading ?? look.view.capturesReading,
  shape: look.sizeOf(name),
  radius: radius,
  onOpen: onOpen,
);

/// An option's page on the phone (the decisions page's phone, Option A and
/// Option B): its capture at the bar's choice, as large as fits, with the
/// capture bar under it, which switches every option's at once and stays as
/// you left it from page to page; then its letter or number and its title,
/// Recommended when it is, its words, and what else it has. With no
/// captures, it has no capture or bar. Words too long for the page scroll
/// under the capture, which keeps at least [OptionRoom.least] of its
/// height.
///
/// The page you're on doesn't change as its decision is settled (A434): its
/// words, its picture and its height stay as they were, and your place in
/// them, until you leave it, by turning it or closing the decision. The
/// settle's news comes in three, in any order: the decision's row, its
/// thread's settle, and the list of its captures without those it deleted.
/// It shows around the page, in the foot, and in its bar where it was
/// settled on another option, which deletes this one's captures: with no
/// other picture to switch to, it stands off from the first of the three.
/// Come back to, it says how it was settled, with no picture or bar then.
class _OptionPage extends HookWidget {
  const _OptionPage({
    super.key,
    required this.look,
    required this.option,
    required this.parts,
  });

  final _Look look;
  final DecisionBlock option;
  final CaptureParts parts;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final now = _Says(look, option);
    // What it says: as before any news of the settle, where you were on it.
    final last = useRef(now);
    if (!now.settles || last.value.settles) last.value = now;
    final says = last.value;
    final stays = now.settles && !says.settles;
    final what = says.what(counted: false);
    final words = _PatchFlash(
      patched: says.look.patched[option.id],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Wrap(
            spacing: 10,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              if (says.ticked) const _Tick(size: 16),
              Text(
                option.id,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                  color: palette.ink2,
                ),
              ),
              _OptionTitle(says),
              if (option.recommended) const Recommended(),
              if (says.look.changed.contains(option.id))
                _Changed(picked: says.picked),
            ],
          ),
          if (says.option.text.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 12),
              child: _OptionWords(says),
            ),
          Fold(
            fades: true,
            child: what.isEmpty
                ? null
                : Padding(
                    padding: const EdgeInsets.only(top: 12),
                    child: Text(
                      what.join(' · '),
                      style: TextStyle(
                        fontSize: look.sizes.line.size,
                        color: palette.ink3,
                      ),
                    ),
                  ),
          ),
        ],
      ),
    );
    // How far down the page its words' scroll starts, as its picture and
    // its bar over it leave it.
    final starts = useValueNotifier(0.0);
    const padding = EdgeInsets.fromLTRB(16, 6, 16, 10);
    // Its picture, the last it showed: another takes its place where there
    // is one to draw, and never the want of one, as once the settle took the
    // name of the one it drew off the list. One it never drew reads Missing.
    final picture = useRef<({_Says says, CaptureParts parts, bool drawn})?>(
      null,
    );
    final had = picture.value;
    final names = look.view.captures;
    final name = now.capture;
    final listed = names.contains(name);
    final left = had != null && had.drawn && !names.contains(had.says.capture);
    if (had == null || listed || (name != null && !left)) {
      picture.value = (
        says: now,
        parts: parts,
        drawn:
            listed &&
            (look.kept.containsKey(name) ||
                (had != null && had.drawn && had.says.capture == name)),
      );
    }
    final pictured = picture.value!;
    final capture = pictured.says.capture;
    // With none of its pictures left to switch to, its bar stands off.
    final off = now.leftOut || (left && look.capturesOf(option) == 0);
    // One scroll, with a picture over it or none: your place in its words
    // stays as its first picture comes (A567).
    final (outer, inner) = capture == null
        ? (EdgeInsets.zero, padding)
        : (padding, EdgeInsets.zero);
    final room = OptionRoom(
      above: outer.top,
      starts: starts,
      // A picture alone in the page, a box (look.md, *Corners*).
      capture: capture == null
          ? null
          : _capture(pictured.says.look, option, capture, radius: Radii.card),
      bar: capture == null
          ? null
          : IgnorePointer(
              ignoring: off,
              child: Opacity(
                opacity: off ? .45 : 1,
                child: CaptureBar(
                  id: look.decision.id,
                  parts: pictured.parts,
                  shown: pictured.says.look.shown!,
                ),
              ),
            ),
      // Its words are what you read there, whose top stays as its agent
      // changes them (A567).
      words: GlideScrollView(
        bars: BarsAt.head,
        scrollbar: true,
        padding: inner,
        child: StillList.read(
          starts: starts,
          padding: inner,
          child: StillItem(
            id: option.id,
            child: InColumn(child: words),
          ),
        ),
      ),
    );
    final page = ThreadKeyboard(
      child: Padding(padding: outer, child: room),
    );
    // The foot gives back the room of its Answer as it's settled, which the
    // page leaves empty under it: as tall as it last stood with no keyboard,
    // and while one is up as it was settled, as it stood over it.
    final stood = useRef<({double? bare, double full})?>(null);
    return LayoutBuilder(
      builder: (context, room) {
        final view = View.of(context);
        final keyboard = view.viewInsets.bottom;
        final under =
            math.max(keyboard, view.viewPadding.bottom) / view.devicePixelRatio;
        if (!stays) {
          stood.value = (
            bare: keyboard > 0 ? stood.value?.bare : room.maxHeight,
            full: room.maxHeight + under,
          );
        }
        final (:bare, :full) =
            stood.value ?? (bare: null, full: double.infinity);
        final height = [room.maxHeight, full - under, ?bare].reduce(math.min);
        return Align(
          alignment: Alignment.topCenter,
          child: SizedBox(height: math.max(0, height), child: page),
        );
      },
    );
  }
}

/// An option's page's parts, as [OptionRoom] lays them.
enum OptionPart { capture, bar, words }

/// The room of an option's page, laid out as the page draws it (`.pd-cap`,
/// `.pd-ot`, `.pd-od`): the [capture] at the top, in its middle, as large as
/// the room the bar and the words leave it; the [bar] 8 under it, in its
/// middle; the [words] 12 under that. The words take what they need, leaving
/// the capture at least [least] tall, and scroll past that. With no capture,
/// the words' scroll is the whole room.
class OptionRoom
    extends SlottedMultiChildRenderObjectWidget<OptionPart, RenderBox> {
  const OptionRoom({
    super.key,
    required this.above,
    required this.starts,
    required this.capture,
    required this.bar,
    required this.words,
  });

  /// The capture's least height.
  static const least = 160.0;

  /// How far down its page it stands.
  final double above;

  /// Told how far down the page the words start, over a capture as small as
  /// they leave it once they scroll ([StillList.starts]).
  final ValueNotifier<double> starts;

  final Widget? capture;
  final Widget? bar;
  final Widget words;

  @override
  Iterable<OptionPart> get slots => OptionPart.values;

  @override
  Widget? childForSlot(OptionPart slot) => switch (slot) {
    OptionPart.capture => capture,
    OptionPart.bar => bar,
    OptionPart.words => words,
  };

  @override
  SlottedContainerRenderObjectMixin<OptionPart, RenderBox> createRenderObject(
    BuildContext context,
  ) => _RenderOptionRoom(above, starts);

  @override
  void updateRenderObject(BuildContext context, RenderObject renderObject) =>
      (renderObject as _RenderOptionRoom)
        ..above = above
        ..starts = starts;
}

class _RenderOptionRoom extends RenderBox
    with SlottedContainerRenderObjectMixin<OptionPart, RenderBox> {
  _RenderOptionRoom(this._above, this.starts);

  ValueNotifier<double> starts;

  double _above;
  set above(double value) {
    if (value == _above) return;
    _above = value;
    markNeedsLayout();
  }

  /// How far the bar stands under the capture, and the words under the bar.
  static const _overBar = 8.0;
  static const _overWords = 12.0;

  @override
  Iterable<RenderBox> get children => [
    for (final part in OptionPart.values) ?childForSlot(part),
  ];

  @override
  Size computeDryLayout(BoxConstraints constraints) => constraints.biggest;

  @override
  void performLayout() {
    size = constraints.biggest;
    final capture = childForSlot(OptionPart.capture);
    final bar = childForSlot(OptionPart.bar);
    final words = childForSlot(OptionPart.words)!;
    if (capture == null || bar == null) {
      _startAt(_above);
      words.layout(BoxConstraints.tight(size));
      _place(words, Offset.zero);
      return;
    }
    final across = BoxConstraints(maxWidth: size.width);
    bar.layout(across, parentUsesSize: true);
    // What the capture and the words share.
    final room = math.max(
      0.0,
      size.height - bar.size.height - _overBar - _overWords,
    );
    double laid(double most) {
      capture.layout(across.copyWith(maxHeight: most), parentUsesSize: true);
      return capture.size.height + _overBar;
    }

    final least = math.min(OptionRoom.least, room);
    var barTop = laid(least);
    _startAt(_above + barTop + bar.size.height + _overWords);
    words.layout(
      across.copyWith(maxHeight: room - least),
      parentUsesSize: true,
    );
    // Words that need less leave the capture more.
    if (words.size.height < room - least) {
      barTop = laid(room - words.size.height);
    }
    double middle(RenderBox part) => (size.width - part.size.width) / 2;
    _place(capture, Offset(middle(capture), 0));
    _place(bar, Offset(middle(bar), barTop));
    _place(words, Offset(0, barTop + bar.size.height + _overWords));
  }

  /// Tells the words' scroll where it starts, so that it's laid out again
  /// with it, in this layout.
  void _startAt(double top) {
    if (starts.value == top) return;
    invokeLayoutCallback<BoxConstraints>((_) => starts.value = top);
  }

  static void _place(RenderBox part, Offset at) =>
      (part.parentData! as BoxParentData).offset = at;

  @override
  void paint(PaintingContext context, Offset offset) {
    for (final part in children) {
      context.paintChild(
        part,
        offset + (part.parentData! as BoxParentData).offset,
      );
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      children.toList().reversed.any(
        (part) => result.addWithPaintOffset(
          offset: (part.parentData! as BoxParentData).offset,
          position: position,
          hitTest: (result, position) =>
              part.hitTest(result, position: position),
        ),
      );
}

/// The foot under a page on the phone (`.pd-foot`): the decision's one foot
/// ([DecisionFoot]), the same on every page, and under its box what the page
/// gives (decisions.md, *The phone answers on the option's screen*). On the
/// question's page the box's ↑ sends your words as a note on the question,
/// and a check has Done under it; on an [option]'s, Answer, which names the
/// option, as `Answer B`, and answers with it and your words at once, or of
/// several, its tick beside Answer, which names what you ticked, as
/// `Answer A, C`, and answers with that. The box stays as you swipe,
/// your words and the keys with it. What you tick is what you picked in the
/// decision's box, on any device ([decisionFieldProvider]; A553).
class _PageFoot extends ConsumerWidget {
  const _PageFoot({
    required this.look,
    required this.option,
    required this.whenGiven,
  });

  final _Look look;

  /// The option whose page shows; null for the question's.
  final DecisionBlock? option;

  final PassOn Function() whenGiven;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final _Look(:decision, :view) = look;
    final id = decision.id;
    final picked = ref.watch(
      decisionFieldProvider(id).select((field) => field.picked),
    );
    final going = ref.watch(answersGoingProvider.select((all) => all[id]));
    // What the page's Answer answers with: its option, or of several, what
    // you ticked; none until you tick, as your answer that waits for Send
    // notes shows as the ticks until you tick again (L218).
    final answer = switch (option) {
      null => null,
      final option when decision.kind == DecisionKind.several => FootAnswer.of(
        switch (answeredWith(view, picked: picked, going: going)) {
          [] => null,
          final options => options,
        },
        // The page's, so that its tick stays in place as you tick it.
        key: option.id,
        beside: _TickButton(decision: decision, option: option),
      ),
      final option => FootAnswer.of([option.id]),
    };
    return DecisionFoot(
      decision: decision,
      view: view,
      shown: look.shown,
      answer: answer,
      whenGiven: whenGiven,
    );
  }
}

/// An option's page's tick on the phone, of several choices, beside Answer,
/// which answers with what you ticked on every page, quiet until you tick
/// one (the decisions page's phone, Answer, How it behaves 2).
class _TickButton extends ConsumerWidget {
  const _TickButton({required this.decision, required this.option});

  final Decision decision;
  final DecisionBlock option;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = decision.id;
    final (:picked, :repicked) = ref.watch(
      decisionFieldProvider(
        id,
      ).select((field) => (picked: field.picked, repicked: field.repicked)),
    );
    final going = ref.watch(answersGoingProvider.select((all) => all[id]));
    final given = going != null && !going.note;
    // Your answer that waits for Send notes shows as the ticks until you
    // tick again (L218), and one on its way as it gave them, taking no press
    // (L197).
    final ticks = given
        ? going.options
        : picksOf(decision, picked: picked, repicked: repicked);
    final ticked = ticks.contains(option.id);
    return MergeSemantics(
      child: Semantics(
        selected: ticked,
        child: Button(
          label: ticked ? 'Ticked' : 'Tick ${option.id}',
          glyph: ticked ? Glyphs.check : null,
          wide: true,
          onPressed: given
              ? null
              : () => ref
                    .read(decisionFieldProvider(id).notifier)
                    .pick(decision, option.id),
        ),
      ),
    );
  }
}

/// An option's radio button, or its checkbox with [several] (app.css's
/// `input.ui`). Picked, its ring takes the accent and it fills, with the
/// accent's dot, or with the tick on the accent (`:checked`), as a choice
/// fills (motion.md, *A decision*). A review's change marks its box with
/// it too, on the positive's colour (A101; round 2's `.cbox`).
class ChoiceMark extends StatelessWidget {
  const ChoiceMark({
    super.key,
    required this.several,
    required this.picked,
    this.color,
    this.check,
    this.edge,
  });

  final bool several;
  final bool picked;

  /// What it fills with, picked: the accent's, unless given.
  final Color? color;

  /// What a checkbox's ✓ is drawn in on that: what stands on the accent, unless
  /// given.
  final Color? check;

  /// Its edge, unpicked: the fourth ink, unless given, as a review's change
  /// in front of you rings its box in the accent (round 5's `.ck.front`).
  final Color? edge;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final fill = color ?? palette.accent;
    return StateFade(
      on: picked,
      // On the screen's pixels, its ring as thick as the whole pixels it
      // covers, as a browser snaps the page's 1.5 px border. A checkbox is a
      // control, its corner its height's (look.md, *Corners*).
      builder: (context, t, _) => LayoutBuilder(
        builder: (context, room) => WholePixelBox(
          decoration: BoxDecoration(
            color: several ? Color.lerp(palette.page, fill, t) : palette.page,
            shape: several ? BoxShape.rectangle : BoxShape.circle,
            borderRadius: several
                ? BorderRadius.circular(Radii.control(room.maxHeight))
                : null,
            border: PixelBorder.allOf(
              context,
              color: Color.lerp(edge ?? palette.ink4, fill, t)!,
              width: 1.5,
            ),
          ),
          child: Center(
            child: several
                ? Opacity(
                    opacity: t,
                    child: Glyph(
                      Glyphs.check,
                      size: 12,
                      color: check ?? palette.onAccent,
                    ),
                  )
                : Container(
                    width: 7 * t,
                    height: 7 * t,
                    decoration: BoxDecoration(
                      color: fill,
                      shape: BoxShape.circle,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

/// What a patch changed since the newest version you had seen as the
/// decision opened, as an option's tag (the decisions page's `.chg`), until
/// you leave the decision. On a picked option it takes the page's ground.
class _Changed extends StatelessWidget {
  const _Changed({this.picked = false});

  final bool picked;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return StateFade(
      on: picked,
      builder: (context, on, _) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 5, vertical: 2),
        decoration: ControlDecoration(
          color: Color.lerp(palette.hoverRaised, palette.page, on),
        ),
        child: Text(
          'changed',
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: 10.5,
            fontWeight: FontWeight.w500,
            height: 1,
            color: palette.ink2,
          ),
        ),
      ),
    );
  }
}

/// A block a patch changes, which flashes once as the patch lands while you
/// look, and settles (motion.md, *A decision*: `--flash`); a block shown
/// patched already doesn't.
class _PatchFlash extends StatefulWidget {
  const _PatchFlash({
    required this.patched,
    this.radius = const BorderRadius.all(Radius.circular(Radii.flashMark)),
    required this.child,
  });

  /// The version its newest patch made, if any: a newer one flashes it.
  final int? patched;

  final BorderRadius radius;
  final Widget child;

  @override
  State<_PatchFlash> createState() => _PatchFlashState();
}

class _PatchFlashState extends State<_PatchFlash>
    with SingleTickerProviderStateMixin {
  // At rest it has settled, the flash gone.
  late final _settle = AnimationController(vsync: this, value: 1);
  late final _settling = Motion.curved(_settle);

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _settle.duration = Motion.of(context).long;
  }

  @override
  void didUpdateWidget(_PatchFlash oldWidget) {
    super.didUpdateWidget(oldWidget);
    if ((widget.patched ?? 0) > (oldWidget.patched ?? 0)) {
      _settle.forward(from: 0);
    }
  }

  @override
  void dispose() {
    _settling.dispose();
    _settle.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      FlashFade(settle: _settling, radius: widget.radius, child: widget.child);
}

/// Recommended, as an option's tag (the decisions page's `.rtag`): never a
/// choice made for you.
class Recommended extends StatelessWidget {
  const Recommended({super.key});

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 5,
      children: [
        Container(
          width: 6,
          height: 6,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            color: palette.accent,
          ),
        ),
        // A little smaller where its line is too narrow for it.
        Flexible(
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              'Recommended'.toUpperCase(),
              semanticsLabel: 'Recommended',
              style: TextStyle(
                fontSize: 10,
                fontWeight: FontWeight.w600,
                height: 1,
                letterSpacing: .06 * 10,
                color: palette.ink3,
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// An option's capture at the bar's choice (the decisions page's `.cap`),
/// in its own shape, as large as what holds it has it; one the agent didn't
/// make, [name] null, is an empty well of its siblings' shape that says so.
/// Another choice, or a new one its agent replaced it with, cross-fades in,
/// every option's at once (motion.md, *A decision*). Screen readers find it by
/// its option and the bar's choice, [label]. Its corners are [radius]: a
/// picture's, alone in the page or inside what holds it (look.md,
/// *Corners*). A click on it, or Enter with the keyboard on it, does what
/// [onOpen] says, its ring darker under either.
class CaptureWell extends StatelessWidget {
  const CaptureWell({
    super.key,
    required this.name,
    required this.label,
    required this.bytes,
    required this.read,
    required this.shape,
    required this.radius,
    this.onOpen,
  });

  final String? name;
  final String label;

  /// Opens it over the window; null for one that doesn't open.
  final VoidCallback? onOpen;
  final Uint8List? bytes;

  /// The reading of the captures its bytes are of.
  final (int, int) read;
  final Size shape;
  final double radius;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final bytes = this.bytes;
    final size = pngSizeOf(bytes) ?? shape;
    final ratio = lineRatioOf(context);
    // On the screen's pixels, and its ring around it a whole pixel of the
    // screen, as a browser draws the page's `box-shadow: 0 0 0 1px`.
    Widget ringed(Color ring, Widget? picture) => WholePixelBox(
      clip: true,
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(radius),
        boxShadow: [
          BoxShadow(
            color: ring,
            spreadRadius: ratio == null ? 1 : lineOnWholePixels(1, ratio),
          ),
        ],
      ),
      child: picture,
    );
    final picture = ExcludeSemantics(
      child: AspectRatio(
        aspectRatio: size.width / size.height,
        child: ComingPicture(
          of: (name, read),
          bytes: name == null ? null : bytes,
          empty: switch (name) {
            null => Center(
              key: const ValueKey('missing'),
              child: Text(
                'No picture',
                style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
              ),
            ),
            final name => SizedBox.expand(
              key: ValueKey(('reading', name, read)),
            ),
          },
          fit: BoxFit.fill,
          label: name,
        ),
      ),
    );
    return Semantics(
      container: true,
      image: true,
      label: name == null ? '$label, no picture' : label,
      // One that doesn't open yet, as before it's read, is the same to it, so
      // that it fades in as its bytes come.
      child: Control(
        onTap: onOpen,
        says: ControlSays.words,
        touches: false,
        builder: (context, look, picture) => ringed(
          Color.lerp(palette.line2, palette.ink3, look.hover)!,
          picture,
        ),
        child: picture,
      ),
    );
  }
}

/// The commits that build a settled decision (the decisions page's
/// `.dcom`), the newest first, by main's history (L611):
/// each one's short sha, its subject and the day it was written; one the
/// repository doesn't hold, its sha alone. None yet says so.
class _Commits extends HookConsumerWidget {
  const _Commits(this.id, this.commits);

  final DecisionId id;

  /// The newest last ([DecisionView.commits]).
  final List<DecisionCommit> commits;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asked = ref.watch(
      footAsksProvider.select((asks) => asks[decisionCommits(id)]),
    );
    useEffect(() {
      if (asked == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(footAsksProvider.notifier).served(decisionCommits(id), asked);
        // Its own view alone: the phone's pages come to it themselves.
        unawaited(
          Scrollable.of(context).position.ensureVisible(
            context.findRenderObject()!,
            duration: Motion.of(context).medium,
            curve: Motion.curve,
          ),
        );
      });
      return null;
    }, [asked]);
    final palette = Palette.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        Text(
          'Commits'.toUpperCase(),
          semanticsLabel: 'Commits',
          style: TextStyle(
            fontSize: FontSizes.xs,
            fontWeight: FontWeight.w600,
            height: 1.3,
            letterSpacing: .08 * FontSizes.xs,
            color: palette.ink3,
          ),
        ),
        if (commits.isEmpty)
          Text(
            'None yet.',
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          )
        else
          for (final commit in commits.reversed) _CommitRow(commit),
      ],
    );
  }
}

/// A commit's row (the decisions page's `.crow`): its short sha, its
/// subject and the day it was written, which takes its year once that is
/// past. Its height and its sha's room grow with the system's text size.
class _CommitRow extends HookConsumerWidget {
  const _CommitRow(this.commit);

  final DecisionCommit commit;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final at = commit.at;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => at == null ? null : dayLabelChanges(at, now),
    );
    final grown =
        MediaQuery.textScalerOf(context).scale(FontSizes.s) / FontSizes.s;
    final needsSubjectRoom =
        FormFactor.of(context) == FormFactor.phone && TextSize.larger(context);
    return SizedBox(
      height: 26 * grown,
      child: Row(
        spacing: 8,
        children: [
          SizedBox(
            width: 14,
            child: Glyph(Glyphs.commit, size: 13, color: palette.ink3),
          ),
          SizedBox(
            width: needsSubjectRoom ? null : 64 * grown,
            child: Text(
              commit.short,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
          ),
          Expanded(
            child: Text(
              commit.subject ?? '',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
            ),
          ),
          if (at != null)
            Text(
              dayLabel(at, now),
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11,
                color: palette.ink3,
              ),
            ),
        ],
      ),
    );
  }
}

/// Decision [id]'s captures at [view], [none] for an older version's: each
/// one read as the decision opens, and again as the view says they changed,
/// so that the bar switches them all at once; the bar's parts and what it
/// shows of them; and the shape of a capture the agent didn't make, or one
/// whose size isn't known yet: its siblings' at the bar's choice, or any
/// other's.
({
  List<Capture> captures,
  Map<String, Uint8List?> read,
  CaptureParts parts,
  CaptureShown? shown,
  Size shape,
})
watchCaptures(
  BuildContext context,
  WidgetRef ref,
  DecisionId id,
  DecisionView view, {
  bool none = false,
}) {
  final captures = none
      ? const <Capture>[]
      : [for (final name in view.captures) ?Capture.of(name)];
  final read = {
    for (final capture in captures)
      capture.name: ref
          .watch(captureBytesProvider((id, capture.name, view.capturesReading)))
          .value,
  };
  final parts = CaptureParts.of(captures);
  final choice = ref.watch(captureChoiceProvider(id));
  final shown = parts.isEmpty
      ? null
      : parts.shownOf(choice, Theme.of(context).brightness);
  final shape =
      [
            for (final option in view.options)
              if (shown != null) shown.nameOf(option.id),
            ...read.keys,
          ]
          .map((name) => pngSizeOf(read[name]) ?? view.captureSizes[name])
          .nonNulls
          .firstOrNull ??
      // As wide as its name says it was taken, until one is read.
      switch (shown) {
        final shown? => Size(shown.width.toDouble(), shown.width / 1.6),
        null => const Size(16, 10),
      };
  return (
    captures: captures,
    read: read,
    parts: parts,
    shown: shown,
    shape: shape,
  );
}

/// The size [bytes], a PNG, says it is, from its header, or null for bytes
/// that aren't a PNG's.
Size? pngSizeOf(Uint8List? bytes) {
  const signature = [0x89, 0x50, 0x4E, 0x47, 0x0D, 0x0A, 0x1A, 0x0A];
  if (bytes == null || bytes.length < 24) return null;
  for (var at = 0; at < signature.length; at++) {
    if (bytes[at] != signature[at]) return null;
  }
  final header = ByteData.sublistView(bytes, 16, 24);
  final width = header.getUint32(0);
  final height = header.getUint32(4);
  if (width == 0 || height == 0) return null;
  return Size(width.toDouble(), height.toDouble());
}
