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
import 'chat_avatar.dart';
import 'decisions_state.dart';
import 'open_item.dart';
import 'pages_state.dart';
import 'team.dart';
import 'time.dart';

// A project's Decisions view (the decisions page's view, find and built
// states): its decisions by where they stand, Find, and each one opening in
// the side panel beside the list.

/// How a project's Decisions view's header counts its decisions after
/// [project], its name: how many wait on you, how many you answered,
/// waiting on their agents, and how many are settled and built, each left
/// out at none (decisions-app.md, A38's answer 6; design page 2's round 2).
String decisionsSummary(String project, Iterable<Decision> decisions) {
  var onYou = 0;
  var answered = 0;
  var settled = 0;
  var built = 0;
  for (final decision in decisions) {
    switch (decision.state) {
      case DecisionState.waiting || DecisionState.notBlocking
          when decision.onAgent:
        answered++;
      case DecisionState.waiting:
        onYou++;
      case DecisionState.notBlocking:
        break;
      case DecisionState.settled:
        settled++;
      case DecisionState.built:
        built++;
    }
  }
  return [
    project,
    if (onYou > 0) '$onYou wait on you',
    if (answered > 0) '$answered answered',
    if (settled > 0) '$settled settled',
    if (built > 0) '$built built',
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
/// found, and Escape clears it (decisions-app.md, A38's answer 8).
class DecisionsFind extends HookConsumerWidget {
  const DecisionsFind({super.key, required this.project});

  final Project project;

  /// Its width (`.dv-find`).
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
        width: width,
        height: 30,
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
/// then its decisions by where they stand, Waiting, Not blocking, Settled
/// and Built, each newest first, and Settled by topic with the newest topic
/// open. While Find looks, what it found, by where each stands, and in place
/// of the tabs and chips, where it looks. A row opens its decision in the
/// side panel, beside the list (the view state's last rule), which narrows
/// its rows to two lines (the built state). Another tab or topic, or Find,
/// cross-fades the list in, and within it rows open in, fold away and glide
/// (motion.md).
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
                  child: SingleChildScrollView(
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
          child: SingleChildScrollView(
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

/// The view's decisions as its tab and topic show them (How it behaves 2
/// and 5): Waiting, with a line when nothing waits, Not blocking and
/// Settled while they hold any, and Built, with a line while nothing is
/// built; each newest first. With every topic shown, Settled goes by topic,
/// the newest topic open with its three newest rows, and the rest of its
/// rows a click away. A page's questions that wait on you stand under
/// their page, in page order, where its oldest stands (round 2 of design
/// page 2, rview 3).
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

  /// How many of an open topic's rows show until you ask for the rest.
  static const _firstRows = 3;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final topic = shown.topic;
    final pages = ref.watch(agentPagesProvider).value ?? const <AgentPage>[];
    final listed = _newestFirst([
      for (final decision in decisions)
        if (topic == null || decision.topic == topic) decision,
    ]);
    List<Decision> standing(DecisionState state) => [
      for (final decision in listed)
        if (decision.state == state && !decision.onAgent) decision,
    ];
    // What waits on you, the oldest first, and then what you answered,
    // waiting on its agent (design page 2's round 2).
    final waiting = standing(DecisionState.waiting).reversed.toList();
    final answered = [
      for (final decision in listed)
        if (decision.onAgent) decision,
    ];
    final notBlocking = standing(DecisionState.notBlocking);
    final settled = standing(DecisionState.settled);
    final built = standing(DecisionState.built);
    final tab = shown.tab;
    final all = tab == DecisionsTab.all;
    Widget row(Decision decision) => _DecisionRow(
      key: ValueKey(decision.id),
      decision: decision,
      look: look,
    );
    return GlideColumn(
      children: [
        if (all || tab == DecisionsTab.open) ...[
          _Section(
            'Waiting on you',
            waiting.length,
            key: const ValueKey('waiting'),
          ),
          if (waiting.isEmpty)
            const _None('Nothing waits on you.', key: ValueKey('no waiting')),
          ..._byPage(ref, waiting, pages, row),
          if (answered.isNotEmpty) ...[
            _Section(
              'Answered, waiting on its agent',
              answered.length,
              key: const ValueKey('answered'),
            ),
            for (final decision in answered) row(decision),
          ],
          if (notBlocking.isNotEmpty) ...[
            _Section(
              'Not blocking',
              notBlocking.length,
              key: const ValueKey('not blocking'),
            ),
            for (final decision in notBlocking) row(decision),
          ],
        ],
        if ((all && settled.isNotEmpty) || tab == DecisionsTab.settled) ...[
          _Section('Settled', settled.length, key: const ValueKey('settled')),
          if (topic != null)
            for (final decision in settled) row(decision)
          else
            ..._byTopic(settled, row),
        ],
        if (all || tab == DecisionsTab.built) ...[
          _Section('Built', built.length, key: const ValueKey('built')),
          if (built.isEmpty)
            const _None(
              'Nothing built yet. A settled decision moves here once one of '
              'its commits is on main.',
              key: ValueKey('none built'),
            ),
          for (final decision in built) row(decision),
        ],
      ],
    );
  }

  /// [waiting], the oldest first, each page's questions gathered under its
  /// row where the oldest of them stands, in page order (rview 3), as Needs
  /// you gathers them ([byPage]). A click on the page's row opens it at the
  /// first, as Open page and Needs you's page do (rlist 8, rnext 4).
  List<Widget> _byPage(
    WidgetRef ref,
    List<Decision> waiting,
    List<AgentPage> pages,
    Widget Function(Decision decision) row,
  ) => [
    for (final (page, questions) in byPage(waiting, (each) => each, pages))
      if (page == null)
        row(questions.single)
      else ...[
        for (final (index, question) in questionsInPageOrder(
          questions,
          ref.watch(pageReadingProvider(page.id)),
        ).indexed) ...[
          if (index == 0)
            _GroupRow(
              key: ValueKey(('page', page.id)),
              glyph: Glyphs.web,
              label: page.topicLabel,
              info:
                  '${page.file} · ${questions.length} '
                  '${questions.length == 1 ? 'waits' : 'wait'} on you',
              onTap: () =>
                  ref.read(sidePanelProvider.notifier).open(question.id),
            ),
          row(question),
        ],
      ],
  ];

  /// [settled], newest first, by topic (How it behaves 5): each topic's
  /// row, the newest topic first and open, with its three newest rows and
  /// the rest a click away, the others closed until you open them.
  List<Widget> _byTopic(
    List<Decision> settled,
    Widget Function(Decision decision) row,
  ) {
    final topics = <String, List<Decision>>{};
    for (final decision in settled) {
      (topics[decision.topic] ??= []).add(decision);
    }
    return [
      for (final (index, MapEntry(key: topic, value: rows))
          in topics.entries.indexed) ...[
        _GroupRow(
          key: ValueKey('topic $topic'),
          label: topicLabelOf(topic),
          info: _groupInfo(rows, look.now),
          open: (index == 0) != shown.flipped.contains(topic),
          onTap: () => views.flip(topic),
        ),
        if ((index == 0) != shown.flipped.contains(topic)) ...[
          for (final decision
              in shown.whole.contains(topic) ? rows : rows.take(_firstRows))
            row(decision),
          if (!shown.whole.contains(topic) && rows.length > _firstRows)
            _MoreRow(
              key: ValueKey('more $topic'),
              words:
                  '${rows.length - _firstRows} more in ${topicLabelOf(topic)}',
              onTap: () => views.showWhole(topic),
            ),
        ],
      ],
    ];
  }

  /// How a topic's row of Settled counts [rows], newest first, and says
  /// when they settled: their time when they settled together, as a
  /// design page's round settles its questions, else the newest's.
  static String _groupInfo(List<Decision> rows, DateTime now) {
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
}

/// When [at] was, as a row of the Decisions view stamps it (the decisions
/// page's `.dv-r .w`): the time on its day, and its date before that, with
/// its year once it isn't this year's.
String _rowStamp(DateTime at, DateTime now) =>
    daysUntil(at, now) == 0 ? stampLabel(at, now) : dayLabel(at, now);

/// What Find found (the decisions page's find state), by where each stands,
/// each part as the list without Find has it: what waits on you the oldest
/// first, and the others newest first, with nothing found said so.
class _FoundList extends StatelessWidget {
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
  Widget build(BuildContext context) {
    final found = this.found;
    if (found == null) return const SizedBox.shrink();
    final matches = {for (final (decision, match) in found) decision.id: match};
    final listed = _newestFirst([for (final (decision, _) in found) decision]);
    // Each part as the list's: what waits on you, the oldest first, then
    // what you answered, then Not blocking (design page 2's round 2).
    List<Widget> part(
      String name,
      bool Function(Decision decision) holds, {
      bool oldestFirst = false,
    }) {
      final rows = [
        for (final decision in oldestFirst ? listed.reversed : listed)
          if (holds(decision)) decision,
      ];
      return [
        if (rows.isNotEmpty)
          _Section(name, rows.length, key: ValueKey('found $name')),
        for (final decision in rows)
          _DecisionRow(
            key: ValueKey(decision.id),
            decision: decision,
            look: look,
            match: matches[decision.id],
          ),
      ];
    }

    return GlideColumn(
      children: [
        if (found.isEmpty)
          _None(
            'No decision holds “$find”.',
            key: const ValueKey('none found'),
          ),
        ...part('Waiting on you', (each) => each.needsYou, oldestFirst: true),
        ...part('Answered, waiting on its agent', (each) => each.onAgent),
        ...part(
          'Not blocking',
          (each) => each.state == DecisionState.notBlocking && each.onYou,
        ),
        ...part('Settled', (each) => each.state == DecisionState.settled),
        ...part('Built', (each) => each.state == DecisionState.built),
      ],
    );
  }
}

/// A part's heading in the list (the decisions page's `.dv-l .sec`): its
/// name, and how many it holds after it.
class _Section extends StatelessWidget {
  const _Section(this.name, this.count, {super.key});

  final String name;
  final int count;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 4),
      child: Row(
        spacing: 6,
        children: [
          Text(
            name.toUpperCase(),
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w600,
              height: 1.3,
              letterSpacing: .08 * FontSizes.xs,
              color: palette.ink3,
            ),
          ),
          Text(
            '$count',
            style: TextStyle(
              fontSize: FontSizes.xs,
              fontWeight: FontWeight.w500,
              height: 1.3,
              color: palette.ink3,
            ),
          ),
        ],
      ),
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

/// A topic's row in Settled (the decisions page's `.dv-g`): its chevron,
/// which turns down as it opens, its name, how many settled and when.
/// Clicking it opens the topic, or closes it, its rows opening downward
/// from it and folding back into it (motion.md). A page's row over its
/// questions (round 2 of design page 2, rview 3) has the page's [glyph],
/// still, in the chevron's place, and opens nothing in the list.
class _GroupRow extends HookWidget {
  const _GroupRow({
    super.key,
    required this.label,
    required this.info,
    this.open = false,
    this.glyph,
    required this.onTap,
  });

  final String label;
  final String info;
  final bool open;

  /// A page's glyph, for a page's row.
  final GlyphData? glyph;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final motion = Motion.of(context);
    final hovered = useState(false);
    final glyph = this.glyph;
    return _Clickable(
      hovered: hovered,
      label: label,
      expanded: glyph == null ? open : null,
      onTap: onTap,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, _) => Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          decoration: BoxDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
            borderRadius: BorderRadius.circular(Radii.control),
          ),
          child: Row(
            children: [
              if (glyph != null)
                Glyph(glyph, size: 12, color: palette.ink4)
              else
                AnimatedRotation(
                  turns: open ? .25 : 0,
                  duration: motion.short,
                  curve: Motion.curve,
                  child: Glyph(
                    Glyphs.chevronRight,
                    size: 12,
                    color: palette.ink4,
                  ),
                ),
              const SizedBox(width: 8),
              Text(
                label,
                maxLines: 1,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  fontWeight: FontWeight.w500,
                  color: palette.ink2,
                ),
              ),
              const SizedBox(width: 8),
              Flexible(
                child: Text(
                  info,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: FontSizes.s,
                    color: Color.lerp(palette.ink3, palette.ink2, t),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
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
    return _Clickable(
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

/// [child] as a button for the pointer, a tap and screen readers, named
/// [label], which tells [hovered] while the pointer is on it.
class _Clickable extends StatelessWidget {
  const _Clickable({
    required this.hovered,
    required this.label,
    this.selected,
    this.expanded,
    required this.onTap,
    required this.child,
  });

  final ValueNotifier<bool> hovered;
  final String label;
  final bool? selected;
  final bool? expanded;
  final VoidCallback onTap;
  final Widget child;

  @override
  Widget build(BuildContext context) => TouchTarget(
    child: Semantics(
      button: true,
      label: label,
      selected: selected,
      expanded: expanded,
      onTap: onTap,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: child,
        ),
      ),
    ),
  );
}

/// How a decision's answer column is marked (the decisions page's `.m`): a
/// waiting one's recommendation, a not-blocking one's option its agent goes
/// on with, your answer or note one waits on its agent with (round 2's
/// `.m.ans`), a settled one's choice, or a built one's.
enum _Mark { recommended, goesOn, answered, settled, built }

/// What a row says a decision goes with, and its mark (How it behaves 3):
/// the recommendation while it waits, the option its agent goes on with
/// meanwhile, the settle's choice, with how many commits built it once
/// built, and a check's answer given, Done or Approved. While it waits on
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

/// [line] from a little before [find]'s first match, case aside, cut at a
/// word with … where it was cut, so that the match shows on one line.
String _excerpt(String line, String find) {
  const before = 40;
  final at = line.toLowerCase().indexOf(find.toLowerCase());
  if (at <= before) return line;
  final start = line.indexOf(' ', at - before) + 1;
  return '…${line.substring(start <= 0 || start > at ? at : start)}';
}

/// Whether [unit] is part of a word, a letter or a figure, as a mark runs
/// to its word's end.
bool _inWord(String unit) =>
    RegExp(r'[\p{L}\p{N}]', unicode: true).hasMatch(unit);

/// [text] in spans, with each match of [find], case aside, marked in
/// [mark] to the end of its word (the find state's `mark`).
List<TextSpan> _markedSpans(String text, String find, TextStyle mark) {
  final wanted = find.toLowerCase();
  if (wanted.isEmpty) return [TextSpan(text: text)];
  final lower = text.toLowerCase();
  final spans = <TextSpan>[];
  var from = 0;
  while (from < text.length) {
    final at = lower.indexOf(wanted, from);
    if (at < 0) break;
    var end = at + wanted.length;
    while (end < text.length && _inWord(text[end])) {
      end++;
    }
    if (at > from) spans.add(TextSpan(text: text.substring(from, at)));
    spans.add(TextSpan(text: text.substring(at, end), style: mark));
    from = end;
  }
  if (from < text.length) spans.add(TextSpan(text: text.substring(from)));
  return spans;
}

/// [text] on one line, ending in … where it runs out of room, with what
/// Find looks for, [find], marked on the accent's tint.
class _Marked extends StatelessWidget {
  const _Marked(this.text, {required this.find, required this.style});

  final String text;
  final String find;
  final TextStyle style;

  @override
  Widget build(BuildContext context) => Text.rich(
    TextSpan(
      children: _markedSpans(
        text,
        find,
        TextStyle(backgroundColor: Palette.of(context).accentSoft),
      ),
    ),
    maxLines: 1,
    softWrap: false,
    overflow: TextOverflow.ellipsis,
    style: style,
  );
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
  });

  final Decision decision;
  final _RowLook look;

  /// Where Find found it, while it looks.
  final DecisionMatch? match;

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
                    _excerpt(line, look.find),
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
    return _Clickable(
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
          _Mark.answered => palette.ink4,
        },
        border: mark == _Mark.goesOn
            ? Border.all(color: palette.ink3, width: 1.5)
            : null,
      ),
    );
  }
}
