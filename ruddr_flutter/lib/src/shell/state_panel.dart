import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/box_draft.dart';
import '../model/chat.dart';
import '../model/shortcuts.dart' show trimmedWithChips, writtenFor;
import '../model/chat_model.dart' show ModelPart;
import '../model/state.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/reported.dart';
import '../widgets/key_stops.dart' show KeyList;
import '../widgets/scrolled_in.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/still_bars.dart';
import '../widgets/tip.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'card_comes.dart';
import 'chat_draws.dart';
import 'chat_models.dart' show partComingProvider;
import 'composer.dart' show BoxLook, BoxSend, MessageBox;
import '../model/thread.dart'
    show AgentMessage, Bubble, ThreadItem, YourMessage;
import 'message_text.dart';
import 'named_files.dart' show saidIn;
import 'news.dart' show ThreadCover;
import 'on_its_way.dart' show waitOf;
import 'on_show.dart' show OnShow, useSeen;
import 'open_chat.dart';
import 'open_item.dart' show openDecisionHere;
import 'queue_link.dart';
import 'state_strip.dart';
import 'state_today.dart';
import 'team.dart';
import 'thread_view.dart' show ThreadNote;
import 'time.dart';
import '../widgets/unselected.dart';
import 'kept_boxes.dart';
import 'read_selection.dart';
import 'send_to.dart';
import 'sent_once.dart' show goingFrom, goingProvider;

/// [child], a chat's thread, with the chat's state over its top while it's
/// open (quiet.md, *The state under the header*; the quiet page's
/// `.st-panel`): it slides down from under the strip over the thread, its
/// content on it, and the chat stays where it was, and it slides back up
/// under the strip as it closes (motion.md, *The state and the team strip*),
/// on the strip, Escape, or a tap on the thread. Taller than the thread, it
/// scrolls. Escape and a tap on the thread close the team's strip too
/// (quiet.md, *One under the header at a time*).
class StateOverThread extends HookConsumerWidget {
  const StateOverThread({super.key, required this.chat, required this.child});

  final ChatId chat;
  final Widget child;

  /// How far past the thread's foot the state's room reaches: two points,
  /// past its line, a point wide at most, and half a screen's pixel more at
  /// any zoom from half a pixel a point, whichever way the thread's clip
  /// rounds its foot to the screen's pixels.
  static const _footPast = 2.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final open = ref.watch(openStateProvider) == chat;
    // Whether this chat's state or its team's strip shows under its header.
    final under = open || ref.watch(openTeamStripProvider) == chat;
    void close() {
      ref.read(openStateProvider.notifier).close();
      ref.read(openTeamStripProvider.notifier).close();
    }

    final state = ref.watch(stateViewProvider(chat));
    // The item it opened at, as from a unit's dot in the team's strip.
    final opensAt = switch (ref.watch(stateOpensAtProvider)) {
      (:final chat, :final item) when chat == this.chat => item,
      _ => null,
    };
    // Each opening starts afresh, at the item it opened at or at none, though
    // it opens again as it still folds away: what the last one kept goes
    // with it.
    final openings = useRef(0);
    final lastOpened = useRef<(bool, String?)>((false, null));
    if (open && lastOpened.value != (true, opensAt)) openings.value++;
    lastOpened.value = (open, opensAt);
    // The item whose history shows, one at a time, in the opening it shows
    // in, and as a click on it saw it.
    final picked = useState<({int opening, String? id, StateBlock? seen})?>(
      null,
    );
    final opened = switch (picked.value) {
      final picked? when picked.opening == openings.value => picked,
      _ => (opening: openings.value, id: opensAt, seen: null),
    };
    // It stays while its history shows, by its latest version, though it
    // left the state: read once done, by the click that opened it or on
    // another device (S367; A626). The panel stays with it, though nothing
    // else is left, until its history closes or the panel does.
    final latest = useRef<({int opening, String? id, StateBlock? block})?>(
      null,
    );
    if ((latest.value?.opening, latest.value?.id) !=
        (opened.opening, opened.id)) {
      latest.value = (
        opening: opened.opening,
        id: opened.id,
        block: opened.seen,
      );
    }
    final told = switch (opened.id) {
      final id? => state?.blockOf(id),
      null => null,
    };
    if (told != null) {
      latest.value = (opening: opened.opening, id: opened.id, block: told);
    }
    final kept = state != null && told == null ? latest.value?.block : null;
    // Open before its state came (S511), it stands as bars until it does.
    final coming = ref.watch(partComingProvider((chat, ModelPart.state)));
    final shows =
        open && state != null && (coming || !state.isEmpty || kept != null);
    // Open with nothing left to show, as once the history of the done item
    // it kept closes, it closes, its strip gone with it (quiet.md, *No
    // state, no strip*): Back, Escape and a click in the thread find it
    // closed, what comes in next brings its strip back closed, and the
    // server is told you closed it then.
    final emptied = open && state != null && !shows;
    useEffect(() {
      if (!emptied) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (context.mounted && ref.read(openStateProvider) == chat) {
          ref.read(openStateProvider.notifier).close();
        }
      });
      return null;
    }, [emptied]);
    final full = fullStateIn(context, ref, chat);
    final duration = Motion.of(context).medium;
    final controller = useAnimationController(
      duration: duration,
      initialValue: shows ? 1 : 0,
    );
    // Reduced motion reaches a fold that starts after it.
    controller.duration = duration;
    final growth = useMemoized(() => Motion.curved(controller), [controller]);
    useEffect(() => growth.dispose, [growth]);
    // Its status, so that it goes once it has folded away.
    final status = useState(controller.status);
    useEffect(() {
      void heard(AnimationStatus now) => status.value = now;
      controller.addStatusListener(heard);
      return () => controller.removeStatusListener(heard);
    }, [controller]);
    useEffect(() {
      shows ? controller.forward() : controller.reverse();
      return null;
    }, [shows]);
    // What it showed last, kept while it folds away.
    final last = useRef<({StateView state, bool coming})?>(null);
    if (shows) last.value = (state: state, coming: coming);
    final shown = !shows && status.value.isDismissed ? null : last.value;
    // Escape closes it as the last opened of what takes Escape (A79), while
    // nothing covers the window, nor its thread: a panel given the window,
    // or docked in the chat's place, takes the press though the state was
    // opened after it, and the state keeps its place in the order for when
    // the panel goes back beside the chat.
    final route = ModalRoute.of(context);
    final covered = useRef(false)..value = ThreadCover.of(context);
    useEffect(() {
      if (!under) return null;
      return EscapeOrder.join(() {
        // On the phone it's the Back of its chat's screen's, which closes it,
        // full screen first back under the app bar (A660).
        if (covered.value ||
            !(route?.isCurrent ?? true) ||
            ref.read(onPhoneProvider)) {
          return false;
        }
        close();
        return true;
      });
    }, [under, route]);
    return Stack(
      children: [
        Positioned.fill(
          child: Listener(
            onPointerDown: under ? (_) => close() : null,
            child: child,
          ),
        ),
        // Full screen, it takes the whole screen: the thread fades out of
        // sight under its ground, which takes no tap for the thread, and
        // back in as it comes back (L148).
        if (shown != null)
          Positioned.fill(
            child: IgnorePointer(
              ignoring: !full,
              child: AnimatedOpacity(
                opacity: full ? 1 : 0,
                duration: duration,
                curve: Motion.curve,
                child: ColoredBox(color: Palette.of(context).page),
              ),
            ),
          ),
        if (shown != null)
          // Taller than the thread, it goes under the message box as the
          // thread does: its room reaches a point past the thread's foot,
          // where the thread clips its line away (L110).
          Positioned(
            left: 0,
            top: 0,
            right: 0,
            bottom: -_footPast,
            child: Align(
              alignment: Alignment.topCenter,
              // Its foot at the fold's, which brings the state down.
              child: SizeTransition(
                sizeFactor: growth,
                alignment: Alignment.bottomCenter,
                // Each opening starts afresh, though it was still folding
                // away.
                child: ScrolledIn(
                  key: ValueKey(openings.value),
                  view: ScrolledView.state,
                  child: StatePanel(
                    chat: chat,
                    state: shown.state,
                    coming: shown.coming,
                    open: shows,
                    opened: opened.id,
                    kept: kept,
                    onOpened: (id, seen) => picked.value = (
                      opening: openings.value,
                      id: id,
                      seen: seen,
                    ),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// The state open (design page 8, A, and page 47's round 3; state.md): for
/// a coordinator's chat, whether its team has units or not, and a chat
/// with units, Today and Next, on both devices (A288); then, in a chat with
/// no team, how many items are new since you read it, with Mark all read,
/// over the work as one list, with no headings, each row's marker saying
/// what it is and where it stands: the features under way over two lines,
/// the fixes under way on one each, what's up next, then what's done until
/// you've read it, which then folds away (state-r3/p1 A); and the routine
/// as pills at its foot. A chat with a team has no list, no count and
/// nothing to read: under Today and Next, its foot alone, Installed
/// (A288). On a phone turned
/// sideways, the button that puts it full screen stands at its top. A click
/// on an item opens its history in place, one at a time ([opened]), and
/// reads it: one that leaves the list, done and read here or on another
/// device, stays while its history shows ([kept]). Opening the panel reads
/// nothing, and tells the server it opened. Open before its state came
/// ([coming]), it stands as still bars where its blocks will be, which fade
/// in over them as the state comes (loading.md, *Motion*; S511).
class StatePanel extends HookConsumerWidget {
  const StatePanel({
    super.key,
    required this.chat,
    required this.state,
    this.coming = false,
    required this.open,
    this.opened,
    this.kept,
    required this.onOpened,
  });

  final ChatId chat;
  final StateView state;

  /// Whether its state is on its way, [state] empty until it comes.
  final bool coming;

  /// Whether it shows open, rather than on its way out.
  final bool open;

  /// The id of the item whose history shows, if any.
  final String? opened;

  /// The item whose history shows, by its latest version, once it left
  /// [state], done and read.
  final StateBlock? kept;

  /// Opens the history of the item [id], as a click saw it, [seen], or
  /// closes the one open, with null.
  final void Function(String? id, StateBlock? seen) onOpened;

  /// How long a pointer rests on a row before it reads it.
  static const restFor = Duration(seconds: 1);

  /// How many bars stand for its blocks until they come, and how tall the
  /// row of each is, an item's of one line.
  static const _bars = 4;
  static const _barRow = 30.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final reads = ref.watch(stateReadsProvider(chat));
    final reader = ref.read(stateReadsProvider(chat).notifier);
    useEffect(() {
      if (open) {
        unawaited(
          quietly(
            ref.read(backendProvider).openState(chat),
            "while opening a chat's state",
          ),
        );
      }
      return null;
    }, [open]);
    // The week's older units, which its state left out (S924), are read as it
    // opens, and again as its state leaves out others while it stands open.
    useEffect(() {
      if (!open || state.earlier == null) return null;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        unawaited(ref.read(earlierUnitsProvider(chat).notifier).read());
      });
      return null;
    }, [open, state.earlier]);
    final older = ref.watch(earlierUnitsProvider(chat));
    final updated = state.updatedAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => lineTimeLabelChanges(updated ?? now, now),
    );
    // All it draws of its chat, so that none of its chat's news builds it
    // (A547): whether it's in a team, and whether it leads one.
    final draws = useDrawn(
      ref,
      drawnOf(
        chat,
        (chat) => (team: chat.inTeam, leads: chat.members.isNotEmpty),
      ),
    );
    // A team's chat has nothing to read here (state-r3/p1 A).
    final team = draws?.team ?? false;
    final unread = team ? const <StateBlock>[] : unreadOf(state, reads);
    // In the phone's frame from the desktop's width, as a phone turned
    // sideways, a button at Mark all read's right puts it full screen.
    final sideways = phone && FormFactor.wideOf(context);
    final full = fullStateIn(context, ref, chat);
    // A coordinator's chat draws Today and Next whether its team has units
    // or not (A288), and a chat with units does (state.md); its units'
    // items aren't rows of the list under it: on the desktop a click on a
    // unit opens its item's row there, with its history, and on the phone
    // a tap opens its unit as a sheet.
    final today =
        (draws?.leads ?? false) ||
        state.units.isNotEmpty ||
        state.earlier != null;
    final unitItems = today
        ? {
            for (final unit in [...state.units, ...older.units]) ?unit.item,
            ...?state.earlier?.items,
          }
        : const <String>{};
    bool listed(StateBlock block) => !unitItems.contains(block.id);
    // The one that left the state while its history shows stands where it
    // stood.
    final rows = switch (kept) {
      final kept? => state.copyWith(blocks: [...state.blocks, kept]),
      null => state,
    };
    final openedUnit = switch (opened) {
      final id? when unitItems.contains(id) => rows.blockOf(id),
      _ => null,
    };
    final done = team ? const <StateBlock>[] : rows.done.where(listed);
    // Opens a unit's item, as this build would.
    final openUnit = useRef<ValueChanged<StateUnit>>((_) {});
    openUnit.value = (unit) {
      final block = switch (unit.item) {
        final id? => state.blockOf(id),
        null => null,
      };
      if (block == null) return;
      // On the phone its sheet shows it, and the tap reads it.
      if (!phone) {
        onOpened(opened == block.id ? null : block.id, block);
      }
      reader.read(block);
    };
    // Today and Next as it stands until its chat or its state changes: what
    // you open or read builds this panel again, and leaves Today and Next as
    // it is (A244).
    final todayAndNext = useMemoized(
      () => TodayAndNext(
        key: const ValueKey(TodayAndNext),
        chat: chat,
        state: state,
        olderUnits: older.units,
        older: state.earlier == null
            ? null
            : waitOf(
                older.reading,
                reading: 'Reading the older units',
                failed: "Couldn't read the older units",
                again: () => unawaited(
                  ref.read(earlierUnitsProvider(chat).notifier).read(),
                ),
              ),
        onOpen: (unit) => openUnit.value(unit),
      ),
      [chat, state, older],
    );
    // A team's chat's foot holds Installed alone, which the install scripts
    // write; its other facts stay out of its panel (state-r3/p1 A; A288).
    final facts = team
        ? [
            for (final fact in state.facts)
              if (fact.id == StateBlock.installed) fact,
          ]
        : state.facts;
    // A finished item is another row under Done than the one it was, so
    // that it folds away in place and opens in there.
    Widget item(StateBlock block) => _Item(
      key: ValueKey((block.id, block.stand == Stand.done)),
      chat: chat,
      block: block,
      unread: isUnread(block, reads),
      historyOpen: opened == block.id,
      now: now,
      onTap: () {
        final opens = opened != block.id;
        onOpened(opens ? block.id : null, opens ? block : null);
        reader.read(block);
      },
      onRead: () => reader.read(block),
    );
    return ReadSelection(
      chat: chat,
      child: Container(
        decoration: BoxDecoration(
          color: palette.page,
          border: PixelBorder.of(
            context,
            bottom: BorderSide(color: palette.line),
          ),
          boxShadow: Shadows.float(Theme.of(context).brightness),
        ),
        child: GlideScrollView(
          padding: phone
              ? const EdgeInsets.fromLTRB(4, 2, 4, 8)
              : const EdgeInsets.fromLTRB(12, 4, 12, 8),
          child: CardComes(
            coming: coming,
            bars: Padding(
              padding: EdgeInsets.symmetric(horizontal: phone ? 8 : 10),
              child: const StillBars(count: _bars, rowHeight: _barRow),
            ),
            child: coming
                ? null
                : GlideColumn(
                    children: [
                      if (unread.isNotEmpty || sideways)
                        _NewSince(
                          key: const ValueKey(_NewSince),
                          count: unread.length,
                          since: state.seenAt,
                          now: now,
                          onReadAll: () => reader.readAll(state),
                          full: sideways ? full : null,
                          onFull: () =>
                              ref.read(fullStateProvider.notifier).toggle(chat),
                        ),
                      if (today) todayAndNext,
                      ?switch (openedUnit) {
                        final block? => item(block),
                        null => null,
                      },
                      if (!team) ...[
                        for (final block in rows.underWay)
                          if (listed(block)) item(block),
                        for (final block in rows.upNext)
                          if (listed(block)) item(block),
                        // What's done, until you've read it, and while its history
                        // shows: then it folds away in place.
                        for (final block in done)
                          if (isUnread(block, reads) || opened == block.id)
                            item(block),
                      ],
                      if (facts.isNotEmpty)
                        _Pills(key: const ValueKey(_Pills), facts: facts),
                    ],
                  ),
          ),
        ),
      ),
    );
  }
}

/// How many items are new to you since you last read it all, and Mark all
/// read (the page's `.ws-top`): the accent's dot, `4 new since you read it
/// at 16:30`, as `4 new since 16:30` on the phone. With [full] given, as on
/// a phone turned sideways, the button that puts the state full screen, or
/// back while it is ([full]), stands at its right, alone while nothing is
/// new ([count] 0).
class _NewSince extends StatelessWidget {
  const _NewSince({
    super.key,
    required this.count,
    required this.since,
    required this.now,
    required this.onReadAll,
    this.full,
    this.onFull,
  });

  final int count;

  /// When you last read it all; null for never.
  final DateTime? since;
  final DateTime now;
  final VoidCallback onReadAll;

  /// Whether the state shows full screen, where its button shows; null
  /// where none does.
  final bool? full;
  final VoidCallback? onFull;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final tall = TextSize.box(context, 34);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final since = this.since;
    final words = switch (since) {
      null => '$count new',
      _ when phone => '$count new since ${lineTimeLabel(since, now, hours)}',
      _
          when lineTimeLabelChanges(since, now) != null &&
              lineTimeLabel(since, now, hours).contains(':') =>
        '$count new since you read it at ${lineTimeLabel(since, now, hours)}',
      _ =>
        '$count new since you read it on ${lineTimeLabel(since, now, hours)}',
    };
    final full = this.full;
    return Container(
      height: tall,
      padding: EdgeInsets.symmetric(horizontal: phone ? 8 : 10),
      child: Row(
        children: [
          if (count > 0) ...[
            Container(
              width: 7,
              height: 7,
              decoration: BoxDecoration(
                color: palette.accent,
                shape: BoxShape.circle,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                words,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: phone ? 13.5 : FontSizes.s,
                  color: palette.ink2,
                ),
              ),
            ),
            QueueLink(
              label: 'Mark all read',
              style: TextStyle(
                fontSize: phone ? 13.5 : FontSizes.s,
                fontWeight: FontWeight.w500,
              ),
              onTap: onReadAll,
            ),
          ] else
            const Spacer(),
          // The page's `.xp`, its ink the third, a little into the row's
          // room at its end.
          if (full != null) ...[
            const SizedBox(width: 8),
            Transform.translate(
              offset: const Offset(6, 0),
              child: IconButtonGhost(
                glyph: full ? Glyphs.collapse : Glyphs.expand,
                label: full ? 'Collapse' : 'Expand',
                small: false,
                color: palette.ink3,
                onPressed: onFull,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// The routine as pills at the panel's foot (state/p5 A; the page's
/// `.rpill`): each fact an icon, its label and its value as a bubble
/// reads them, looking like status rather than work.
class _Pills extends StatelessWidget {
  const _Pills({super.key, required this.facts});

  final List<StateBlock> facts;

  /// The icon a fact labelled [label] takes: a tag for a release, a check
  /// in a ring for CI, a device for what's installed where, and the state's
  /// own for any other.
  static GlyphData iconOf(String label) {
    final words = label.toLowerCase();
    if (words.contains('releas')) return Glyphs.tag;
    if (RegExp(r'\bci\b').hasMatch(words)) return Glyphs.ci;
    if (RegExp(r'install|app\b|phone|windows|device').hasMatch(words)) {
      return Glyphs.device;
    }
    return Glyphs.state;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 24);
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(8, 14, 8, 4)
          : const EdgeInsets.fromLTRB(10, 14, 10, 4),
      child: Wrap(
        spacing: 6,
        runSpacing: 6,
        children: [
          for (final fact in facts)
            Container(
              key: ValueKey(fact.id),
              height: tall,
              padding: const EdgeInsets.fromLTRB(8, 0, 10, 0),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(Radii.round),
                border: Border.all(color: palette.line2),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 6,
                children: [
                  Glyph(
                    iconOf(fact.title ?? fact.name),
                    size: 13,
                    color: palette.ink3,
                  ),
                  Flexible(
                    // Its label and its value as a bubble reads them (A69),
                    // as MessageLine draws them.
                    child: Text.rich(
                      TextSpan(
                        children: [
                          TextSpan(
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: palette.ink2,
                            ),
                            children: messageLineSpans(
                              fact.title ?? fact.name,
                              palette: palette,
                              fontSize: FontSizes.xs,
                            ),
                          ),
                          if (fact.latest case final line?) ...[
                            const TextSpan(text: ' '),
                            ...messageLineSpans(
                              line.text,
                              palette: palette,
                              fontSize: FontSizes.xs,
                            ),
                          ],
                        ],
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: FontSizes.xs,
                        color: palette.ink3,
                      ),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}

/// An item of the list: its row, and under it, while it's open, its
/// history, its thread of questions and, while it's open work, the field
/// to ask about it, opening and folding in place.
class _Item extends ConsumerWidget {
  const _Item({
    super.key,
    required this.chat,
    required this.block,
    required this.unread,
    required this.historyOpen,
    required this.now,
    required this.onTap,
    required this.onRead,
  });

  final ChatId chat;
  final StateBlock block;
  final bool unread;
  final bool historyOpen;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Open, its history and its thread read whole as they come, its newest
    // line standing meanwhile (S154).
    final whole = historyOpen
        ? ref.watch(stateBlockProvider((chat, block.id))).value
        : null;
    final thread = whole?.thread ?? block.thread;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        StateRow(
          block: block,
          unread: unread,
          open: historyOpen,
          now: now,
          onTap: onTap,
          onRead: onRead,
        ),
        Fold(
          child: historyOpen
              ? Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StateHistory(
                      chat: chat,
                      lines: whole?.lines ?? block.lines,
                      now: now,
                    ),
                    _Thread(chat: chat, block: block.id, thread: thread),
                    if (block.droppedAt == null && block.kind.isWork)
                      _Ask(chat: chat, block: block),
                  ],
                )
              : null,
        ),
      ],
    );
  }
}

/// [block]'s history, as a unit's sheet shows it on the phone: [unit]'s
/// own steps, the lines that name it, or with none given the whole of it,
/// every unit's steps among the item's own lines (state-r3/p3 A). Read
/// whole as it shows, its newest line standing meanwhile (S154).
class ItemHistory extends ConsumerWidget {
  const ItemHistory({
    super.key,
    required this.chat,
    required this.block,
    this.unit,
    required this.now,
    required this.titleAt,
    this.end = StateHistory.under,
  });

  /// The chat whose state holds it.
  final ChatId chat;
  final StateBlock block;

  /// The unit whose steps alone it shows, by its name; null for all.
  final String? unit;
  final DateTime now;

  /// Where its item's title starts, from its left ([StateHistory.titleAt]).
  final double titleAt;

  /// The room under its last step ([StateHistory.end]).
  final double end;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final whole =
        ref.watch(stateBlockProvider((chat, block.id))).value?.lines ??
        block.lines;
    final lines = switch (unit) {
      final unit? => [
        for (final line in whole)
          if (line.unit == unit) line,
      ],
      null => whole,
    };
    if (lines.isEmpty) return const SizedBox.shrink();
    return StateHistory(
      chat: chat,
      lines: lines,
      now: now,
      titleAt: titleAt,
      end: end,
    );
  }
}

/// An item's row (the page's `.r`): its marker, its title and its line, a
/// feature under way over two lines, the members on it, moving while they
/// work, its time, and while it's new to you the accent's dot at its left
/// and ✓ at its right, which reads it. A rest of [StatePanel.restFor] on it
/// with you in front reads it too (L562), and a click opens its history; a
/// pointer passing over reads nothing. On the phone each row takes two
/// lines: its marker, title, time and ✓, then its line, with no avatars.
class StateRow extends HookConsumerWidget {
  const StateRow({
    super.key,
    required this.block,
    required this.unread,
    required this.open,
    required this.now,
    required this.onTap,
    required this.onRead,
  });

  final StateBlock block;
  final bool unread;

  /// Whether its history shows under it.
  final bool open;
  final DateTime now;
  final VoidCallback onTap;
  final VoidCallback onRead;

  /// The room between its columns.
  static const _gapWidth = 10.0;
  static const _gap = SizedBox(width: _gapWidth);

  /// How wide the faces of the members on it stand, where it has any (the
  /// page's `.who`).
  static const _facesWidth = 40.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final rest = useRef<Timer?>(null);
    useEffect(
      () =>
          () => rest.value?.cancel(),
      const [],
    );
    useEffect(() {
      if (!unread) rest.value?.cancel();
      return null;
    }, [unread]);
    // A rest reads it only while it's seen, with you in front (A450).
    void rests() {
      rest.value?.cancel();
      if (!unread) return;
      rest.value = Timer(StatePanel.restFor, () {
        if (OnShow.seenNow(context)) onRead();
      });
    }

    // The pointer that rested on it while you were away rests on it anew as
    // you come back, on what it says by then.
    final seen = useSeen(listens: hovered.value && unread);
    useEffect(() {
      if (seen && hovered.value) rests();
      return null;
    }, [seen]);
    void enter() {
      hovered.value = true;
      rests();
    }

    void exit() {
      hovered.value = false;
      rest.value?.cancel();
    }

    final stand = block.stand;
    final feature = block.kind == StateKind.feature;
    final twoLines = feature && stand == Stand.on;
    final title = MessageLine(
      block.title ?? block.name,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: phone
            ? (twoLines ? 14 : 13.5)
            : (twoLines ? FontSizes.m : FontSizes.s),
        fontWeight: feature && stand != Stand.done
            ? FontWeight.w600
            : FontWeight.w400,
        color: stand == Stand.done ? palette.ink2 : palette.ink,
      ),
    );
    final line = _Said(
      // Its latest line, which says what changed while it's new to you.
      text: block.latest?.text ?? '',
      waits: block.waits,
      style: TextStyle(
        fontSize: phone ? 13 : FontSizes.s,
        color: unread ? palette.ink2 : palette.ink3,
      ),
      onRead: onRead,
    );
    final stamp = TextStyle(
      fontSize: FontSizes.xs,
      color: palette.ink3,
      fontFeatures: const [FontFeature.tabularFigures()],
    );
    final time = Text(
      stand == Stand.next ? '' : lineTimeLabel(block.changedAt, now, hours),
      maxLines: 1,
      softWrap: false,
      style: stamp,
    );
    final ack = SizedBox.square(
      dimension: _Ack.size,
      child: ShownFade(
        shown: unread,
        child: _Ack(onTap: onRead),
      ),
    );
    final marker = StateMarker(kind: block.kind, stand: stand);
    final Widget content;
    if (phone) {
      content = Padding(
        padding: const EdgeInsets.all(8),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      marker,
                      _gap,
                      Expanded(child: title),
                      _gap,
                      time,
                    ],
                  ),
                  const SizedBox(height: 2),
                  Padding(
                    padding: const EdgeInsets.only(left: 26),
                    child: line,
                  ),
                ],
              ),
            ),
            _gap,
            ack,
          ],
        ),
      );
    } else {
      final faces = _Members.shownOf(ref, block.members);
      final timeWidth = 40 + hourWidens(context, stamp);
      // Its time and its ✓ in their columns at its right, whatever stands
      // before them; before them its faces, only where it has any (L743).
      final tail = [
        _Aside(
          width: _facesWidth,
          child: faces.isEmpty ? null : _Members(faces),
        ),
        _gap,
        SizedBox(
          width: timeWidth,
          child: Align(alignment: Alignment.centerRight, child: time),
        ),
        _gap,
        ack,
      ];
      // One frame for both layouts, its marker first in its first line, so
      // that the marker stays itself, filling, as its item starts and takes
      // two lines.
      content = Padding(
        padding: EdgeInsets.symmetric(
          horizontal: 10,
          vertical: twoLines ? 7 : 0,
        ),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: twoLines ? 0 : 30),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 1,
            children: [
              Row(
                children: [
                  marker,
                  _gap,
                  Expanded(
                    child: twoLines
                        ? title
                        // Its title as wide as its words, up to the page's
                        // 300, and narrower where the row is, as beside a
                        // docked panel: its line takes the rest.
                        : LayoutBuilder(
                            builder: (context, room) => Row(
                              children: [
                                ConstrainedBox(
                                  constraints: BoxConstraints(
                                    maxWidth: (room.maxWidth - _gapWidth).clamp(
                                      0,
                                      300,
                                    ),
                                  ),
                                  child: title,
                                ),
                                _gap,
                                Expanded(child: line),
                              ],
                            ),
                          ),
                  ),
                  ...tail,
                ],
              ),
              // Its line ends where its title does.
              if (twoLines)
                Padding(
                  padding: EdgeInsets.only(
                    left: StateMarker.size + _gapWidth,
                    right: timeWidth + _Ack.size + 2 * _gapWidth,
                  ),
                  child: Row(
                    children: [
                      Expanded(child: line),
                      _Aside(
                        width: _facesWidth,
                        child: faces.isEmpty ? null : const SizedBox.shrink(),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
      );
    }
    return TouchTarget(
      child: Semantics(
        button: true,
        expanded: open,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: phone ? null : (_) => enter(),
          onExit: phone ? null : (_) => exit(),
          child: Unselected(
            joins: true,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: onTap,
              child: StateFade(
                on: (hovered.value && !phone) || open,
                builder: (context, t, child) => DecoratedBox(
                  decoration: ControlDecoration(
                    color: palette.hover.withValues(alpha: palette.hover.a * t),
                  ),
                  child: child,
                ),
                child: Stack(
                  clipBehavior: Clip.none,
                  children: [
                    content,
                    // The page's `.r.nw::before`.
                    Positioned(
                      left: -1,
                      top: phone
                          ? 16
                          : twoLines
                          ? 15
                          : 12,
                      child: ShownFade(shown: unread, child: const NewDot()),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The accent's dot at a row's left while it's new to you (the page's
/// `.r.nw::before`).
class NewDot extends StatelessWidget {
  const NewDot({super.key});

  @override
  Widget build(BuildContext context) => Container(
    width: 6,
    height: 6,
    decoration: BoxDecoration(
      color: Palette.of(context).accent,
      shape: BoxShape.circle,
    ),
  );
}

/// ✓ on a row new to you (the page's `.ack`), which reads it.
class _Ack extends HookWidget {
  const _Ack({required this.onTap});

  /// How wide and tall it stands.
  static const size = 22.0;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    // Its tip inside its touch room, which a touch beside it reaches, as
    // its press is.
    return TouchTarget(
      child: Semantics(
        button: true,
        label: 'Read',
        child: Tip(
          tip: 'Read',
          onPhone: true,
          excludeFromSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: Unselected(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: onTap,
                child: StateFade(
                  on: hovered.value,
                  builder: (context, t, child) => DecoratedBox(
                    decoration: BoxDecoration(
                      color: palette.hoverRaised.withValues(
                        alpha: palette.hoverRaised.a * t,
                      ),
                      // A control, as tall as it stands.
                      borderRadius: BorderRadius.circular(Radii.control(size)),
                    ),
                    child: Center(
                      child: Glyph(
                        Glyphs.check,
                        size: 13,
                        color: Color.lerp(palette.ink3, palette.ink, t),
                      ),
                    ),
                  ),
                  child: const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// An item's line, as its bubble reads it (A69): what changed, or its
/// latest line, and while it waits on you, so (the page's `.wt`): the
/// decision's glyph in the accent, `Waits on you:` and its question, which
/// a click opens as a decision card does, reading its item as a click on
/// its row does ([onRead]), the state never asking for you itself.
class _Said extends ConsumerWidget {
  const _Said({
    required this.text,
    required this.waits,
    required this.style,
    required this.onRead,
  });

  final String text;
  final StateWait? waits;
  final TextStyle style;
  final VoidCallback onRead;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final words = MessageLine(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    final waits = this.waits;
    if (waits == null) return words;
    return Row(
      children: [
        if (text.isNotEmpty) ...[
          Flexible(child: words),
          const SizedBox(width: 6),
        ],
        Flexible(
          child: TouchTarget.heard(
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: Unselected(
                child: GestureDetector(
                  behavior: HitTestBehavior.opaque,
                  onTap: () {
                    onRead();
                    openDecisionHere(context, ref, waits.decision);
                  },
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Glyph(Glyphs.decide, size: 13, color: palette.accent),
                      Flexible(
                        child: Text.rich(
                          TextSpan(
                            children: [
                              TextSpan(
                                text: switch (waits.question) {
                                  final question? => 'Waits on you: $question',
                                  null => 'Waits on you',
                                },
                                style: TextStyle(color: palette.ink2),
                              ),
                              TextSpan(
                                text: ' ›',
                                style: TextStyle(color: palette.ink3),
                              ),
                            ],
                          ),
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: style,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// An item's marker (design page 8, *Markers*): a circle for a feature and
/// a diamond for a fix, dotted while under way, empty up next, checked in
/// the positive's colour once done; a flag or a fact has none. As its item
/// starts, its dot fills the ring in the time a small change takes.
class StateMarker extends StatelessWidget {
  const StateMarker({super.key, required this.kind, required this.stand});

  final StateKind kind;
  final Stand stand;

  /// Its size, on its row.
  static const size = 16.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (ring, core, done) = switch (kind) {
      StateKind.feature => (
        Glyphs.feature,
        Glyphs.featureCore,
        Glyphs.featureDone,
      ),
      StateKind.fix => (Glyphs.fix, Glyphs.fixCore, Glyphs.fixDone),
      _ => (null, null, null),
    };
    if (ring == null || core == null || done == null) {
      return const SizedBox.square(dimension: size);
    }
    if (stand == Stand.done) {
      return Center(
        widthFactor: 1,
        child: SizedBox.square(
          dimension: size,
          child: Center(child: Glyph(done, size: 14, color: palette.positive)),
        ),
      );
    }
    return SizedBox.square(
      dimension: size,
      child: Center(
        child: SizedBox.square(
          dimension: 14,
          child: Stack(
            children: [
              Glyph(ring, size: 14, color: palette.ink3),
              TweenAnimationBuilder<double>(
                tween: Tween(end: stand == Stand.on ? 1 : 0),
                duration: Motion.of(context).short,
                curve: Motion.curve,
                builder: (context, filled, core) =>
                    Transform.scale(scale: filled, child: core),
                child: Glyph(core, size: 14, color: palette.ink4),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The members on an item (the page's `.who`): each one's avatar, moving
/// while it works, which opens its chat, overlapping as the team's do, at
/// the right of their place; one whose chat the window doesn't have shows
/// none.
class _Members extends ConsumerWidget {
  const _Members(this.shown);

  final ChatIds shown;

  /// Those of [members] whose faces show, as [ref] watches them.
  static ChatIds shownOf(WidgetRef ref, List<Member> members) => ref.watch(
    chatsProvider.select(
      (chats) => ChatIds([
        for (final member in members)
          if ((chats.value ?? const <Chat>[]).any(
            (chat) => chat.id == member.chat,
          ))
            member.chat,
      ]),
    ),
  );

  @override
  Widget build(BuildContext context, WidgetRef ref) => Align(
    alignment: Alignment.centerRight,
    child: TeamAvatars(
      members: shown.ids,
      ring: Palette.of(context).page,
      dimRest: false,
      onTap: (member) => ref.read(openChatIdProvider.notifier).open(member),
    ),
  );
}

/// [child] at the end of a row's words, [width] wide, after the room between
/// the row's columns; neither while there's none, so that the words take that
/// room (L743). It opens as it comes and folds away as it goes.
class _Aside extends StatelessWidget {
  const _Aside({required this.width, required this.child});

  final double width;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Fold(
    axis: Axis.horizontal,
    child: child == null
        ? null
        : Padding(
            padding: const EdgeInsets.only(left: StateRow._gapWidth),
            child: SizedBox(width: width, child: child),
          ),
  );
}

/// An item's history (state.md, *An item's history*; design page 8's
/// `.hist2`): a thin timeline in place, the latest first, a hairline down
/// its left with a dot a step, then each step's time and its words, small,
/// with room between them, the latest in ink. A step that comes opens in at
/// its place, and one that goes folds away. Its hairline stands just before
/// where its item's title does, [titleAt] from its left, and its steps just
/// after: under a row of the list, or a unit's words in its sheet.
class StateHistory extends StatelessWidget {
  const StateHistory({
    super.key,
    required this.chat,
    required this.lines,
    required this.now,
    this.titleAt = _rowTitle,
    this.end = under,
  });

  /// The chat whose state it's of.
  final ChatId chat;

  /// The steps it shows, the latest first.
  final List<StateLine> lines;
  final DateTime now;

  /// Where its item's title starts, from its left.
  final double titleAt;

  /// The room under its last step: under a row, the next row's ([under]).
  final double end;

  /// The room under its last step under a row of the list.
  static const under = 10.0;

  /// Where its words start, from the list's left: the thread and the field
  /// under it start there too.
  static double wordsAt(BuildContext context) =>
      _rowTitle +
      _after +
      _Step.time +
      hourWidens(context, _Step.stamp) +
      _Step.gap;

  /// Where a row's title starts, from the list's left (the page's `.r`).
  static const _rowTitle = 36.0;

  /// How far before the title its hairline stands, and how far after it its
  /// steps start (the page's `.hist2`, at 31 and 42 under a row).
  static const _before = 5.0;
  static const _after = 6.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Stack(
      children: [
        // From its first dot to its last, as the page's `.hist2::before`,
        // whatever the room under its last step.
        Positioned(
          left: titleAt - _before,
          top: 8,
          bottom: end + 5,
          width: 1,
          child: ColoredBox(color: palette.line2),
        ),
        Padding(
          padding: EdgeInsets.fromLTRB(titleAt + _after, 2, 10, end),
          child: GlideColumn(
            gap: 6,
            children: [
              for (final (index, line) in lines.indexed)
                _Step(
                  key: ValueKey(line.version),
                  chat: chat,
                  line: line,
                  now: now,
                  latest: index == 0,
                ),
            ],
          ),
        ),
      ],
    );
  }
}

/// One step of an item's history: its dot on the hairline, its time and
/// its words, as its bubble reads them (A69), in ink while it's the latest.
class _Step extends StatelessWidget {
  const _Step({
    super.key,
    required this.chat,
    required this.line,
    required this.now,
    required this.latest,
  });

  final ChatId chat;
  final StateLine line;
  final DateTime now;
  final bool latest;

  /// How wide its time is, at 24 hours ([hourWidens]), and its type.
  static const time = 34.0;
  static const stamp = TextStyle(
    fontSize: FontSizes.xs,
    fontFeatures: [FontFeature.tabularFigures()],
  );

  /// The room between its time and its words.
  static const gap = 10.0;

  /// Its dot's size.
  static const _dot = 5.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final ink = latest ? palette.ink2 : palette.ink3;
    return DefaultTextStyle.merge(
      style: TextStyle(fontSize: FontSizes.xs, height: 1.6, color: ink),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                // As wide as its time grows with the phone's text.
                width:
                    time * TextSize.times(context, FontSizes.xs) +
                    hourWidens(context, stamp),
                child: Text(
                  lineTimeLabel(line.at, now, hours),
                  maxLines: 1,
                  softWrap: false,
                  style: stamp,
                ),
              ),
              const SizedBox(width: gap),
              Expanded(
                child: MessageText(
                  line.text,
                  onPage: true,
                  said: saidIn(chat, at: line.at),
                ),
              ),
            ],
          ),
          // The page's `.hist2 > div::before`, on the hairline.
          Positioned(
            left: -StateHistory._before - StateHistory._after - 2,
            top: 7,
            child: Container(
              width: _dot,
              height: _dot,
              decoration: BoxDecoration(
                color: latest ? palette.ink2 : palette.ink4,
                shape: BoxShape.circle,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// A block's thread (quiet.md, *Questions on a block*), under the block's
/// lines: your questions and its agent's answers, each drawn as a thread's
/// message is ([ThreadNote]; A502), with its Copy, then your questions on
/// their way from the block's box, dimmed until the entry each made takes
/// its place, whole. What comes opens in at its foot, the first of them
/// too, and a question the server refuses folds away, its words back in
/// the box ([_Ask]).
class _Thread extends HookConsumerWidget {
  const _Thread({
    required this.chat,
    required this.block,
    required this.thread,
  });

  final ChatId chat;

  /// The block, by its id.
  final String block;
  final List<StateEntry> thread;

  /// The room between two of its messages, as between a page's note's.
  static const _gap = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => stampLabelsChange([for (final entry in thread) entry.at], now),
    );
    final taken = {for (final entry in thread) ?entry.sendId};
    // The skills and files you picked in a question as its agent gets them,
    // which your words draw back as their chips (A175).
    final agent = ref.watch(
      agentProvider(
        ref.watch(drawnOf(chat, (chat) => chat.kind)) ?? AgentKind.unknown,
      ),
    );
    // Yours by the id they were sent with, the one they were drawn by on
    // their way, so that each takes its place there (chat.md, *Your message
    // shows once*).
    Widget message(Object key, ThreadItem words) => ThreadNote(
      key: ValueKey(key),
      chat: chat,
      bubble: Bubble([words]),
      face: chat,
      now: now,
    );
    final messages = [
      for (final entry in thread)
        message(
          switch (entry.sendId) {
            final sendId? => ('sent', sendId),
            null => entry.id,
          },
          switch (entry.kind) {
            StateEntryKind.question => YourMessage(
              id: entry.id,
              at: entry.at,
              text: writtenFor(entry.text, entry.chips, agent),
              images: entry.images,
            ),
            StateEntryKind.answer => AgentMessage(
              id: entry.id,
              at: entry.at,
              text: entry.text,
            ),
          },
        ),
      for (final going in goingFrom(ref, _askBoxOf(chat, block)))
        if (!taken.contains(going.sendId))
          message((
            'sent',
            going.sendId,
          ), going.message(writtenFor(going.words, going.chips, agent))),
    ];
    return Fold(
      // A tap's mark on the phone stands out past its message.
      cutsOpen: false,
      child: messages.isEmpty
          ? null
          : Padding(
              // At the history's words, which it follows.
              padding: EdgeInsets.fromLTRB(
                StateHistory.wordsAt(context),
                0,
                phone ? 12 : 10,
                8,
              ),
              child: KeyList.whole(
                newest: true,
                child: GlideColumn(gap: _gap, children: messages),
              ),
            ),
    );
  }
}

/// What the box to ask about [chat]'s block [block] is known by: what you
/// wrote in it is kept by it, and what you sent from it is on its way under
/// it.
KeptBox _askBoxOf(ChatId chat, String block) =>
    PlaceBox(DraftPlace.chat(chat, 'ask:$block'));

/// The field to ask about an open block (quiet.md, *Questions on a block*):
/// the one message box (A70), in a thread's look, as the block holds its
/// thread, naming the block by its title, as its row does. Enter sends your
/// question on the desktop, and Send's arrow anywhere, as every message of
/// yours goes ([goingProvider]): it leaves the box at once for the block's
/// thread, on its way there until the server's entry takes its place
/// ([_Thread]; A502). One whose answer is lost on the way stays on its
/// way, sent again under its id until the server answers, to a server that
/// takes each id once (A347); one the server refuses, or whose answer is
/// lost where it can't go again, comes back to the box, with why under it.
/// What you write keeps for the block while the app runs.
class _Ask extends ConsumerWidget {
  const _Ask({required this.chat, required this.block});

  final ChatId chat;
  final StateBlock block;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Padding(
      // At the history's words, which it follows.
      padding: EdgeInsets.fromLTRB(
        StateHistory.wordsAt(context),
        0,
        phone ? 12 : 10,
        8,
      ),
      child: MessageBox(
        draft: _askBoxOf(chat, block.id),
        look: BoxLook.card.at(FontSizes.s),
        send: BoxSend.whileWritten,
        growsUp: false,
        hint: 'Ask about ${block.title ?? block.name}…',
        onSend: (words, images, chips) async {
          // Trimmed as every message of yours is, a chip's or a picture's
          // space kept (A343).
          final kept = trimmedWithChips(words, chips);
          await ref
              .read(goingProvider.notifier)
              .send(
                _askBoxOf(chat, block.id),
                ToStateBlock(chat, block.id),
                from: _askBoxOf(chat, block.id),
                landed: (sendId, {made}) =>
                    stateEntrySent(chat, block.id, sendId, made: made),
                words: kept.text,
                images: images,
                chips: kept.chips,
              );
        },
      ),
    );
  }
}
