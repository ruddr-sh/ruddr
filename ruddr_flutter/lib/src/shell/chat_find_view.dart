import 'dart:async';

import 'package:flutter/scheduler.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';
import 'package:ruddr_client/find_words.dart';
import 'package:ruddr_client/server_lacks.dart';

import '../backend/backend.dart' show drawnChatOf;
import '../backend/clock.dart';
import '../model/chat.dart';
import '../model/chat_find.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart' show AvatarPalettes;
import '../widgets/buttons.dart';
import '../widgets/found_words.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'chat_find_state.dart';
import 'decisions_state.dart';
import 'find_field.dart';
import 'list_groups.dart';
import 'list_spots.dart';
import 'older_ruddr.dart';
import 'on_its_way.dart';
import 'on_show.dart' show OnShow;
import 'phone_line.dart';
import 'rail_find.dart' show railFindProvider;
import 'side_panel.dart' show WindowBody, sideWidthsProvider;
import 'time.dart'
    show
        Hours,
        dayNameLabel,
        daysUntil,
        hourLabel,
        nextMidnight,
        useTime,
        wholeDateLabel;
import 'trail.dart' show PlaceKind;

// Find in a chat (A550; design page 129, *Find in a chat, and among your
// chats*): what was said in it that holds your words, in its panel on the
// desktop and on a screen of its own on the phone.

/// Chat [chat]'s Find in the side panel: its field, over what it found.
class ChatFindView extends StatelessWidget {
  const ChatFindView({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context) => ColoredBox(
    color: Palette.of(context).page,
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(11, 11, 11, 0),
          child: ChatFindField(chat: chat),
        ),
        Expanded(child: ChatFoundList(chat: chat)),
      ],
    ),
  );
}

/// Chat [chat]'s Find's field: your words, the last you looked for as it
/// opens, all selected, and how many it found, "6 so far" while it still
/// reads the chat back. ↑ and ↓ in it take the chat to the one before and
/// the one after, Enter leaves you there with the keys in the chat's box, and
/// Escape goes back to where you were reading. One pressed before it found
/// any does so as the first come, while the keys are still in it. In the
/// phone's chat at one it found ([inChat]) it says which that is, "1 of 9",
/// and a tap on it goes back to its list.
class ChatFindField extends HookConsumerWidget {
  const ChatFindField({super.key, required this.chat, this.inChat = false});

  final ChatId chat;
  final bool inChat;

  static const hint = 'Find in this chat';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final finding = ref.watch(chatFindProvider(chat));
    final panel = ref.read(sidePanelProvider.notifier);
    final count = finding.found.length;
    final says = switch (finding) {
      _ when !finding.told => null,
      ChatFinding(:final on?) when inChat => '${on + 1} of $count',
      ChatFinding(reads: true) => count == 0 ? null : '$count so far',
      ChatFinding(failed: _?) when count == 0 => null,
      _ => '$count found',
    };
    final field = FindField(
      hint: hint,
      text: finding.typed,
      onChanged: ref.read(chatFindProvider(chat).notifier).look,
      says: says,
      maxWidth: double.infinity,
      asks: inChat ? null : finding.asks,
      onEscape: panel.up,
      onTap: inChat ? panel.backToFound : null,
    );
    if (inChat) return field;
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent) return KeyEventResult.ignored;
        final does = switch (event.logicalKey) {
          LogicalKeyboardKey.arrowDown => () => panel.stepFound(1),
          LogicalKeyboardKey.arrowUp => () => panel.stepFound(-1),
          LogicalKeyboardKey.enter ||
          LogicalKeyboardKey.numpadEnter => () => _stay(context, ref),
          _ => null,
        };
        if (does == null) return KeyEventResult.ignored;
        ref.read(chatFindProvider(chat).notifier).onceFound(() {
          if (context.mounted && node.hasFocus) does();
        });
        return KeyEventResult.handled;
      },
      child: field,
    );
  }
}

/// Leaves you at the one Find took the chat to: in a window that holds no
/// panel beside the chat, Find closes for the chat to show.
void _stay(BuildContext context, WidgetRef ref) {
  final panel = ref.read(sidePanelProvider.notifier)..stayAtFound();
  if (_covers(context, ref)) panel.close();
}

/// Opens the chat where [words] were [said] at the newest that says them, as
/// the Find among your chats lists it: the chat's own Find beside it, on
/// them, and in a window that holds no panel beside the chat, the chat alone
/// (A630). The rail's Find ends there, as with any chat it opens, the chat
/// open already too.
void openFoundIn(
  BuildContext context,
  WidgetRef ref,
  MessagesIn said,
  String words,
) {
  ref
      .read(sidePanelProvider.notifier)
      .openFoundIn(said.chat, words, said.newest);
  ref.read(railFindProvider.notifier).openedMessage();
  if (_covers(context, ref)) _stay(context, ref);
}

/// Whether Find's panel stands in the chat's place, in a desktop's window
/// too narrow for both.
bool _covers(BuildContext context, WidgetRef ref) =>
    !ref.read(phoneFrameProvider).stands &&
    !WindowBody.besideIn(context, ref.read(sideWidthsProvider));

/// Tells [finds] as what builds this, which shows it, comes on show and goes off it
/// ([OnShow]): kept built while you're in another chat, it isn't built anew as you
/// come back (A811).
void useFindShows(ChatFind finds) {
  final context = useContext();
  final shown = OnShow.shownIn(context);
  useEffect(() {
    void says() {
      if (!shown.value) return finds.leaves();
      // After the tree builds, which no provider changes in.
      scheduleMicrotask(() {
        if (context.mounted && shown.value) finds.shows();
      });
    }

    says();
    shown.addListener(says);
    return () {
      shown.removeListener(says);
      finds.leaves();
    };
  }, [finds, shown]);
}

/// What chat [chat]'s Find found, the newest first, by day, each row with
/// who and when over the words round its match; then, while it reads the
/// chat back, how far it has got, over which what it finds next comes.
class ChatFoundList extends HookConsumerWidget {
  const ChatFoundList({super.key, required this.chat});

  final ChatId chat;

  /// What it says under as many as it lists.
  static const moreLabel = 'Only the newest 500 results are shown';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final finding = ref.watch(chatFindProvider(chat));
    final row = ref.watch(drawnChatOf(chat)).chats.firstOrNull;
    final now = useTime(ref.watch(clockProvider), nextMidnight);
    final words = useMemoized(() => FindWords.of(finding.typed), [
      finding.typed,
    ]);
    final lit = useRef(words);
    if (finding.told || finding.before.isEmpty) lit.value = words;
    final spots = ref.read(listSpotsProvider);
    final spot = spots.scrollOf(chat, PanelKind.find);
    final scroll = useWheelGlideController(spot: spot);
    final rows = spots.rowsOf(chat, PanelKind.find);
    useFindShows(ref.read(chatFindProvider(chat).notifier));
    // The one you're on comes in sight as ↑ and ↓ go on past the list's
    // edge.
    final on = finding.on;
    useEffect(() {
      if (on == null) return null;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted || !scroll.hasClients) return;
        final key = _keyOf(finding.found[on]);
        final view = scroll.position.viewportDimension;
        final at = rows.laidOut.where((row) => row.id == key).firstOrNull;
        final top = at == null ? null : at.top - scroll.offset;
        if (top != null && top >= 0 && top + at!.height <= view) return;
        rows.goTo(
          key,
          under: top != null && top < 0 ? _apart : view - (at?.height ?? 0),
        );
      });
      return null;
    }, [on]);
    // Words other than those before find from the list's top.
    useEffect(() {
      if (!finding.told || finding.on != null) return null;
      SchedulerBinding.instance.addPostFrameCallback((_) {
        if (scroll.hasClients) scroll.jumpTo(0);
      });
      return null;
    }, [finding.told ? words : null]);
    final none =
        finding.told &&
        !finding.reads &&
        finding.failed == null &&
        finding.found.isEmpty;
    final days = <DateTime, List<(int, FoundItem)>>{};
    for (final (at, item) in finding.listed.indexed) {
      final day = item.at.toLocal();
      (days[DateTime(day.year, day.month, day.day)] ??= []).add((at, item));
    }
    final selected = switch (on) {
      final on? => _keyOf(finding.found[on]),
      null => null,
    };
    final side = phone ? 8.0 : 7.0;
    return WaitsFor(
      wait: finding.failed is ServerLacks
          ? ViewNone(olderRuddr, where: updateItTo('search further back'))
          : none
          ? ViewNone('No results for “${finding.typed.trim()}”')
          : null,
      chat: chat,
      builder: (_) => GlideScrollView.slivers(
        controller: scroll,
        spot: spot,
        padding: EdgeInsets.fromLTRB(side, 2, side, 10),
        slivers: [
          GlideList(
            rows: rows,
            gap: 4,
            gapOverFirst: false,
            selected: selected,
            selection: BoxDecoration(
              color: palette.hoverRaised,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
            children: [
              for (final MapEntry(key: day, value: items) in days.entries) ...[
                ListSection(
                  _dayOf(day, now),
                  items.length,
                  key: ValueKey(('day', day)),
                ),
                for (final (at, item) in items)
                  _FoundRow(
                    key: _keyOf(item),
                    item: item,
                    chat: row,
                    words: lit.value,
                    selected: at == on,
                    phone: phone,
                    onTap: () {
                      // One the words before found, drawn until these find
                      // theirs.
                      if (!finding.told) return;
                      ref.read(sidePanelProvider.notifier).goToFound(at);
                      if (_covers(context, ref)) _stay(context, ref);
                    },
                  ),
              ],
              if (finding.failed case final why?)
                _AtFoot(
                  key: const ValueKey('failed'),
                  child: OnItsWayLine.failed(
                    ViewFailed.of(
                      "Couldn't search further back",
                      why,
                      again: ref.read(chatFindProvider(chat).notifier).again,
                    ),
                    chat: chat,
                  ),
                )
              else if (finding.reads && finding.told)
                _AtFoot(
                  key: const ValueKey('reads'),
                  child: OnItsWayLine(
                    what: [
                      'Looking further back',
                      if (finding.readBackTo case final to?) _dayOf(to, now),
                    ].join(' · '),
                    chat: chat,
                  ),
                )
              else if (finding.more)
                _AtFoot(
                  key: const ValueKey('more'),
                  child: Text(
                    moreLabel,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }

  /// A message found by its words and by a file it carries is two rows.
  static Key _keyOf(FoundItem item) => ValueKey((item.itemId, item.kind));

  /// How far from the list's edge the row you're on comes to stand.
  static const _apart = 40.0;
}

/// The day [at] is on, over what was said on it: Today, Yesterday, and its
/// date before that, whole.
String _dayOf(DateTime at, DateTime now) =>
    daysUntil(at, now) >= -1 ? dayNameLabel(at, now) : wholeDateLabel(at, now);

/// What stands at the list's foot, in line with its rows' words' lead.
class _AtFoot extends StatelessWidget {
  const _AtFoot({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) =>
      Padding(padding: const EdgeInsets.fromLTRB(8, 10, 8, 4), child: child);
}

/// One thing Find found in [chat]: who said it, or what it is, and when, led
/// by a face or a glyph, over the words round its match, your [words] lit in
/// them. A message of yours has when alone, from the row's own edge
/// (threads.md, *Your own words carry no face and no "You"*).
class _FoundRow extends HookConsumerWidget {
  const _FoundRow({
    super.key,
    required this.item,
    required this.chat,
    required this.words,
    required this.selected,
    required this.phone,
    required this.onTap,
  });

  final FoundItem item;
  final Chat? chat;
  final FindWords words;
  final bool selected;
  final bool phone;
  final VoidCallback onTap;

  /// How big the face or the glyph's room that leads it is.
  static const _lead = 16.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final hovered = useState(false);
    final chat = this.chat;
    final name = item.name;
    final (lead, who) = switch (item.kind) {
      FoundKind.yours || FoundKind.attached => (null, null),
      FoundKind.agent => (_face(null, chat), chat?.agentName),
      FoundKind.mailIn => (
        _face(item.seed ?? name, chat),
        name == null ? null : 'From $name',
      ),
      FoundKind.mailOut => (
        _face(item.seed ?? name, chat),
        name == null ? null : 'To $name',
      ),
      FoundKind.decision => (
        _glyph(Glyphs.decide, palette),
        name == null ? 'Decision' : 'Decision $name',
      ),
      FoundKind.page => (_glyph(Glyphs.pages, palette), 'Page'),
      FoundKind.issue => (
        _glyph(Glyphs.issue, palette),
        name == null ? 'Issue' : 'Issue $name',
      ),
      FoundKind.thread => (_glyph(Glyphs.thread, palette), 'Thread'),
    };
    final yours =
        item.kind == FoundKind.yours || item.kind == FoundKind.attached;
    final when = hourLabel(item.at, hours);
    return ListButton(
      hovered: hovered,
      selected: selected,
      onTap: onTap,
      child: StateFade(
        on: hovered.value && !selected,
        builder: (context, t, child) => DecoratedBox(
          decoration: BoxDecoration(
            color: palette.hoverRaised.withValues(
              alpha: palette.hoverRaised.a * t / 2,
            ),
            borderRadius: BorderRadius.circular(Radii.card),
          ),
          child: child,
        ),
        child: Padding(
          padding: EdgeInsets.symmetric(horizontal: 8, vertical: phone ? 8 : 6),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              if (lead != null)
                Padding(
                  padding: const EdgeInsets.only(top: 1),
                  child: SizedBox.square(dimension: _lead, child: lead),
                ),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      [?who, when].join(' · '),
                      semanticsLabel: yours ? 'You · $when' : null,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 12,
                        height: 20 / 12,
                        color: palette.ink2,
                      ),
                    ),
                    FoundWords.of(
                      words,
                      child: Text(
                        item.text,
                        maxLines: 3,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontSize: phone ? 14 : 13,
                          height: 1.5,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// The face [seed] draws in [chat]'s project's colours, or its own.
  static Widget _face(String? seed, Chat? chat) => switch (chat) {
    final chat? => Avatar(
      seed: seed ?? chat.avatarSeed,
      colors: AvatarPalettes.of(chat.palette),
      size: _lead,
    ),
    null => const SizedBox.shrink(),
  };

  static Widget _glyph(GlyphData glyph, Palette palette) =>
      Center(child: Glyph(glyph, size: 14, color: palette.ink2));
}

/// The head of the phone's chat at one its Find found, in place of its app
/// bar's title and its actions: your words, which one of how many it is, and
/// two arrows, ↓ to the next in the list, an older one, and ↑ to the one
/// before it.
class FoundInChatBar extends ConsumerWidget {
  const FoundInChatBar({super.key, required this.chat, required this.builder});

  final ChatId chat;

  /// The bar it stands in, given its title and its actions.
  final Widget Function(Widget title, List<Widget> actions) builder;

  static const beforeLabel = 'Previous result';
  static const nextLabel = 'Next result';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (before, next) = ref.watch(
      chatFindProvider(chat).select(
        (finding) => (
          (finding.on ?? 0) > 0,
          (finding.on ?? -1) + 1 < finding.found.length,
        ),
      ),
    );
    final panel = ref.read(sidePanelProvider.notifier);
    return builder(ChatFindField(chat: chat, inChat: true), [
      IconButtonGhost(
        glyph: Glyphs.chevronUp,
        label: beforeLabel,
        small: false,
        onPressed: before ? () => panel.stepFound(-1) : null,
      ),
      IconButtonGhost(
        glyph: Glyphs.chevronDown,
        label: nextLabel,
        small: false,
        onPressed: next ? () => panel.stepFound(1) : null,
      ),
    ]);
  }
}

/// Whether chat [chat]'s screen on the phone is at one its Find found, its
/// head saying which ([FoundInChatBar]), as it last showed: while it slides
/// out under Back too.
bool useFoundInChat(WidgetRef ref, ChatId chat) {
  final shows = ref.watch(
    phoneTopProvider.select(
      (top) => top.place == (PlaceKind.chat, chat)
          ? top.panel.find?.inChat ?? false
          : null,
    ),
  );
  final last = useRef(false);
  if (shows != null) last.value = shows;
  return last.value;
}

/// [child], chat [chat]'s thread, with what its Find looks for lit in it
/// while it's open, in its panel or in the head of the phone's chat; or its
/// subagent's [run], while that one's is.
class FoundInThread extends HookConsumerWidget {
  const FoundInThread({
    super.key,
    required this.chat,
    this.run,
    required this.child,
  });

  final ChatId chat;
  final String? run;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = viewedFind(chat, run);
    final inChat = useFoundInChat(ref, chat);
    final beside = ref.watch(
      sidePanelProvider.select((panel) => panel.findShown == chat),
    );
    final ofRun = ref.watch(find.select((finding) => finding.open));
    final open = run != null
        ? ofRun
        : ref.read(phoneFrameProvider).stands
        ? inChat
        : beside;
    final typed = ref.watch(
      find.select((finding) => open ? finding.typed : ''),
    );
    final on = ref.watch(find.select((finding) => finding.onItem));
    final words = useMemoized(() => FindWords.of(typed), [typed]);
    return FoundScope(
      words: words.isEmpty ? null : words,
      on: open ? on : null,
      child: child,
    );
  }
}
