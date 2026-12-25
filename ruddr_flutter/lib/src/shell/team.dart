import 'chat_menu.dart' show chatActionsProvider;
import 'dart:math' as math;

import 'package:flutter/foundation.dart' show precisionErrorTolerance;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/state.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/fold.dart';
import '../widgets/middle_cut.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/still_list.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/tip.dart';
import 'attention.dart';
import 'chat_avatar.dart';
import 'context_donut.dart' show ContextFigure, tokensLabel;
import 'interrupted.dart';
import 'message_text.dart';
import 'on_its_way.dart' show underWay;
import 'open_chat.dart';
import 'pause.dart' show startingLabel;
import 'rail_state.dart';
import 'state_strip.dart';
import 'state_today.dart';
import 'chat_acts.dart' show chatActLateProvider;
import 'time.dart';

// A coordinator's team (SPEC §19, §20; the shell page's team state): the
// members it started, each in a chat of its own, which the list leaves out
// and the coordinator's chat stands for.

/// The chats the list shows: all but the members whose coordinator's chat
/// is among them.
List<Chat> listedChats(List<Chat> chats) {
  final listed = {for (final chat in chats) chat.id};
  return [
    for (final chat in chats)
      if (!listed.contains(chat.coordinator)) chat,
  ];
}

/// [chats] as a Find narrows them to those [holds] (L391), each with its
/// team around it ([teamsFoundOf]).
List<Chat> teamsFound(List<Chat> chats, bool Function(Chat chat) holds) =>
    teamsFoundOf(
      chats,
      holds,
      id: (chat) => chat.id,
      coordinator: (chat) => chat.coordinator,
      members: (chat) => [for (final member in chat.members) member.chat],
    );

/// [rows] as a Find narrows them to those [holds] (L391), each with its
/// team around it: a coordinator that holds it keeps its members under it,
/// and a member that holds it keeps its coordinator over it, so that no
/// member's row stands apart from its team's. Each row is told by its [id],
/// and its team by its [coordinator]'s and its [members]': a list's chats,
/// or Bring in's sessions, each with those dropped onto it.
List<T> teamsFoundOf<T, K>(
  List<T> rows,
  bool Function(T row) holds, {
  required K Function(T row) id,
  required K? Function(T row) coordinator,
  required Iterable<K> Function(T row) members,
}) {
  final found = {
    for (final row in rows)
      if (holds(row)) id(row),
  };
  final kept = {
    ...found,
    for (final row in rows)
      if (found.contains(id(row))) ...[?coordinator(row), ...members(row)],
  };
  return [
    for (final row in rows)
      if (kept.contains(id(row))) row,
  ];
}

/// [coordinator]'s members as [chats] have them, the oldest first, ended ones
/// too.
List<Chat> membersOf(Chat coordinator, List<Chat> chats) {
  if (coordinator.members.isEmpty) return const [];
  final byId = {for (final chat in chats) chat.id: chat};
  return [for (final member in coordinator.members) ?byId[member.chat]];
}

/// [member]'s name in its team (SPEC §20), as its row has it, or as its
/// coordinator's does.
String teamNameOf(Chat member, [Chat? coordinator]) =>
    member.memberName ??
    coordinator?.members
        .where((each) => each.chat == member.id)
        .firstOrNull
        ?.name ??
    member.name;

/// What blocks [chat] and its [members]: the stop of any of them, else an
/// Allow? any of them waits on, for as long as it waits, as the team strip
/// marks a member's avatar. A member speaks for its team only once its
/// stop or an Allow? of its reaches you, as Needs you lists it (shell.md,
/// *Needs you is what blocks*); its own avatar, as the team strip draws
/// it, shows it blocked either way. A list row's dot takes only its stop
/// from it: an Allow? dots the row as news, until you see the chat
/// ([rowMarkOf], L158). With neither, [chat]'s own interruption marks it
/// while Ruddr or its agent goes on with it on its own, not yet waiting for
/// you ([interruptedMarks]); past its 6 hours its agent reads stopped.
AvatarMark? teamMarkOf(Chat chat, List<Chat> members) {
  final team = [
    chat,
    for (final member in members)
      if (member.stopReachesYou || member.approvalsReachingYou.isNotEmpty)
        member,
  ];
  if (team.any((each) => each.state == AgentState.stopped)) {
    return AvatarMark.stop;
  }
  if (team.any((each) => each.approvals.isNotEmpty)) return AvatarMark.need;
  if (interruptedMarks(chat)) return AvatarMark.interrupted;
  return null;
}

/// Whether [chat]'s avatar wears the interrupted dot (agents.md, *Its
/// mark*; L217): its agent's turn ended short and waits for its next try
/// ([Chat.interrupted]), which Ruddr or the agent takes on its own, not yet
/// past its 6 hours, when it waits for you.
bool interruptedMarks(Chat chat) => chat.interrupted?.waitsForYou == false;

/// A paused member's step in its team's strip (the shell page, pauseone,
/// note 2): since when, as [sinceWhen] says it.
String sinceLabel(DateTime pausedAt, DateTime now) =>
    'Since ${sinceWhen(pausedAt, now)}';

/// When [at] was, as a since says it: at its time today, then yesterday,
/// then its date.
String sinceWhen(DateTime at, DateTime now) {
  final when = stampLabel(at, now);
  return when == 'Yesterday' ? 'yesterday' : when;
}

/// What an agent runs, a call in its turn or a command it left running in
/// the background, as its step in its team's strip names it (the shell
/// page, failed, note 1): [command], then [time], how long it has run.
String runningLabel(String command, String? time) =>
    [command, ?time].join(' · ');

/// Whether [member] was just started: its row has no terminal yet, nor says
/// it had one ([Chat.hadTerminal]), and its transcript nothing, so that hc
/// has no word for it, nor its start shows ([Chat.starting]), which has one.
/// One paused or pausing, whose terminal has gone or goes, wasn't.
bool isStarting(Chat member) =>
    !member.starting &&
    member.agentId == null &&
    member.state != AgentState.stopped &&
    !member.paused &&
    !member.pausing &&
    !member.hadTerminal &&
    member.latest == null;

/// Whether [member]'s chat has ended: its agent left its terminal after it
/// started, as its row says it had one ([Chat.hadTerminal]) or its
/// transcript says, and didn't stop. One paused, or pausing, never has: its
/// session stays to resume (SPEC §21); nor one that starts again, before its
/// terminal comes ([Chat.starting]).
bool hasEnded(Chat member) =>
    !member.starting &&
    member.agentId == null &&
    member.state != AgentState.stopped &&
    !member.paused &&
    !member.pausing &&
    (member.hadTerminal || member.latest != null);

/// The chat of the coordinator whose team's strip shows open under its
/// header, if any: one at a time, closed as its chat's view is left, as the
/// chat's state is (quiet.md, *One under the header at a time*).
final openTeamStripProvider = NotifierProvider<OpenTeamStrip, ChatId?>(
  OpenTeamStrip.new,
);

class OpenTeamStrip extends Notifier<ChatId?> {
  @override
  ChatId? build() {
    // Leaving its chat's view closes it: for another chat or a new one, a
    // member's from its rows included, or for a project's view in its place.
    ref
      ..listen(openChatIdProvider, (_, _) => state = null)
      ..listen(railProvider.select((rail) => rail.page), (_, page) {
        if (page != null) state = null;
      });
    return null;
  }

  /// Opens [chat]'s strip, or closes it while it's open.
  void toggle(ChatId chat) => state = state == chat ? null : chat;

  /// Closes it, as the chat's state opens, which shares its place, or on
  /// Escape or a click in the thread.
  void close() => state = null;
}

/// A team's avatars, [size] across, each over the one before by [over] and
/// ringed by [ring] (app.css's `.minis`): working ones move, one that
/// stopped or waits on an Allow? carries its dot, and with [dimRest] the
/// rest are faded. One that joins them opens in at its place, and one that
/// leaves folds away where it was, while the rest glide aside (motion.md).
/// With [onTap], a click on one opens it, as a block's members do (the
/// state's blocks). With [fitSize], where the room is short of them, each
/// is [fitSize] across and they stack as close as fills it, as a long
/// team's faces do in the phone's doors row (page 21, A long team). With
/// [most], past that many it shows one fewer, then a ball in [ball]'s
/// colour holding +N for the rest, moving while any of them works, as a
/// chat's row does (shell.md, *A row shows up to nine working members'
/// faces*).
class TeamAvatars extends StatefulWidget {
  const TeamAvatars({
    super.key,
    required this.members,
    required this.ring,
    this.dimRest = true,
    this.onTap,
    this.size = 16,
    this.over = 4,
    this.fitSize,
    this.most,
    this.ball,
  });

  final List<Chat> members;

  /// How many faces it shows at most, the ball among them, if it has a
  /// most.
  final int? most;

  /// The colour of the ball that holds those past [most]: their project's.
  final Color? ball;

  /// The ground they sit on (app.css's `--ring`).
  final Color ring;

  /// How wide each is, and how far it reaches over the one before.
  final double size;
  final double over;

  /// How wide each is where the room is short of them, if they fit it.
  final double? fitSize;

  /// Whether the members neither working nor marked are faded, as the
  /// header's are (the team state, note 1).
  final bool dimRest;

  /// What a click on a member does, if anything.
  final void Function(Chat member)? onTap;

  @override
  State<TeamAvatars> createState() => _TeamAvatarsState();
}

/// One of a team's avatars, or the ball that holds the rest, and how far it
/// has opened in: whole once it has, and back to nothing as it folds away.
final class _Mini {
  _Mini(this.member, {required TickerProvider vsync, required double open})
    : controller = AnimationController(vsync: vsync, value: open);

  /// Its member; null for the ball.
  Chat? member;

  /// What the ball holds, as of the last members it held, which it keeps
  /// as it folds away.
  ({String label, bool working}) rest = (label: '', working: false);

  /// What tells it from the others: its member's id, or the ball's.
  Object? get id => member?.id ?? #rest;
  final AnimationController controller;
  late final CurvedAnimation open = Motion.curved(controller);

  /// Whether it is on its way out.
  var leaving = false;

  void dispose() {
    open.dispose();
    controller.dispose();
  }
}

class _TeamAvatarsState extends State<TeamAvatars>
    with TickerProviderStateMixin {
  /// The avatars on show, those on their way out included.
  late var _minis = [
    for (final member in _shown) _mini(member, open: 1)..rest = _rest,
  ];

  /// The members whose faces show, then null for the ball, when there are
  /// more of them than [TeamAvatars.most].
  List<Chat?> get _shown {
    final most = widget.most;
    final members = widget.members;
    if (most == null || members.length <= most) return members;
    return [...members.take(most - 1), null];
  }

  /// What the ball holds: how many it stands for, and whether any of them
  /// works.
  ({String label, bool working}) get _rest {
    final rest = widget.members.skip((widget.most ?? 1) - 1);
    return (
      label: '+${rest.length}',
      working: rest.any((member) => member.works),
    );
  }

  _Mini _mini(Chat? member, {required double open}) {
    final mini = _Mini(member, vsync: this, open: open);
    mini.controller.addStatusListener((status) {
      if (status.isDismissed && mini.leaving && mounted) {
        setState(() => _drop(mini));
      }
    });
    return mini;
  }

  /// Takes [mini] off once it has folded away, and lets it go after the
  /// frame, as nothing listens to it any more.
  void _drop(_Mini mini) {
    if (!_minis.remove(mini)) return;
    WidgetsBinding.instance.addPostFrameCallback((_) => mini.dispose());
  }

  @override
  void didUpdateWidget(TeamAvatars oldWidget) {
    super.didUpdateWidget(oldWidget);
    final had = {for (final mini in _minis) mini.id: mini};
    final shown = _shown;
    final stays = {for (final member in shown) member?.id ?? #rest};
    // Each member in its order, and each that left where it was: after the
    // one it came after.
    final next = [
      for (final member in shown)
        (had[member?.id ?? #rest] ?? _mini(member, open: 0))..member = member,
    ];
    if (shown.contains(null)) {
      for (final mini in next) {
        if (mini.member == null) mini.rest = _rest;
      }
    }
    for (final (index, mini) in _minis.indexed) {
      if (stays.contains(mini.id)) continue;
      next.insert(index == 0 ? 0 : next.indexOf(_minis[index - 1]) + 1, mini);
    }
    _minis = next;
    final duration = Motion.of(context).medium;
    for (final mini in [..._minis]) {
      mini.controller.duration = duration;
      if (!stays.contains(mini.id)) {
        if (mini.leaving) continue;
        mini.leaving = true;
        mini.controller.reverse();
        // Under reduced motion the reverse ends at once, and a controller
        // that started open never reported it open, so its listener hears
        // nothing.
        if (mini.controller.isDismissed) _drop(mini);
      } else if (mini.leaving || mini.controller.isDismissed) {
        mini.leaving = false;
        mini.controller.forward();
      }
    }
  }

  @override
  void dispose() {
    for (final mini in _minis) {
      mini.dispose();
    }
    super.dispose();
  }

  /// From the first one's start to the last one's end of [opened] of them,
  /// each [size] across and [step] after the one before.
  static double _across(double opened, double size, double step) =>
      step * opened + (size - step) * math.min(1, opened);

  @override
  Widget build(BuildContext context) {
    if (_minis.isEmpty) return const SizedBox.shrink();
    if (widget.fitSize == null) return _avatars(null);
    // Its widest is the team's once each has opened or folded, whole: so a
    // row that makes room for it reads where it is going (NameAndDoors).
    return _Widest(
      width: _across(
        _shown.length.toDouble(),
        widget.size,
        widget.size - widget.over,
      ),
      child: LayoutBuilder(builder: (context, room) => _avatars(room.maxWidth)),
    );
  }

  /// The avatars, as close as fills [room] where it is short of them.
  Widget _avatars(double? room) {
    return AnimatedBuilder(
      animation: Listenable.merge([for (final mini in _minis) mini.open]),
      builder: (context, _) {
        final opened = _minis.fold(0.0, (sum, mini) => sum + mini.open.value);
        // From the first one's start to the last one's end, each [step]
        // after the one before.
        double across(double size, double step) => _across(opened, size, step);
        var size = widget.size;
        var step = widget.size - widget.over;
        if (room != null &&
            across(size, step) > room + precisionErrorTolerance) {
          size = widget.fitSize!;
          if (opened > 1) step = math.max(2, (room - size) / (opened - 1));
        }
        // Each after the one before, which it is drawn over, as far along as
        // those before it have opened; one opening or folding shows as much
        // of itself as it has opened.
        var left = 0.0;
        final placed = <Widget>[];
        final onTap = widget.onTap;
        for (final mini in _minis) {
          final open = mini.open.value;
          final member = mini.member;
          final ball = widget.ball ?? Palette.of(context).ink3;
          final Widget avatar = member == null
              ? Avatar(
                  seed: '${mini.rest.label} more',
                  colors: [ball],
                  size: size,
                  working: mini.rest.working,
                  ring: widget.ring,
                  ringed: true,
                  ball: (label: mini.rest.label, colour: ball),
                )
              : MemberAvatar(
                  member: member,
                  ring: widget.ring,
                  dim: widget.dimRest,
                  size: size,
                );
          placed.add(
            Positioned(
              key: ValueKey(mini.id),
              left: left,
              top: 0,
              child: ClipRect(
                clipBehavior: open < 1 ? Clip.hardEdge : Clip.none,
                child: Align(
                  alignment: Alignment.centerLeft,
                  widthFactor: open,
                  child: onTap == null || member == null
                      ? avatar
                      : GestureDetector(
                          behavior: HitTestBehavior.opaque,
                          onTap: () => onTap(member),
                          child: MouseRegion(
                            cursor: SystemMouseCursors.click,
                            child: avatar,
                          ),
                        ),
                ),
              ),
            ),
          );
          left += step * open;
        }
        return SizedBox(
          width: across(size, step),
          height: size,
          child: Stack(clipBehavior: Clip.none, children: placed),
        );
      },
    );
  }
}

/// A member's avatar [size] across, 16 px unless given, ringed by its
/// ground (app.css's `.av.xs`): moving while it works, with its dot while
/// it stopped or waits on an Allow?, and faded, with [dim] or while it is
/// paused, while neither.
class MemberAvatar extends StatelessWidget {
  const MemberAvatar({
    super.key,
    required this.member,
    required this.ring,
    this.dim = false,
    this.size = 16,
  });

  final Chat member;
  final Color ring;
  final bool dim;
  final double size;

  @override
  Widget build(BuildContext context) {
    final mark = teamMarkOf(member, const []);
    final working = member.works;
    return Avatar(
      seed: member.avatarSeed,
      colors: AvatarPalettes.of(member.palette),
      size: size,
      mark: mark,
      working: working,
      ring: ring,
      ringed: true,
      dim: (dim || member.paused) && !working && mark == null,
    );
  }
}

/// The header's team button (app.css's `.teambtn`): every member's avatar,
/// on no ground of its own until it is hovered, as a ghost button is
/// (shell.md, The team button has no ground). It opens the team's strip.
/// In the phone's doors row ([doors]), it is a pill as the doors are, its
/// avatars 20 px across, and closer where the row is short of them (page
/// 21, `.doors .door`).
class TeamButton extends StatefulWidget {
  const TeamButton({
    super.key,
    required this.members,
    required this.onTap,
    this.doors = false,
  });

  final List<Chat> members;
  final VoidCallback onTap;
  final bool doors;

  @override
  State<TeamButton> createState() => _TeamButtonState();
}

class _TeamButtonState extends State<TeamButton> {
  var _hovered = false;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Tip(
        tip: 'Team',
        // Its faces alone say it, so the phone shows it too (L270).
        onPhone: true,
        excludeFromSemantics: true,
        child: Semantics(
          button: true,
          label: 'Team',
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) => setState(() => _hovered = true),
            onExit: (_) => setState(() => _hovered = false),
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: widget.onTap,
              child: StateFade(
                on: _hovered,
                builder: (context, t, _) => Container(
                  height: widget.doors ? 32 : 28,
                  padding: EdgeInsets.symmetric(
                    horizontal: widget.doors ? 10 : 8,
                  ),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      palette.hoverRaised.withValues(alpha: 0),
                      palette.hoverRaised,
                      t,
                    ),
                    borderRadius: BorderRadius.circular(
                      widget.doors ? Radii.float : Radii.control(28),
                    ),
                  ),
                  child: Center(
                    widthFactor: 1,
                    // Ringed on the header's page at rest, the phone's as the
                    // desktop's, and on the hover's ground under the pointer.
                    child: TeamAvatars(
                      members: widget.members,
                      ring: Color.lerp(palette.page, palette.hoverRaised, t)!,
                      size: widget.doors ? 20 : 16,
                      over: widget.doors ? 6 : 4,
                      fitSize: widget.doors ? 18 : null,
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

/// What [useTeamRows] reads for a team's rows: its units, by member; the time
/// it was read at; the item a unit goes under; what of a member's waits on
/// you, by its name in the team, with its item's question when that waits on
/// a decision; and the widest word of the rows ([StripRow.word]).
typedef TeamRows = ({
  TodayTeam team,
  DateTime now,
  StateBlock? Function(StateUnit unit) itemOf,
  ({String title, String? question})? Function(String name) waitsOf,
  double word,
});

/// Reads what the rows of [members] say beside each member's own, from the
/// state of their [coordinator]: the team's strip and the phone's sheet say
/// the same, and differ by their layout alone.
TeamRows useTeamRows(
  BuildContext context,
  WidgetRef ref, {
  required Chat coordinator,
  required List<Chat> members,
}) {
  final state = ref.watch(stateViewProvider(coordinator.id));
  // A unit's card says its times as today's, or another day's.
  final now = useTime(
    ref.watch(clockProvider),
    (now) => DateTime(now.year, now.month, now.day + 1),
  );
  // Its units' column stands from the strip's first frame, while the
  // state is still to come too, so that the first unit to come opens in
  // at its place, as each after it does.
  final team = useMemoized(() => TodayTeam.of(state ?? const StateView()), [
    state,
  ]);
  StateBlock? itemOf(StateUnit unit) => switch (unit.item) {
    final id? => state?.blockOf(id),
    null => null,
  };
  // What of [name]'s waits on you, the first of its dots in the accent:
  // its title, and its item's question when the item waits on a decision.
  ({String title, String? question})? waitsOf(String name) {
    final unit = [
      ...?team.inHand[name],
      ...?team.next[name],
    ].where((unit) => team.waitOnYou.contains(unit.name)).firstOrNull;
    if (unit == null) return null;
    return (title: unit.title, question: itemOf(unit)?.waits?.question);
  }

  // Its rows' words stand in one column, as wide as the widest of them.
  final word = [
    for (final member in members)
      if (!isStarting(member))
        StatusWord.widthOf(
          context,
          member,
          ended: hasEnded(member),
          waits:
              waitsOf(teamNameOf(member, coordinator)) != null &&
              StatusWord.waitsShow(member, ended: hasEnded(member)),
          now: now,
        ),
  ].fold(0.0, math.max);
  return (team: team, now: now, itemOf: itemOf, waitsOf: waitsOf, word: word);
}

/// The team's strip (app.css's `.strip`), read-only: a row per member, ended
/// ones too, the oldest first. A row opens its member's chat in place. Each
/// row carries a dot a unit queued for its member, in a column of its own
/// that stands before its coordinator's state comes (state.md, *The team's
/// strip*; design page 8, A dot a unit), and says what waits on you; a click
/// on a dot opens its unit's item in the state, its history showing.
///
/// Given less room than its rows take, it scrolls them, from its first ones:
/// what you scrolled to stays where it stands as rows come and go above it,
/// and it fades at its foot while more of them follow (L599).
class TeamStrip extends HookConsumerWidget {
  const TeamStrip({
    super.key,
    required this.coordinator,
    required this.members,
  });

  final Chat coordinator;
  final List<Chat> members;

  /// The room around its rows, which scrolls with them.
  static const _around = EdgeInsets.fromLTRB(20, 6, 20, 8);

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final (:team, :now, :itemOf, :waitsOf, :word) = useTeamRows(
      context,
      ref,
      coordinator: coordinator,
      members: members,
    );
    // As a click on its bar or block does, it reads the item it opens.
    void open(StateUnit unit) {
      final block = itemOf(unit);
      if (block == null) return;
      ref.read(stateReadsProvider(coordinator.id).notifier).read(block);
      ref.read(openStateProvider.notifier).openAt(coordinator.id, block.id);
    }

    final rows = Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        for (final (index, member) in members.indexed)
          StillItem(
            key: ValueKey(member.id),
            id: ValueKey(member.id),
            child: Padding(
              padding: EdgeInsets.only(top: index == 0 ? 0 : 1),
              child: StripRow(
                member: member,
                name: teamNameOf(member, coordinator),
                ground: palette.surface,
                waits: waitsOf(teamNameOf(member, coordinator)),
                word: word,
                queue: UnitDots(
                  team: team,
                  member: teamNameOf(member, coordinator),
                  now: now,
                  onOpen: open,
                  onReview: (unit) => ref
                      .read(chatActionsProvider)
                      .reviewUnit(
                        coordinator.id,
                        unit.name,
                        phone: FormFactor.of(context) == FormFactor.phone,
                      ),
                ),
              ),
            ),
          ),
      ],
    );
    return Container(
      decoration: BoxDecoration(
        color: palette.surface,
        border: PixelBorder.of(
          context,
          bottom: BorderSide(color: palette.line),
        ),
      ),
      // The header's line and its own stand at its ends, so its scroll draws
      // none (polish.md, *13*).
      child: LayoutBuilder(
        builder: (context, room) => SheetFade(
          child: GlideScrollView(
            padding: _around,
            child: StillList(
              open: null,
              whole: const {},
              cards: {for (final member in members) ValueKey(member.id)},
              of: ValueKey(coordinator.id),
              view: room.maxHeight,
              padding: _around,
              child: rows,
            ),
          ),
        ),
      ),
    );
  }
}

/// [child], which takes the room it's given, saying it is [width] wide,
/// which a LayoutBuilder can't say of itself.
class _Widest extends SingleChildRenderObjectWidget {
  const _Widest({required this.width, required super.child});

  final double width;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderWidest(width);

  @override
  void updateRenderObject(BuildContext context, _RenderWidest renderObject) =>
      renderObject.width = width;
}

class _RenderWidest extends RenderProxyBox {
  _RenderWidest(this._width);

  double _width;

  set width(double width) {
    if (width == _width) return;
    _width = width;
    markNeedsLayout();
  }

  @override
  double computeMinIntrinsicWidth(double height) => _width;

  @override
  double computeMaxIntrinsicWidth(double height) => _width;
}

/// A member's row in its team's strip (app.css's `.strip-row`): its avatar
/// and its name in the team, what it runs on, its model and effort once
/// the server says them, else its agent, with a ring before them while a
/// pick waits (design page 12, `.mdlv`), hc's word for it, and the
/// command it runs and for how long, or else what it says it is doing, or
/// why it stopped, or what a usage limit holds it for, its word then
/// "waits · 11:00" (A165), and its context at the row's end (design page 1's
/// `.ctxv`). One whose chat ended is faded,
/// and one just started has no word yet. While one of its units waits on you
/// ([waits]), its word says so, in an Allow?'s look, and its step says what,
/// unless it stopped, waits on an Allow?, ended or is paused. Its units'
/// dots ([queue]) come before its context. Tapping it opens its chat in place.
///
/// In the phone's team sheet, its step stands on a line of its own under its
/// name, as wide as the row, for want of room beside the rest (shell.md, *One
/// list by activity*; L578). With no step it has no second line, which opens
/// in as a step comes and folds away as it goes.
class StripRow extends HookConsumerWidget {
  const StripRow({
    super.key,
    required this.member,
    required this.name,
    required this.ground,
    this.waits,
    this.queue,
    this.onOpened,
    this.word = 0,
  });

  final Chat member;

  /// Its name in its team.
  final String name;

  /// The widest word of its strip's rows ([StatusWord.widthOf]), which its
  /// word's column is at least as wide as, so that the rows' columns stand
  /// in line.
  final double word;

  /// The ground the row is on, which rings its avatar until it is hovered.
  final Color ground;

  /// One of its units that waits on you, while one does: its title, and its
  /// item's question when the item waits on a decision.
  final ({String title, String? question})? waits;

  /// Its units, after its step, as the team's strip draws them.
  final Widget? queue;

  /// What else its tap does, after it opens the member's chat, as closing the
  /// phone's sheet.
  final VoidCallback? onOpened;

  /// How wide its avatar is and the room after it, past which its name
  /// starts, and its step under it in the phone's sheet.
  static const _face = 16.0;
  static const _afterFace = 8.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final sheet = Popover.inSheet(context);
    final ended = hasEnded(member);
    // What waits on you, while its word says so.
    final waits = StatusWord.waitsShow(member, ended: ended)
        ? this.waits
        : null;
    final pausedAt = member.pausedAt;
    final commandSince = member.commandSince;
    // What you picked for it that waits, its role and what it runs on, as
    // the row names it until it runs on it (polish.md, *9*; L253).
    final agent = ref.watch(agentProvider(member.kind)).name;
    // Another agent that waits to take it over, by its name (A458).
    final next = switch (member.nextAgent) {
      final next? when next.kind != member.kind =>
        ref.watch(agentProvider(next.kind)).name,
      _ => null,
    };
    final comes = comesOf(member, next: next);
    // A paused member's step says since when, which changes at midnight,
    // and one running a command how long it has run.
    // A usage limit's wait says when it goes on in its word, which changes
    // at midnight (A165).
    final wait = member.atWork ? null : member.limitWait;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => pausedAt != null
          ? stampLabelChanges(pausedAt, now)
          : commandSince != null && member.running
          ? waitLabelChanges(commandSince, now)
          : limitWaitChange(wait, now),
    );
    // An act of yours on it on its way past its wait says so in its step's
    // place (A426's answer 1).
    final late = ref.watch(chatActLateProvider(member.id));
    final ran = commandSince == null
        ? null
        : spanLabel(now.difference(commandSince));
    final step = switch (member) {
      _ when late => const Text('On its way'),
      Chat(state: AgentState.stopped, stop: _?, :final kind) => Text(
        stopReasonOf(member, ref.watch(agentProvider(kind))),
      ),
      // Its start, once it shows, but one that switches it to what you
      // picked, whose step names what comes.
      Chat(starting: true, :final pickStep)
          when pickStep != PickStep.switching =>
        Text(underWay(startingLabel)),
      _ when pausedAt != null => Text(sinceLabel(pausedAt, now)),
      // What a usage limit holds it for, as its row in Chats says it (A165).
      _ when wait != null => MessageLine(limitWaitWords(wait)),
      // What waits on you: its unit, and its item's question.
      _ when waits?.question != null => MessageLine(
        '${waits!.title}: ${waits.question}',
      ),
      // A call in its turn, or a command it left running in the background
      // (the shell page, failed, note 1). In the phone's sheet, where no tip
      // says it, how long it has run stays whole, the command cut short
      // before it, as on its row in Chats (L386).
      Chat(running: true, :final command?) when sheet && ran != null => EndCut(
        command,
        kept: ' \u00b7 $ran',
      ),
      Chat(running: true, :final command?) => Text(runningLabel(command, ran)),
      // What it picked as it applies (polish.md, *9*; L253): its
      // compaction first, then the switch, each naming what comes.
      Chat(pickStep: PickStep.compacting) => Text(
        'Compacting${switch (member.context) {
          final context? => ' ${tokensLabel(context.tokens)}',
          null => '',
        }}, then switching',
      ),
      Chat(pickStep: PickStep.switching) when comes != null => Text(
        'Switching to $comes',
      ),
      // What it says it does, as its bubble reads it (A69).
      Chat(:final status?) when status.isNotEmpty => MessageLine(status),
      _ => null,
    };
    // The sheet's second line, at the size of an item's detail there.
    final under = Fold(
      child: step == null
          ? null
          : Padding(
              padding: const EdgeInsets.only(left: _face + _afterFace, top: 1),
              child: DefaultTextStyle.merge(
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
                child: step,
              ),
            ),
    );
    return TouchTarget(
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () {
            ref.read(openChatIdProvider.notifier).open(member.id);
            onOpened?.call();
          },
          child: StateFade(
            on: hovered.value,
            builder: (context, t, _) {
              final ring = Color.lerp(ground, palette.hoverRaised, t)!;
              final named = Row(
                children: [
                  // One whose chat ended fades, as the team's
                  // avatars fade those that aren't working.
                  MemberAvatar(
                    member: member,
                    ring: ring,
                    dim: ended,
                    size: _face,
                  ),
                  const SizedBox(width: _afterFace),
                  Flexible(
                    child: AnimatedOpacity(
                      opacity: ended ? Avatar.faded : 1,
                      duration: Motion.of(context).short,
                      curve: Motion.curve,
                      child: Text(
                        name,
                        style: TextStyle(
                          fontSize: sheet ? SheetSizes.words : FontSizes.m,
                          fontWeight: FontWeight.w500,
                          color: palette.ink,
                        ),
                      ),
                    ),
                  ),
                ],
              );
              // While a pick waits, an arrow opens in before what
              // comes, in ink, and what it runs on until then is
              // its tip; both fold back as it runs on it
              // (polish.md, *9*; L253).
              final on = Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Fold(
                    axis: Axis.horizontal,
                    child: comes == null
                        ? null
                        : const Padding(
                            padding: EdgeInsets.only(right: 6),
                            child: Text('\u2192'),
                          ),
                  ),
                  Flexible(
                    child: comes == null
                        ? Text(member.runsOn?.label ?? agent)
                        : Tip(
                            tip: waitsTip(member, agent, next: next),
                            child: Text(
                              comes,
                              style: TextStyle(
                                color: palette.ink,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                  ),
                ],
              );
              // One just started has no word until it has its terminal.
              final says = isStarting(member)
                  ? null
                  : StatusWord(
                      member: member,
                      ended: ended,
                      waits: waits != null,
                      now: now,
                    );
              // Where the phone's text is larger, what it runs on and its
              // word stand under its name, the word whole (A496).
              final columns = sheet && TextSize.larger(context)
                  ? Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        named,
                        Padding(
                          padding: const EdgeInsets.only(
                            left: _face + _afterFace,
                            top: 1,
                          ),
                          child: Wrap(
                            spacing: _RenderColumns._gap,
                            runSpacing: 2,
                            crossAxisAlignment: WrapCrossAlignment.center,
                            children: [on, ?says],
                          ),
                        ),
                      ],
                    )
                  : _StripColumns(
                      trailing: queue == null ? 0 : UnitDots.width,
                      word: word,
                      wordWhole: sheet,
                      children: [
                        named,
                        on,
                        Align(alignment: Alignment.centerLeft, child: says),
                        // In the sheet, it stands under the name.
                        if (sheet)
                          const SizedBox.shrink()
                        else
                          step ?? const MessageLine(''),
                        ?queue,
                        ContextFigure(member.context),
                      ],
                    );
              // In the phone's team sheet, a sheet's row (L128), taller as
              // its second line needs, as an item's with a detail is.
              final height = sheet ? SheetSizes.rowIn(context) : 30.0;
              return Container(
                height: sheet ? null : height,
                constraints: sheet ? BoxConstraints(minHeight: height) : null,
                padding: EdgeInsets.symmetric(
                  horizontal: MenuPanel.wordsInset(context),
                  vertical: sheet ? 7 : 0,
                ),
                decoration: BoxDecoration(
                  color: palette.hoverRaised.withValues(
                    alpha: palette.hoverRaised.a * t,
                  ),
                  borderRadius: BorderRadius.circular(Radii.control(height)),
                ),
                child: DefaultTextStyle.merge(
                  style: TextStyle(
                    fontSize: sheet ? FontSizes.m : FontSizes.s,
                    color: palette.ink3,
                  ),
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  child: !sheet
                      ? columns
                      : Column(
                          mainAxisSize: MainAxisSize.min,
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [columns, under],
                        ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}

/// A strip row's columns (app.css's `.strip-row` grid): the member, what it
/// runs on and hc's word for it, as wide as the page has them and 10 px
/// apart, then the step in the rest of the row, and after it, [trailing]
/// wide when it's more than nothing, its units, in the columns of a strip
/// that carries them (design page 8's `.strip.q .strip-row`), and last
/// the member's context (design page 1's `.ctxv`). In a row too
/// narrow for all of them, as in a narrow window, the step gives way first,
/// then the context, and then the columns, each as much as its width.
class _StripColumns extends MultiChildRenderObjectWidget {
  const _StripColumns({
    required super.children,
    this.trailing = 0,
    this.word = 0,
    this.wordWhole = false,
  });

  final double trailing;

  /// The widest word of its strip's rows, which its word's column is at
  /// least as wide as.
  final double word;

  /// Whether it is in a row too narrow for the columns too, what it runs on
  /// giving way for it, as in the phone's sheet, where no tip says a word
  /// cut short.
  final bool wordWhole;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderColumns(trailing, word, wordWhole: wordWhole);

  @override
  void updateRenderObject(BuildContext context, _RenderColumns renderObject) =>
      renderObject
        ..trailing = trailing
        ..word = word
        ..wordWhole = wordWhole;
}

class _ColumnData extends ContainerBoxParentData<RenderBox> {}

class _RenderColumns extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _ColumnData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _ColumnData> {
  _RenderColumns(this._trailing, this._word, {required this._wordWhole});

  /// The columns' widths before the step's, as the page has them (design
  /// page 12's `.strip-row`, whose second says the model and effort), and
  /// in a strip that carries its units (page 8's `.strip.q .strip-row`,
  /// whose word can say waits on you).
  static const _plain = [136.0, 132.0, 72.0];
  static const _queued = [136.0, 96.0, 104.0];
  List<double> get _drawn => _trailing > 0 ? _queued : _plain;

  /// Them with the word's as wide as its strip's widest word, when that's
  /// wider, as a usage limit's wait with its time (A165).
  List<double> get _widths {
    final [name, runsOn, word] = _drawn;
    return [name, runsOn, math.max(word, _word)];
  }

  /// The widest word of the strip's rows.
  double _word;

  set word(double word) {
    if (word == _word) return;
    _word = word;
    markNeedsLayout();
  }

  /// Whether the word's column is as wide as that word in a row too narrow
  /// for the columns too.
  bool _wordWhole;

  set wordWhole(bool wordWhole) {
    if (wordWhole == _wordWhole) return;
    _wordWhole = wordWhole;
    markNeedsLayout();
  }

  /// The context's column, the last, as the pages have it: page 1's
  /// `.strip-row`, and page 8's in a strip that carries its units.
  double get _context => _trailing > 0 ? 40.0 : 48.0;

  /// The room between each two columns.
  static const _gap = 10.0;

  /// The width of the column after the step, if any.
  double _trailing;

  set trailing(double trailing) {
    if (trailing == _trailing) return;
    _trailing = trailing;
    markNeedsLayout();
  }

  /// The widths of the columns other than the step's, as the page has
  /// them, and how far they reach together.
  List<double> get _others => [
    ..._widths,
    if (_trailing > 0) _trailing,
    _context,
  ];
  double get _fixed => _others.reduce((sum, width) => sum + width);

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _ColumnData) child.parentData = _ColumnData();
  }

  List<RenderBox> get _children => getChildrenAsList();

  /// The step, the column after the others before it.
  RenderBox? get _step => _children.elementAtOrNull(_widths.length);

  /// The width the columns would take with room to spare, the step whole.
  double get _natural =>
      _fixed +
      _gap * _others.length +
      (_step?.getMaxIntrinsicWidth(double.infinity) ?? 0);

  /// Each column's width in [room], in their order. Without room for the
  /// step, its gap goes with it, and the rest share what there is. Without
  /// room for the rest at their widths, the context goes next, with its
  /// gap, so the names stay whole (L203), and the others share what's
  /// left, up to their widths ([_besideWord] where the word stays whole).
  List<double> _widthsIn(double room) {
    final others = _others;
    final width = room.isFinite ? room : _natural;
    final step = width - _fixed - _gap * others.length;
    final trailing = others.skip(_widths.length);
    if (step >= 0) return [..._widths, step, ...trailing];
    final share = (width - _gap * (others.length - 1)) / _fixed;
    if (share >= 1) {
      return [
        for (final each in _widths) each * share,
        0,
        for (final each in trailing) each * share,
      ];
    }
    if (_wordWhole) {
      return [
        ..._besideWord(width - _gap * (_widths.length - 1)),
        0,
        for (final _ in trailing) 0,
      ];
    }
    final named = others.take(others.length - 1);
    final left = math.min(
      1.0,
      math.max(0.0, width - _gap * (named.length - 1)) /
          named.reduce((sum, each) => sum + each),
    );
    return [
      for (final each in _widths) each * left,
      0,
      for (final each in trailing.take(trailing.length - 1)) each * left,
      0,
    ];
  }

  /// The columns' widths before the step's in [room], the word whole: the
  /// name's as beside any word, so that the names, and what they run on,
  /// start in place as a wider word comes, and what it runs on takes what's
  /// left.
  List<double> _besideWord(double room) {
    final [name, runsOn, word] = _drawn;
    final share = math.min(1.0, math.max(0.0, room) / (name + runsOn + word));
    final whole = math.max(word * share, _word);
    return [
      name * share,
      (room - name * share - whole).clamp(0.0, runsOn),
      whole,
    ];
  }

  /// How tall the row is with [widths]: as its tallest column, laid out or
  /// measured by [height].
  double _heightOf(
    List<double> widths,
    double Function(RenderBox child, double width) height,
  ) {
    var tallest = 0.0;
    for (final (index, child) in _children.indexed) {
      if (index < widths.length) {
        tallest = math.max(tallest, height(child, widths[index]));
      }
    }
    return tallest;
  }

  @override
  double computeMinIntrinsicWidth(double height) => 0;

  @override
  double computeMaxIntrinsicWidth(double height) => _natural;

  @override
  double computeMinIntrinsicHeight(double width) => _heightOf(
    _widthsIn(width),
    (child, width) => child.getMinIntrinsicHeight(width),
  );

  @override
  double computeMaxIntrinsicHeight(double width) => _heightOf(
    _widthsIn(width),
    (child, width) => child.getMaxIntrinsicHeight(width),
  );

  BoxConstraints _column(double width, BoxConstraints constraints) =>
      BoxConstraints(
        minWidth: width,
        maxWidth: width,
        maxHeight: constraints.maxHeight,
      );

  @override
  Size computeDryLayout(covariant BoxConstraints constraints) {
    final widths = _widthsIn(constraints.maxWidth);
    final width = widths.reduce((sum, each) => sum + each);
    return constraints.constrain(
      Size(
        width + _gapsIn(widths),
        _heightOf(
          widths,
          (child, width) =>
              child.getDryLayout(_column(width, constraints)).height,
        ),
      ),
    );
  }

  /// The room between the columns that have some: the step's gap goes
  /// with it, and the context's with it.
  double _gapsIn(List<double> widths) =>
      _gap * math.max(0, widths.where((width) => width > 0).length - 1);

  @override
  void performLayout() {
    final widths = _widthsIn(constraints.maxWidth);
    final children = _children;
    for (final (index, child) in children.indexed) {
      child.layout(
        _column(index < widths.length ? widths[index] : 0, constraints),
        parentUsesSize: true,
      );
    }
    final width = widths.reduce((sum, each) => sum + each);
    size = constraints.constrain(
      Size(
        width + _gapsIn(widths),
        children.fold(0.0, (tallest, child) {
          return math.max(tallest, child.size.height);
        }),
      ),
    );
    // Each after the one before, a column given no room at the row's end,
    // and with no gap after it.
    var x = 0.0;
    for (final child in children) {
      (child.parentData! as _ColumnData).offset = Offset(
        math.min(x, size.width - child.size.width),
        (size.height - child.size.height) / 2,
      );
      x += child.size.width + (child.size.width > 0 ? _gap : 0);
    }
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    // A column given no room, as the step in a narrow strip, shows nothing.
    for (final child in _children) {
      if (child.size.width > 0) {
        context.paintChild(
          child,
          (child.parentData! as _ColumnData).offset + offset,
        );
      }
    }
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}

/// How hc's word for a member looks (app.css's `.sw`).
enum WordLook {
  /// Working: on the raised hover.
  working,

  /// Running a command it left running, with no turn of its own
  /// (team-words/p1 A; design page 36's `.sw-runs`): outlined, in the
  /// second ink.
  running,

  /// Idle, paused or ended: outlined, muted.
  resting,

  /// Done: on the positive tint, after its dot.
  done,

  /// Waiting on an Allow?: on the accent's tint, after its dot.
  asking,

  /// Held by a usage limit (A165; the limits page's `.sw-wait`): outlined,
  /// in the second ink, after the gray dot its avatar wears.
  waiting,

  /// Stopped: on the negative tint, in its ink.
  stopped,
}

/// The word for [member], `ended` once its chat has, in its look (app.css's
/// `.sw`): what it is doing, whether it waits on you, and whether it stopped.
/// Working and running are its machine's, as its avatar moves for them
/// ([Chat.works]; team-words/p1 A), with running's command and its time in
/// its tip; the rest are hc's. With [waits], one of its units waits on you,
/// which its word says in an Allow?'s look unless [waitsShow] says
/// otherwise.
/// What waits for [member] to take, as its row names it after the arrow
/// (polish.md, *9*; L253): the role you gave it, no role as `no role`,
/// then what you picked for it to run on, `coordinator · astra · high`;
/// another agent that waits to take it over (A458), as [next] names that
/// agent, then its role where it isn't the member's, and what it runs on,
/// `Codex · sol · high`; null with none waiting.
String? comesOf(Chat member, {String? next}) {
  if ((next, member.nextAgent) case (final name?, final agent?)) {
    return [
      name,
      if (agent.role != member.role) agent.role ?? 'no role',
      if (agent.runsOn case final runsOn?) runsOn.label,
    ].join(' \u00b7 ');
  }
  final taken = member.takesRole;
  final pick = member.pick;
  if (taken == null && pick == null) return null;
  return [
    if (taken != null) taken.role ?? 'no role',
    if (pick != null) pick.label,
  ].join(' \u00b7 ');
}

/// What [member] runs on until what waits is in, as its row's tip says
/// it (design page 40, `#d-pick`): `Runs on astra · xhigh until its turn
/// ends`, as its role, or with none, when one waits, [agent] standing for
/// a model none names; until it resumes, paused, and until it switches
/// once its turn is over. While another agent waits to take it over
/// ([next]; A458), [agent] runs it until its next message, as its card
/// says: `Runs on Claude · Opus · high until its next message`.
String waitsTip(Chat member, String agent, {String? next}) {
  if (next != null && member.nextAgent != null) {
    final on = [
      agent,
      if (member.runsOn case final runsOn?) runsOn.label,
    ].join(' \u00b7 ');
    return 'Runs on $on until its next message';
  }
  final until = member.paused
      ? 'until it resumes'
      : member.atWork
      ? 'until its turn ends'
      : 'until it switches';
  return [
    'Runs',
    if (member.pick != null) 'on ${member.runsOn?.label ?? agent}',
    if (member.takesRole != null)
      member.role == null ? 'with no role' : 'as ${member.role}',
    until,
  ].join(' ');
}

class StatusWord extends StatelessWidget {
  const StatusWord({
    super.key,
    required this.member,
    required this.ended,
    this.waits = false,
    this.now,
  });

  final Chat member;
  final bool ended;
  final bool waits;

  /// The time a usage limit's wait is read at, which names when it goes on
  /// ([limitWaitWord]), and running's tip how long its command has run.
  final DateTime? now;

  /// Whether [member]'s word can say a unit of its waits on you: not while
  /// it stopped, waits on an Allow?, ended, a usage limit holds it, or is
  /// paused or on its way to or from it, each of which keeps its own word.
  static bool waitsShow(Chat member, {required bool ended}) =>
      !ended &&
      member.state != AgentState.stopped &&
      member.approvals.isEmpty &&
      member.limitWait == null &&
      !member.paused &&
      !member.pausing &&
      !member.resuming;

  /// [member]'s word and its look; with [waits], one of its units waits on
  /// you. Working and running are its machine's alone, as its avatar
  /// moves for them ([Chat.works]); at rest, its machine's word for what it
  /// does, compacting or switching, else hc's for which rest, never hc's
  /// working. A start that shows reads working too, whatever hc says of it
  /// yet ([Chat.starting]; A487). A usage limit's wait reads "waits", and when it goes on as of
  /// [now] when given, "waits · 11:00", never hc's word (A165; the limits
  /// page's `#wait`, pin 1).
  static (String, WordLook) of(
    Chat member, {
    required bool ended,
    bool waits = false,
    DateTime? now,
  }) {
    if (waits && waitsShow(member, ended: ended)) {
      return ('waits on you', WordLook.asking);
    }
    if (member.limitWait case final wait? when !ended && !member.atWork) {
      return switch (now) {
        final now? => (limitWaitWord(wait, now), WordLook.waiting),
        null => ('waits', WordLook.waiting),
      };
    }
    // What its machine says it does at rest, when it says (team-words/p1
    // A): a compaction the server typed, or a switch at a limit. Another
    // move begun at rest has no word of its own, and reads as at rest.
    final busy = member.compactingSince != null
        ? 'compacting'
        : member.switchingTo != null || member.pickStep == PickStep.switching
        ? 'switching'
        : null;
    final look = switch (member) {
      Chat(state: AgentState.stopped) => WordLook.stopped,
      Chat(approvals: [_, ...]) => WordLook.asking,
      _ when ended => WordLook.resting,
      // Its agent starts, one that comes back from its pause too: its word
      // and its look say working, as its avatar moves (A487).
      Chat(starting: true) when busy == null => WordLook.working,
      Chat(paused: true) => WordLook.resting,
      // Working or running, from its machine, never hc's: the word and the
      // avatar read one status (team-words/p1 A); one pausing works out
      // the turn its pause waits to end ([Chat.turnOpen]; S379).
      Chat(turnOpen: true) => WordLook.working,
      Chat(pausing: true) => WordLook.resting,
      Chat(runsInBackground: true) => WordLook.running,
      _ when busy != null => WordLook.resting,
      Chat(word: 'done') => WordLook.done,
      _ => WordLook.resting,
    };
    // Paused is the app's word, since hc no longer has the terminal (the
    // shell page, pauseone, note 2); pausing is on its way there, from the
    // request on, and resuming on its way back, until a terminal joins.
    final word = ended
        ? 'ended'
        // A pick or a role switching in says so over the pause and the
        // resume its relaunch takes (polish.md, *9*; L253).
        : member.pickStep == PickStep.switching && !member.paused
        ? 'switching'
        : member.starting && busy == null
        ? 'working'
        : member.resuming
        ? 'resuming'
        : member.paused
        ? 'paused'
        : member.pausing
        ? 'pausing'
        : member.atWork
        ? 'working'
        : member.runsInBackground
        ? 'running'
        : busy ??
              // At rest, hc's word for which rest, never its working,
              // which its machine alone says.
              switch (member.word) {
                final word? when word != 'working' => word,
                _ when member.state == AgentState.stopped => 'stopped',
                // You answered it, and its machine is about to say it
                // works (L603).
                _ when member.machineWaitsOnYou ?? false => 'blocked',
                _ => 'idle',
              };
    return (word, look);
  }

  /// The type its words are set in, but for their ink.
  static const _type = TextStyle(
    fontFamily: Fonts.mono,
    fontSize: 11,
    fontWeight: FontWeight.w500,
    height: 1,
  );

  /// Its room on each side, and its dot with the room after it.
  static const _inset = 6.0;
  static const _dot = 6.0 + 5;

  /// Whether a word in [look] stands after its dot.
  static bool _dotted(WordLook look) =>
      look == WordLook.done ||
      look == WordLook.asking ||
      look == WordLook.waiting;

  /// Whether a word in [look] is outlined.
  static bool _outlined(WordLook look) =>
      look == WordLook.resting ||
      look == WordLook.running ||
      look == WordLook.waiting;

  /// Its outline, in [color].
  static Border _outline(BuildContext context, Color color) =>
      PixelBorder.allOf(context, color: color);

  /// How wide [member]'s word stands whole, as [of] says it: its words in
  /// their type, as the text around it sets them, its dot, its room and
  /// its outline (A165).
  static double widthOf(
    BuildContext context,
    Chat member, {
    required bool ended,
    bool waits = false,
    DateTime? now,
  }) {
    final (word, look) = of(member, ended: ended, waits: waits, now: now);
    final painter = TextPainter(
      text: TextSpan(
        text: word,
        style: DefaultTextStyle.of(context).style.merge(_type),
      ),
      textDirection: TextDirection.ltr,
      textScaler: MediaQuery.textScalerOf(context),
      maxLines: 1,
    )..layout();
    final width =
        painter.width +
        _inset * 2 +
        (_dotted(look) ? _dot : 0) +
        (_outlined(look)
            ? _outline(context, const Color(0x00000000)).dimensions.horizontal
            : 0);
    painter.dispose();
    return width.ceilToDouble();
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final (word, look) = of(member, ended: ended, waits: waits, now: now);
    final (ground, ink, dot) = switch (look) {
      WordLook.working => (palette.hoverRaised, palette.ink2, null),
      WordLook.running => (null, palette.ink2, null),
      WordLook.resting => (null, palette.ink3, null),
      WordLook.done => (palette.positiveSoft, palette.ink2, palette.positive),
      WordLook.asking => (palette.accentSoft, palette.ink, palette.accent),
      WordLook.waiting => (null, palette.ink2, palette.ink3),
      WordLook.stopped => (palette.negativeSoft, palette.negative, null),
    };
    final tall = TextSize.box(context, 18);
    final box = Container(
      height: tall,
      padding: const EdgeInsets.symmetric(horizontal: _inset),
      decoration: BoxDecoration(
        color: ground,
        borderRadius: BorderRadius.circular(Radii.control(tall)),
        border: _outlined(look) ? _outline(context, palette.line2) : null,
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (dot != null) ...[
            Container(
              width: 6,
              height: 6,
              decoration: BoxDecoration(color: dot, shape: BoxShape.circle),
            ),
            const SizedBox(width: 5),
          ],
          // Cut short, as its column gives way on a narrow phone.
          Flexible(
            child: Text(
              word,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: _type.copyWith(color: ink),
            ),
          ),
        ],
      ),
    );
    // Running's tip names the command and how long it has run, on the word
    // itself, since its step gives way on a narrow strip (team-words/p1 A).
    final command = member.command;
    if (look != WordLook.running || command == null) return box;
    final (since, at) = (member.commandSince, now);
    return Tip(
      tip: runningLabel(
        command,
        since == null || at == null ? null : spanLabel(at.difference(since)),
      ),
      child: box,
    );
  }
}
