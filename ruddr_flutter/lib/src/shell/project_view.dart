import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:flutter_riverpod/misc.dart' show ProviderListenable;
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/decision.dart';
import '../model/project.dart';
import '../model/thread.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../theme/form_factor.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'attention.dart';
import 'chat_avatar.dart';
import 'chat_menu.dart';
import 'chat_pages.dart';
import 'composer.dart';
import 'context_donut.dart';
import 'copy_button.dart';
import 'find_field.dart';
import 'flags_fold.dart';
import 'input_while_shown.dart';
import 'list_groups.dart' show FoldHead;
import 'message_images.dart';
import 'message_text.dart';
import 'notes_state.dart';
import 'open_chat.dart';
import 'post_issue.dart';
import 'project_colour.dart';
import 'project_decisions.dart';
import 'project_rename.dart';
import 'files_view.dart';
import 'project_work.dart';
import 'rail_state.dart';
import 'send_note.dart';
import 'team.dart';
import 'time.dart';
import 'window_bar.dart';
import 'on_its_way.dart';

// A project's views in the chat area (the shell page, project and notes;
// the decisions page, view): its Overview, the tree of its chats, its
// Decisions, and its Notes.

/// [folder] as the page writes a folder: your home as ~.
String homeShortened(String folder) =>
    folder.replaceFirst(RegExp(r'^/home/[^/]+(?=/|$)'), '~');

/// How the Overview's header counts a project's chats and agents, with its
/// folder after them.
String overviewSummary({
  required int chats,
  required int agents,
  required String folder,
}) => [
  '$chats ${chats == 1 ? 'chat' : 'chats'}',
  '$agents ${agents == 1 ? 'agent' : 'agents'}',
  homeShortened(folder),
].join(' · ');

/// One of [project]'s views, [page], with its header: its Overview, its
/// Decisions, its Pages, with Find and the style button, its Notes, or its
/// Code, its folder after its name and its switch after them (A115). It
/// takes the keyboard, clicks and taps only while the chat area shows it.
class ProjectPageView extends ConsumerWidget {
  const ProjectPageView({super.key, required this.project, required this.page});

  final Project project;
  final ProjectPage page;

  /// How tall its header is, as a chat's is.
  static const header = 49.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    return InputWhileShown(
      shows: (ref) => switch (ref.read(openPageProvider)) {
        (final shown, final page) =>
          shown.id == project.id && page == this.page,
        null => false,
      },
      child: ColoredBox(
        color: palette.page,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            WindowDrag(
              child: Container(
                height: header,
                padding: const EdgeInsets.symmetric(horizontal: 20),
                decoration: BoxDecoration(
                  border: PixelBorder.of(
                    context,
                    bottom: BorderSide(color: palette.line),
                  ),
                ),
                child: WindowRow(
                  children: [
                    Expanded(
                      child: switch (page) {
                        ProjectPage.overview => _OverviewHeader(
                          project: project,
                        ),
                        ProjectPage.decisions => _DecisionsHeader(
                          project: project,
                        ),
                        ProjectPage.pages => _WithFind(
                          heading: _Heading(
                            title: 'Pages',
                            detail: project.name,
                          ),
                          find: PagesFind(project: project.id),
                          action: const PagesStyleButton(),
                        ),
                        ProjectPage.notes => _WithFind(
                          heading: _Heading(
                            title: 'Notes',
                            detail: project.name,
                          ),
                          find: NotesFind(project: project),
                          action: NewNoteButton(project: project),
                        ),
                        // The heading and the switch take the room up to
                        // Files' actions, so they stand at the end: a loose
                        // Flexible beside a Spacer kept half of it (L208).
                        ProjectPage.code => Row(
                          children: [
                            Expanded(
                              child: Row(
                                children: [
                                  Flexible(
                                    child: _Heading(
                                      title: ProjectPage.code.label,
                                      detail:
                                          '${project.name} · ${homeShortened(project.folder)}',
                                      fills: false,
                                    ),
                                  ),
                                  const SizedBox(width: 18),
                                  CodeSwitch(project: project.id),
                                ],
                              ),
                            ),
                            FilesHeadActions(project: project.id),
                          ],
                        ),
                      },
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: switch (page) {
                ProjectPage.overview => ProjectOverview(project: project),
                ProjectPage.decisions => ProjectDecisions(project: project),
                ProjectPage.pages => ChatPagesList.ofProject(
                  project: project.id,
                  wide: true,
                ),
                ProjectPage.notes => ProjectNotes(project: project),
                ProjectPage.code => ProjectCode(project: project),
              },
            ),
          ],
        ),
      ),
    );
  }
}

/// A view's header with its Find, Decisions', Pages' and Notes': its
/// [heading], then Find, then its [action] when it has one. Find takes its
/// own width while the heading keeps half of their room, and half of it in
/// a narrower window, as in the phone's app bar ([FindField.besideTitle]),
/// so that nothing runs past the header's end (L155).
class _WithFind extends StatelessWidget {
  const _WithFind({required this.heading, required this.find, this.action});

  final Widget heading;
  final Widget find;
  final Widget? action;

  /// The room between the heading and Find.
  static const _gap = 10.0;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      Expanded(
        child: LayoutBuilder(
          builder: (context, room) => Row(
            children: [
              Expanded(child: heading),
              const SizedBox(width: _gap),
              SizedBox(
                width: FindField.besideTitle(room.maxWidth - _gap),
                child: find,
              ),
            ],
          ),
        ),
      ),
      if (action case final action?) ...[const SizedBox(width: 8), action],
    ],
  );
}

/// A view's name and, muted after it, what it is of (app.css's `.ch-name`):
/// the name takes the room it needs, and the rest gives way first; in less
/// room than the name needs, it ends in … too. [named] stands in the
/// name's place, and [detailed] in the rest's, each in its type, when
/// given: the Overview's project's name, which renames it, and Renaming…
/// while it does.
class _Heading extends StatelessWidget {
  const _Heading({
    required this.title,
    required this.detail,
    this.fills = true,
    this.named,
    this.detailed,
  });

  final String title;
  final String detail;
  final Widget Function(TextStyle style)? named;
  final Widget Function(TextStyle style)? detailed;

  /// Whether it takes its room's width, or only what it needs, as Code's
  /// does with its switch after it.
  final bool fills;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final titled = TextStyle(
      fontSize: FontSizes.l,
      fontWeight: FontWeight.w600,
      color: palette.ink,
    );
    final muted = TextStyle(fontSize: FontSizes.s, color: palette.ink3);
    return LayoutBuilder(
      builder: (context, room) => Row(
        mainAxisSize: fills ? MainAxisSize.max : MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        children: [
          ConstrainedBox(
            constraints: BoxConstraints(maxWidth: room.maxWidth),
            child:
                named?.call(titled) ??
                Text(
                  title,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: titled,
                ),
          ),
          Flexible(
            child: Padding(
              padding: const EdgeInsets.only(left: 8),
              child:
                  detailed?.call(muted) ??
                  Text(
                    detail,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
                    style: muted,
                  ),
            ),
          ),
        ],
      ),
    );
  }
}

/// The Decisions view's header (the decisions page's view state): Decisions,
/// and muted after it the project with how many of its decisions are open,
/// settled and built, and Find at its right.
class _DecisionsHeader extends ConsumerWidget {
  const _DecisionsHeader({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final summary = ref.watch(
      decisionsProvider.select(
        (decisions) => decisionsSummary(project.name, [
          for (final decision in decisions.value ?? const <Decision>[])
            if (decision.project == project.id) decision,
        ]),
      ),
    );
    return _WithFind(
      heading: _Heading(title: 'Decisions', detail: summary),
      find: DecisionsFind(project: project),
    );
  }
}

/// How many chats and agents [project] has among [chats], as its
/// Overview's header counts them: its chats listed, but its archived ones
/// (design page 17, parchived), and each with its members.
({int chats, int agents}) projectCounts(List<Chat> chats, ProjectId project) {
  final its = [
    for (final chat in chats)
      if (chat.projectId == project) chat,
  ];
  final listed = [
    for (final chat in listedChats(its))
      if (!chat.archived) chat,
  ];
  return (
    chats: listed.length,
    agents: [
      for (final chat in listed) ...[chat, ...membersOf(chat, its)],
    ].length,
  );
}

/// The Overview's header: the project's dot, which opens its colour (A94),
/// its name, which renames it ([ProjectName]), how many chats and agents it
/// has and its folder, Renaming… in their place while it renames. It has no
/// +: a new chat comes from Chats' + (navigation.md, *One + per page*).
class _OverviewHeader extends ConsumerWidget {
  const _OverviewHeader({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:chats, :agents) = ref.watch(
      chatsProvider.select(
        (chats) => projectCounts(chats.value ?? const <Chat>[], project.id),
      ),
    );
    final renaming = ref.watch(projectRenamingProvider(project.id)) != null;
    return Row(
      children: [
        ProjectColourDot(project: project),
        const SizedBox(width: 8),
        Expanded(
          child: _Heading(
            title: project.name,
            named: (style) => ProjectName(project: project, style: style),
            detail: overviewSummary(
              chats: chats,
              agents: agents,
              folder: project.folder,
            ),
            detailed: renaming
                ? (style) => RenamingWords(project: project.id, style: style)
                : null,
          ),
        ),
      ],
    );
  }
}

/// A project's Overview (the shell page, project, note 5): the pause sheet's
/// tree, each chat its coordinator's row, by activity, with its members
/// under it, the oldest first, and a line between chats. A row that comes
/// opens in at its place, and one that goes folds away (motion.md). Under
/// them, its archived chats' foot, the list's own ([ArchivedFoot]), folded
/// until you open it, which opens their rows under it, the latest archived
/// first, and folds them back (polish.md, *14*); another project's starts
/// folded.
class ProjectOverview extends HookConsumerWidget {
  const ProjectOverview({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // Its project's chats as they draw, so that a change elsewhere in the
    // list, or one that tells you saw one of them, builds none of it
    // (A181).
    final chats = ref
        .watch(
          chatsProvider.select(
            (chats) => DrawnChats([
              for (final chat in chats.value ?? const <Chat>[])
                if (chat.projectId == project.id) chat,
            ]),
          ),
        )
        .chats;
    final all = listedChats(byActivity(chats));
    final listed = [
      for (final chat in all)
        if (!chat.archived) chat,
    ];
    final archived = [
      for (final chat in all)
        if (chat.archivedAt != null) chat,
    ]..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));
    // The project whose archived chats are open, so that another's starts
    // folded.
    final openIn = useState<ProjectId?>(null);
    final open = openIn.value == project.id;
    final palette = Palette.of(context);
    return GlideScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
      child: Align(
        alignment: Alignment.topLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 960),
          child: GlideColumn(
            children: [
              for (final (index, chat) in listed.indexed) ...[
                if (index > 0)
                  PixelLine(
                    key: ValueKey(('line', chat.id)),
                    margin: const EdgeInsets.symmetric(
                      horizontal: 6,
                      vertical: 7,
                    ),
                    color: palette.line,
                  ),
                TreeRow(key: ValueKey(('chat', chat.id)), chat: chat),
                for (final member in membersOf(chat, chats))
                  TreeRow(
                    key: ValueKey(('member', member.id)),
                    chat: member,
                    coordinator: chat,
                  ),
              ],
              // Its archived chats under the rest (design page 17,
              // parchived), the latest archived first, once their foot
              // opens them, as the list's open under its own
              // ([ArchivedChats]): how many beside Archived, the room
              // being the window's, and the rows coming into sight as
              // they open (L362).
              if (archived.isNotEmpty)
                Padding(
                  key: const ValueKey('archived'),
                  padding: const EdgeInsets.only(top: 8),
                  child: KeptInSight(
                    kept: open,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        ArchivedFoot(
                          count: archived.length,
                          open: open,
                          countBeside: true,
                          onTap: () => openIn.value = open ? null : project.id,
                        ),
                        Fold(
                          child: open
                              ? GlideColumn(
                                  children: [
                                    for (final chat in archived)
                                      _ArchivedRow(
                                        key: ValueKey(chat.id),
                                        chat: chat,
                                        members: membersOf(chat, chats).length,
                                      ),
                                  ],
                                )
                              : null,
                        ),
                      ],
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

/// An archived chat in its project's Overview (design page 17's `.ar`): its
/// avatar, its name, its team or its agent muted after it, when it was
/// archived, Reopen, and its menu, which holds Reopen and Delete, and which
/// a right-click on it opens too. A tap
/// opens the chat, Reopen at its foot. Its columns stand as drawn while the
/// row has room for them beside a name; narrower, as on the phone, when it
/// was archived goes under its name, and Reopen and its menu follow it.
class _ArchivedRow extends HookConsumerWidget {
  const _ArchivedRow({super.key, required this.chat, required this.members});

  final Chat chat;

  /// How many members it has, which go and come back with it.
  final int members;

  /// The room its drawn columns take, each with its gap: when it was
  /// archived, Reopen and its menu.
  static const _columns = 10 + 240 + 10 + 92 + 10 + 28.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(ref.watch(clockProvider), archivedLabelChanges);
    final who = switch (members) {
      0 => ref.watch(agentProvider(chat.kind)).name,
      1 => 'coordinator and 1 member',
      _ => 'coordinator and $members members',
    };
    final name = Text.rich(
      TextSpan(
        text: chat.name,
        style: TextStyle(fontWeight: FontWeight.w500, color: palette.ink),
        children: [
          TextSpan(
            text: '  $who',
            style: TextStyle(fontWeight: FontWeight.w400, color: palette.ink3),
          ),
        ],
      ),
    );
    final archived = Text(
      'archived ${archivedAgoLabel(chat.archivedAt ?? now, now)}',
      style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
    );
    final reopen = Button(
      label: 'Reopen',
      small: true,
      onPressed: () => ref.read(chatActionsProvider).reopen(chat.id),
    );
    final menu = ChatMenuButton(chat: chat.id);
    // A right-click on it opens the menu its ⋯ does, under the pointer
    // (navigation.md, *Doors, menus and keys*, rule 2).
    return RightClickMenu(
      menu: (context, asked) => ChatMenu(chat: chat.id, openOn: asked),
      child: LayoutBuilder(
        builder: (context, room) => TreeRowFrame(
          chat: chat,
          member: false,
          height: 44,
          hangFrom: 0,
          ring: palette.page,
          onTap: () => ref.read(openChatIdProvider.notifier).open(chat.id),
          children: room.maxWidth >= TreeColumns._least + _columns
              ? [
                  Expanded(child: name),
                  const SizedBox(width: 10),
                  SizedBox(width: 240, child: archived),
                  const SizedBox(width: 10),
                  SizedBox(
                    width: 92,
                    child: Align(
                      alignment: Alignment.centerLeft,
                      child: reopen,
                    ),
                  ),
                  const SizedBox(width: 10),
                  SizedBox(width: 28, child: Center(child: menu)),
                ]
              : [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [name, archived],
                    ),
                  ),
                  const SizedBox(width: 10),
                  reopen,
                  const SizedBox(width: 4),
                  menu,
                ],
        ),
      ),
    );
  }
}

/// What the Overview's rows show at their width: the drawing's columns
/// while they leave the step room for a few words. Narrower, the cache goes
/// first, then the context, then hc's word, and the name narrows last, so
/// that every row keeps the same columns at the same places.
@immutable
class TreeColumns {
  const TreeColumns._({
    required this.word,
    required this.context,
    required this.cache,
    required this.narrower,
  });

  /// The columns of rows [width] wide.
  factory TreeColumns.at(double width) {
    var room = width - _least - _stepLeast;
    // A column that goes takes those after it, however little room they
    // would need, so that they go in their order as the row narrows.
    bool fits(double column) {
      if (room < column) {
        room = double.negativeInfinity;
        return false;
      }
      room -= column;
      return true;
    }

    return TreeColumns._(
      word: fits(_word),
      context: fits(_context),
      cache: fits(_cache),
      narrower: switch (width - _least - _stepLeast) {
        < 0 && final short => -short,
        _ => 0,
      },
    );
  }

  /// A row's room for its avatar, name and gaps, with its margins: a
  /// chat's and a member's alike, so that their columns line up.
  static const _least = 248.0;

  /// The room each column takes, with its gap.
  static const _word = 66.0;
  static const _context = 54.0;
  static const _cache = 186.0;

  /// The room the step keeps before a column goes: a few words.
  static const _stepLeast = 120.0;

  final bool word;
  final bool context;
  final bool cache;

  /// How much narrower than the drawing's the name is.
  final double narrower;
}

/// An agent's row in the Overview's tree (app.css's `.ptree.ov .pt-r`): its
/// avatar, its name, a chat's in bold or a member's in its team, and its
/// vendor muted; hc's word for it; its status message as the step, or why
/// it stopped, or since when it is paused; its context; and its cache, with
/// when the idle rule compacts it, each column there while the row's width
/// has room for it ([TreeColumns]). A member's row hangs under its chat's.
/// Tapping a row opens that agent's chat, a member's in place; a
/// right-click, or a long press on the phone, opens its chat's menu.
class TreeRow extends HookConsumerWidget {
  const TreeRow({super.key, required this.chat, this.coordinator});

  final Chat chat;

  /// Its chat's coordinator, when it is a member.
  final Chat? coordinator;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final coordinator = this.coordinator;
    final member = coordinator != null;
    final ended = hasEnded(chat);
    final pausedAt = chat.pausedAt;
    final agent = ref.watch(agentProvider(chat.kind));
    final now = useTime(ref.watch(clockProvider), (now) {
      final changes = [
        ?overviewCacheLabelChanges(chat, agent, now),
        if (pausedAt != null) ?stampLabelChanges(pausedAt, now),
      ];
      return changes.isEmpty
          ? null
          : changes.reduce((a, b) => a.isBefore(b) ? a : b);
    });
    final word = isStarting(chat) ? '' : StatusWord.of(chat, ended: ended).$1;
    final cache = overviewCacheLabel(chat, agent, now);
    final muted = TextStyle(color: palette.ink3);
    final step = switch (chat) {
      Chat(state: AgentState.stopped, :final stop?) => Text(
        stopReason(stop, agent, interruption: chat.interruption),
        style: muted,
      ),
      _ when pausedAt != null => Text(sinceLabel(pausedAt, now), style: muted),
      // What it says it does, as its bubble reads it (A69).
      _ => MessageLine(chat.status ?? '', style: muted),
    };
    // A right-click on it opens its chat's menu, the one its chat's ⋯
    // does, under the pointer, and on the phone a long press its sheet
    // (navigation.md, *Doors, menus and keys*, rule 2): a member's its
    // own, a coordinator's its team's.
    return RightClickMenu(
      menu: (context, asked) => ChatMenu(chat: chat.id, openOn: asked),
      child: LayoutBuilder(
        builder: (context, constraints) {
          final columns = TreeColumns.at(constraints.maxWidth);
          return TreeRowFrame(
            chat: chat,
            member: member,
            height: member ? 26 : 30,
            hangFrom: 8,
            ring: palette.page,
            dim: ended,
            onTap: () => ref.read(openChatIdProvider.notifier).open(chat.id),
            children: [
              SizedBox(
                width: math.max(0, (member ? 164 : 190) - columns.narrower),
                child: Text.rich(
                  TextSpan(
                    children: [
                      if (coordinator != null)
                        TextSpan(text: teamNameOf(chat, coordinator))
                      else
                        TextSpan(
                          text: chat.name,
                          style: TextStyle(
                            fontWeight: FontWeight.w500,
                            // Muted until its agent titles it.
                            color: chat.titled ? palette.ink : palette.ink3,
                          ),
                        ),
                      TextSpan(text: ' · ${agent.name}', style: muted),
                    ],
                  ),
                ),
              ),
              if (columns.word) ...[
                const SizedBox(width: 10),
                SizedBox(width: 56, child: Text(word)),
              ],
              const SizedBox(width: 10),
              Expanded(child: step),
              if (columns.context) ...[
                const SizedBox(width: 10),
                SizedBox(width: 44, child: ContextFigure(chat.context)),
              ],
              if (columns.cache) ...[
                const SizedBox(width: 10),
                SizedBox(
                  width: 176,
                  child: Text.rich(
                    TextSpan(
                      style: muted,
                      children: [
                        TextSpan(text: cache.cache),
                        if (cache.compacts case final compacts?) ...[
                          const TextSpan(text: ', '),
                          TextSpan(
                            text: compacts,
                            style: TextStyle(
                              fontWeight: FontWeight.w500,
                              color: palette.ink2,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}

/// An agent's row in a tree of chats with their members under them (app.css's
/// `.pt-r`), the Overview's ([TreeRow]) and Pause all's sheet's: on the
/// hover's ground while the pointer rests on it, its avatar, a chat's, or
/// for a [member] its team's, hanging from its chat's by a line that starts
/// [hangFrom] above it, then [children] in the row's type. With [onTap] a
/// tap does that.
class TreeRowFrame extends HookWidget {
  const TreeRowFrame({
    super.key,
    required this.chat,
    required this.member,
    required this.height,
    required this.hangFrom,
    required this.ring,
    required this.children,
    this.dim = false,
    this.onTap,
  });

  final Chat chat;

  /// Whether it is a member's row, under its chat's.
  final bool member;

  final double height;

  /// How far above it the line it hangs from starts: as far as the room
  /// between it and the row over it.
  final double hangFrom;

  /// The ground around its avatar (app.css's `--ring`).
  final Color ring;

  /// Whether a member's avatar is drawn faded, as an ended one's.
  final bool dim;

  final VoidCallback? onTap;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final tap = onTap;
    Widget row = StateFade(
      on: hovered.value,
      builder: (context, t, row) => Container(
        height: height,
        padding: EdgeInsets.only(left: member ? 40 : 6, right: 8),
        decoration: BoxDecoration(
          color: palette.hoverRaised.withValues(
            alpha: palette.hoverRaised.a * t,
          ),
          borderRadius: BorderRadius.circular(Radii.control(height)),
        ),
        child: row,
      ),
      child: DefaultTextStyle.merge(
        style: TextStyle(fontSize: FontSizes.s, color: palette.ink2),
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        child: Stack(
          clipBehavior: Clip.none,
          children: [
            if (member)
              // The line from its chat's avatar down to it (app.css's
              // `.pt-r.m::before`), to its middle.
              Positioned(
                left: -23,
                top: -hangFrom,
                width: 12,
                bottom: height / 2,
                child: CustomPaint(
                  painter: HangLine(
                    color: palette.line2,
                    ratio: lineRatioOf(context),
                  ),
                ),
              ),
            Row(
              children: [
                SizedBox(
                  width: member ? 16 : 24,
                  child: Center(
                    child: member
                        ? MemberAvatar(member: chat, ring: ring, dim: dim)
                        : ChatAvatar(chat: chat, size: 24, ring: ring),
                  ),
                ),
                const SizedBox(width: 10),
                ...children,
              ],
            ),
          ],
        ),
      ),
    );
    row = MouseRegion(
      cursor: tap == null ? MouseCursor.defer : SystemMouseCursors.click,
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: tap == null
          ? row
          : GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: tap,
              child: row,
            ),
    );
    return tap == null ? row : TouchTarget(child: row);
  }
}

/// The line a member's row hangs from: down from above it, then along to
/// it, with a rounded corner, in the Overview's tree and in Bring in's list.
/// Where it has a [ratio], on whole pixels of the screen, as [PixelBorder]
/// draws a box's sides and corners.
class HangLine extends CustomPainter {
  const HangLine({required this.color, required this.ratio});

  final Color color;

  /// The screen's pixels a point, where its line lands on whole pixels of
  /// the screen (lineRatioOf).
  final double? ratio;

  /// How far its elbow bends: a line's curve, no box's corner.
  static const _bend = 4.0;

  @override
  void paint(Canvas canvas, Size size) {
    if (ratio case final ratio?) {
      _paintOnPixels(canvas, size, ratio);
      return;
    }
    const bend = _bend;
    final path = Path()
      ..moveTo(.5, 0)
      ..lineTo(.5, size.height - bend)
      ..arcToPoint(
        Offset(.5 + bend, size.height - .5),
        radius: const Radius.circular(bend),
        clockwise: false,
      )
      ..lineTo(size.width, size.height - .5);
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 1,
    );
  }

  /// Down and along not smoothed, a whole pixel of a screen that draws
  /// [ratio] pixels a point thick, so that the rasterizer fills whole pixels
  /// in the line's full colour, and the corner smoothed between them, within
  /// its own square.
  void _paintOnPixels(Canvas canvas, Size size, double ratio) {
    final thick = math.max(1, ratio.floorToDouble()) / ratio;
    final sharp = Paint()
      ..color = color
      ..isAntiAlias = false;
    canvas
      ..drawRect(Rect.fromLTRB(0, 0, thick, size.height - _bend), sharp)
      ..drawRect(
        Rect.fromLTRB(_bend, size.height - thick, size.width, size.height),
        sharp,
      );
    final corner = Rect.fromLTRB(0, size.height - _bend, _bend, size.height);
    canvas
      ..save()
      ..clipRect(corner, doAntiAlias: false)
      ..drawPath(
        Path()
          ..moveTo(thick / 2, corner.top)
          ..arcToPoint(
            Offset(corner.right, size.height - thick / 2),
            radius: Radius.circular(_bend - thick / 2),
            clockwise: false,
          ),
        Paint()
          ..color = color
          ..style = PaintingStyle.stroke
          ..strokeWidth = thick,
      )
      ..restore();
  }

  @override
  bool shouldRepaint(HangLine oldDelegate) =>
      oldDelegate.color != color || oldDelegate.ratio != ratio;
}

/// The notes [notes] shows while its Find looks for [find] (shell.md, *One
/// Find*; L153): those whose title or text hold it, and the one open,
/// which keeps its place while you write in it, as a new one's.
List<Note> notesFound(Notes notes, String find) => [
  for (final note in notes.notes)
    if (note.id == notes.open || findsIn(find, [note.title, note.text])) note,
];

/// Notes' Find, at the right of its header, as Decisions' is, and in the
/// phone's app bar (L153): "Find a note", and how many it shows while it
/// looks ([notesFound]).
class NotesFind extends ConsumerWidget {
  const NotesFind({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(notesFindProvider(project.id));
    final found = ref.watch(
      notesProvider(project.id).select(
        (notes) => find.trim().isEmpty ? null : notesFound(notes, find).length,
      ),
    );
    return FindField(
      hint: 'Find a note',
      text: find,
      onChanged: ref.read(notesFindProvider(project.id).notifier).look,
      found: found,
    );
  }
}

/// The + in a view's head for its new thing, a project's Notes' or the
/// rail's (`RailPlus`), and in the phone's app bar over it (navigation.md,
/// *Doors, menus and keys*, rule 3; *One + per page*): a
/// ghost icon button named [label], its tip [label] with the [keys] that
/// do it, if any; on the phone at its app bar's size, with no tip.
class ViewPlus extends StatelessWidget {
  const ViewPlus({
    super.key,
    required this.label,
    this.keys,
    required this.onPressed,
  });

  final String label;
  final SingleActivator? keys;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => IconButtonGhost(
    glyph: Glyphs.plus,
    label: label,
    keys: keys,
    // At the phone's app bar's size there, as its other buttons.
    small: FormFactor.of(context) != FormFactor.phone,
    onPressed: onPressed,
  );
}

/// + in the head of a project's Notes, and in the phone's app bar over them
/// (navigation.md, *Doors, menus and keys*, rule 3), as Pages' head has its
/// own: its tip "New note", which opens a new note at the top of the list.
class NewNoteButton extends ConsumerWidget {
  const NewNoteButton({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) => ViewPlus(
    label: 'New note',
    // Read as it's pressed: Notes' own list keeps its notes while it
    // shows, and saves what's left as it goes.
    onPressed: () => ref.read(notesProvider(project.id).notifier).add(),
  );
}

/// A project's Notes (the shell page, notes): the last updated first, each
/// a title and some text with the day it was last updated, under its head's
/// + ([NewNoteButton]), which opens a new one at the top. A note opens
/// where it sits as you tap it, its title and text written in place; it is
/// saved a moment after you
/// stop writing, and as you leave it. While Find looks, only the notes it
/// finds show ([notesFound]). A new note opens in at its place, and one
/// that goes folds away, as one Find leaves out does (motion.md).
///
/// Under your notes, its chats' flags (flags.md; design page 25's notes):
/// a fold as the state panel's Flags ([FoldHead]), how many, and how many
/// came since you last opened it, "· 2 new" in the accent, then the flags,
/// the newest first, each a note's card with its chat's face, a dot after
/// the title of each new one. It stays open or folded as you left it
/// ([flagsFoldProvider]). Open as Notes shows, or as you open it, it tells
/// the server you looked ([Backend.openFlags]); what was new as Notes
/// showed stays so while it does.
///
/// It builds only the cards on screen and a little past it, however many
/// notes and flags it holds ([GlideList]; A161).
class ProjectNotes extends HookConsumerWidget {
  const ProjectNotes({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final notes = ref.watch(notesProvider(project.id));
    final shown = notesFound(notes, ref.watch(notesFindProvider(project.id)));
    final yours = [
      for (final note in shown)
        if (!note.isFlag) note,
    ];
    final flags = [
      for (final note in shown)
        if (note.isFlag) note,
    ]..sort((a, b) => _dateOf(b).compareTo(_dateOf(a)));
    final open = ref.watch(
      flagsFoldProvider.select((open) => open.contains(project.id)),
    );
    // The mark as Notes showed, which your look now moves.
    final seenAt = useState(project.flagsSeenAt).value;
    bool fresh(Note flag) =>
        seenAt == null ||
        flag.updatedAt == null ||
        _dateOf(flag).isAfter(seenAt);
    useEffect(() {
      if (open) {
        unawaited(
          ref.read(backendProvider).openFlags(project.id).catchError((
            Object error,
            StackTrace stack,
          ) {
            FlutterError.reportError(
              FlutterErrorDetails(
                exception: error,
                stack: stack,
                library: 'ruddr',
                context: ErrorDescription("while opening a project's flags"),
              ),
            );
          }),
        );
      }
      return null;
    }, [open]);
    final desktop = FormFactor.of(context) != FormFactor.phone;
    // Until they're read, Ruddr's face once they've been on their way a
    // while, and no empty list, nor one after a read that failed, which
    // says so and reads them again on a click; those written here show
    // meanwhile (loading.md).
    final wait = switch (notes) {
      Notes(notes: [_, ...]) => null,
      Notes(read: false) => const ViewReading('Reading your notes'),
      Notes(:final failure?) => ViewFailed.of(
        "Couldn't read your notes",
        failure,
        again: ref.read(notesProvider(project.id).notifier).reread,
      ),
      _ => null,
    };
    final scroll = useWheelGlideController();
    // A new note opens in at the top as you click +: from further down, the
    // list goes there as it does, from the click itself, as a landing does
    // ([jumpThenGlide]), and its title takes the focus once the list is
    // there, so that its field's own reveal never takes the list elsewhere.
    final landedFor = useState<String?>(null);
    ref.listen(notesProvider(project.id).select((notes) => notes.added), (
      was,
      added,
    ) {
      if (added == null || added == was) return;
      if (!scroll.hasClients) {
        landedFor.value = added;
        return;
      }
      final position = scroll.position;
      final top = position.minScrollExtent;
      if (position.pixels <= top) {
        landedFor.value = added;
        return;
      }
      jumpThenGlide(position, top, Motion.of(context).medium).then((_) {
        if (context.mounted) landedFor.value = added;
      });
    });
    return WaitsFor(
      wait: wait,
      // Its column 720 wide at the most, at the left, its padding measured
      // outside the scroll view, as the thread's is: positioned_sliver_list's
      // list under a SliverConstrainedCrossAxis loses its height once it
      // jumps far. Its wheel glides, as every list's does (L132).
      builder: (_) => LayoutBuilder(
        builder: (context, constraints) => GlideScrollView.slivers(
          controller: scroll,
          slivers: [
            SliverPadding(
              padding: EdgeInsets.fromLTRB(
                24,
                14,
                math.max(24, constraints.maxWidth - 24 - 720),
                14,
              ),
              sliver: SliverMainAxisGroup(
                slivers: [
                  SliverToBoxAdapter(
                    child: Padding(
                      // Its margin; the first note's gap follows it.
                      padding: const EdgeInsets.fromLTRB(12, 0, 12, 4),
                      child: Text(
                        'Recently updated',
                        style: TextStyle(
                          fontSize: FontSizes.s,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                  ),
                  // The notes read show at once; only what changes after
                  // them moves.
                  if (notes.read || notes.notes.isNotEmpty)
                    GlideList(
                      gap: 2,
                      selected: switch (notes.open) {
                        final open? => ValueKey(open),
                        null => null,
                      },
                      selection: BoxDecoration(
                        color: palette.surface,
                        borderRadius: BorderRadius.circular(Radii.card),
                      ),
                      children: [
                        for (final note in yours)
                          NoteCard(
                            key: ValueKey(note.id),
                            note: note,
                            open: note.id == notes.open,
                            focused:
                                note.id == notes.added &&
                                landedFor.value == notes.added,
                          ),
                        if (flags.isNotEmpty)
                          Container(
                            key: const ValueKey('Flags'),
                            margin: EdgeInsets.only(top: desktop ? 10 : 6),
                            decoration: BoxDecoration(
                              border: PixelBorder.of(
                                context,
                                top: BorderSide(color: palette.line),
                              ),
                            ),
                            child: FoldHead(
                              title: 'Flags',
                              count: flags.length,
                              news: flags.where(fresh).length,
                              open: open,
                              onTap: () => ref
                                  .read(flagsFoldProvider.notifier)
                                  .toggle(project.id),
                              action: desktop
                                  ? Text(
                                      'from your agents, newest first',
                                      style: TextStyle(
                                        fontSize: FontSizes.xs,
                                        color: palette.ink3,
                                      ),
                                    )
                                  : null,
                            ),
                          ),
                        if (open)
                          for (final flag in flags)
                            NoteCard(
                              key: ValueKey(flag.id),
                              note: flag,
                              open: flag.id == notes.open,
                              fresh: fresh(flag),
                            ),
                      ],
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  static DateTime _dateOf(Note note) =>
      note.updatedAt ?? DateTime.fromMillisecondsSinceEpoch(0);
}

/// A note (app.css's `.note`): its title and the day it was last updated,
/// then its text, muted. Tapping it opens it, on the surface, its title and
/// text written where they are; Escape, or a tap anywhere else, leaves it.
/// Under the pointer, and while it is open, Copy, Delete and Send to an
/// agent show in its day's place, as icons with their tips (shell.md, *An
/// item's actions are icons*, *A note goes to an agent*), the day fading
/// out as they fade in; a click on any does that alone, opening nothing.
/// Send to an agent's sheet keeps them while it's open.
///
/// A flag (flags.md) is the same card, its text at rest two lines at the
/// most, with the face and name of the chat that flagged it under it, and
/// the unit it came from, "· L186"; a dot after its title while it's
/// [fresh]. Every note's actions are Copy, Send to an agent, Post as an
/// issue, where its project has a repository on GitHub ([PostIssueSheet]),
/// and Delete. On the phone, a flag's stand in a row at its foot while
/// it's open, at the phone's size.
class NoteCard extends HookConsumerWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.open,
    this.focused = false,
    this.fresh = false,
  });

  final Note note;

  /// Whether it is the note open.
  final bool open;

  /// Whether its title takes the focus as it comes, as a new note's does.
  final bool focused;

  /// Whether it is a flag that came since you last opened its project's
  /// flags.
  final bool fresh;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final notifier = ref.read(notesProvider(note.project).notifier);
    final hovered = useState(false);
    // Whether Send to an agent's sheet is open, or Post's.
    final sending = useState(false);
    final posting = useState(false);
    final posts = ref.watch(
      projectsProvider.select(
        (all) =>
            all.value
                ?.where((project) => project.id == note.project)
                .firstOrNull
                ?.gitHub !=
            null,
      ),
    );
    // Open, it stays built as the list scrolls it away, its focus and its
    // caret kept ([GlideList]).
    useAutomaticKeepAlive(wantKeepAlive: open);
    final title = useTextEditingController(text: note.title);
    final titleFocus = useFocusNode(debugLabel: 'Note title');
    final textFocus = useFocusNode(debugLabel: 'Note text');
    // Its foot's clip asks its box to pick image files (L114).
    final pick = useState<Object?>(null);
    // What the server says of a note you aren't writing in shows; its text
    // comes into its box as it changes ([_NoteText]).
    if (!open) {
      if (title.text != note.title) title.text = note.title;
    }
    useEffect(() {
      if (focused) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (titleFocus.context != null) titleFocus.requestFocus();
        });
      }
      return null;
    }, [focused]);
    final updatedAt = note.updatedAt;
    final now = useTime(
      ref.watch(clockProvider),
      (now) => updatedAt == null ? null : dayLabelChanges(updatedAt, now),
    );

    void leave() => notifier.leave(note.id);

    Widget field({
      required TextEditingController controller,
      required FocusNode focusNode,
      required TextStyle style,
      required String hint,
      required ValueChanged<String> onChanged,
      TextInputAction? action,
      VoidCallback? onDone,
    }) => Material(
      type: MaterialType.transparency,
      child: TextField(
        controller: controller,
        focusNode: focusNode,
        selectionWidthStyle: BoxWidthStyle.tight,
        maxLines: null,
        // The title takes Enter as its way to the text, which wraps as it
        // does.
        keyboardType: action == null
            ? TextInputType.multiline
            : TextInputType.text,
        textInputAction: action,
        onEditingComplete: onDone,
        onChanged: onChanged,
        cursorColor: palette.ink,
        style: style,
        mouseCursor: open ? SystemMouseCursors.text : SystemMouseCursors.click,
        decoration: InputDecoration(
          isCollapsed: true,
          contentPadding: EdgeInsets.zero,
          border: InputBorder.none,
          // Its hint shows while it is open and empty, as a new note's do.
          hintText: open ? hint : null,
          hintStyle: style.copyWith(color: palette.ink4),
          hintFadeDuration: Duration.zero,
        ),
      ),
    );

    // Material's field starts from its own type, so the note's is set in
    // full.
    final titleStyle = TextStyle(
      fontSize: FontSizes.m,
      fontWeight: FontWeight.w600,
      letterSpacing: 0,
      height: Fonts.height,
      leadingDistribution: TextLeadingDistribution.even,
      color: palette.ink,
    );
    // Copy, Delete and Send to an agent, in the day's place: they float
    // there, centred on the title's first line, so that nothing moves as
    // they come.
    final acting = hovered.value || open || sending.value || posting.value;
    final desktop = FormFactor.of(context) != FormFactor.phone;
    // A flag's actions on the phone stand at its foot, at the phone's size.
    final atFoot = !desktop && note.isFlag;
    final titleLine =
        MediaQuery.textScalerOf(context).scale(FontSizes.m) * Fonts.height;
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _actionsGap,
      children: [
        CopyButton(
          text: noteWordsOf(note),
          label: 'Copy',
          ghost: true,
          large: atFoot,
        ),
        Popover(
          sheetWidth: SendNoteSheet.width,
          onOpen: (shown) => sending.value = shown,
          anchor: (context, toggle) => IconButtonGhost(
            glyph: Glyphs.message,
            label: SendNoteSheet.title,
            small: !atFoot,
            onPressed: toggle,
          ),
          panel: (context, close) => SendNoteSheet(note: note, close: close),
        ),
        if (posts)
          Popover(
            sheetWidth: PostIssueSheet.width,
            onOpen: (shown) => posting.value = shown,
            anchor: (context, toggle) => IconButtonGhost(
              glyph: Glyphs.issue,
              label: PostIssueSheet.title,
              small: !atFoot,
              onPressed: toggle,
            ),
            panel: (context, close) => PostIssueSheet(note: note, close: close),
          ),
        IconButtonGhost(
          glyph: Glyphs.trash,
          label: 'Delete',
          small: !atFoot,
          onPressed: () => notifier.delete(note.id),
        ),
      ],
    );
    final actions = atFoot
        ? const SizedBox.shrink()
        : PositionedDirectional(
            top: _padding.top + (titleLine - _action) / 2,
            end: _padding.end,
            child: ShownFade(shown: acting, child: buttons),
          );
    final by = note.by;
    return TapRegion(
      // Its fields share the text fields' group, so that moving between
      // them, or to another note's, is no tap outside it. A tap outside
      // leaves it, and its field the keyboard, a touch's as a click's.
      groupId: EditableText,
      onTapOutside: open
          ? (_) {
              leave();
              FocusManager.instance.primaryFocus?.unfocus();
            }
          : null,
      child: CallbackShortcuts(
        // While Send to an agent's sheet is open, or Post's, Escape is the
        // sheet's.
        bindings: {
          if (!sending.value && !posting.value)
            const SingleActivator(LogicalKeyboardKey.escape): () =>
                FocusManager.instance.primaryFocus?.unfocus(),
        },
        child: Focus(
          canRequestFocus: false,
          skipTraversal: true,
          onFocusChange: (focused) {
            if (focused) {
              notifier.open(note.id);
            } else {
              leave();
            }
          },
          child: MouseRegion(
            cursor: open ? MouseCursor.defer : SystemMouseCursors.click,
            onEnter: (_) => hovered.value = true,
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              // A tap on the note away from its words opens it at its
              // title.
              onTap: open ? null : titleFocus.requestFocus,
              child: StateFade(
                on: hovered.value && !open,
                builder: (context, t, content) => DecoratedBox(
                  decoration: BoxDecoration(
                    color: palette.hover.withValues(alpha: palette.hover.a * t),
                    borderRadius: BorderRadius.circular(Radii.card),
                  ),
                  child: content,
                ),
                child: Stack(
                  fit: StackFit.passthrough,
                  children: [
                    Padding(
                      padding: _padding,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.baseline,
                            textBaseline: TextBaseline.alphabetic,
                            children: [
                              // A new flag's dot follows its title's words,
                              // the day still at the row's end.
                              Expanded(
                                child: Row(
                                  crossAxisAlignment:
                                      CrossAxisAlignment.baseline,
                                  textBaseline: TextBaseline.alphabetic,
                                  children: [
                                    Flexible(
                                      fit: fresh && !open
                                          ? FlexFit.loose
                                          : FlexFit.tight,
                                      child: IntrinsicWidth(
                                        child: field(
                                          controller: title,
                                          focusNode: titleFocus,
                                          style: titleStyle,
                                          hint: 'Title',
                                          action: TextInputAction.next,
                                          onDone: textFocus.requestFocus,
                                          onChanged: (value) => notifier.write(
                                            note.id,
                                            title: value,
                                          ),
                                        ),
                                      ),
                                    ),
                                    if (fresh && !open)
                                      Padding(
                                        padding: EdgeInsetsDirectional.only(
                                          start: 8,
                                          top: (titleLine - 6) / 2,
                                        ),
                                        child: Semantics(
                                          container: true,
                                          label: 'New',
                                          child: SizedBox.square(
                                            dimension: 6,
                                            child: DecoratedBox(
                                              decoration: BoxDecoration(
                                                color: palette.accent,
                                                shape: BoxShape.circle,
                                              ),
                                            ),
                                          ),
                                        ),
                                      ),
                                  ],
                                ),
                              ),
                              const SizedBox(width: 12),
                              // The day's place keeps the room its actions
                              // take there, the day at its end.
                              Container(
                                constraints: BoxConstraints(
                                  minWidth: atFoot
                                      ? 0
                                      : (posts ? 4 : 3) * _action +
                                            (posts ? 3 : 2) * _actionsGap,
                                ),
                                alignment: AlignmentDirectional.centerEnd,
                                child: ShownFade(
                                  shown: !acting || atFoot,
                                  child: Text(
                                    updatedAt == null
                                        ? ''
                                        : dayLabel(updatedAt, now),
                                    style: TextStyle(
                                      fontSize: FontSizes.xs,
                                      color: palette.ink3,
                                    ),
                                  ),
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 3),
                          // Its text is written in the one message box
                          // (A70), in a note's look: Markdown styled as you
                          // type, and Enter starting a new line.
                          MessageBox(
                            draft: noteDraftOf(note.id),
                            words: _NoteText(note.project, note.id),
                            // Its hint shows while it is open and empty, as
                            // a new note's does.
                            hint: open ? 'Note' : '',
                            // A flag's words at rest are two lines at the
                            // most.
                            look: note.isFlag && !open
                                ? BoxLook.note.upTo(2)
                                : BoxLook.note,
                            // Its images wait as chips over its words while
                            // it is open, its clip at its foot (L114).
                            clip: false,
                            pick: pick.value,
                            chips: open,
                            send: BoxSend.none,
                            enterSends: false,
                            ground: palette.page.withValues(alpha: 0),
                            growsUp: false,
                            focus: textFocus,
                            cursor: open
                                ? SystemMouseCursors.text
                                : SystemMouseCursors.click,
                          ),
                          // A flag's chat's face and name, and the unit it
                          // came from.
                          if (by != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 3),
                              child: _NoteBy(by: by),
                            ),
                          // On the phone, a flag's actions at its foot
                          // while it's open.
                          if (atFoot)
                            Fold(
                              child: !acting
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 4),
                                      child: Align(
                                        alignment:
                                            AlignmentDirectional.centerEnd,
                                        child: buttons,
                                      ),
                                    ),
                            ),
                          // At rest, its images stand under its words, as
                          // a message's do, folding away as it opens, while
                          // their chips' row opens over the words (L114).
                          Fold(
                            child: open || note.images.isEmpty
                                ? null
                                : Padding(
                                    padding: const EdgeInsets.only(top: 8),
                                    child: _NoteShots(note: note),
                                  ),
                          ),
                          // Open, its foot, with its clip at its start, as
                          // the note dialog's (design page 20; L114).
                          Fold(
                            child: !open
                                ? null
                                : Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Row(
                                      children: [
                                        IconButtonGhost(
                                          glyph: Glyphs.clip,
                                          label: 'Attach an image',
                                          onPressed: () =>
                                              pick.value = Object(),
                                        ),
                                      ],
                                    ),
                                  ),
                          ),
                        ],
                      ),
                    ),
                    actions,
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// The room around a note's words (`.note`'s padding).
  static const _padding = EdgeInsetsDirectional.symmetric(
    horizontal: 12,
    vertical: 10,
  );

  /// How wide and tall its actions are (`.btn.sm.icon`), and the gap
  /// between them (`.rail-h`'s).
  static const _action = 24.0;
  static const _actionsGap = 2.0;
}

/// Under a flag's words (design page 25's `.nby`): the face of the chat
/// that flagged it, its name, and the unit it came from, "· L186", muted.
/// A chat gone shows as its number.
class _NoteBy extends ConsumerWidget {
  const _NoteBy({required this.by});

  final NoteBy by;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chat = ref.watch(
      chatsProvider.select((chats) => flaggedBy(chats.value ?? [], by.chat)),
    );
    final style = TextStyle(fontSize: FontSizes.xs, color: palette.ink3);
    return Row(
      spacing: 6,
      children: [
        if (chat != null) ChatAvatar(chat: chat, size: 16, dot: false),
        Flexible(
          child: Text.rich(
            TextSpan(
              children: [
                TextSpan(
                  text: chat?.name ?? 'chat ${by.chat.value}',
                  style: TextStyle(
                    fontWeight: FontWeight.w500,
                    color: palette.ink2,
                  ),
                ),
                if (by.unit case final unit?) TextSpan(text: '  · $unit'),
              ],
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
      ],
    );
  }
}

/// A note's images at rest, under its words, as a message's are under its
/// (L114): each its picture, once this device has it, and the number its
/// marker in the words shows. A click opens one whole.
class _NoteShots extends StatelessWidget {
  const _NoteShots({required this.note});

  final Note note;

  @override
  Widget build(BuildContext context) {
    final marked = markedImagesIn(note.text, note.images.length);
    return Align(
      alignment: AlignmentDirectional.centerStart,
      child: MessageShots(
        shots: [
          for (final (index, image) in note.images.indexed)
            MessageShot(
              key: ValueKey(index),
              bytes: image.image?.bytes,
              label: image.image?.name ?? imageNameOf(image.id ?? ''),
              number: marked.contains(index + 1) ? index + 1 : null,
            ),
        ],
      ),
    );
  }
}

/// Where a note's text keeps as you write it in its box: in its project's
/// notes, which save it a moment after you stop ([NotesNotifier.writeWords]),
/// with the images whose marks it holds. What the box holds already, as its
/// caret moves, isn't written again.
class _NoteText implements BoxWords {
  const _NoteText(this.project, this.id);

  final ProjectId project;
  final String id;

  String? _of(Notes notes) =>
      notes.words[id] ??
      notes.notes.where((note) => note.id == id).firstOrNull?.text;

  @override
  String read(WidgetRef ref) => _of(ref.read(notesProvider(project))) ?? '';

  @override
  void write(WidgetRef ref, String text) {
    if (read(ref) == text) return;
    ref.read(notesProvider(project).notifier).writeWords(id, text);
  }

  @override
  ProviderListenable<String> get kept =>
      notesProvider(project).select((notes) => _of(notes) ?? '');
}
