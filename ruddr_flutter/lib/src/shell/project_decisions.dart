import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/page.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import 'chat_avatar.dart';
import 'decisions_state.dart';
import 'list_groups.dart';
import 'message_text.dart';
import 'open_item.dart';
import 'pages_state.dart';
import 'time.dart';

// A project's Decisions view (the decisions page's view, find and built
// states): its decisions by where they stand, Find, and each one opening in
// the side panel beside the list.

/// How a project's Decisions view's header counts its decisions after
/// [project], its name, as its list's groups hold them ([standingOf]): how
/// many wait on you, Not blocking ones among them, how many you answered,
/// waiting on their agents, and how many are settled, built and withdrawn,
/// each left out at none (decisions-app.md, A38's answer 6; design page 2's
/// round 2; S83).
String decisionsSummary(String project, Iterable<Decision> decisions) {
  var onYou = 0;
  var answered = 0;
  var settled = 0;
  var built = 0;
  var withdrawn = 0;
  for (final decision in decisions) {
    switch (standingOf(decision)) {
      case Standing.waiting:
        onYou++;
      case Standing.answered:
        answered++;
      case Standing.settled when decision.state == DecisionState.built:
        built++;
      case Standing.settled when decision.state == DecisionState.withdrawn:
        withdrawn++;
      case Standing.settled:
        settled++;
    }
  }
  return [
    project,
    if (onYou > 0) '$onYou wait on you',
    if (answered > 0) '$answered answered',
    if (settled > 0) '$settled settled',
    if (built > 0) '$built built',
    if (withdrawn > 0) '$withdrawn withdrawn',
  ].join(' · ');
}

/// What Find found for a text in a project, or in every project with null,
/// each match with its decision's row: none for no text, and null until the
/// server answers. A match whose row the window doesn't list is left out.
final _foundProvider = Provider.autoDispose
    .family<List<(Decision, DecisionMatch)>?, (String, ProjectId?)>((ref, key) {
      if (key.$1.isEmpty) return const [];
      final matches = ref.watch(foundDecisionsProvider(key)).value;
      if (matches == null) return null;
      final rows = {
        for (final decision
            in ref.watch(decisionsProvider).value ?? const <Decision>[])
          decision.id: decision,
      };
      return [
        for (final match in matches)
          if (rows[match.decision] case final row?) (row, match),
      ];
    });

/// What Find found for what [shown] looks for in [project], or in every
/// project, each with its row; while the server answers a new text, what it
/// found for the last. Null while it looks for nothing, and before its
/// first answer.
List<(Decision, DecisionMatch)>? _useFound(
  WidgetRef ref,
  ProjectId project,
  DecisionsShown shown,
) {
  final found = ref.watch(
    _foundProvider((shown.find.trim(), shown.everywhere ? null : project)),
  );
  final last = useRef<List<(Decision, DecisionMatch)>?>(null);
  if (!shown.finding) {
    last.value = null;
  } else if (found != null) {
    last.value = found;
  }
  return last.value;
}

/// Find, at the right of a project's Decisions view's header (the decisions
/// page's `.dv-find`, and its find state, How it behaves 1): it looks as you
/// type, among the project's decisions or every project's, says how many it
/// found, and Escape clears it (decisions-app.md, A38's answer 8). In the
/// phone's app bar it narrows to the room the bar leaves it.
class DecisionsFind extends HookConsumerWidget {
  const DecisionsFind({super.key, required this.project});

  final Project project;

  /// Its width, at most (`.dv-find`).
  static const width = 280.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shown = ref.watch(decisionsShownProvider(project.id));
    final views = ref.read(decisionsShownProvider(project.id).notifier);
    final controller = useTextEditingController(text: shown.find);
    final found = _useFound(ref, project.id, shown);
    return Focus(
      canRequestFocus: false,
      skipTraversal: true,
      onKeyEvent: (node, event) {
        if (event is KeyUpEvent ||
            event.logicalKey != LogicalKeyboardKey.escape ||
            controller.text.isEmpty) {
          return KeyEventResult.ignored;
        }
        controller.clear();
        views.look('');
        return KeyEventResult.handled;
      },
      child: Container(
        height: 30,
        constraints: const BoxConstraints(maxWidth: width),
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: palette.well,
          borderRadius: BorderRadius.circular(Radii.control),
        ),
        child: Row(
          children: [
            Glyph(Glyphs.search, size: 14, color: palette.ink3),
            const SizedBox(width: 8),
            Expanded(
              // Material's field asks for a Material over it; the well is
              // the field's ground.
              child: Material(
                type: MaterialType.transparency,
                child: TextField(
                  controller: controller,
                  onChanged: views.look,
                  maxLines: 1,
                  cursorColor: palette.ink,
                  cursorWidth: 1.5,
                  // Material's field starts from its own type, so the
                  // window's is set again in full.
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    fontWeight: FontWeight.w400,
                    letterSpacing: 0,
                    height: Fonts.height,
                    leadingDistribution: TextLeadingDistribution.even,
                    color: palette.ink,
                  ),
                  decoration: InputDecoration(
                    isCollapsed: true,
                    border: InputBorder.none,
                    floatingLabelBehavior: FloatingLabelBehavior.never,
                    hintText: 'Find a decision',
                    hintStyle: TextStyle(color: palette.ink3),
                    hintFadeDuration: Duration.zero,
                  ),
                ),
              ),
            ),
            if (found != null) ...[
              const SizedBox(width: 8),
              Text(
                '${found.length} found',
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 11,
                  color: palette.ink3,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

/// A project's Decisions view under its header (the decisions page's view
/// and built states, How it behaves 2 to 5): its tabs and its topics' chips,
/// then its decisions in the three groups, Waiting on you, Answered and
/// Settled (navigation.md, *Every list in three groups*), and Settled by
/// topic, each closed until a click opens it. While Find looks, what it
/// found, in the same groups, and in place of the tabs and chips, where it
/// looks. A row opens its decision in the side panel, beside the list (the
/// view state's last rule), which narrows its rows to two lines (the built
/// state). Another tab or topic, or Find, cross-fades the list in, and
/// within it rows open in, fold away and glide (motion.md).
class ProjectDecisions extends HookConsumerWidget {
  const ProjectDecisions({super.key, required this.project});

  final Project project;

  /// How wide the list is at the least for a row to keep one line, its
  /// answer beside its question and its topic after it.
  static const narrowBelow = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final motion = Motion.of(context);
    final shown = ref.watch(decisionsShownProvider(project.id));
    final views = ref.read(decisionsShownProvider(project.id).notifier);
    final decisions = ref.watch(
      decisionsProvider.select(
        (all) => [
          for (final decision in all.value ?? const <Decision>[])
            if (decision.project == project.id) decision,
        ],
      ),
    );
    final projects = ref.watch(
      projectsProvider.select(
        (all) => {
          for (final each in all.value ?? const <Project>[]) each.id: each.name,
        },
      ),
    );
    final selected = ref.watch(
      sidePanelProvider.select((panel) => panel.decision),
    );
    // Each row's time changes at midnight at the most.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day + 1),
    );
    final found = _useFound(ref, project.id, shown);
    final filters = shown.finding
        ? Tabs<bool>(
            key: const ValueKey('where'),
            values: const [false, true],
            chosen: shown.everywhere,
            labelOf: (everywhere) => everywhere ? 'All projects' : project.name,
            onChosen: views.lookEverywhere,
          )
        : _Filters(
            key: const ValueKey('filters'),
            decisions: decisions,
            shown: shown,
            views: views,
          );
    // The page draws no scrollbar, for calm.
    final calm = ScrollConfiguration.of(context).copyWith(scrollbars: false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(24, 10, 24, 4),
          // The row glides to the height of what comes as what goes fades
          // out over it, both at once.
          child: GlideSize(
            alignment: Alignment.topLeft,
            child: AnimatedSwitcher(
              duration: motion.medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                alignment: Alignment.topLeft,
                clipBehavior: Clip.none,
                children: [
                  for (final going in previous)
                    Positioned(
                      left: 0,
                      top: 0,
                      right: 0,
                      child: Align(alignment: Alignment.topLeft, child: going),
                    ),
                  SizedBox(
                    width: double.infinity,
                    child: Align(alignment: Alignment.topLeft, child: current),
                  ),
                ],
              ),
              child: filters,
            ),
          ),
        ),
        Expanded(
          child: LayoutBuilder(
            builder: (context, room) {
              final look = _RowLook(
                narrow: room.maxWidth < narrowBelow,
                now: now,
                selected: selected,
                find: shown.finding ? shown.find.trim() : '',
                home: project.id,
                projects: projects,
              );
              return AnimatedSwitcher(
                duration: motion.medium,
                switchInCurve: Motion.curve,
                switchOutCurve: Motion.reverseCurve,
                layoutBuilder: (current, previous) => Stack(
                  fit: StackFit.expand,
                  children: [...previous, ?current],
                ),
                child: ScrollConfiguration(
                  key: ValueKey((
                    shown.tab,
                    shown.topic,
                    shown.finding,
                    shown.everywhere,
                  )),
                  behavior: calm,
                  child: GlideScrollView(
                    padding: const EdgeInsets.fromLTRB(16, 2, 16, 16),
                    child: shown.finding
                        ? _FoundList(
                            found: found,
                            find: shown.find.trim(),
                            look: look,
                          )
                        : _DecisionList(
                            decisions: decisions,
                            shown: shown,
                            views: views,
                            look: look,
                          ),
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}

/// Chat [id]'s decisions, as its Decisions lists and counts them
/// (navigation.md, *One door per kind*): its own and its team's, as Needs
/// you lists its team's under it, a page's questions among them.
final chatDecisionsProvider = Provider.autoDispose
    .family<List<Decision>, ChatId>((ref, id) {
      final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
      final team = {
        id,
        for (final chat in chats)
          if (listedChatOf(chat, chats).id == id) chat.id,
      };
      return [
        for (final decision
            in ref.watch(decisionsProvider).value ?? const <Decision>[])
          if (team.contains(decision.chat)) decision,
      ];
    });

/// Chat [chat]'s decisions behind its header's Decisions (navigation.md,
/// *One door per kind*; design page 14's `.tp-list`), in the side panel and
/// on the phone's screen: the Decisions view's list (How it behaves 2 to
/// 5), by where each stands, over [chatDecisionsProvider]'s, narrowed to
/// two lines where it is narrow. A row opens its decision, and a page's
/// question its page.
class ChatDecisions extends HookConsumerWidget {
  const ChatDecisions({super.key, required this.chat});

  final ChatId chat;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final shown = ref.watch(chatDecisionsShownProvider(chat));
    final views = ref.read(chatDecisionsShownProvider(chat).notifier);
    final decisions = ref.watch(chatDecisionsProvider(chat));
    final home = ref.watch(
      chatsProvider.select(
        (chats) => chats.value
            ?.where((each) => each.id == chat)
            .firstOrNull
            ?.projectId,
      ),
    );
    final projects = ref.watch(
      projectsProvider.select(
        (all) => {
          for (final each in all.value ?? const <Project>[]) each.id: each.name,
        },
      ),
    );
    final selected = ref.watch(
      sidePanelProvider.select((panel) => panel.decision),
    );
    // Each row's time changes at midnight at the most.
    final now = useTime(
      ref.watch(clockProvider),
      (now) => DateTime(now.year, now.month, now.day + 1),
    );
    // The panel draws no scrollbar, for calm, as the view does.
    final calm = ScrollConfiguration.of(context).copyWith(scrollbars: false);
    return ColoredBox(
      color: palette.page,
      child: LayoutBuilder(
        builder: (context, room) => ScrollConfiguration(
          behavior: calm,
          child: GlideScrollView(
            padding: const EdgeInsets.fromLTRB(10, 2, 10, 10),
            child: _DecisionList(
              decisions: decisions,
              shown: shown,
              views: views,
              look: _RowLook(
                narrow: room.maxWidth < ProjectDecisions.narrowBelow,
                now: now,
                selected: selected,
                find: '',
                home: home,
                projects: projects,
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// [decisions] newest first, as the view orders each part (How it behaves
/// 2): by when each came to stand where it does, one whose time isn't known
/// after those whose is, and of two at once, the one opened later first: by
/// when each opened, and where that's the same or not known, by its id,
/// which the server gives in the order it opens them.
List<Decision> _newestFirst(Iterable<Decision> decisions) =>
    decisions.toList()..sort((a, b) {
      final stands = _laterFirst(a.standsSince, b.standsSince);
      if (stands != 0) return stands;
      final opened = _laterFirst(a.openedAt, b.openedAt);
      return opened != 0 ? opened : b.id.value.compareTo(a.id.value);
    });

/// How [a] and [b] go, the later first, and one not known after one known.
int _laterFirst(DateTime? a, DateTime? b) => switch ((a, b)) {
  (final a?, final b?) => b.compareTo(a),
  (null, null) => 0,
  (null, _) => 1,
  (_, null) => -1,
};

/// The view's tabs and its topics' chips (the decisions page's `.dv-f`):
/// All, Open, Settled and Built, then All topics and each topic with how
/// many decisions it holds, the topic with the newest first (How it behaves
/// 4). One topic narrows the list at a time.
class _Filters extends StatelessWidget {
  const _Filters({
    super.key,
    required this.decisions,
    required this.shown,
    required this.views,
  });

  final List<Decision> decisions;
  final DecisionsShown shown;
  final DecisionsShownNotifier views;

  @override
  Widget build(BuildContext context) {
    final topics = <String, int>{};
    for (final decision in _newestFirst(decisions)) {
      topics[decision.topic] = (topics[decision.topic] ?? 0) + 1;
    }
    return Wrap(
      spacing: 14,
      runSpacing: 8,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        Tabs<DecisionsTab>(
          values: DecisionsTab.values,
          chosen: shown.tab,
          labelOf: (tab) => switch (tab) {
            DecisionsTab.all => 'All',
            DecisionsTab.open => 'Open',
            DecisionsTab.settled => 'Settled',
            DecisionsTab.built => 'Built',
          },
          onChosen: views.choose,
        ),
        if (topics.isNotEmpty)
          Semantics(
            container: true,
            label: 'Topics',
            child: Wrap(
              spacing: 6,
              runSpacing: 6,
              children: [
                _TopicChip(
                  label: 'All topics',
                  on: shown.topic == null,
                  onTap: () => views.narrow(null),
                ),
                for (final MapEntry(key: topic, value: count) in topics.entries)
                  _TopicChip(
                    label: topicLabelOf(topic),
                    count: count,
                    on: shown.topic == topic,
                    onTap: () => views.narrow(topic),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A topic's chip (the decisions page's `.tchip`): its name and how many
/// decisions it holds, on the surface, raised while it is the one chosen
/// or under the pointer.
class _TopicChip extends HookWidget {
  const _TopicChip({
    required this.label,
    this.count,
    required this.on,
    required this.onTap,
  });

  final String label;
  final int? count;
  final bool on;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: on,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          onEnter: (_) => hovered.value = true,
          onExit: (_) => hovered.value = false,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: StateFade(
              on: on || hovered.value,
              builder: (context, raised, _) => StateFade(
                on: on,
                builder: (context, chosen, _) => Container(
                  height: 24,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  decoration: BoxDecoration(
                    color: Color.lerp(
                      palette.surface,
                      palette.hoverRaised,
                      raised,
                    ),
                    borderRadius: BorderRadius.circular(999),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 6,
                    children: [
                      Text(
                        label,
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          fontWeight: chosen > .5
                              ? FontWeight.w500
                              : FontWeight.w400,
                          height: 1,
                          color: Color.lerp(palette.ink2, palette.ink, chosen),
                        ),
                      ),
                      if (count case final count?)
                        Text(
                          '$count',
                          style: TextStyle(
                            fontFamily: Fonts.mono,
                            fontSize: 11,
                            height: 1,
                            color: palette.ink3,
                          ),
                        ),
                    ],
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

/// How the list draws its rows: narrowed to two lines or not, against what
/// time, which decision the side panel shows, what Find looks for, and the
/// project the view is of, beside every project's name.
@immutable
class _RowLook {
  const _RowLook({
    required this.narrow,
    required this.now,
    required this.selected,
    required this.find,
    required this.home,
    required this.projects,
  });

  /// Whether a row takes two lines, its answer under its question and no
  /// topic (the built state).
  final bool narrow;

  final DateTime now;

  /// The decision the side panel shows, whose row is selected.
  final DecisionId? selected;

  /// What Find looks for, marked where a row shows it; empty while it
  /// doesn't look.
  final String find;

  /// The project the view, or the chat, is of: a row of another, as Find
  /// finds in every project, says its project after its topic. Null for a
  /// chat no project holds yet.
  final ProjectId? home;

  final Map<ProjectId, String> projects;
}

/// The view's decisions as its tab and topic show them, in the three groups
/// (navigation.md, *Every list in three groups*), each while it holds any:
/// Waiting on you, the oldest first, Not blocking ones among them; Answered,
/// waiting on its agent; and Settled, built ones among them; each but the
/// first newest first. The tabs narrow them: Open to the first two,
/// Settled to the settled, and Built to the built, under Settled. A list
/// with nothing at all has its one line: that nothing waits on you, or
/// under Built that nothing is built. With every topic shown, Settled goes
/// by topic, the latest first, each closed until a click opens it with its
/// three newest rows, and the rest of its rows a click away (design page
/// 14). A page's questions stand under their page, in page order, where its
/// oldest stands (round 2 of design page 2, rview 3).
class _DecisionList extends ConsumerWidget {
  const _DecisionList({
    required this.decisions,
    required this.shown,
    required this.views,
    required this.look,
  });

  final List<Decision> decisions;
  final DecisionsShown shown;
  final DecisionsShownNotifier views;
  final _RowLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topic = shown.topic;
    final tab = shown.tab;
    final listed = _newestFirst([
      for (final decision in decisions)
        if ((topic == null || decision.topic == topic) &&
            switch (tab) {
              DecisionsTab.all => true,
              DecisionsTab.open => decision.open,
              DecisionsTab.settled => decision.state == DecisionState.settled,
              DecisionsTab.built => decision.state == DecisionState.built,
            })
          decision,
    ]);
    Widget row(Decision decision, {double indent = 0}) => _DecisionRow(
      key: ValueKey(decision.id),
      decision: decision,
      look: look,
      indent: indent,
    );
    return GlideColumn(
      children: [
        if (listed.isEmpty)
          ?switch (tab) {
            DecisionsTab.built => const _None(
              'Nothing built yet. A settled decision moves here once one of '
              'its commits is on main.',
              key: ValueKey('none built'),
            ),
            DecisionsTab.settled => null,
            _ => const _None(
              'Nothing waits on you.',
              key: ValueKey('no waiting'),
            ),
          },
        ..._grouped(
          ref,
          listed,
          row: row,
          settled: (settled) => topic != null
              ? [for (final decision in settled) row(decision)]
              : _byTopic(settled, row, shown, views, look.now),
        ),
      ],
    );
  }
}

/// How many of an open topic's rows show until you ask for the rest.
const _firstRows = 3;

/// [listed], newest first, in the three groups, each under its heading
/// while it holds any (navigation.md, *Every list in three groups*): what
/// waits on you the oldest first, then what you answered, waiting on its
/// agent, each page's questions in either under their page ([_byPage]); and
/// Settled as [settled] lays it out.
List<Widget> _grouped(
  WidgetRef ref,
  List<Decision> listed, {
  required Widget Function(Decision decision, {double indent}) row,
  required List<Widget> Function(List<Decision> settled) settled,
}) {
  final pages = ref.watch(agentPagesProvider).value ?? const <AgentPage>[];
  List<Decision> under(Standing standing) => [
    for (final decision in listed)
      if (standingOf(decision) == standing) decision,
  ];
  final waiting = under(Standing.waiting).reversed.toList();
  final answered = under(Standing.answered);
  final done = under(Standing.settled);
  return [
    if (waiting.isNotEmpty) ...[
      ListSection(
        Standing.waiting.label,
        waiting.length,
        key: const ValueKey(Standing.waiting),
      ),
      ..._byPage(ref, waiting, pages, row),
    ],
    if (answered.isNotEmpty) ...[
      ListSection(
        Standing.answered.label,
        answered.length,
        key: const ValueKey(Standing.answered),
      ),
      ..._byPage(ref, answered, pages, row),
    ],
    if (done.isNotEmpty) ...[
      ListSection(
        Standing.settled.label,
        done.length,
        key: const ValueKey(Standing.settled),
      ),
      ...settled(done),
    ],
  ];
}

/// [decisions], in their group's order, each page's questions gathered
/// under its row where the first of them stands, in page order (rview 3),
/// as Needs you gathers them ([byPage]), and set in under it (design page
/// 14's `.dl-r.sub`). The page's row says how many wait on you, or on its
/// agent, and a click on it opens the page at the first, as Open page and
/// Needs you's page do (rlist 8, rnext 4). Each row keeps its key there, so
/// that one leaving for another group glides there.
List<Widget> _byPage(
  WidgetRef ref,
  List<Decision> decisions,
  List<AgentPage> pages,
  Widget Function(Decision decision, {double indent}) row,
) => [
  for (final (page, questions) in byPage(decisions, (each) => each, pages))
    if (page == null)
      row(questions.single)
    else ...[
      for (final (index, question) in questionsInPageOrder(
        questions,
        ref.watch(pageReadingProvider(page.id)),
      ).indexed) ...[
        if (index == 0)
          GroupRow(
            key: ValueKey(('page', page.id, standingOf(question))),
            glyph: Glyphs.web,
            label: page.topicLabel,
            info:
                '${page.file} · ${questions.length} '
                '${questions.length == 1 ? 'waits' : 'wait'} on '
                '${question.onAgent ? ref.watch(agentNameProvider(question.chat)) : 'you'}',
            onTap: () => ref.read(sidePanelProvider.notifier).open(question.id),
          ),
        row(question, indent: _underPage),
      ],
    ],
];

/// How far a page's question is set in under its page's row (design page
/// 14's `.dl-r.sub`).
const _underPage = 24.0;

/// [settled], newest first, by topic (How it behaves 5; design page 14):
/// each topic's row, the latest topic first, with how many it holds and
/// when, each closed until you open it, then with its three newest rows
/// and the rest a click away.
List<Widget> _byTopic(
  List<Decision> settled,
  Widget Function(Decision decision) row,
  DecisionsShown shown,
  DecisionsShownNotifier views,
  DateTime now,
) {
  final topics = <String, List<Decision>>{};
  for (final decision in settled) {
    (topics[decision.topic] ??= []).add(decision);
  }
  return [
    for (final MapEntry(key: topic, value: rows) in topics.entries) ...[
      GroupRow(
        key: ValueKey('topic $topic'),
        label: topicLabelOf(topic),
        info: _groupInfo(rows, now),
        open: shown.opened.contains(topic),
        onTap: () => views.flip(topic),
      ),
      if (shown.opened.contains(topic)) ...[
        for (final decision
            in shown.whole.contains(topic) ? rows : rows.take(_firstRows))
          row(decision),
        if (!shown.whole.contains(topic) && rows.length > _firstRows)
          _MoreRow(
            key: ValueKey('more $topic'),
            words: '${rows.length - _firstRows} more in ${topicLabelOf(topic)}',
            onTap: () => views.showWhole(topic),
          ),
      ],
    ],
  ];
}

/// How a topic's row of Settled counts [rows], newest first, and says
/// when they settled: their time when they settled together, as a
/// design page's round settles its questions, else the newest's.
String _groupInfo(List<Decision> rows, DateTime now) {
  final newest = rows.first.standsSince;
  if (newest == null) return '${rows.length}';
  final together = rows.every(
    (decision) => switch (decision.standsSince) {
      final at? => newest.difference(at) < const Duration(minutes: 1),
      null => false,
    },
  );
  final stamp = _rowStamp(newest, now);
  if (together) return '${rows.length} · $stamp';
  final when = daysUntil(newest, now) == 0 ? 'at $stamp' : 'on $stamp';
  return '${rows.length} · the newest $when';
}

/// When [at] was, as a row of the Decisions view stamps it (the decisions
/// page's `.dv-r .w`): the time on its day, and its date before that, with
/// its year once it isn't this year's.
String _rowStamp(DateTime at, DateTime now) =>
    daysUntil(at, now) == 0 ? stampLabel(at, now) : dayLabel(at, now);

/// What Find found (the decisions page's find state), in the list's three
/// groups as the list without Find has them ([_grouped]), but whole: what
/// it found under Settled shows, newest first, with no topic folding it.
/// Nothing found is said so.
class _FoundList extends ConsumerWidget {
  const _FoundList({
    required this.found,
    required this.find,
    required this.look,
  });

  /// What it found, with each decision's row; null until the server
  /// answers.
  final List<(Decision, DecisionMatch)>? found;

  final String find;
  final _RowLook look;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final found = this.found;
    if (found == null) return const SizedBox.shrink();
    final matches = {for (final (decision, match) in found) decision.id: match};
    Widget row(Decision decision, {double indent = 0}) => _DecisionRow(
      key: ValueKey(decision.id),
      decision: decision,
      look: look,
      match: matches[decision.id],
      indent: indent,
    );
    return GlideColumn(
      children: [
        if (found.isEmpty)
          _None(
            'No decision holds “$find”.',
            key: const ValueKey('none found'),
          ),
        ..._grouped(
          ref,
          _newestFirst([for (final (decision, _) in found) decision]),
          row: row,
          settled: (settled) => [for (final decision in settled) row(decision)],
        ),
      ],
    );
  }
}

/// A part's line while it holds nothing (the decisions page's `.dv-none`).
class _None extends StatelessWidget {
  const _None(this.words, {super.key});

  final String words;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(8, 4, 8, 6),
    child: Text(
      words,
      style: TextStyle(fontSize: FontSizes.s, color: Palette.of(context).ink3),
    ),
  );
}

/// The rest of an open topic's rows, a click away (the decisions page's
/// `.dv-g` after a topic's rows): how many more there are.
class _MoreRow extends HookWidget {
  const _MoreRow({super.key, required this.words, required this.onTap});

  final String words;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return ListButton(
      hovered: hovered,
      label: words,
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, _) => Container(
          height: 28,
          // Under its topic's name, past where its chevron stands.
          padding: const EdgeInsets.only(left: 28, right: 8),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          child: Text(
            words,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: FontSizes.s,
              color: Color.lerp(palette.ink3, palette.ink2, t),
            ),
          ),
        ),
      ),
    );
  }
}

/// How a decision's answer column is marked (the decisions page's `.m`): a
/// waiting one's recommendation, a not-blocking one's option its agent goes
/// on with, your answer or note one waits on its agent with (round 2's
/// `.m.ans`), a settled one's choice, a built one's, or a withdrawn one's
/// reason (S83).
enum _Mark { recommended, goesOn, answered, settled, built, withdrawn }

/// What a row says a decision goes with, and its mark (How it behaves 3):
/// the recommendation while it waits, the option its agent goes on with
/// meanwhile, the settle's choice, with how many commits built it once
/// built, a check's answer given, Done or Approved, and once withdrawn its
/// agent's reason, its first line, or that its page took it along
/// (S83). While it waits on
/// its agent, called [agent], your answer, or that you wrote it a note
/// (design page 2's round 2). Null where there's none to say, and nothing
/// of what the server doesn't say, as one before S46.
(_Mark, String)? _answerOf(Decision decision, {String agent = ''}) {
  if (decision.onAgent) {
    return (
      _Mark.answered,
      switch (answerOf(decision)) {
        _? when decision.kind == DecisionKind.check =>
          'you ${decision.checkAnswer.youGave} · waits on $agent',
        final answer? => 'you answered $answer · waits on $agent',
        null => 'you wrote a note · waits on $agent',
      },
    );
  }
  final settledOn = decision.kind == DecisionKind.check
      ? decision.checkAnswer.given
      : switch (decision.chosen) {
          null => null,
          [] => 'none',
          final chosen => _optionsLabel(chosen),
        };
  switch (decision.state) {
    case DecisionState.waiting:
      if (decision.recommended.isEmpty) return null;
      return (_Mark.recommended, _optionsLabel(decision.recommended));
    case DecisionState.notBlocking:
      final option = decision.goesOnWith;
      if (option == null) return null;
      final title = decision.goesOnTitle;
      return (
        _Mark.goesOn,
        'goes on with $option${title == null ? '' : ' · $title'}',
      );
    case DecisionState.settled:
      return settledOn == null ? null : (_Mark.settled, settledOn);
    case DecisionState.built:
      final said = [
        ?settledOn,
        if (decision.commits case final commits?)
          '$commits ${commits == 1 ? 'commit' : 'commits'}',
      ];
      return said.isEmpty ? null : (_Mark.built, said.join(' · '));
    case DecisionState.withdrawn:
      final reason = withdrawnReasonOf(decision)?.split('\n').first.trim();
      return (_Mark.withdrawn, 'withdrawn · ${reason ?? 'with its page'}');
  }
}

/// [options] as a row names them: `A · Docked, with Expand`, and several as
/// `B and A · The harness, HTML for blank slates`.
String _optionsLabel(List<TitledOption> options) {
  final ids = [for (final option in options) option.id];
  final names = switch (ids) {
    [final one] => one,
    [...final rest, final last] => '${rest.join(', ')} and $last',
    [] => '',
  };
  return '$names · ${[for (final option in options) option.title].join(', ')}';
}

/// Where Find found a decision, as its row's second line starts (the find
/// state, How it behaves 2); nothing for its code, or for a place the app
/// doesn't know.
String? _whereOf(DecisionMatch match) => switch (match.where) {
  MatchedIn.code || null => null,
  MatchedIn.question => 'in the question',
  MatchedIn.context => 'in the context',
  MatchedIn.option => 'in option ${match.option ?? ''}'.trimRight(),
  MatchedIn.note => 'in your note',
  MatchedIn.answer => 'in your answer',
  MatchedIn.reply => 'in a reply',
};

/// [line]'s words, drawn as their bubble reads them, from a little before
/// [find]'s first match, case aside, cut at a word with … where it was
/// cut, so that the match shows on one line.
List<TextSpan> _excerpt(List<TextSpan> line, String find) {
  const before = 40;
  final words = _wordsOf(line);
  final at = words.toLowerCase().indexOf(find.toLowerCase());
  if (at <= before) return line;
  final start = words.indexOf(' ', at - before) + 1;
  final from = start <= 0 || start > at ? at : start;
  return [
    const TextSpan(text: '…'),
    for (final (span, (begin, end)) in _placed(line))
      if (end > from)
        TextSpan(
          text: span.text!.substring(begin < from ? from - begin : 0),
          style: span.style,
        ),
  ];
}

/// The words [spans] draw.
String _wordsOf(List<TextSpan> spans) =>
    spans.map((span) => span.text ?? '').join();

/// Each of [spans] with where its words start and end in theirs.
List<(TextSpan, (int, int))> _placed(List<TextSpan> spans) {
  var at = 0;
  return [
    for (final span in spans) (span, (at, at += (span.text ?? '').length)),
  ];
}

/// Whether [unit] is part of a word, a letter or a figure, as a mark runs
/// to its word's end.
bool _inWord(String unit) =>
    RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(unit);

/// [words], drawn in spans, with each match of [find] in them, case aside,
/// marked in [mark] to the end of its word (the find state's `mark`).
List<TextSpan> _markedSpans(List<TextSpan> words, String find, TextStyle mark) {
  final wanted = find.toLowerCase();
  if (wanted.isEmpty) return words;
  final text = _wordsOf(words);
  final lower = text.toLowerCase();
  final marked = <(int, int)>[];
  var from = 0;
  while (from < text.length) {
    final at = lower.indexOf(wanted, from);
    if (at < 0) break;
    var end = at + wanted.length;
    while (end < text.length && _inWord(text[end])) {
      end++;
    }
    marked.add((at, end));
    from = end;
  }
  // Each span cut where a match starts or ends within it.
  return [
    for (final (span, (begin, end)) in _placed(words))
      for (final (cut, next) in _cuts(begin, end, marked))
        TextSpan(
          text: span.text!.substring(cut - begin, next - begin),
          style: marked.any((match) => match.$1 <= cut && next <= match.$2)
              ? span.style?.merge(mark) ?? mark
              : span.style,
        ),
  ];
}

/// The pieces from [begin] to [end] that the starts and ends of [marked]
/// cut it in.
List<(int, int)> _cuts(int begin, int end, List<(int, int)> marked) {
  final at = {
    begin,
    end,
    for (final (start, stop) in marked) ...[start, stop],
  }.where((at) => at >= begin && at <= end).toList()..sort();
  return [
    for (var index = 0; index + 1 < at.length; index++)
      (at[index], at[index + 1]),
  ];
}

/// [text] on one line as its bubble reads it (A69), ending in … where it
/// runs out of room, with what Find looks for, [find], marked on the
/// accent's tint.
class _Marked extends StatelessWidget {
  const _Marked(this.text, {required this.find, required this.style});

  final String text;
  final String find;
  final TextStyle style;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Text.rich(
      TextSpan(
        children: _markedSpans(
          messageLineSpans(
            text,
            palette: palette,
            fontSize: style.fontSize ?? FontSizes.m,
          ),
          find,
          TextStyle(backgroundColor: palette.accentSoft),
        ),
      ),
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
  }
}

/// A decision's row in the view (the decisions page's `.dv-r`): the asking
/// agent's avatar, the decision's code, its question, what it goes with
/// beside its mark, its topic, and when it came to stand where it does (How
/// it behaves 3). Narrow, it takes two lines, what it goes with under its
/// question, and no topic (the built state). Found, a line under it says
/// where Find found it, the match marked (the find state, How it behaves
/// 2). Clicking it opens its decision in the side panel, and its ground
/// takes the hover's tint under the pointer and while the panel shows its
/// decision.
class _DecisionRow extends HookConsumerWidget {
  const _DecisionRow({
    super.key,
    required this.decision,
    required this.look,
    this.match,
    this.indent = 0,
  });

  final Decision decision;
  final _RowLook look;

  /// Where Find found it, while it looks.
  final DecisionMatch? match;

  /// How far it is set in: under its page's row, or not.
  final double indent;

  /// The width of what it goes with, beside its question (`.dv-r`'s
  /// fourth column).
  static const _answer = 270.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final chat = ref.watch(
      chatsProvider.select(
        (chats) =>
            chats.value?.where((each) => each.id == decision.chat).firstOrNull,
      ),
    );
    final selected = look.selected == decision.id;
    final question = decision.question.isEmpty
        ? '${decision.topicLabel} ${decision.codeLabel}'
        : decision.question;
    final at = decision.standsSince;
    final project = decision.project == look.home
        ? null
        : look.projects[decision.project];
    final topic = project == null
        ? decision.topicLabel
        : '${decision.topicLabel} · $project';
    final answer = _answerOf(
      decision,
      agent: ref.watch(agentNameProvider(decision.chat)),
    );
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    final avatar = SizedBox.square(
      dimension: 20,
      child: chat == null
          ? null
          : ChatAvatar(chat: chat, size: 20, dot: false, ring: palette.page),
    );
    final code = Text(
      decision.codeLabel,
      maxLines: 1,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11.5,
        fontWeight: FontWeight.w500,
        color: palette.ink2,
      ),
    );
    final asked = _Marked(
      question,
      find: look.find,
      style: TextStyle(fontSize: FontSizes.m, color: palette.ink),
    );
    final goesWith = Row(
      spacing: 7,
      children: [
        if (answer != null) ...[
          _MarkDot(answer.$1),
          Flexible(
            child: Text(
              answer.$2,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
        ],
      ],
    );
    final time = Text(
      at == null ? '' : _rowStamp(at, look.now),
      maxLines: 1,
      textAlign: TextAlign.end,
      style: TextStyle(
        fontFamily: Fonts.mono,
        fontSize: 11,
        color: palette.ink3,
        fontFeatures: const [FontFeature.tabularFigures()],
      ),
    );
    final where = switch (match) {
      final match? => _whereOf(match),
      null => null,
    };
    final line = match?.line;
    final found = where == null
        ? null
        : Text.rich(
            TextSpan(
              children: [
                TextSpan(text: where),
                if (line != null && match?.where != MatchedIn.question) ...[
                  const TextSpan(text: ' · '),
                  ..._markedSpans(
                    _excerpt(
                      messageLineSpans(
                        line,
                        palette: palette,
                        fontSize: FontSizes.xs,
                      ),
                      look.find,
                    ),
                    look.find,
                    TextStyle(backgroundColor: palette.accentSoft),
                  ),
                ],
              ],
            ),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
          );
    final Widget content;
    if (look.narrow) {
      content = Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          SizedBox(width: 30, child: code),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 1,
              children: [
                Row(
                  children: [
                    Expanded(child: asked),
                    const SizedBox(width: 10),
                    SizedBox(width: 44, child: time),
                  ],
                ),
                if (answer != null) goesWith,
                ?found,
              ],
            ),
          ),
        ],
      );
    } else {
      final first = Row(
        children: [
          avatar,
          const SizedBox(width: 10),
          SizedBox(width: 34, child: code),
          const SizedBox(width: 10),
          Expanded(child: asked),
          const SizedBox(width: 10),
          SizedBox(width: _answer, child: goesWith),
          const SizedBox(width: 10),
          SizedBox(
            width: 104,
            child: Text(
              topic,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: muted,
            ),
          ),
          const SizedBox(width: 10),
          SizedBox(width: 40, child: time),
        ],
      );
      content = found == null
          ? first
          : Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 2,
              children: [
                first,
                Padding(padding: const EdgeInsets.only(left: 74), child: found),
              ],
            );
    }
    final twoLines = look.narrow || found != null;
    // Set in under its page's row, it glides out to its new place's edge as
    // it leaves for another group, while the column glides it there.
    return AnimatedPadding(
      duration: Motion.of(context).medium,
      curve: Motion.curve,
      padding: EdgeInsets.only(left: indent),
      child: ListButton(
        hovered: hovered,
        label: '${decision.codeLabel}. $question',
        selected: selected,
        // On the phone, a chat's Decisions opens it on its own screen, as
        // Needs you does.
        onTap: () => FormFactor.of(context) == FormFactor.phone
            ? openOnPhone(ref, decision.id)
            : ref.read(sidePanelProvider.notifier).open(decision.id),
        child: StateFade(
          on: hovered.value || selected,
          builder: (context, t, content) => Container(
            constraints: BoxConstraints(minHeight: twoLines ? 44 : 30),
            padding: EdgeInsets.symmetric(
              horizontal: 8,
              vertical: twoLines ? 6 : 0,
            ),
            alignment: Alignment.centerLeft,
            decoration: BoxDecoration(
              color: palette.hover.withValues(alpha: palette.hover.a * t),
              borderRadius: BorderRadius.circular(Radii.control),
            ),
            child: content,
          ),
          child: content,
        ),
      ),
    );
  }
}

/// The dot before what a row says a decision goes with (the decisions
/// page's `.m`): the accent for a recommendation, a ring for the option an
/// agent goes on with, the positive colour once settled, and muted once
/// built.
class _MarkDot extends StatelessWidget {
  const _MarkDot(this.mark);

  final _Mark mark;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      width: 7,
      height: 7,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        color: switch (mark) {
          _Mark.recommended => palette.accent,
          _Mark.goesOn => null,
          _Mark.settled => palette.positive,
          _Mark.built => palette.ink3,
          _Mark.answered || _Mark.withdrawn => palette.ink4,
        },
        border: mark == _Mark.goesOn
            ? Border.all(color: palette.ink3, width: 1.5)
            : null,
      ),
    );
  }
}
