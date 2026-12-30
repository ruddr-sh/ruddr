import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/found.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/among_words.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_line.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'bring_in.dart';
import 'chat_name.dart';
import 'find_field.dart';
import 'project_view.dart';
import 'team.dart' show teamsFoundOf;
import 'time.dart';
import 'on_its_way.dart';

/// Bring in in the chat area's place (design page 17, A first start and
/// Bringing in): what Ruddr found, by repository, beside the aside saying
/// they stay Claude's and Codex's, over its foot, with Not now or Done and
/// Bring in all. Your running agents, until you bring one in; then Coming
/// in.
class BringInView extends ConsumerWidget {
  const BringInView({super.key});

  /// How wide the aside is (`.ob`'s second column).
  static const _aside = 300.0;

  /// How wide the list is at least beside the aside, which leaves where
  /// the window is narrower (A89b's round 2).
  static const _least = 460.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shown = ref.watch(bringInProvider);
    if (shown == null) return const SizedBox.expand();
    final count = FoundCount.of(ref, shown);
    return ColoredBox(
      color: palette.page,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(32, 28, 32, 0),
              // The aside only where it leaves the list its room.
              child: LayoutBuilder(
                builder: (context, room) => Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Text(
                            shown.began ? 'Coming in' : 'Your running agents',
                            style: TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w600,
                              letterSpacing: -.22,
                              color: palette.ink,
                            ),
                          ),
                          if (shown.found != null && !shown.foundNone) ...[
                            const SizedBox(height: 6),
                            _Sub(count.sub),
                          ],
                          if (!shown.foundNone) ...[
                            const SizedBox(height: 12),
                            Row(
                              children: [
                                Glyph(
                                  Glyphs.team,
                                  size: 14,
                                  color: palette.ink3,
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Drop one onto another to make it its '
                                    'member; drag it back out and it comes in '
                                    'alone.',
                                    style: TextStyle(
                                      fontSize: FontSizes.s,
                                      color: palette.ink3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 10),
                          const Expanded(
                            child: FoundOrWait(
                              child: GlideScrollView(child: FoundList()),
                            ),
                          ),
                        ],
                      ),
                    ),
                    if (room.maxWidth >= _least + 28 + _aside) ...[
                      const SizedBox(width: 28),
                      const SizedBox(width: _aside, child: _Theirs()),
                    ],
                  ],
                ),
              ),
            ),
          ),
          Container(
            height: 60,
            margin: const EdgeInsets.symmetric(horizontal: 32),
            decoration: BoxDecoration(
              border: PixelBorder.of(
                context,
                top: BorderSide(color: palette.line),
              ),
            ),
            child: Row(
              spacing: 10,
              children: [
                Expanded(
                  child: Text(
                    count.foot,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: FontSizes.s,
                      color: palette.ink3,
                    ),
                  ),
                ),
                if (shown.began)
                  Button(
                    label: 'Done',
                    onPressed: ref.read(bringInProvider.notifier).leave,
                  )
                else
                  Button(
                    label: 'Not now',
                    look: ButtonLook.ghost,
                    onPressed: ref.read(bringInProvider.notifier).leave,
                  ),
                if (count.toBring > 0)
                  Button(
                    label: 'Bring in all ${count.toBring}',
                    glyph: Glyphs.bringIn,
                    look: ButtonLook.ink,
                    onPressed: ref.read(bringInProvider.notifier).bringInAll,
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// The line under the heading, which has the room of the longest it can say
/// ([FoundCount.longest]), whichever it says, so that nothing under it moves
/// as one comes in (L616).
class _Sub extends StatelessWidget {
  const _Sub(this.words);

  final String words;

  @override
  Widget build(BuildContext context) {
    final style = TextStyle(
      fontSize: FontSizes.m,
      height: 1.5,
      color: Palette.of(context).ink3,
    );
    return Stack(
      children: [
        Visibility.maintain(
          visible: false,
          child: Text(FoundCount.longest, style: style),
        ),
        Text(words, style: style),
      ],
    );
  }
}

/// The aside beside the list (`.yours`): that they stay Claude's and
/// Codex's, the same sessions, with nothing global changed. It names the
/// agents whose sessions the list holds (A652), one whose program is gone
/// too; while it holds none, those on the PC.
class _Theirs extends ConsumerWidget {
  const _Theirs();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // By their descriptors' names, in the registry's order (A147): "Claude
    // and Codex".
    final agents = ref.watch(agentsProvider).value ?? Agents.none;
    final found = {
      for (final repository
          in ref.watch(bringInProvider)?.found ?? const <FoundRepository>[])
        for (final agent in repository.agents) agent.kind,
    };
    final whose = found.isEmpty
        ? {for (final agent in agents.here) agent.kind}
        : found;
    final names = agents.namesOf(whose);
    Widget item(GlyphData glyph, String head, String line) => Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(top: 3),
          child: Glyph(glyph, size: 14, color: palette.ink2),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: '$head\n',
                  style: TextStyle(
                    fontWeight: FontWeight.w600,
                    color: palette.ink,
                  ),
                ),
                TextSpan(text: line),
              ],
            ),
            style: TextStyle(
              fontSize: FontSizes.s,
              height: 1.5,
              color: palette.ink3,
            ),
          ),
        ),
      ],
    );
    return Container(
      margin: const EdgeInsets.only(top: 56),
      padding: const EdgeInsets.fromLTRB(18, 18, 18, 20),
      decoration: BoxDecoration(
        color: palette.surface,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 16,
        children: [
          Text(
            "Still ${agents.namesOf(whose, suffix: "'s")}".toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w600,
              letterSpacing: .06 * FontSizes.s,
              color: palette.ink3,
            ),
          ),
          item(
            Glyphs.session,
            'Plain sessions',
            'The same sessions, in their folders: $names '
                '${whose.length == 1 ? 'resumes' : 'resume'} them anywhere, '
                'as before. Ruddr adds nothing to them.',
          ),
          item(
            Glyphs.file,
            'Nothing global changes',
            "Ruddr's hooks come with each launch it makes, never in your "
                'settings.',
          ),
        ],
      ),
    );
  }
}

/// [child], what Bring in found, once it's in; until then Ruddr's face,
/// once it has been on its way a while, "Looking for your agents", and
/// once the server couldn't be asked, that it couldn't, which asks again
/// on a click, rather than finding none (loading.md). One that found none
/// at all, once the server's read of what runs has ended
/// ([BringInState.read]), says so, its face at rest (github.md, *A view that
/// holds nothing says so with its face at rest*).
class FoundOrWait extends ConsumerWidget {
  const FoundOrWait({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(bringInProvider);
    return WaitsFor(
      wait: switch (shown) {
        BringInState(foundNone: true, :final read) =>
          read ? const ViewNone('No agents found') : _looking,
        BringInState(found: _?) || null => null,
        BringInState(:final failure?) => ViewFailed.of(
          "Couldn't look for your agents",
          failure,
          again: ref.read(bringInProvider.notifier).reread,
        ),
        _ => _looking,
      },
      builder: (_) => child,
    );
  }

  static const _looking = ViewReading('Looking for your agents');
}

/// How many Bring in found and brought in, and what it says of them.
@immutable
class FoundCount {
  const FoundCount._({
    required this.running,
    required this.repositories,
    required this.resting,
    required this.inNow,
    required this.coming,
    required this.toBring,
    required this.read,
  });

  /// [shown]'s counts, its chats' rows telling which are in.
  factory FoundCount.of(WidgetRef ref, BringInState shown) {
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    var running = 0, repositories = 0, resting = 0, toBring = 0;
    for (final repository in shown.found ?? const <FoundRepository>[]) {
      final runs = repository.agents.where((agent) => agent.running).length;
      running += runs;
      if (runs > 0) repositories++;
      resting += repository.agents.length - runs;
      toBring += repository.agents
          .where(
            (agent) =>
                agent.running &&
                !shown.brought.containsKey(agent.session) &&
                !shown.bringing.contains(agent.session),
          )
          .length;
    }
    // One whose agent stopped is neither in nor coming.
    var inNow = 0, ended = 0;
    for (final start in shown.brought.values) {
      if (endedOf(start, chats) != null) {
        ended++;
      } else if (comingOf(start, chats) == null) {
        inNow++;
      }
    }
    return FoundCount._(
      running: running,
      repositories: repositories,
      resting: resting,
      inNow: inNow,
      coming: shown.brought.length - inNow - ended + shown.bringing.length,
      toBring: toBring,
      read: shown.read,
    );
  }

  /// How many run, in how many repositories, and how many don't.
  final int running, repositories, resting;

  /// How many of those brought in are in, and how many are coming.
  final int inNow, coming;

  /// How many running ones Bring in all takes.
  final int toBring;

  /// Whether the server's read of what runs has ended: until then nothing
  /// says that none does (loading.md, *No empty state before the view
  /// knows*).
  final bool read;

  /// The line under the heading: what was found, or how many are in; none
  /// before it's known that none runs.
  String get sub {
    if (inNow + coming > 0) {
      final are = inNow == 1 ? 'is' : 'are';
      final first = inNow == 0 ? '' : '${_upper(_words(inNow))} $are in. ';
      if (coming == 0) return '${first}You can close this.';
      final one = coming == 1;
      return '${first}The ${_words(coming)} still '
          'busy or open elsewhere ${one ? 'comes' : 'come'} in automatically '
          "once ${one ? "it's" : "they're"} free. You can close this.";
    }
    if (running == 0) {
      if (!read) return '';
      return 'No agents are running now. You can bring in '
          '${resting == 1 ? 'the session under its repository' : 'any of '
                    'the $resting sessions under their repositories'}.';
    }
    return _found(running, repositories, resting);
  }

  static String _found(int running, int repositories, int resting) {
    final beside = switch (resting) {
      0 => '',
      1 => ", beside 1 session that isn't",
      _ => ", beside $resting sessions that aren't",
    };
    return 'Ruddr found $running running in '
        '${countLabel(repositories, 'repository', 'repositories')}$beside. Bring '
        'only a few or all at once. You can always bring the others later '
        'if you need.';
  }

  /// The longest [sub] says, whatever it counts: what was found, with as
  /// many as anyone runs, which every other line is shorter than.
  static final longest = _found(88, 88, 888);

  /// The foot's line: how many wait under their repositories, or how many
  /// are in and coming.
  String get foot {
    if (inNow + coming > 0) {
      return [
        if (inNow > 0) '$inNow brought in',
        if (coming > 0) '$coming on ${coming == 1 ? 'its' : 'their'} way',
      ].join(' · ');
    }
    return resting == 0 ? '' : '$resting more under their repositories';
  }

  /// The phone's app bar's line: how many run where, as they were found,
  /// whichever are in since (page 17's phone), or that none does; null
  /// before that's known, and with none found at all.
  String? get line => switch (running) {
    0 when !read || resting == 0 => null,
    0 => 'None running now',
    _ =>
      '$running running in '
          '${countLabel(repositories, 'repository', 'repositories')}',
  };

  static String _words(int count) => switch (count) {
    1 => 'one',
    2 => 'two',
    3 => 'three',
    4 => 'four',
    5 => 'five',
    6 => 'six',
    7 => 'seven',
    8 => 'eight',
    9 => 'nine',
    10 => 'ten',
    _ => '$count',
  };

  static String _upper(String word) =>
      word.isEmpty ? word : word[0].toUpperCase() + word.substring(1);
}

/// How the session [start] brought in is coming, as its chat's row tells it
/// once it's listed, and as its start said until then; null once it's in.
ComingIn? comingOf(BringInStart start, List<Chat> chats) {
  final chat = chats.where((each) => each.id == start.chat).firstOrNull;
  return chat == null ? start.coming : chat.comingIn;
}

/// The chat [start] brought in, while its agent is stopped: as when its
/// launch ended with no agent before it came in (S100), or it stopped
/// since. Its chat's row says why.
Chat? endedOf(BringInStart start, List<Chat> chats) => chats
    .where((each) => each.id == start.chat && each.state == AgentState.stopped)
    .firstOrNull;

/// What Bring in's Find looks for, while its list shows.
final bringInFindProvider = NotifierProvider.autoDispose<FindText, String>(
  FindText.new,
);

/// A repository as Bring in's list holds it: how many of its sessions
/// aren't running, as its heading counts them, whether they show, the
/// sessions it lists, each a member after the one it was dropped onto, its
/// [coordinator], and how many of those hold what Find looks for, [found].
typedef FoundListed = ({
  FoundRepository repository,
  int resting,
  bool open,
  List<({FoundAgent agent, FoundAgent? coordinator})> rows,
  int found,
});

/// What Bring in's list holds of [shown]: each repository, then its running
/// sessions, each followed by those dropped onto it as its members, then,
/// once its count unfolds them, those not running. While [find] looks, the
/// sessions whose name or whose repository's holds it, each with its team
/// around it, as a list's chats are ([teamsFoundOf]), those not running
/// unfolded, as every list's Find opens what it finds; a repository left
/// with none goes. Each counts as found only where it holds what Find looks
/// for, its team around it aside.
List<FoundListed> foundListed(BringInState shown, {String find = ''}) {
  final finding = find.trim().isNotEmpty;
  final listed = <FoundListed>[];
  for (final repository in shown.found ?? const <FoundRepository>[]) {
    final named = findsIn(find, [repository.name]);
    bool holds(FoundAgent agent) =>
        named || findsIn(find, [shown.nameOf(agent)]);
    final kept = {
      for (final agent in teamsFoundOf(
        repository.agents,
        holds,
        id: (agent) => agent.session,
        coordinator: (agent) => shown.drops[agent.session],
        members: (agent) => shown.membersOf(agent.session),
      ))
        agent.session,
    };
    bool keeps(String session) => !finding || kept.contains(session);
    final open = finding || shown.unfolded.contains(repository.folder);
    final rows = <({FoundAgent agent, FoundAgent? coordinator})>[];
    var resting = 0;
    for (final agent in repository.agents) {
      if (shown.drops.containsKey(agent.session) || !keeps(agent.session)) {
        continue;
      }
      if (!agent.running) resting++;
      if (!agent.running && !open) continue;
      rows.add((agent: agent, coordinator: null));
      for (final member in shown.membersOf(agent.session)) {
        if (!keeps(member)) continue;
        if (shown.agentOf(member)?.agent case final found?) {
          rows.add((agent: found, coordinator: agent));
        }
      }
    }
    if (finding && rows.isEmpty) continue;
    listed.add((
      repository: repository,
      resting: finding
          ? resting
          : repository.agents.where((agent) => !agent.running).length,
      open: open,
      rows: rows,
      found: rows.where((row) => holds(row.agent)).length,
    ));
  }
  return listed;
}

/// Bring in's list (`.ob-list`): on the desktop its Find first, as every
/// list's (navigation.md, *Doors, menus and keys*, rule 4), then what it
/// holds ([foundListed]), each repository's heading over its sessions,
/// each moving to its place as it changes (motion.md). On the phone, its
/// Find stands in the app bar ([BringInScreen]).
class FoundList extends ConsumerWidget {
  const FoundList({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(bringInProvider);
    if (shown == null) return const SizedBox.shrink();
    final phone = FormFactor.of(context) == FormFactor.phone;
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final children = <Widget>[
      if (!phone)
        const Padding(
          key: ValueKey('find'),
          padding: EdgeInsets.only(bottom: 4),
          child: BringInFind(),
        ),
    ];
    final find = ref.watch(bringInFindProvider);
    for (final listed in foundListed(shown, find: find)) {
      final repository = listed.repository;
      final project = projects
          .where((each) => each.id == repository.projectId)
          .firstOrNull;
      // A repository with no project yet takes a grey of its own (A89b).
      final colors = project == null
          ? AvatarPalettes.slate
          : AvatarPalettes.of(project.palette);
      children.add(
        _RepositoryHeading(
          key: ValueKey(('repository', repository.folder)),
          repository: repository,
          resting: listed.resting,
          open: listed.open,
        ),
      );
      for (final (:agent, :coordinator) in listed.rows) {
        children.add(
          FoundRow(
            key: ValueKey(('session', agent.session)),
            agent: agent,
            colors: colors,
            coordinator: coordinator,
          ),
        );
      }
    }
    return GlideColumn(children: children);
  }
}

/// Bring in's Find, the first row of its list on the desktop, "Find an
/// agent or a repository", and in the phone's app bar, "Find" beside its
/// title, as Home's (L391): it looks among the sessions by their names and
/// their repositories' as you type ([foundListed]), says how many sessions
/// hold what it looks for while it looks, once the server's read of what
/// runs has ended ([BringInState.read]), and × or Escape clears it.
class BringInFind extends ConsumerWidget {
  const BringInFind({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    final find = ref.watch(bringInFindProvider);
    final shown = ref.watch(bringInProvider);
    return FindField(
      hint: phone ? 'Find' : 'Find an agent or a repository',
      text: find,
      onChanged: ref.read(bringInFindProvider.notifier).look,
      // None before the server's read of what runs has ended, whatever
      // list it told from before meanwhile (loading.md, *No empty state
      // before the view knows*).
      found: find.trim().isEmpty || shown == null || !shown.read
          ? null
          : foundListed(
              shown,
              find: find,
            ).fold<int>(0, (sum, listed) => sum + listed.found),
      maxWidth: double.infinity,
    );
  }
}

/// A repository's heading in the list (`.grp`): its name, on the desktop its
/// folder, and how many of its sessions aren't running, which a click
/// unfolds among its running ones and folds again.
class _RepositoryHeading extends HookConsumerWidget {
  const _RepositoryHeading({
    super.key,
    required this.repository,
    required this.resting,
    required this.open,
  });

  final FoundRepository repository;
  final int resting;
  final bool open;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final hovered = useState(false);
    final more = '$resting more';
    void toggle() =>
        ref.read(bringInProvider.notifier).toggle(repository.folder);
    final name = Text(
      repository.name,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: TextStyle(
        fontSize: FontSizes.s,
        fontWeight: FontWeight.w600,
        color: palette.ink,
      ),
    );
    return Padding(
      padding: EdgeInsets.fromLTRB(phone ? 4 : 10, 12, phone ? 4 : 10, 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 10,
        children: [
          if (phone) Expanded(child: name) else name,
          if (!phone)
            Expanded(
              child: Text(
                homeShortened(repository.folder),
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: FontSizes.xs,
                  height: 1.3,
                  color: palette.ink3,
                ),
              ),
            ),
          if (resting > 0)
            TouchTarget(
              child: Semantics(
                button: true,
                expanded: open,
                label: more,
                onTap: toggle,
                excludeSemantics: true,
                child: MouseRegion(
                  cursor: SystemMouseCursors.click,
                  onEnter: (_) => hovered.value = true,
                  onExit: (_) => hovered.value = false,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: toggle,
                    child: StateFade(
                      on: hovered.value,
                      builder: (context, t, _) {
                        final ink = Color.lerp(palette.ink3, palette.ink2, t)!;
                        return Row(
                          mainAxisSize: MainAxisSize.min,
                          spacing: 2,
                          children: [
                            Text(
                              more,
                              style: TextStyle(
                                fontSize: FontSizes.xs,
                                fontFeatures: const [
                                  FontFeature.tabularFigures(),
                                ],
                                color: ink,
                              ),
                            ),
                            AnimatedRotation(
                              turns: open ? .25 : 0,
                              duration: Motion.of(context).short,
                              curve: Motion.curve,
                              child: Glyph(
                                Glyphs.chevronRight,
                                size: 12,
                                color: ink,
                              ),
                            ),
                          ],
                        );
                      },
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

/// A session in Bring in's list (`.fr`): the face its chat will have, its
/// name, which a click turns into a field on the desktop, and under it its
/// agent, where it runs and how it stands; at its end, Bring in, or how it
/// is coming, or that it is in, each turning into the next in place. A
/// [coordinator]'s member hangs under it. On the desktop one can be dragged
/// onto another of its repository's, which takes it as its member, and back
/// out (p6 A).
class FoundRow extends HookConsumerWidget {
  const FoundRow({
    super.key,
    required this.agent,
    required this.colors,
    this.coordinator,
  });

  final FoundAgent agent;

  /// Its face's colours: its project's, or slate's.
  final List<Color> colors;

  /// The session it is a member of, under which it hangs.
  final FoundAgent? coordinator;

  static const _bringIn = 'Bring in';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final shown = ref.watch(bringInProvider);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final now = useTime(ref.watch(clockProvider), archivedLabelChanges);
    final hovered = useState(false);
    final editing = useState(false);
    final field = useTextEditingController();
    final focus = useFocusNode(debugLabel: 'Found name');
    final bringIn = ref.read(bringInProvider.notifier);
    final session = agent.session;
    // Its agent as its descriptor names it (A147).
    final described = ref.watch(agentProvider(agent.kind));
    final name = shown?.nameOf(agent) ?? agent.shownName;
    final start = shown?.brought[session];
    final asked = shown?.bringing.contains(session) ?? false;
    final refusal = shown?.refusals[session];
    final member = coordinator != null;
    final ended = start == null ? null : endedOf(start, chats);
    final coming = start == null ? null : comingOf(start, chats);
    final isIn = start != null && ended == null && coming == null;
    // A member comes with its coordinator, but one left out, as when it was
    // refused, once its coordinator is in, comes by its own Bring in.
    final waitsForCoordinator =
        member && shown?.brought[coordinator!.session] == null;
    final settled = start != null || asked;

    void keep() {
      if (!editing.value) return;
      editing.value = false;
      bringIn.rename(session, field.text);
    }

    final keeping = useRef(keep)..value = keep;
    useEffect(() {
      void moved() {
        if (!focus.hasFocus) keeping.value();
      }

      focus.addListener(moved);
      return () => focus.removeListener(moved);
    }, [focus]);

    const faceSize = 32.0;
    final gap = phone ? 10.0 : 12.0;
    final nameStyle = TextStyle(
      fontSize: FontSizes.m,
      fontWeight: FontWeight.w500,
      color: palette.ink,
    );
    final renames = !phone && !settled;
    // On the phone, where its Bring in would leave its name under half the
    // row, as with the phone's text large, what stands at its end stands under
    // its words instead, and its name takes two lines at the most (A649). Each
    // of what stands there does, so that the row stays as it comes in.
    bool standsUnder(double across) =>
        phone &&
        across -
                faceSize -
                2 * gap -
                Button.widthOf(
                  context,
                  _bringIn,
                  small: true,
                  glyph: Glyphs.bringIn,
                ) <
            across / 2;
    Widget named({required bool under}) => editing.value
        ? Transform.translate(
            // Its words stay where they stood (`.nm.ed > span`'s margin).
            offset: const Offset(-7, 0),
            child: NameField(
              field: field,
              focus: focus,
              style: nameStyle,
              look: NameFieldLook.ringed,
              onKeep: keep,
              onLeave: () => editing.value = false,
            ),
          )
        : Row(
            spacing: 6,
            children: [
              Flexible(
                child: MouseRegion(
                  cursor: renames ? SystemMouseCursors.text : MouseCursor.defer,
                  child: GestureDetector(
                    behavior: HitTestBehavior.opaque,
                    onTap: renames
                        ? () {
                            // The caret at the name's end, as drawn.
                            field.value = TextEditingValue(
                              text: name,
                              selection: TextSelection.collapsed(
                                offset: name.length,
                              ),
                            );
                            editing.value = true;
                          }
                        : null,
                    child: Text(
                      name,
                      maxLines: under ? 2 : 1,
                      softWrap: under,
                      overflow: TextOverflow.ellipsis,
                      style: nameStyle,
                    ),
                  ),
                ),
              ),
              if (renames)
                Opacity(
                  opacity: hovered.value ? 1 : 0,
                  child: Glyph(Glyphs.rename, size: 13, color: palette.ink3),
                ),
            ],
          );

    final meta = _metaOf(
      agent,
      described: described,
      phone: phone,
      member: member,
      isIn: isIn,
      now: now,
      palette: palette,
    );

    final Widget action = switch ((start, asked, coming)) {
      (_, true, _) => _Said(
        key: const ValueKey('asked'),
        words: comingLabel(ComingIn.loading),
        look: _SaidLook.waits,
      ),
      // Its agent stopped, before it came in or since: why, as its chat's
      // row says it.
      _ when ended != null => _Said(
        key: const ValueKey('ended'),
        words: switch (ended.stop) {
          _? => stopReasonOf(ended, ref.watch(agentProvider(ended.kind))),
          null => 'Stopped',
        },
        look: _SaidLook.waits,
      ),
      (final start?, _, null) => _Said(
        key: const ValueKey('in'),
        words: phone
            ? '✓ Brought in'
            : '✓ Brought in, chat ${start.chat.value}',
        look: _SaidLook.ok,
      ),
      (_?, _, final coming?) => _Said(
        key: ValueKey(coming),
        words: comingLabel(
          coming,
          place: agent.place?.labelFor(described.name),
          coordinator: coordinator == null ? null : shown?.nameOf(coordinator!),
        ),
        look: coming == ComingIn.onceClosed ? _SaidLook.yours : _SaidLook.waits,
      ),
      (null, false, _) when waitsForCoordinator => const SizedBox.shrink(
        key: ValueKey('member'),
      ),
      (null, false, _) => Button(
        key: const ValueKey('bring'),
        label: _bringIn,
        glyph: Glyphs.bringIn,
        small: true,
        onPressed: () => bringIn.bringIn(session),
      ),
    };
    final face = Avatar(seed: agent.seed, colors: colors, size: faceSize);
    // How tall it is with nothing under it, and the room over and under it.
    final least = phone ? 58.0 : 52.0;
    const room = 6.0;
    // A member stands in under its coordinator, gliding there and back out
    // as it is dropped and dragged out (motion.md).
    Widget row(bool target) => AnimatedPadding(
      padding: EdgeInsets.only(left: member ? 40 : 0),
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      child: MouseRegion(
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: StateFade(
          on: hovered.value || target,
          builder: (context, t, child) => Container(
            padding: EdgeInsets.symmetric(
              horizontal: phone ? 4 : 10,
              vertical: room,
            ),
            decoration: ControlDecoration(
              color: palette.hover.withValues(alpha: palette.hover.a * t),
            ),
            foregroundDecoration: target
                ? ControlDecoration(
                    border: Border.all(color: palette.accent, width: 1.5),
                  )
                : null,
            child: child,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              ConstrainedBox(
                constraints: BoxConstraints(minHeight: least - 2 * room),
                child: LayoutBuilder(
                  builder: (context, across) {
                    final under = standsUnder(across.maxWidth);
                    final comes = AnimatedSwitcher(
                      duration: Motion.of(context).short,
                      switchInCurve: Motion.curve,
                      switchOutCurve: Motion.reverseCurve,
                      layoutBuilder: (current, previous) => Stack(
                        alignment: under
                            ? AlignmentDirectional.centerStart
                            : Alignment.center,
                        children: [...previous, ?current],
                      ),
                      child: action,
                    );
                    return Row(
                      spacing: gap,
                      children: [
                        face,
                        Expanded(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              named(under: under),
                              const SizedBox(height: 3),
                              meta,
                              if (under) ...[
                                const SizedBox(height: room),
                                comes,
                              ],
                            ],
                          ),
                        ),
                        // At its end, its words cut short where they would
                        // take more than half the row.
                        if (!under)
                          ConstrainedBox(
                            constraints: BoxConstraints(
                              maxWidth: across.maxWidth / 2,
                            ),
                            child: comes,
                          ),
                      ],
                    );
                  },
                ),
              ),
              // Why the server refused it, under its words, its Bring in
              // where it was (L616, L697).
              Fold(
                child: refusal == null
                    ? null
                    : Padding(
                        padding: EdgeInsets.only(left: faceSize + gap, top: 3),
                        child: Semantics(
                          liveRegion: true,
                          child: Text(
                            refusal,
                            style: TextStyle(
                              fontSize: FontSizes.xs,
                              height: 1.4,
                              color: palette.negative,
                            ),
                          ),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );

    // The same stack, a member's or not, so that its padding glides as it
    // becomes one and back.
    Widget hung(Widget row) => Stack(
      clipBehavior: Clip.none,
      children: [
        row,
        // The line from its coordinator's face down to it.
        if (member)
          Positioned(
            left: 18,
            top: -6,
            width: 14,
            height: 32,
            child: CustomPaint(
              painter: HangLine(
                color: palette.line2,
                ratio: lineRatioOf(context),
              ),
            ),
          ),
      ],
    );
    final drawn = hung(row(false));
    if (phone || shown == null) return drawn;
    // On the desktop, dragged onto another, it becomes its member; dropped
    // anywhere else, a member comes in alone again.
    final drags = !settled && shown.membersOf(session).isEmpty;
    return DragTarget<String>(
      onWillAcceptWithDetails: (details) =>
          bringIn.canDrop(details.data, session),
      onAcceptWithDetails: (details) => bringIn.drop(details.data, session),
      builder: (context, candidates, _) {
        final target = candidates.isNotEmpty;
        final over = target && !member ? hung(row(true)) : drawn;
        return Draggable<String>(
          data: session,
          maxSimultaneousDrags: drags ? 1 : 0,
          onDraggableCanceled: (_, _) => bringIn.undrop(session),
          feedback: _Lifted(face: face, name: name),
          // Faded while it is dragged, in the same tree as at rest, so that
          // what glides as it is dropped glides on.
          childWhenDragging: Opacity(opacity: .4, child: over),
          child: Opacity(opacity: 1, child: over),
        );
      },
    );
  }

  /// The line under its name (`.fr .mt`): its agent, [described], by its
  /// name (A147), then where it runs and how it stands; a member's, that it
  /// is one, then how it stands where; once in, where it came from and how;
  /// one not running, when it was last written. On the phone, its agent and
  /// where it runs, and busy when it is, or when it was last written.
  static Widget _metaOf(
    FoundAgent agent, {
    required AgentDescriptor described,
    required bool phone,
    required bool member,
    required bool isIn,
    required DateTime now,
    required Palette palette,
  }) {
    final where = switch (agent.place) {
      FoundPlace.herdr when agent.placeName != null =>
        'herdr, ${agent.placeName}',
      FoundPlace.orca when agent.placeName != null =>
        'Orca, worktree ${agent.placeName}',
      final place? => place.labelFor(described.name),
      null => null,
    };
    final via = switch (agent.via) {
      FoundVia.clone => 'in a clone',
      FoundVia.worktree when agent.place != FoundPlace.orca => 'in a worktree',
      _ => null,
    };
    final at = [?where, ?via].join(', ');
    final stands = switch (agent.state) {
      FoundState.idle => 'idle',
      FoundState.busy => 'busy',
      FoundState.open => 'open',
      FoundState.notRunning => null,
    };
    final how = switch (agent.state) {
      FoundState.idle => 'stopped there once idle, resumed here',
      FoundState.busy => 'resumed here after its turn',
      FoundState.open => 'closed there, resumed here',
      FoundState.notRunning => 'resumed here',
    };
    final muted = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    final parts = <InlineSpan>[
      TextSpan(
        text: described.name,
        style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink2),
      ),
    ];
    void add(String text) => parts.add(TextSpan(text: ' · $text'));
    if (phone) {
      if (agent.place?.labelFor(described.name) case final place?) {
        add(agent.state == FoundState.busy ? '$place, busy' : place);
      }
      if (stands == null && !isIn) {
        add(archivedAgoLabel(agent.lastActivityAt, now));
      }
    } else {
      if (member) add('its member');
      if (isIn) {
        add(at.isEmpty ? how : 'came in from $at · $how');
      } else if (stands == null) {
        // Where it's kept, as one in Orca's worktree is, else how its
        // folder stands (S123).
        add(
          [
            if (at.isNotEmpty) at,
            archivedAgoLabel(agent.lastActivityAt, now),
          ].join(' · '),
        );
      } else if (member) {
        add(at.isEmpty ? stands : '$stands in $at');
      } else {
        if (at.isNotEmpty) add(at);
        parts.add(const TextSpan(text: ' · '));
        parts.add(
          AmongWords(
            alignment: PlaceholderAlignment.middle,
            child: Padding(
              padding: const EdgeInsets.only(right: 5),
              child: DecoratedBox(
                decoration: BoxDecoration(
                  color: palette.positive,
                  shape: BoxShape.circle,
                ),
                child: const SizedBox.square(dimension: 6),
              ),
            ),
          ),
        );
        parts.add(TextSpan(text: stands));
      }
    }
    return Text.rich(
      TextSpan(children: parts),
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: muted,
    );
  }
}

/// How a row's end says what it is doing.
enum _SaidLook {
  /// In, in the positive's ink.
  ok,

  /// Waiting where it runs, in the second ink.
  waits,

  /// Waiting for you, in the ink after the accent's dot.
  yours,
}

/// What a row's end says once it was asked to come in (`.fr .ac`).
class _Said extends StatelessWidget {
  const _Said({super.key, required this.words, required this.look});

  final String words;
  final _SaidLook look;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final text = WholeLine(
      child: Text(
        words,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: FontSizes.xs,
          color: switch (look) {
            _SaidLook.ok => palette.positive,
            _SaidLook.waits => palette.ink2,
            _SaidLook.yours => palette.ink,
          },
        ),
      ),
    );
    if (look != _SaidLook.yours) return text;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        DecoratedBox(
          decoration: BoxDecoration(
            color: palette.accent,
            shape: BoxShape.circle,
          ),
          child: const SizedBox.square(dimension: 6),
        ),
        Flexible(child: text),
      ],
    );
  }
}

/// What follows the pointer as a row is dragged: its face and its name, on
/// the raised surface.
class _Lifted extends StatelessWidget {
  const _Lifted({required this.face, required this.name});

  final Widget face;
  final String name;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      padding: const EdgeInsets.fromLTRB(6, 6, 12, 6),
      decoration: ControlDecoration(
        color: palette.surface,
        border: PixelBorder.allOf(context, color: palette.line),
        boxShadow: Shadows.float(Theme.of(context).brightness),
      ),
      child: DefaultTextStyle(
        style: TextStyle(
          fontFamily: Fonts.ui,
          fontSize: FontSizes.m,
          fontWeight: FontWeight.w500,
          color: palette.ink,
          decoration: TextDecoration.none,
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          spacing: 8,
          children: [face, Text(name)],
        ),
      ),
    );
  }
}
