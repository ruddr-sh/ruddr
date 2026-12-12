import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show lerpDouble;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/work.dart' show WorkRow;
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/count_pill.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_or_none.dart';
import '../widgets/tip.dart';
import 'chat_models.dart' show chatModelProvider;
import 'chat_pages.dart' show chatOwnPagesProvider, projectPagesProvider;
import 'chat_terminals.dart'
    show PrintedDot, TerminalsSheet, chatTerminalsProvider;
import 'chat_threads.dart';
import 'decisions_state.dart';
import 'list_groups.dart';
import 'live_pages.dart';
import 'pages_state.dart';
import 'project_decisions.dart';
import 'project_work.dart' show projectWorkProvider;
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
/// its model holds them ([chatOwnPagesProvider]): with a question or a
/// thread waiting on you, or notes of yours to send; a chat with artifacts
/// or an open live page and no page has it too, counting none;
/// Decisions, its decisions and its team's waiting on you, Not blocking
/// ones and a page's questions among them. Threads, its threads waiting
/// on you, once it has one, as Pages and Decisions: a thread from nothing
/// starts from the chat's menu's New thread instead (threads.md, *Threads
/// is the chat's third door*; L162, which took back L159's door in every
/// chat); until the chat's model brings its threads, as its row tells
/// them, so a chat opened before its model came has the door from its
/// first frame, as Pages has it from the row's artifacts (S377). Code, its
/// rows of its project's work waiting on you, as Code's
/// Work lists them, once it has a row there (A156). Terminals, once the
/// chat has terminals of yours, its own or its team's: 1 while one printed
/// since you last looked at it, which its door's dot says, else 0 (A257;
/// terminal.md, *A chat's own terminals*).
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
        final own = ref.watch(chatOwnPagesProvider(chat));
        if (own.isEmpty) return artifacts || live ? 0 : null;
        return own
            .where((listed) => listed.standing.standing == Standing.waiting)
            .length;
      case PanelKind.decisions:
        final decisions = ref.watch(chatDecisionsProvider(chat));
        if (decisions.isEmpty) return null;
        return decisions.where((decision) => decision.onYou).length;
      case PanelKind.threads:
        final threads = ref.watch(
          chatModelProvider(chat).select((model) => model?.threads),
        );
        // Its row says, until its model comes (S377).
        if (threads == null) {
          return ref.watch(
            chatsProvider.select((chats) {
              final row = chats.value
                  ?.where((each) => each.id == chat)
                  .firstOrNull;
              return row == null || !row.hasThreads ? null : row.threadsWaiting;
            }),
          );
        }
        if (threads.isEmpty) return null;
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
        if (project == null) return null;
        return ref.watch(
          projectWorkProvider(project).select((work) {
            int? waiting;
            for (final row in work.value?.rows ?? const <WorkRow>[]) {
              if (row.chat != chat) continue;
              waiting = (waiting ?? 0) + (row.waitsOnYou ? 1 : 0);
            }
            return waiting;
          }),
        );
      case PanelKind.terminals:
        return ref.watch(
          chatTerminalsProvider(chat).select((listed) {
            final terminals = listed.value;
            if (terminals == null || terminals.isEmpty) return null;
            return terminals.any((each) => each.unseen) ? 1 : 0;
          }),
        );
    }
  },
);

/// How many of project [ProjectId]'s pages wait on you, as its Pages view's
/// row counts them, under Waiting on you in its list, as a chat's door
/// counts its own (L121).
final projectPagesWaitingProvider = Provider.autoDispose.family<int, ProjectId>(
  (ref, project) =>
      ref.watch(projectPagesProvider(project)).own[Standing.waiting]?.length ??
      0,
);

/// Chat [chat]'s doors, as its header ends in them, and with [phone] the
/// phone's doors row: one for each kind the chat has, Pages, Decisions,
/// Threads, Code and Terminals, on both devices (navigation.md, *Doors,
/// menus and keys*, rule 6; A257).
List<Widget> chatDoorsOf(WidgetRef ref, ChatId chat, {bool phone = false}) => [
  for (final kind in PanelKind.values)
    if (ref.watch(chatDoorProvider((chat, kind))) case final waiting?)
      ChatDoor(
        key: ValueKey(kind),
        chat: chat,
        kind: kind,
        waiting: waiting,
        phone: phone,
      ),
];

/// A door in a chat's header (design page 14's `.tbtn.ghost`): [kind]'s
/// icon, its name, and how many of what it holds wait on you, [waiting], in
/// the accent, none while none does. Its ground rises under the pointer and
/// while the side panel shows what it holds, the door you are in, each as
/// a small change of state does (motion.md). A click goes through it
/// ([SidePanelNotifier.door]). On the desktop it is its icon at every
/// width, its name in its tip and its count a badge on its icon's corner,
/// as on the phone (newchat/p1 A; design page 70, section 2). In the
/// phone's doors row ([phone]), it is its name and count where the row has
/// the room, else its icon with the count at its corner (page 21).
///
/// Terminals' door says with a dot, not a count, that one printed while
/// hidden. On the phone it raises the chat's terminals as a sheet from the
/// foot ([TerminalsSheet]), as long as the side panel's state shows them,
/// and closing the sheet closes them there (A257).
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
    final within = ref.watch(
      sidePanelProvider.select((panel) => panel.open && panel.shows == kind),
    );
    if (phone && kind == PanelKind.terminals) {
      return _TerminalsDoor(
        chat: chat,
        door: (onTap) => _door(context, ref, hovered, within, onTap),
      );
    }
    return _door(
      context,
      ref,
      hovered,
      within,
      () => ref.read(sidePanelProvider.notifier).door(chat, kind),
    );
  }

  Widget _door(
    BuildContext context,
    WidgetRef ref,
    ValueNotifier<bool> hovered,
    bool within,
    VoidCallback onTap,
  ) {
    return TouchTarget(
      child: Tip(
        tip: kind.label,
        keys: switch (kind) {
          PanelKind.pages => Keys.pages,
          PanelKind.decisions => Keys.decisions,
          PanelKind.threads => Keys.threads,
          PanelKind.code => Keys.code,
          PanelKind.terminals => null,
        },
        // On the phone too, where its name gives way to its icon (L270).
        onPhone: true,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          selected: within,
          label: switch (waiting) {
            0 => kind.label,
            _ when kind == PanelKind.terminals =>
              '${kind.label}, one printed while hidden',
            1 => '${kind.label}, 1 waits on you',
            _ => '${kind.label}, $waiting wait on you',
          },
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

/// Terminals' door on the phone (A257; design page 38, section 7's C),
/// drawn by [door] given what a tap does: a tap shows chat [chat]'s
/// terminals in its side panel's state, as on the desktop, and while that
/// shows them they rise as the phone's sheet from the foot
/// ([TerminalsSheet]), as a door opened elsewhere does too, as New terminal
/// in its menu. The sheet going back down, by a swipe down, Back or a tap
/// outside it, closes them there.
class _TerminalsDoor extends HookConsumerWidget {
  const _TerminalsDoor({required this.chat, required this.door});

  final ChatId chat;
  final Widget Function(VoidCallback onTap) door;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final asks = useMemoized(PopoverAsks.new);
    useEffect(() => asks.dispose, [asks]);
    final shows = ref.watch(
      sidePanelProvider.select((panel) => panel.terminalsShown == chat),
    );
    ref.listen(
      sidePanelProvider.select((panel) => panel.terminalsShown == chat),
      (_, shows) {
        if (shows) asks.ask();
      },
    );
    return Popover(
      asks: asks,
      openAtStart: shows,
      onOpen: (open) {
        if (open || ref.read(sidePanelProvider).terminalsShown != chat) {
          return;
        }
        ref.read(sidePanelProvider.notifier).close();
      },
      anchor: (context, _) => door(() {
        ref.read(sidePanelProvider.notifier).door(chat, PanelKind.terminals);
        asks.ask();
      }),
      panel: (context, close) => TerminalsSheet(chat: chat, onClose: close),
    );
  }
}

/// How far apart a chat's doors stand on the phone (page 21's `.doors`).
const doorsGap = 2.0;

/// How far apart they stand on the desktop, each its icon, room for its
/// badge on its corner between them (design page 70's `.ch-row`).
const _desktopDoorsGap = 10.0;

/// How far apart a door's icon, name and count stand (page 21's `.door`).
const _inDoor = 7.0;

/// The count a door is measured with, as the head lays its doors out: the
/// widest of one digit, as wide as a count's pill stands with any. One of
/// two digits widens its door past it.
const _widestCount = 9;

/// What a door draws: on the desktop, [kind]'s icon with how many of what
/// it holds wait on you, [waiting], on a badge at its corner, none while
/// none does, the same room either way (newchat/p1 A); on the [phone], its
/// name and count, or its icon with the count at its corner where its name
/// doesn't fit whole. Both draw the icon and its badge as one piece
/// ([_IconDoor]). Its ground rises by [ground], and on the desktop its ink
/// deepens by [inside], for the door you are in. [DoorFace.widest] is the
/// one the head measures its doors by.
class DoorFace extends StatelessWidget {
  const DoorFace({
    super.key,
    required this.kind,
    required this.waiting,
    this.ground = 0,
    this.inside = 0,
    this.phone = false,
  });

  /// [kind]'s door at its widest, its count of two digits, as the head
  /// measures its doors (A131): never drawn.
  const DoorFace.widest({super.key, required this.kind, this.phone = false})
    : waiting = _widestCount,
      ground = 0,
      inside = 0;

  final PanelKind kind;
  final int waiting;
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
    };
    // Terminals' says with a dot that one printed while hidden (A257).
    final dot = kind == PanelKind.terminals;
    if (phone) {
      return WholeOrElse(
        whole: _PhoneDoor(
          label: kind.label,
          glyph: glyph,
          waiting: waiting,
          ground: ground,
          named: true,
          dot: dot,
        ),
        instead: _PhoneDoor(
          label: kind.label,
          glyph: glyph,
          waiting: waiting,
          ground: ground,
          named: false,
          dot: dot,
        ),
      );
    }
    final palette = Palette.of(context);
    // The door you are in reads in ink, the others muted.
    return _IconDoor(
      look: _IconDoorLook.desktop,
      glyph: glyph,
      ink: Color.lerp(palette.ink2, palette.ink, inside)!,
      ground: ground,
      waiting: waiting,
      dot: dot,
    );
  }
}

/// A door in the phone's doors row (page 21, `.door` and `.ic-d`): with
/// [named], a pill with its name and how many wait on you, [waiting], in
/// the accent, else its icon with that count at its corner ([_IconDoor]);
/// none while none does. With [dot], a dot says it in place of the count,
/// as Terminals' does. Its ground rises by [ground].
class _PhoneDoor extends StatelessWidget {
  const _PhoneDoor({
    required this.label,
    required this.glyph,
    required this.waiting,
    required this.ground,
    required this.named,
    this.dot = false,
  });

  final String label;
  final GlyphData glyph;
  final int waiting;
  final double ground;
  final bool named;
  final bool dot;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final color = palette.hoverRaised.withValues(
      alpha: palette.hoverRaised.a * ground,
    );
    if (!named) {
      return _IconDoor(
        look: _IconDoorLook.phone,
        glyph: glyph,
        ink: palette.ink2,
        ground: ground,
        waiting: waiting,
        dot: dot,
      );
    }
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(Radii.float),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        spacing: _inDoor,
        children: [
          Text(
            label,
            maxLines: 1,
            softWrap: false,
            style: TextStyle(
              fontSize: FontSizes.m,
              fontWeight: FontWeight.w500,
              height: 1,
              color: palette.ink2,
            ),
          ),
          if (dot)
            PrintedDot(shown: waiting > 0)
          else if (waiting > 0)
            CountPill(
              waiting,
              across: 18,
              side: 5,
              decoration: BoxDecoration(
                color: palette.accent,
                borderRadius: BorderRadius.circular(Radii.round),
              ),
              style: TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w600,
                height: 1,
                color: palette.onAccent,
              ),
            ),
        ],
      ),
    );
  }
}

/// The sizes of a door drawn as its icon ([_IconDoor]), the phone's
/// (page 21's `.ic-d`) or the desktop's (design page 70's `.hdoor.i`).
class _IconDoorLook {
  const _IconDoorLook({
    required this.width,
    required this.height,
    required this.glyph,
    required this.badge,
    required this.ring,
    required this.top,
    required this.right,
  });

  static const phone = _IconDoorLook(
    width: 34,
    height: 36,
    glyph: 18,
    badge: 15,
    ring: 1.5,
    top: 3,
    right: 1,
  );

  /// The desktop's, as tall as the head's ⋯, its badge `.badge.sm`.
  static const desktop = _IconDoorLook(
    width: 28,
    height: 28,
    glyph: 14,
    badge: 16,
    ring: 2,
    top: -3,
    right: -6,
  );

  final double width;
  final double height;
  final double glyph;

  /// How tall its badge stands, inside its ring.
  final double badge;

  /// How wide the ring in the page's colour around its badge is.
  final double ring;

  /// Where its badge stands inside the door's top and right edges, its
  /// ring outside that.
  final double top;
  final double right;
}

/// A door drawn as its [glyph] in [ink], with how many of what it holds
/// wait on you, [waiting], on a badge in the accent at its top right
/// corner, ringed in the page's colour, none while none does: the door
/// takes the same room with or without it, so nothing beside it moves as a
/// count comes or goes (newchat/p1 A). The phone's and the desktop's alike,
/// each at its [look]'s sizes. Its ground rises by [ground].
///
/// With [dot], a dot inside its icon's corner says it in place of the
/// badge, as Terminals' does (A257).
class _IconDoor extends StatelessWidget {
  const _IconDoor({
    required this.look,
    required this.glyph,
    required this.ink,
    required this.ground,
    required this.waiting,
    this.dot = false,
  });

  final _IconDoorLook look;
  final GlyphData glyph;
  final Color ink;
  final double ground;
  final int waiting;
  final bool dot;

  /// How far inside the door's top right corner its dot stands
  /// (`.tdoor5 .tdot`).
  static const _dotIn = 4.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final ring = look.ring;
    return Container(
      width: look.width,
      height: look.height,
      decoration: BoxDecoration(
        color: palette.hoverRaised.withValues(
          alpha: palette.hoverRaised.a * ground,
        ),
        borderRadius: BorderRadius.circular(Radii.control(look.height)),
      ),
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Center(
            child: Glyph(glyph, size: look.glyph, color: ink),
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
              child: CountPill(
                waiting,
                across: look.badge + 2 * ring,
                side: 4,
                decoration: BoxDecoration(
                  color: palette.accent,
                  borderRadius: BorderRadius.circular(Radii.round),
                  border: Border.all(color: palette.page, width: ring),
                ),
                style: TextStyle(
                  fontSize: 10,
                  fontWeight: FontWeight.w600,
                  height: 1,
                  color: palette.onAccent,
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
/// its start, and its [doors] at its end, [gap] at least after the faces
/// and [doorsGap] between them, the [phone]'s or the desktop's, the
/// phone's words turning into icons where the faces leave them too little
/// room, and gliding there and back ([NameAndDoors]), [sides] in from its
/// ends. The
/// phone's head has it below the desktop's width; the desktop's where one
/// line would cut the chat's name short (L188).
class DoorsRow extends StatelessWidget {
  const DoorsRow({
    super.key,
    this.team,
    required this.doors,
    this.sides = 8,
    this.gap = 2,
    this.glides = true,
    this.phone = true,
    this.onWidest,
  });

  /// How tall it is (page 21's `.doors`).
  static const height = 44.0;

  final Widget? team;
  final List<Widget> doors;
  final double sides;
  final double gap;

  /// Whether its doors glide between their words and icons, as the
  /// phone's do as its team grows; the desktop's are their icons at every
  /// width (newchat/p1 A).
  final bool glides;

  /// Whether its doors are the phone's.
  final bool phone;

  /// Hears what every door takes at its narrowest ([NameAndDoors]).
  final ValueChanged<double>? onWidest;

  @override
  Widget build(BuildContext context) => Container(
    height: height,
    padding: EdgeInsets.fromLTRB(sides, 0, sides, 6),
    child: NameAndDoors(
      gap: gap,
      glides: glides,
      phone: phone,
      onWidest: onWidest,
      name: team ?? const SizedBox.shrink(),
      doors: doors,
    ),
  );
}

/// A header row's [name], and what follows it, then [doors] at its end,
/// [gap] before the first and [doorsGap] between them on the phone,
/// [_desktopDoorsGap] on the desktop (navigation.md, *One
/// door per kind*): the phone's doors with their names while [name] stands
/// whole before the doors it keeps room for, each named with a count of two
/// digits (those the chat has; A156), else with their icons and counts
/// alone; the desktop's, their icons at every width, room kept for every
/// kind (newchat/p1 A); [name] taking the room the doors leave, cut short
/// if it must be. So a count or a door that comes later
/// takes its place in the form the width chose, and the doors themselves
/// stand at their own widths (A131). The [phone]'s doors or the
/// desktop's; [onWidest] hears what they take at their narrowest, as
/// it lays out. In the chat's header and the phone's app bar. One that [glides]
/// takes its doors from their names to their icons and back as a glide,
/// each door's width with them, as the phone's doors row does when its team
/// grows past the room and back (motion.md): it reads whether [name] stands
/// whole as it will once it has moved, from its widest, so the doors glide
/// as the team's faces open or fold, and not after them. Reduced motion
/// takes them there at once. In the chat's header they turn at once, as the
/// window's width moves them.
class NameAndDoors extends StatefulWidget {
  const NameAndDoors({
    super.key,
    required this.name,
    required this.doors,
    this.gap = 10,
    this.glides = false,
    this.phone = false,
    this.onWidest,
  });

  final Widget name;
  final List<Widget> doors;
  final double gap;
  final bool glides;
  final bool phone;
  final ValueChanged<double>? onWidest;

  @override
  State<NameAndDoors> createState() => _NameAndDoorsState();
}

class _NameAndDoorsState extends State<NameAndDoors>
    with SingleTickerProviderStateMixin {
  @override
  Widget build(BuildContext context) {
    // The doors whose room it keeps: on the desktop every kind, so that no
    // head moves as a door's first item comes (A131); on the phone the
    // doors the chat has, so that its words stand where its team leaves
    // them room, a door that comes gliding them to icons as its team's
    // faces do (A156's answer).
    final kept = widget.phone
        ? [
            for (final door in widget.doors)
              if (door case ChatDoor(:final kind)) kind,
          ]
        : PanelKind.values;
    return _NameAndDoorsRow(
      gap: widget.gap,
      apart: widget.phone ? doorsGap : _desktopDoorsGap,
      vsync: widget.glides ? this : null,
      duration: Motion.of(context).medium,
      onWidest: widget.onWidest,
      kept: kept.length,
      children: [
        widget.name,
        ...widget.doors,
        // Each door it keeps room for at its widest, measured, never drawn.
        for (final kind in kept)
          Offstage(
            child: DoorFace.widest(kind: kind, phone: widget.phone),
          ),
      ],
    );
  }
}

class _NameAndDoorsRow extends MultiChildRenderObjectWidget {
  const _NameAndDoorsRow({
    required this.gap,
    required this.apart,
    required this.vsync,
    required this.duration,
    required this.onWidest,
    required this.kept,
    super.children,
  });

  final double gap;

  /// How far apart its doors stand.
  final double apart;

  final TickerProvider? vsync;
  final Duration duration;
  final ValueChanged<double>? onWidest;

  /// How many doors it keeps room for, its last children.
  final int kept;

  @override
  RenderObject createRenderObject(BuildContext context) => RenderNameAndDoors(
    gap,
    apart: apart,
    vsync: vsync,
    duration: duration,
    onWidest: onWidest,
    kept: kept,
  );

  @override
  void updateRenderObject(
    BuildContext context,
    RenderNameAndDoors renderObject,
  ) => renderObject
    ..gap = gap
    ..apart = apart
    ..vsync = vsync
    ..duration = duration
    ..onWidest = onWidest
    ..kept = kept;
}

class _DoorSlot extends ContainerBoxParentData<RenderBox> {}

/// How [NameAndDoors] lays its name and doors out: the doors at the end,
/// with their names while the name stands whole before the doors it keeps
/// room for at their widest, measured by its last children, which it never
/// draws. Given a
/// [vsync], it takes them from their names to their icons and back as a
/// glide, [duration] long on the one curve, as an AnimatedSize does its
/// size, and at once without one or with no time.
class RenderNameAndDoors extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _DoorSlot>,
        RenderBoxContainerDefaultsMixin<RenderBox, _DoorSlot> {
  RenderNameAndDoors(
    this._gap, {
    this._apart = doorsGap,
    TickerProvider? vsync,
    required this.duration,
    this.onWidest,
    this._kept = 4,
  }) {
    this.vsync = vsync;
  }

  /// How many doors it keeps room for, measured by its last children.
  int _kept;

  set kept(int kept) {
    if (kept == _kept) return;
    _kept = kept;
    markNeedsLayout();
  }

  /// Hears what the doors it keeps room for take at their narrowest, their
  /// icons and
  /// widest counts, with the gaps before them, as it lays out.
  ValueChanged<double>? onWidest;

  double _gap;

  set gap(double gap) {
    if (gap == _gap) return;
    _gap = gap;
    markNeedsLayout();
  }

  /// How far apart its doors stand.
  double _apart;

  set apart(double apart) {
    if (apart == _apart) return;
    _apart = apart;
    markNeedsLayout();
  }

  Duration duration;

  /// How far its doors are on their way from their icons, at 0, to their
  /// names, at 1, while it glides.
  AnimationController? _turn;
  CurvedAnimation? _turning;

  TickerProvider? _vsync;

  set vsync(TickerProvider? vsync) {
    if (identical(vsync, _vsync)) return;
    _vsync = vsync;
    if (vsync == null) {
      _turning?.dispose();
      _turn?.dispose();
      _turning = null;
      _turn = null;
      _goal = null;
      return;
    }
    if (_turn case final turn?) return turn.resync(vsync);
    final turn = _turn = AnimationController(vsync: vsync)..addListener(_moved);
    _turning = Motion.curved(turn);
  }

  /// Where its doors were on their way as it was last laid out, so that
  /// only a move it didn't make itself lays it out again, as an
  /// AnimatedSize does.
  var _laidOutAt = 1.0;

  void _moved() {
    if (_turn?.value != _laidOutAt) markNeedsLayout();
  }

  /// Where its doors are going: to their names, or to their icons; none
  /// before its first layout.
  bool? _goal;

  @override
  void detach() {
    _turn?.stop();
    super.detach();
  }

  @override
  void dispose() {
    vsync = null;
    super.dispose();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _DoorSlot) child.parentData = _DoorSlot();
  }

  /// How far its doors stand on their way to their names, now that they
  /// are to go to them, [named], or to their icons: there at once as they
  /// first show or with no time, else on their way from where they were.
  double _namedShare(bool named) {
    final turn = _turn;
    final to = named ? 1.0 : 0.0;
    if (turn == null) return to;
    if (_goal == null || duration == Duration.zero) {
      _laidOutAt = to;
      turn.value = to;
    } else if (named != _goal) {
      turn.duration = duration;
      unawaited(named ? turn.forward() : turn.reverse());
    }
    _goal = named;
    _laidOutAt = turn.value;
    return _turning!.value;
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
    double widthOf(RenderBox door, bool named) => named
        ? door.getMaxIntrinsicWidth(double.infinity)
        : door.getMinIntrinsicWidth(double.infinity);
    // What [boxes] take, each [width] wide, with the gaps before them.
    double across(List<RenderBox> boxes, double Function(RenderBox) width) =>
        boxes.isEmpty
        ? 0
        : boxes.fold<double>(
            _gap - _apart,
            (sum, box) => sum + _apart + width(box),
          );
    // A door at its widest, as its face lays out under its Offstage.
    RenderBox faceOf(RenderBox door) => (door as RenderProxyBox).child!;
    for (final door in widest) {
      door.layout(tall.copyWith(maxWidth: widthOf(faceOf(door), true)));
    }
    onWidest?.call(across(widest, (door) => widthOf(faceOf(door), false)));
    // Named while the name stands whole in the room the doors it keeps leave,
    // each named with its widest count: laid out there, it is cut short
    // only when it takes all of it. One that glides reads it at its widest,
    // as it will stand once it has moved.
    final left = room - across(widest, (door) => widthOf(faceOf(door), true));
    var named = doors.isNotEmpty && left > 0;
    var laidOutLeft = false;
    if (named && _turn != null) {
      named =
          name.getMaxIntrinsicWidth(constraints.maxHeight) <
          left - precisionErrorTolerance;
    } else if (named) {
      name.layout(tall.copyWith(maxWidth: left), parentUsesSize: true);
      laidOutLeft = true;
      named = name.size.width < left - precisionErrorTolerance;
    }
    // On their way, each door as wide as that takes it.
    final share = _namedShare(named);
    double widthAt(RenderBox door) => switch (share) {
      1.0 => widthOf(door, true),
      0.0 => widthOf(door, false),
      _ => lerpDouble(widthOf(door, false), widthOf(door, true), share)!,
    };
    final doorsWidth = across(doors, widthAt);
    if (!laidOutLeft || room - doorsWidth != left) {
      name.layout(
        tall.copyWith(maxWidth: math.max(0, room - doorsWidth)),
        parentUsesSize: true,
      );
    }
    var height = name.size.height;
    for (final door in doors) {
      door.layout(tall.copyWith(maxWidth: widthAt(door)), parentUsesSize: true);
      height = math.max(height, door.size.height);
    }
    size = constraints.constrain(Size(room, height));
    (name.parentData! as _DoorSlot).offset = Offset(
      0,
      (size.height - name.size.height) / 2,
    );
    var x = size.width - doorsWidth + _gap - _apart;
    for (final door in doors) {
      x += _apart;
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
