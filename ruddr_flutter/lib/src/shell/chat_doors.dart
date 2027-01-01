import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/chat_on.dart';
import '../model/review_checks.dart' show CheckCounts;
import '../model/work.dart' show WorkRow;
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/checks_ring.dart';
import '../widgets/count_pill.dart';
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/head_ground.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/tip.dart';
import 'chat_models.dart' show chatModelProvider;
import 'chat_on.dart' show chatOnProvider;
import 'chat_on_frame.dart' show ChatOnRest, firstOnSaid;
import 'chat_pages.dart'
    show chatOwnPagesToldProvider, chatPagesWaitingProvider;
import 'chat_terminals.dart'
    show
        PrintedDot,
        TerminalsSheet,
        chatTerminalsProvider,
        startingTerminalProvider;
import 'chat_threads.dart';
import 'decisions_state.dart';
import 'in_turn.dart';
import 'list_groups.dart';
import 'live_pages.dart';
import 'pages_state.dart';
import 'project_decisions.dart';
import 'project_work.dart' show CodeShows, projectWorkProvider;
import 'in_background.dart' show BackgroundSheet;
import 'routines.dart' show RoutinesSheet;
import 'window_keys.dart' show Keys;

// A chat's doors in its header (navigation.md, *One door per kind*; design
// page 14, state 1): Pages, Decisions, Threads and Code (A156), each once
// the chat has one, each counting what waits on you, each opening what it
// holds in the side panel, and on the phone its list on a screen of its
// own. A first thread starts from the chat's menu, New thread (L162).

/// Chat [ChatId]'s door to [PanelKind] (navigation.md, *One door per
/// kind*): how many of what it holds wait on you, as its count says, or
/// null while the chat has none of it, and so no door to it. Pages counts
/// the chat's pages under Waiting on you in its list ([PageStanding]), as
/// its model holds them ([chatPagesWaitingProvider]): with a question or a
/// thread waiting on you, or notes of yours to send; a chat with artifacts
/// or an open live page and no page has it too, counting none;
/// Decisions, its decisions and its team's waiting on you, Not blocking
/// ones and a page's questions among them. Threads, its threads waiting
/// on you, once it has one, as Pages and Decisions: a thread from nothing
/// starts from the chat's menu's New thread instead (threads.md, *Threads
/// is the chat's third door*; L162, which took back L159's door in every
/// chat), and while one you began waits in it, none there yet, it has the door
/// too, on each of your devices ([threadBegunProvider]; A632); until the chat's
/// model brings its threads, as its row tells them, so a chat opened before its
/// model came has the door from its first frame, as Pages has it from the row's
/// artifacts (S377). Code, its rows of its project's work waiting on you, as
/// Code's Work lists them, once it has a row there (A156), or once it's on a
/// pull request or an issue on GitHub ([ChatOn]; A801). Terminals, once the
/// chat has terminals of yours, its own or its team's: 1 while one printed
/// since you last looked at it, which its door's dot says, else 0 (A257;
/// terminal.md, *A chat's own terminals*). Routines, once the chat has one, on
/// or off, as its row says: always 0, since a routine doesn't wait on you
/// (routines.md, *In its chat*); none in an archived chat, whose routines are
/// stopped.
final chatDoorProvider = Provider.autoDispose.family<int?, (ChatId, PanelKind)>(
  (ref, of) {
    final (chat, kind) = of;
    switch (kind) {
      case PanelKind.pages:
        // A chat whose agent made artifacts and no page has the door too,
        // counting nothing, as an artifact never waits (pages/p2 A).
        final artifacts = ref.watch(
          chatsProvider.select(
            (chats) =>
                chats.value
                    ?.where((each) => each.id == chat)
                    .firstOrNull
                    ?.hasArtifacts ??
                false,
          ),
        );
        // So does one with a live page open, until its last closes, as
        // Ctrl+T opens a first one (A109); links alone give none.
        final live = ref.watch(
          livePagesProvider.select((pages) => pages.of(chat).isNotEmpty),
        );
        return ref.watch(chatPagesWaitingProvider(chat)) ??
            (artifacts || live ? 0 : null);
      case PanelKind.decisions:
        final decisions = ref.watch(chatDecisionsProvider(chat));
        if (decisions.isEmpty) return null;
        return decisions.where((decision) => decision.onYou).length;
      case PanelKind.threads:
        final threads = ref.watch(
          chatModelProvider(chat).select((model) => model?.threads),
        );
        // What you began there waits on nobody but you, and counts nothing.
        final begun = ref.watch(threadBegunProvider(chat)) ? 0 : null;
        // Its row says, until its model comes (S377).
        if (threads == null) {
          return ref.watch(
            chatsProvider.select((chats) {
              final row = chats.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull;
              return row == null || !row.hasThreads
                  ? begun
                  : row.threadsWaiting;
            }),
          );
        }
        if (threads.isEmpty) return begun;
        return threads
            .where((thread) => threadStanding(thread) == Standing.waiting)
            .length;
      case PanelKind.code:
        final project = ref.watch(
          chatsProvider.select(
            (chats) => chats.value
                ?.where((each) => each.id == chat)
                .firstOrNull
                ?.projectId,
          ),
        );
        // A chat in no project has no work there.
        final waiting = project == null
            ? null
            : ref.watch(
                projectWorkProvider(project).select((work) {
                  int? waiting;
                  for (final row in work.value?.rows ?? const <WorkRow>[]) {
                    if (row.chat != chat) continue;
                    waiting = (waiting ?? 0) + (row.waitsOnYou ? 1 : 0);
                  }
                  return waiting;
                }),
              );
        // What it's on with no work of its own, as an issue it opened.
        final on = ref.watch(
          chatOnProvider(chat).select((on) => !(on.value?.isEmpty ?? true)),
        );
        return waiting ?? (on ? 0 : null);
      case PanelKind.terminals:
        // One it starts opens it (A519).
        final none = ref.watch(startingTerminalProvider(chat)) == null
            ? null
            : 0;
        return ref.watch(
          chatTerminalsProvider(chat).select((listed) {
            final terminals = listed.value;
            if (terminals == null || terminals.isEmpty) return none;
            return terminals.any((each) => each.unseen) ? 1 : 0;
          }),
        );
      case PanelKind.routines:
        return ref.watch(
              chatsProvider.select(
                (chats) => switch (chats.value
                    ?.where((each) => each.id == chat)
                    .firstOrNull) {
                  final row? => row.hasRoutines && !row.archived,
                  null => false,
                },
              ),
            )
            ? 0
            : null;
      case PanelKind.background || PanelKind.issue || PanelKind.find:
        return null;
    }
  },
);

/// Whether what tells of a chat's door to a kind has told it yet: the chat's
/// row, then its pages, the decisions, its project's work for Code, or its
/// terminals. What comes with that is what the chat opens with ([_DoorFold]).
final _doorToldProvider = Provider.autoDispose
    .family<bool, (ChatId, PanelKind)>((ref, of) {
      final (chat, kind) = of;
      final (listed, project) = ref.watch(
        chatsProvider.select((chats) {
          final row = chats.value?.where((each) => each.id == chat).firstOrNull;
          return (row != null, row?.projectId);
        }),
      );
      return listed &&
          switch (kind) {
            PanelKind.pages => ref.watch(chatOwnPagesToldProvider(chat)),
            PanelKind.decisions => ref.watch(
              decisionsProvider.select((decisions) => decisions.hasValue),
            ),
            PanelKind.code =>
              (project == null ||
                      ref.watch(
                        projectWorkProvider(
                          project,
                        ).select((work) => work.hasValue),
                      )) &&
                  ref.watch(chatOnProvider(chat).select((on) => on.hasValue)),
            PanelKind.terminals => ref.watch(
              chatTerminalsProvider(chat).select((listed) => listed.hasValue),
            ),
            _ => true,
          };
    });

/// Chat [chat]'s doors, as its header ends in them, and with [phone] the
/// phone's doors row: one for each kind the chat has, Pages, Decisions,
/// Threads, Code, Terminals and Routines, on both devices (navigation.md,
/// *Doors, menus and keys*, rule 6; A257; A477).
List<Widget> chatDoorsOf(WidgetRef ref, ChatId chat, {bool phone = false}) => [
  for (final kind in PanelKind.doors)
    if (ref.watch(chatDoorProvider((chat, kind))) case final waiting?)
      ChatDoor(
        key: ValueKey(kind),
        chat: chat,
        kind: kind,
        waiting: waiting,
        phone: phone,
      ),
];

/// Has what chat [chat]'s doors count worked out as it opens, and kept while
/// its view stands: the two that count the most, each in its turn, before its
/// head, which draws them (A687).
class DoorsTold extends StatelessWidget {
  const DoorsTold({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context) => Column(
    mainAxisSize: MainAxisSize.min,
    children: [
      for (final (kind, part) in const [
        (PanelKind.pages, Part.pagesCount),
        (PanelKind.decisions, Part.decisionsCount),
      ])
        InTurn(
          part: part,
          height: 0,
          child: Consumer(
            builder: (context, ref, _) {
              ref.watch(chatDoorProvider((chat, kind)));
              return const SizedBox.shrink();
            },
          ),
        ),
    ],
  );
}

/// A door in a chat's header (design page 14's `.tbtn.ghost`): [kind]'s
/// icon, its name, and how many of what it holds wait on you, [waiting], in
/// the accent, none while none does. Its ground rises under the pointer and
/// while the side panel shows what it holds, the door you are in, each as
/// a small change of state does (motion.md). A click goes through it
/// ([SidePanelNotifier.door]). It is its icon at every width, its name in
/// its tip and its count a badge on its icon's corner, on the desktop and
/// on the [phone] alike, at each one's sizes (newchat/p1 A; design page 70,
/// section 2; phone.md, *A chat's head, in two rows*; L436).
///
/// Code's wears the ring of the checks of the pull request that leads what its
/// chat is on ([ChatOn.leads]), around its icon, and on the desktop a rest on it
/// lists all that ([ChatOnRest]; A801).
///
/// Terminals' door says with a dot, not a count, that one printed while
/// hidden. On the phone it raises the chat's terminals as a sheet from the
/// foot ([TerminalsSheet]), and Routines' its routines ([RoutinesSheet]), as
/// long as the side panel's state shows them, and closing the sheet closes
/// them there (A257; A477).
class ChatDoor extends HookConsumerWidget {
  const ChatDoor({
    super.key,
    required this.chat,
    required this.kind,
    required this.waiting,
    this.phone = false,
  });

  final ChatId chat;
  final PanelKind kind;
  final int waiting;
  final bool phone;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final hovered = useState(false);
    // By its chat's own panel, whichever the window shows: a chat you leave stands
    // as it stood until the next has come, its door too (A811).
    final Object? owner = chat;
    final within = ref.watch(
      sidePanelsProvider.select(
        (panels) => switch (panels[owner]) {
          null => false,
          final panel when kind == PanelKind.threads =>
            panel.threadsShown != null,
          final panel => panel.open && panel.shows == kind,
        },
      ),
    );
    if (phone && (kind == PanelKind.terminals || kind == PanelKind.routines)) {
      return _SheetDoor(
        chat: chat,
        kind: kind,
        door: (onTap) => _door(hovered, within, onTap),
      );
    }
    void goes() => ref.read(sidePanelProvider.notifier).door(chat, kind);
    if (kind != PanelKind.code) return _door(hovered, within, goes);
    final leads = ref.watch(
      chatOnProvider(chat).select((on) => on.value?.leads),
    );
    final first = firstOnSaid(ref, chat);
    if (phone) return _door(hovered, within, goes, leads: leads, first: first);
    return ChatOnRest(
      chat: chat,
      onMore: () => ref
          .read(sidePanelProvider.notifier)
          .listCode(chat, shows: CodeShows.work),
      door: (away, {required lists}) => _door(
        hovered,
        within,
        () {
          away();
          goes();
        },
        leads: leads,
        first: first,
        tipped: !lists,
      ),
    );
  }

  /// The door, which a click takes through [onTap]: Code's with the pull request
  /// that [leads] what its chat is on, saying the [first] of all that
  /// ([firstOnSaid]), and with no tip while its list stands under it, unless
  /// [tipped].
  Widget _door(
    ValueNotifier<bool> hovered,
    bool within,
    VoidCallback onTap, {
    ChatPull? leads,
    String? first,
    bool tipped = true,
  }) {
    return TouchTarget(
      child: Tip(
        tip: tipped ? kind.label : '',
        keys: switch (kind) {
          PanelKind.pages => Keys.pages,
          PanelKind.decisions => Keys.decisions,
          PanelKind.threads => Keys.threads,
          PanelKind.code => Keys.code,
          PanelKind.terminals ||
          PanelKind.routines ||
          PanelKind.background ||
          PanelKind.issue ||
          PanelKind.find => null,
        },
        // On the phone too, where it is its icon alone (L270; L436).
        onPhone: true,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          selected: within,
          label: [
            switch (waiting) {
              0 => kind.label,
              _ when kind == PanelKind.terminals =>
                '${kind.label}, one printed while hidden',
              1 => '${kind.label}, 1 waits on you',
              _ => '${kind.label}, $waiting wait on you',
            },
            ?first,
          ].join('. '),
          onTap: onTap,
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              onTap: onTap,
              child: StateFade(
                on: hovered.value || within,
                builder: (context, ground, _) => StateFade(
                  on: within,
                  builder: (context, inside, _) => DoorFace(
                    kind: kind,
                    waiting: waiting,
                    checks: leads?.pull?.checks,
                    ground: ground,
                    inside: inside,
                    phone: phone,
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

/// What rises over chat [chat] on the phone from the lines at its thread's foot:
/// the sheet of what its agent runs in the background ([BackgroundSheet]; A765),
/// as long as the side panel's state shows it, wherever that was asked. It draws
/// nothing itself, and stands with the chat, where a line comes and goes.
class BackgroundRises extends StatelessWidget {
  const BackgroundRises({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context) => _SheetDoor(
    chat: chat,
    kind: PanelKind.background,
    door: (_) => const SizedBox.shrink(),
  );
}

/// A door on the phone that raises a sheet from the foot, Terminals' (A257;
/// design page 38, section 7's C) or Routines' (A477; design page 117's
/// `#phone`), or what has no door and raises one ([BackgroundRises]), drawn by
/// [door] given what a tap does: a tap shows what chat
/// [chat]'s [kind] holds in its side panel's state, as on the desktop, and
/// while that shows it, it rises as the phone's sheet ([TerminalsSheet],
/// [RoutinesSheet], [BackgroundSheet]), as one opened elsewhere does too, as New terminal in
/// its menu, or a routine's line in the thread. The sheet going back down,
/// by a swipe down, Back or a tap outside it, closes it there.
class _SheetDoor extends HookConsumerWidget {
  const _SheetDoor({
    required this.chat,
    required this.kind,
    required this.door,
  });

  final ChatId chat;
  final PanelKind kind;
  final Widget Function(VoidCallback onTap) door;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, [asks]);
    bool showsIn(SidePanel panel) =>
        chat ==
        switch (kind) {
          PanelKind.terminals => panel.terminalsShown,
          PanelKind.background => panel.backgroundShown,
          _ => panel.routinesShown,
        };
    final shows = ref.watch(sidePanelProvider.select(showsIn));
    ref.listen(sidePanelProvider.select(showsIn), (_, shows) {
      if (!shows) return;
      // Once what told of it has been heard: Back from what a sheet's words
      // opened shows the sheet again while its screen is still being taken
      // off, when none can come over it (A529).
      scheduleMicrotask(() {
        if (context.mounted && showsIn(ref.read(sidePanelProvider))) asks.ask();
      });
    });
    return Popover(
      asks: asks,
      openAtStart: shows,
      onOpen: (open) {
        if (open || !showsIn(ref.read(sidePanelProvider))) return;
        ref.read(sidePanelProvider.notifier).close();
      },
      anchor: (context, _) => door(() {
        ref.read(sidePanelProvider.notifier).door(chat, kind);
        asks.ask();
      }),
      panel: (context, close) => switch (kind) {
        PanelKind.terminals => TerminalsSheet(chat: chat, onClose: close),
        PanelKind.background => BackgroundSheet(chat: chat, onClose: close),
        _ => RoutinesSheet(chat: chat, onClose: close),
      },
    );
  }
}

/// How far apart a chat's doors stand on the phone (page 21's `.doors`).
const doorsGap = 2.0;

/// How far apart they stand on the desktop, each its icon, room for its
/// badge on its corner between them (design page 70's `.ch-row`).
const _desktopDoorsGap = 10.0;

/// The count a door is measured with, as the head lays its doors out: the
/// widest of one digit, as wide as a count's pill stands with any. One of
/// two digits widens its door past it.
const _widestCount = 9;

/// What a door draws: [kind]'s icon with how many of what it holds wait on
/// you, [waiting], on a badge at its corner, none while none does, the
/// same room either way (newchat/p1 A), on the desktop and on the [phone]
/// alike, each at its own sizes ([_IconDoor]; L436). Code's icon stands in the
/// ring of its [checks], if it has any, in the same room too (A801). Its ground
/// rises by [ground], and its ink deepens by [inside], for the door you are in.
/// [DoorFace.widest] is the one the head measures its doors by.
class DoorFace extends StatelessWidget {
  const DoorFace({
    super.key,
    required this.kind,
    required this.waiting,
    this.checks,
    this.ground = 0,
    this.inside = 0,
    this.phone = false,
  });

  /// [kind]'s door at its widest, its count of two digits, as the head
  /// measures its doors (A131): never drawn.
  const DoorFace.widest({super.key, required this.kind, this.phone = false})
    : waiting = _widestCount,
      checks = null,
      ground = 0,
      inside = 0;

  final PanelKind kind;
  final int waiting;
  final CheckCounts? checks;
  final double ground;
  final double inside;
  final bool phone;

  @override
  Widget build(BuildContext context) {
    final glyph = switch (kind) {
      PanelKind.pages => Glyphs.pages,
      PanelKind.decisions => Glyphs.decide,
      PanelKind.threads => Glyphs.thread,
      PanelKind.code => Glyphs.code,
      PanelKind.terminals => Glyphs.terminal,
      PanelKind.routines => Glyphs.clock,
      PanelKind.background => Glyphs.terminal,
      PanelKind.issue => Glyphs.issue,
      PanelKind.find => Glyphs.search,
    };
    // Terminals' says with a dot that one printed while hidden (A257).
    final dot = kind == PanelKind.terminals;
    final palette = Palette.of(context);
    // The door you are in reads in ink, the others muted.
    return _IconDoor(
      look: phone ? DoorIconLook.phone : DoorIconLook.desktop,
      glyph: glyph,
      ink: Color.lerp(palette.ink2, palette.ink, inside)!,
      ground: ground,
      waiting: waiting,
      rings: kind == PanelKind.code,
      checks: checks,
      dot: dot,
    );
  }
}

/// The sizes of a door drawn as its icon ([DoorIcon]), the phone's
/// (page 21's `.ic-d`) or the desktop's (design page 70's `.hdoor.i`).
class DoorIconLook {
  const DoorIconLook._({
    required this.width,
    required this.height,
    required this.glyph,
    required this.checks,
    required this.badge,
    required this.ring,
    required this.top,
    required this.right,
  });

  static const phone = DoorIconLook._(
    width: 34,
    height: 36,
    glyph: 18,
    checks: 30,
    badge: 15,
    ring: 1.5,
    top: 3,
    right: 1,
  );

  /// The desktop's, as tall as the head's ⋯, its badge `.badge.sm`.
  static const desktop = DoorIconLook._(
    width: 28,
    height: 28,
    glyph: 14,
    checks: 28,
    badge: 16,
    ring: 2,
    top: -3,
    right: -6,
  );

  final double width;
  final double height;
  final double glyph;

  /// How far across the ring of its checks is, around its glyph, inside the
  /// door.
  final double checks;

  /// How wide that ring is (page 161's `.cdr circle`).
  static const checksStroke = 2.0;

  /// How tall its badge stands, inside its ring.
  final double badge;

  /// How wide the ring in the page's colour around its badge is.
  final double ring;

  /// Where its badge stands inside the door's top and right edges, its
  /// ring outside that.
  final double top;
  final double right;
}

/// A door drawn as its [DoorIcon], its ground rising by [ground]: the
/// phone's and the desktop's alike, each at its [look]'s sizes.
class _IconDoor extends StatelessWidget {
  const _IconDoor({
    required this.look,
    required this.glyph,
    required this.ink,
    required this.ground,
    required this.waiting,
    this.rings = false,
    this.checks,
    this.dot = false,
  });

  final DoorIconLook look;
  final GlyphData glyph;
  final Color ink;
  final double ground;
  final int waiting;
  final bool rings;
  final CheckCounts? checks;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      decoration: BoxDecoration(
        color: palette.hoverRaised.withValues(
          alpha: palette.hoverRaised.a * ground,
        ),
        borderRadius: BorderRadius.circular(Radii.control(look.height)),
      ),
      child: DoorIcon(
        look: look,
        glyph: glyph,
        ink: ink,
        waiting: waiting,
        rings: rings,
        checks: checks,
        dot: dot,
      ),
    );
  }
}

/// A door's [glyph] in [ink], with how many of what it holds wait on you,
/// [waiting], on a badge in the accent at its top right corner, ringed in the
/// ground it stands on ([HeadGround]), none while none does: it takes the same
/// room with or without it, so nothing beside it moves as a count comes or
/// goes (newchat/p1 A). A chat's doors draw it, and a project's views (L737),
/// on the phone and the desktop alike, each at its [look]'s sizes.
///
/// One that [rings] has the ring of its [checks], a pull request's, around its
/// glyph, under the badge ([ChecksRing]): none for none, in the same room
/// (A801).
///
/// With [dot], a dot inside its icon's corner says it in place of the
/// badge, as Terminals' does (A257).
class DoorIcon extends StatelessWidget {
  const DoorIcon({
    super.key,
    required this.look,
    required this.glyph,
    required this.ink,
    required this.waiting,
    this.rings = false,
    this.checks,
    this.dot = false,
  });

  final DoorIconLook look;
  final GlyphData glyph;
  final Color ink;
  final int waiting;
  final bool rings;
  final CheckCounts? checks;
  final bool dot;

  /// How far inside the door's top right corner its dot stands
  /// (`.tdoor5 .tdot`).
  static const _dotIn = 4.0;

  /// The most its badge grows with the phone's text.
  static const _badgeMost = 1.3;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ring = look.ring;
    final icon = Glyph(glyph, size: look.glyph, color: ink);
    return SizedBox(
      width: look.width,
      height: look.height,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: rings
                ? ChecksRing(
                    checks: checks,
                    across: look.checks,
                    stroke: DoorIconLook.checksStroke,
                    child: icon,
                  )
                : icon,
          ),
          if (dot)
            Positioned(
              top: _dotIn,
              right: _dotIn,
              child: PrintedDot(shown: waiting > 0),
            )
          else if (waiting > 0)
            // At the icon's top corner, its ring outside it.
            Positioned(
              top: look.top - ring,
              right: look.right - ring,
              // A mark on the icon, which it would hide were it as large as
              // the phone's largest text.
              child: TextSizeCap(
                most: _badgeMost,
                child: CountPill(
                  waiting,
                  across: look.badge + 2 * ring,
                  side: 4,
                  decoration: BoxDecoration(
                    color: palette.accent,
                    borderRadius: BorderRadius.circular(Radii.round),
                    border: Border.all(
                      color: HeadGround.of(context),
                      width: ring,
                    ),
                  ),
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                    height: 1,
                    color: palette.onAccent,
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// A chat's doors in a row of their own, under its head's first row
/// (phone.md, *A chat's head, in two rows*): its team's faces, [team], at
/// its start, and its [doors] at its end, each its icon, [gap] at least
/// after the faces and [doorsGap] between them, the [phone]'s or the
/// desktop's ([NameAndDoors]), [sides] in from its ends. The phone's head
/// has it below the desktop's width; the desktop's where one line would
/// cut the chat's name short (L188).
class DoorsRow extends StatelessWidget {
  const DoorsRow({
    super.key,
    required this.chat,
    this.team,
    required this.doors,
    this.sides = 8,
    this.gap = 2,
    this.phone = true,
    this.onWidest,
    this.places,
  });

  /// How tall it is (page 21's `.doors`).
  static const height = 44.0;

  /// The chat whose doors they are.
  final ChatId chat;

  final Widget? team;
  final List<Widget> doors;
  final double sides;
  final double gap;

  /// Whether its doors are the phone's.
  final bool phone;

  /// Hears what every door takes ([NameAndDoors]).
  final ValueChanged<double>? onWidest;

  /// Each door's place in a head of two forms ([NameAndDoors]).
  final Map<PanelKind, GlobalKey>? places;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.fromLTRB(sides, 0, sides, 6),
    child: NameAndDoors(
      chat: chat,
      gap: gap,
      phone: phone,
      onWidest: onWidest,
      places: places,
      name: team ?? const SizedBox.shrink(),
      doors: doors,
    ),
  );
}

/// A header row's [name], and what follows it, then [doors] at its end,
/// each its icon at every width (newchat/p1 A; L436), [gap] before the
/// first and [doorsGap] between them on the phone, [_desktopDoorsGap] on
/// the desktop (navigation.md, *One door per kind*): [name] takes the room
/// the doors leave, cut short if it must be, and the doors stand at their
/// own widths (A131). The [phone]'s doors or the desktop's; [onWidest]
/// hears what the doors it keeps room for take, as it lays out: on the
/// desktop every kind, so that no head moves as a door's first item comes
/// (A131); on the phone the doors the chat has. A door that comes opens in
/// its place, fading in, as those before it glide aside, and one that goes
/// folds away there; one that [chat] opens with stands at once ([_DoorFold];
/// A632). In a head of two forms, each door's own place, of [places], is the
/// same in both, so that what opens or folds as the head takes its other form
/// goes on there. In the chat's header and the phone's app bar.
class NameAndDoors extends StatelessWidget {
  const NameAndDoors({
    super.key,
    required this.chat,
    required this.name,
    required this.doors,
    this.gap = 10,
    this.phone = false,
    this.onWidest,
    this.places,
  });

  final ChatId chat;
  final Widget name;
  final List<Widget> doors;
  final double gap;
  final bool phone;
  final ValueChanged<double>? onWidest;
  final Map<PanelKind, GlobalKey>? places;

  @override
  Widget build(BuildContext context) {
    final kept = phone
        ? [
            for (final door in doors)
              if (door case ChatDoor(:final kind)) kind,
          ]
        : PanelKind.doors;
    final apart = phone ? doorsGap : _desktopDoorsGap;
    return _NameAndDoorsRow(
      gap: gap,
      apart: apart,
      onWidest: onWidest,
      kept: kept.length,
      children: [
        name,
        for (final kind in PanelKind.doors)
          _DoorFold(
            key: places?[kind] ?? ValueKey(kind),
            chat: chat,
            kind: kind,
            door: switch (doors
                .where((door) => door is ChatDoor && door.kind == kind)
                .firstOrNull) {
              // What parts it from the one before comes and goes with it.
              final door? => Padding(
                padding: EdgeInsetsDirectional.only(start: apart),
                // With its thread, as the phone's chat opens (A692).
                child: ShowsWhole(fades: phone, child: door),
              ),
              null => null,
            },
          ),
        // Each door it keeps room for at its widest, measured, never drawn.
        for (final kind in kept)
          Offstage(
            child: DoorFace.widest(kind: kind, phone: phone),
          ),
      ],
    );
  }
}

/// Chat [chat]'s [door] to [kind] in its row, null while it has none: it opens
/// in its place and folds away there (motion.md). One that comes as what tells
/// of it first does ([_doorToldProvider]), such as its project's work read
/// once the chat shows, stands at once, as what a thread opens with does
/// (motion.md, *The thread*; A632). So does one that comes in its turn as its
/// chat opens, before that shows ([Opens]; A692): the chat's own reveal brings
/// it in.
class _DoorFold extends HookConsumerWidget {
  const _DoorFold({
    super.key,
    required this.chat,
    required this.kind,
    required this.door,
  });

  final ChatId chat;
  final PanelKind kind;
  final Widget? door;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final told = usePrevious(ref.watch(_doorToldProvider((chat, kind))));
    final shows = useValueListenable(Opens.showsOf(context));
    return Fold(
      axis: Axis.horizontal,
      fades: true,
      // Its count stands over its icon's corner.
      cutsOpen: false,
      glides: (told ?? false) && shows,
      child: door,
    );
  }
}

class _NameAndDoorsRow extends MultiChildRenderObjectWidget {
  const _NameAndDoorsRow({
    required this.gap,
    required this.apart,
    required this.onWidest,
    required this.kept,
    super.children,
  });

  final double gap;

  /// How far apart its doors stand, which each holds before it.
  final double apart;

  final ValueChanged<double>? onWidest;

  /// How many doors it keeps room for, its last children.
  final int kept;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      RenderNameAndDoors(gap, apart: apart, onWidest: onWidest, kept: kept);

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNameAndDoors renderObject,
  ) => renderObject
    ..gap = gap
    ..apart = apart
    ..onWidest = onWidest
    ..kept = kept;
}

class _DoorSlot extends ContainerBoxParentData<RenderBox> {}

/// How [NameAndDoors] lays its name and doors out: the doors at the end at
/// their own widths, the name in the room they leave; the doors it keeps
/// room for, measured by its last children, which it never draws.
class RenderNameAndDoors extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DoorSlot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DoorSlot> {
  RenderNameAndDoors(
    this._gap, {
    this._apart = doorsGap,
    this.onWidest,
    this._kept = 4,
  });

  /// How many doors it keeps room for, measured by its last children.
  int _kept;

  set kept(int kept) {
    if (kept == _kept) return;
    _kept = kept;
    markNeedsLayout();
  }

  /// Hears what the doors it keeps room for take, their icons and widest
  /// counts, with the gaps before them, as it lays out.
  ValueChanged<double>? onWidest;

  double _gap;

  set gap(double gap) {
    if (gap == _gap) return;
    _gap = gap;
    markNeedsLayout();
  }

  /// How far apart its doors stand, which each holds before it.
  double _apart;

  set apart(double apart) {
    if (apart == _apart) return;
    _apart = apart;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DoorSlot) child.parentData = _DoorSlot();
  }

  @override
  void performLayout() {
    final name = firstChild!;
    final children = [
      for (var door = childAfter(name); door != null; door = childAfter(door))
        door,
    ];
    final widest = children.sublist(children.length - _kept);
    final doors = children.sublist(0, children.length - widest.length);
    final room = constraints.maxWidth;
    final tall = BoxConstraints(maxHeight: constraints.maxHeight);
    double widthOf(RenderBox door) =>
        door.getMaxIntrinsicWidth(double.infinity);
    // What stands before the first door, past its own gap: none where there's
    // none, and no more than the doors take, as the first one opens.
    double before(double doors) => math.min(_gap - _apart, doors);
    // What [boxes] take, each [width] wide.
    double across(Iterable<RenderBox> boxes, double Function(RenderBox) width) {
      final all = boxes.fold<double>(0, (sum, box) => sum + width(box));
      return all + before(all);
    }

    // A door at its widest, as its face lays out under its Offstage.
    RenderBox faceOf(RenderBox door) => (door as RenderProxyBox).child!;
    for (final door in widest) {
      door.layout(tall.copyWith(maxWidth: widthOf(faceOf(door))));
    }
    onWidest?.call(across(widest, (door) => _apart + widthOf(faceOf(door))));
    final doorsWidth = across(doors, widthOf);
    name.layout(
      tall.copyWith(maxWidth: math.max(0, room - doorsWidth)),
      parentUsesSize: true,
    );
    var height = name.size.height;
    for (final door in doors) {
      door.layout(tall.copyWith(maxWidth: widthOf(door)), parentUsesSize: true);
      height = math.max(height, door.size.height);
    }
    size = constraints.constrain(Size(room, height));
    (name.parentData! as _DoorSlot).offset = Offset(
      0,
      (size.height - name.size.height) / 2,
    );
    var x =
        size.width -
        doors.fold<double>(0, (sum, each) => sum + each.size.width);
    for (final door in doors) {
      (door.parentData! as _DoorSlot).offset = Offset(
        x,
        (size.height - door.size.height) / 2,
      );
      x += door.size.width;
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) =>
      defaultPaint(context, offset);

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
