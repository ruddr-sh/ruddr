import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/foundation.dart' show clampDouble;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/decision.dart';
import '../model/project.dart';
import '../model/unposted.dart' show UnpostedKind;
import '../model/routine.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../theme/form_factor.dart';
import '../widgets/field_drag.dart';
import '../widgets/fold.dart';
import '../widgets/folding_row.dart';
import '../widgets/glide_column.dart';
import '../widgets/glide_list.dart';
import '../widgets/glyph.dart';
import '../widgets/own_menu.dart';
import '../widgets/scrolled_in.dart';
import '../widgets/sentence_input.dart';
import '../widgets/popover.dart';
import '../widgets/middle_cut.dart' show EndCut, lineWidthOf;
import '../widgets/shown_fade.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import '../phone/phone_shell.dart' show PhoneShell;
import 'attention.dart';
import 'built_rows.dart';
import 'chat_avatar.dart';
import 'chat_find.dart' show namesOf;
import 'chat_menu.dart';
import 'chat_pages.dart';
import 'collaborators_list.dart' show CollaboratorsButton;
import 'box_lists.dart' show listsForChat;
import 'composer.dart';
import 'composer_images.dart';
import 'copy_button.dart';
import 'find_field.dart';
import 'github_tabs.dart';
import 'input_while_shown.dart';
import 'interrupted.dart';
import 'issue_view.dart';
import 'kept_views.dart' show KeptSwitcher;
import 'list_spots.dart';
import 'mentions.dart' show ChatNames, chatNamesProvider, chatNumbers;
import 'message_images.dart';
import 'message_text.dart';
import 'note_boxes.dart' show NoteWordsBox;
import 'notes_state.dart';
import 'open_chat.dart';
import 'pause.dart' show startingLabel;
import 'post_issue.dart';
import 'project_acts.dart';
import 'project_choice_menu.dart';
import 'project_colour.dart';
import 'project_decisions.dart';
import 'project_gone.dart';
import 'project_issues.dart' show IssuesFind, ProjectIssuesList, issueTabs;
import 'project_prs.dart';
import 'project_rename.dart';
import 'project_routines.dart';
import 'project_terminals.dart';
import 'files_view.dart';
import 'chat_area.dart' show viewRise;
import '../widgets/giving_head.dart';
import 'project_work.dart';
import 'rail_state.dart';
import 'routines_state.dart'
    show projectRoutinesProvider, shownRoutinesProvider;
import 'repository_door.dart';
import 'send_note.dart';
import 'team.dart';
import 'unposted_state.dart';
import 'chat_acts.dart' show chatActLateProvider;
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
  countLabel(chats, 'chat'),
  countLabel(agents, 'agent'),
  homeShortened(folder),
].join(' · ');

/// One of [project]'s views, [page], with its header: its Overview, its
/// Decisions, its Pages, with Find and the style button, its Notes, its
/// PRs, its repository after its name, its lanes' switch after them and
/// the Collaborators list at its end (A381, A385), its Code, its folder
/// after its name and its switch after them (A115), or its Terminals, how
/// many run and ended after its name (A258); Code's switch, or the PRs'
/// lanes', on a row of its own under the header where the header can't
/// hold it (L482, A385). It takes the keyboard, clicks and taps only while
/// the chat area shows it.
class ProjectPageView extends HookConsumerWidget {
  const ProjectPageView({super.key, required this.project, required this.page});

  final Project project;
  final ProjectPage page;

  /// How tall its header is, as a chat's is.
  static const header = 49.0;

  /// The room between what stands at the end of Issues' head.
  static const _issuesEnd = 6.0;

  /// How wide Issues' Find stands in a head [room] wide, its [tabs] so wide
  /// whole: what the rest of it, each whole, leaves, from Find's least to its
  /// most, so that it gives way before anything beside it does.
  double _issuesFindIn(
    BuildContext context, {
    required double room,
    required double tabs,
  }) {
    final rest =
        _HeadingBeside.headingWidthIn(
          context,
          ProjectPage.issues.label,
          detail: ProjectRepository.wordsOf(project, named: false),
          detailMore: ProjectRepository.moreThanWords(project),
        ) +
        GivingHead.gap +
        tabs +
        CollaboratorsButton.widthIn(context) +
        _issuesEnd;
    // Down to a whole pixel, for the parts' own rounding.
    return clampDouble(
      (room - GivingHead.gap - rest).floorToDouble(),
      IssuesFind.least,
      IssuesFind.most,
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // Whether its switch, Code's or its PRs' lanes', stands beside its
    // heading, as its header last said it fits there.
    final switchBeside = useState(true);
    // An issue opened from this view takes its place, rising in from below
    // as another view does, and ‹ brings the view back from above as it
    // stood, kept out of sight meanwhile (A432; github.md, *An issue,
    // opened*; motion.md).
    final opened = ref.watch(
      issueOpenedProvider(
        project.id,
      ).select((opened) => opened?.from == page ? opened : null),
    );
    final view = KeyedSubtree(
      key: const ValueKey('view'),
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
                      ProjectPage.overview => _OverviewHeader(project: project),
                      ProjectPage.decisions => _DecisionsHeader(
                        project: project,
                      ),
                      ProjectPage.pages => _WithFind(
                        heading: _Heading(title: 'Pages', detail: project.name),
                        find: PagesFind(project: project.id),
                        action: const PagesStyleButton(),
                      ),
                      ProjectPage.notes => _WithFind(
                        heading: _Heading(title: 'Notes', detail: project.name),
                        find: NotesFind(project: project),
                        action: NewNoteButton(project: project),
                      ),
                      // Issues and its repository, then its tabs with their
                      // counts, then the people button and Find (github.md,
                      // *One Issues header*; A400), its tabs in a band of
                      // their own where the head can't hold them, as the
                      // PRs' lanes. While Unposted stands after them, Find
                      // rests as its glass (page 122; A398).
                      ProjectPage.issues => _BesideUnposted(
                        of: (project.id, UnpostedKind.reply),
                        builder: (context, ref, unposted) {
                          final widths = issueTabs.widthsIn(
                            context,
                            ref,
                            project.id,
                            unposted: unposted,
                          );
                          return WidthBuilder(
                            builder: (context, room) => _HeadingBeside(
                              title: ProjectPage.issues.label,
                              // Its repository alone, as page 106's head, the
                              // PRs' door to your fork and its source (A493).
                              detail: ProjectRepository.wordsOf(
                                project,
                                named: false,
                              ),
                              detailMore: ProjectRepository.moreThanWords(
                                project,
                              ),
                              detailed: (style) => ProjectRepository(
                                project: project,
                                style: style,
                                named: false,
                              ),
                              beside: switchBeside.value
                                  ? GitHubTabSwitch(
                                      tabs: issueTabs,
                                      project: project.id,
                                      unposted: unposted,
                                    )
                                  : const SizedBox.shrink(),
                              widths: widths,
                              onBesideFits: (fits) => switchBeside.value = fits,
                              // Each whole where the head holds them, else each
                              // at its least, its glyph ([IssuesFind]).
                              end: FoldingRow(
                                folds: RowFolds(),
                                spacing: _issuesEnd,
                                children: [
                                  CollaboratorsButton(project: project.id),
                                  IssuesFind(
                                    project: project.id,
                                    width: _issuesFindIn(
                                      context,
                                      room: room,
                                      tabs: widths.whole,
                                    ),
                                    asGlass: unposted.stands,
                                  ),
                                ],
                              ),
                            ),
                          );
                        },
                      ),
                      // Its lanes' switch beside its heading, as Code's
                      // (look.md, *Tabs*; A222), and the Collaborators list
                      // at its end (design page 98's head), the head giving
                      // way as Code's does (A385). The switch's tabs say
                      // how many each lane holds, so it's as wide as they
                      // say.
                      // The repository it reads after the project's name,
                      // a door to your fork and its source once its folder
                      // holds both (page 115; A471).
                      ProjectPage.pullRequests => _BesideUnposted(
                        of: (project.id, UnpostedKind.review),
                        builder: (context, ref, unposted) => _HeadingBeside(
                          title: ProjectPage.pullRequests.label,
                          detail: ProjectRepository.wordsOf(project),
                          detailMore: ProjectRepository.moreThanWords(project),
                          detailed: (style) =>
                              ProjectRepository(project: project, style: style),
                          beside: switchBeside.value
                              ? GitHubTabSwitch(
                                  tabs: pullRequestTabs,
                                  project: project.id,
                                  unposted: unposted,
                                )
                              : const SizedBox.shrink(),
                          widths: pullRequestTabs.widthsIn(
                            context,
                            ref,
                            project.id,
                            unposted: unposted,
                          ),
                          onBesideFits: (fits) => switchBeside.value = fits,
                          end: CollaboratorsButton(project: project.id),
                        ),
                      ),
                      // Files' actions stand at the head's end, however
                      // long what comes before them (L208).
                      ProjectPage.code => _HeadingBeside(
                        title: ProjectPage.code.label,
                        detail:
                            '${project.name} · ${homeShortened(project.folder)}',
                        beside: switchBeside.value
                            ? CodeSwitch(project: project.id)
                            : const SizedBox.shrink(),
                        widths: CodeSwitch.widthsIn(context),
                        onBesideFits: (fits) => switchBeside.value = fits,
                        end: FilesHeadActions(project: project.id),
                      ),
                      ProjectPage.terminals => _TerminalsHeader(
                        project: project,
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
              ProjectPage.issues => ProjectIssuesList(
                project: project,
                switchOver: !switchBeside.value,
              ),
              ProjectPage.pullRequests => ProjectPullRequests(
                project: project,
                switchOver: !switchBeside.value,
              ),
              ProjectPage.code => ProjectCode(
                project: project,
                switchOver: !switchBeside.value,
              ),
              ProjectPage.terminals => ProjectTerminals(project: project),
            },
          ),
        ],
      ),
    );
    return InputWhileShown(
      shows: (ref) => switch (ref.read(openPageProvider)) {
        (final shown, final page) =>
          shown.id == project.id && page == this.page,
        null => false,
      },
      child: ColoredBox(
        color: palette.page,
        child: ScrolledIn(
          view: ScrolledView.projectList,
          child: KeptSwitcher(
            keeps: opened == null,
            rise: opened == null ? -viewRise : viewRise,
            child: switch (opened) {
              final opened? => KeyedSubtree(
                key: ValueKey(('issue', opened.number)),
                child: ScrolledIn(
                  view: ScrolledView.other,
                  child: IssueView(project: project, opened: opened),
                ),
              ),
              null => view,
            },
          ),
        ),
      ),
    );
  }
}

/// A PRs' or Issues' head, [builder], given Unposted as it stands among its
/// tabs, coming and going ([useUnpostedTab]; A398), so that the head gives
/// its switch the width it takes at each step.
class _BesideUnposted extends HookConsumerWidget {
  const _BesideUnposted({required this.of, required this.builder});

  final UnpostedOf of;
  final Widget Function(
    BuildContext context,
    WidgetRef ref,
    UnpostedTab unposted,
  )
  builder;

  @override
  Widget build(BuildContext context, WidgetRef ref) =>
      builder(context, ref, useUnpostedTab(context, ref, of));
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

  /// Its name's type, in its [ink].
  static TextStyle _titledIn(Color ink) =>
      TextStyle(fontSize: FontSizes.l, fontWeight: FontWeight.w600, color: ink);

  /// What comes after the name's muted type, in its [ink].
  static TextStyle _mutedIn(Color ink) =>
      TextStyle(fontSize: FontSizes.s, color: ink);

  /// The room between the name and what comes after it.
  static const detailGap = 8.0;

  /// How wide [title] stands whole as a heading's name in [context]'s
  /// type, to the next whole point.
  static double nameWidthIn(BuildContext context, String title) =>
      _widthIn(context, title, _titledIn(Palette.of(context).ink));

  /// How wide [detail] stands whole after a heading's name in [context]'s
  /// type, to the next whole point.
  static double detailWidthIn(BuildContext context, String detail) =>
      _widthIn(context, detail, _mutedIn(Palette.of(context).ink3));

  static double _widthIn(BuildContext context, String text, TextStyle style) {
    final painter = TextPainter(
      text: TextSpan(
        text: text,
        style: DefaultTextStyle.of(context).style.merge(style),
      ),
      maxLines: 1,
      textDirection: Directionality.of(context),
      textScaler: MediaQuery.textScalerOf(context),
    )..layout();
    final width = painter.width.ceilToDouble();
    painter.dispose();
    return width;
  }

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final titled = _titledIn(palette.ink);
    final muted = _mutedIn(palette.ink3);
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
              padding: const EdgeInsets.only(left: detailGap),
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

/// A view's [_Heading] and its switch after it, [beside], and what
/// stands at its [end], as Code's head with Files' actions (look.md,
/// *Tabs*: a view's header keeps its picker beside its heading). Short of
/// room, what comes after the name gives way first, then the switch's tabs
/// narrow their sides, from its [widths]' whole down to its least, then
/// what stands at its end gives way as far as it can, as the worktree's
/// words end in …, then the name ends in … (L482). Where even that can't
/// hold them, [beside] doesn't fit, and the head tells [onBesideFits].
class _HeadingBeside extends StatelessWidget {
  const _HeadingBeside({
    required this.title,
    required this.detail,
    required this.beside,
    required this.widths,
    this.detailed,
    this.detailMore = 0,
    this.onBesideFits,
    this.end,
  });

  final String title;
  final String detail;
  final Widget beside;
  final Widget? end;

  /// What draws [detail], in its type, where it's more than plain words, as
  /// the PRs' repository's door; and how much wider than [detail]'s words
  /// it stands whole.
  final Widget Function(TextStyle style)? detailed;
  final double detailMore;

  /// What learns whether [beside] fits beside the heading
  /// ([GivingHead.onBesideFits]).
  final ValueChanged<bool>? onBesideFits;

  /// How wide [beside] stands with its tabs' sides whole, and at its
  /// least.
  final ({double whole, double least}) widths;

  /// How wide a heading of [title] and [detail] stands whole in [context]'s type.
  static double headingWidthIn(
    BuildContext context,
    String title, {
    required String detail,
    required double detailMore,
  }) =>
      _Heading.nameWidthIn(context, title) +
      _Heading.detailGap +
      _Heading.detailWidthIn(context, detail) +
      detailMore;

  @override
  Widget build(BuildContext context) {
    final name = _Heading.nameWidthIn(context, title);
    return GivingHead(
      name: (whole: name, least: _Heading.nameWidthIn(context, '…')),
      heading: headingWidthIn(
        context,
        title,
        detail: detail,
        detailMore: detailMore,
      ),
      beside: widths,
      onBesideFits: onBesideFits,
      children: [
        _Heading(
          title: title,
          detail: detail,
          detailed: detailed,
          fills: false,
        ),
        beside,
        end ?? const SizedBox.shrink(),
      ],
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

/// The Terminals view's header (design page 38's section 8, Open):
/// Terminals, and muted after it the project with how many of the
/// terminals it lists run and how many ended ([terminalsSummary]),
/// building only as that changes.
class _TerminalsHeader extends ConsumerWidget {
  const _TerminalsHeader({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) => _Heading(
    title: ProjectPage.terminals.label,
    detail: ref.watch(
      projectTerminalsSummaryProvider((project.id, project.name)),
    ),
  );
}

/// Whether [chat], one of [project]'s, stands among its Overview's chats, and
/// not under their Archived foot: one you haven't archived, and, in a project
/// you archived, one its Archive put away, as the project opens as it was
/// (agents.md, *A project you're done with*).
bool standsIn(Project project, Chat chat) =>
    !chat.archived || project.putAway(chat);

/// How many chats and agents [project] has among [chats], as its
/// Overview's header counts them: its chats that stand in it ([standsIn]),
/// but its archived ones
/// (design page 17, parchived), and each with its members.
({int chats, int agents}) projectCounts(List<Chat> chats, Project project) {
  final its = [
    for (final chat in chats)
      if (chat.projectId == project.id) chat,
  ];
  final listed = [
    for (final chat in listedChats(its))
      if (standsIn(project, chat)) chat,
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
/// has and its folder, Renaming… in their place while it renames; and at its
/// end, of a project you archived, Reopen ([ReopenProject]). It has no
/// +: a new chat comes from Chats' + (navigation.md, *One + per page*).
class _OverviewHeader extends ConsumerWidget {
  const _OverviewHeader({required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:chats, :agents) = ref.watch(
      chatsProvider.select(
        (chats) => projectCounts(chats.value ?? const <Chat>[], project),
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
        ReopenProject(project: project),
      ],
    );
  }
}

/// Reopen in the head of a project you archived (agents.md, *A project
/// you're done with*; design page 133), on both devices: it opens in as the
/// project is archived, and folds away as it's back.
class ReopenProject extends ConsumerWidget {
  const ReopenProject({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Fold(
    axis: Axis.horizontal,
    fades: true,
    child: project.archived
        ? Padding(
            padding: const EdgeInsets.only(left: 8),
            child: Button(
              label: 'Reopen',
              small: true,
              onPressed: () =>
                  ref.read(projectActionsProvider).reopen(project.id),
            ),
          )
        : null,
  );
}

/// A project's Overview (shell.md, *A project's Overview*): the pause sheet's
/// tree ([ProjectTree]), each chat its coordinator's row, by activity, with
/// its members under it, the oldest first, and a line between chats, their
/// names' column as wide as the widest of them, so each stands whole. Under
/// them, its archived chats' foot, which opens their rows, the latest
/// archived first ([archivedLatestFirst]). Over them all, once a chat has
/// one, the project's routines ([overviewRoutines]; routines.md, *In its
/// project*; A478): the next three to run and how many more, which opens
/// the rest under it, or all of up to four. While its Find looks on the
/// phone, the chats and agents whose names or roles hold what it looks
/// for, each with its team around it ([overviewFound]; L391), and the
/// routines whose names do, every one of them. Until its chats are read, and
/// until its routines are, Ruddr's face stands where they'll come, or says
/// that they couldn't be read (loading.md). Once the chats are read, a
/// project with none says so over Ruddr's face at rest, and where one
/// starts, Chats' + (github.md, *A view that holds nothing says so with its
/// face at rest*; L550), until its first comes. While its folder is gone, its
/// card stands over them all, with chats or none ([ProjectGoneCard]).
class ProjectOverview extends ConsumerWidget {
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
    final told = ref.watch(serverToldProvider(KeptList.chats));
    final wait = waitOf(
      ref.watch(chatsProvider.select(readingOf)),
      reading: 'Reading your chats',
      failed: "Couldn't read your chats",
      again: () => ref.invalidate(chatsProvider),
    );
    final find = ref.watch(overviewFindProvider(project.id));
    final found = overviewFound(chats, find);
    final all = listedChats(byActivity(found));
    return WaitsFor(
      wait:
          wait ??
          (chats.isNotEmpty || project.gone != null
              ? null
              : told
              ? const ViewNone(
                  'No chats yet',
                  where: 'The + in Chats starts one',
                )
              : const ViewReading('Reading your chats')),
      builder: (_) => _OverviewTree(
        project: project,
        chats: chats,
        find: find,
        found: found,
        all: all,
      ),
    );
  }
}

/// [ProjectOverview]'s tree: the routines of [chats] that [find] finds, over
/// [all], [found]'s chats as the tree lists them, each with its members
/// among [found].
class _OverviewTree extends HookConsumerWidget {
  const _OverviewTree({
    required this.project,
    required this.chats,
    required this.find,
    required this.found,
    required this.all,
  });

  final Project project;
  final List<Chat> chats;
  final String find;
  final List<Chat> found;
  final List<Chat> all;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final (:routines, :wait) = _routinesIn(ref, project.id, find);
    // A line under them only once they, or the face where they'll come, show.
    final waits = useOnItsWay(wait) != null || wait is ViewFailed;
    // The project whose every routine shows, so that another's starts
    // folded.
    final openIn = useState<ProjectId?>(null);
    final open = openIn.value == project.id;
    final finding = find.trim().isNotEmpty;
    final folds = !finding && routines.length > _routinesWhole;
    final first = folds ? _routinesFirst : routines.length;
    final phone = FormFactor.of(context) == FormFactor.phone;
    // The names that share a column with what's beside them: on the phone,
    // where an agent's row takes two lines, its routines' alone.
    final names = [
      for (final routine in routines) (routine.name, false),
      if (!phone)
        for (final chat in all)
          if (standsIn(project, chat)) ...[
            (chat.name, false),
            for (final member in membersOf(chat, found))
              (teamNameOf(member, chat), true),
          ],
    ];
    final type = DefaultTextStyle.of(context).style;
    final scaler = MediaQuery.textScalerOf(context);
    final name = useMemoized(
      () => TreeColumns.widestName(names, type, scaler),
      [names.join('\n'), type, scaler],
    );
    // An agent's line builds its own row alone, not the tree's (A691).
    final built = useMemoized(
      () => BuiltRows<TreeRow>((last, row) => last.handedAs(row)),
    );
    final builtRoutines = useMemoized(
      () => BuiltRows<RoutineTreeRow>((last, row) => last.handedAs(row)),
    );
    final builtArchived = useMemoized(
      () => BuiltRows<_ArchivedRow>((last, row) => last.handedAs(row)),
    );
    final groups = [
      for (final chat in all)
        if (standsIn(project, chat))
          (
            chat: chat.id,
            rows: [
              built.row(
                TreeRow(
                  key: ValueKey(('chat', chat.id)),
                  chat: chat,
                  name: name,
                ),
              ),
              for (final (index, member) in membersOf(chat, found).indexed)
                built.row(
                  TreeRow(
                    key: ValueKey(('member', member.id)),
                    chat: member,
                    coordinator: chat,
                    first: index == 0,
                    name: name,
                  ),
                ),
            ],
          ),
    ];
    built.done();
    List<Widget> rowsOf(Iterable<Routine> routines) => [
      for (final routine in routines)
        if (chats.where((each) => each.id == routine.chat).firstOrNull
            case final chat?)
          builtRoutines.row(
            RoutineTreeRow(
              key: ValueKey(('routine', routine.id)),
              routine: routine,
              chat: chat,
              name: name,
            ),
          ),
    ];
    final routineRows = [
      ...rowsOf(routines.take(first)),
      if (folds) ...[
        MoreRoutinesRow(
          key: const ValueKey('more routines'),
          count: routines.length - first,
          open: open,
          onTap: () => openIn.value = open ? null : project.id,
        ),
        if (open) ...rowsOf(routines.skip(first)),
      ],
    ];
    builtRoutines.done();
    final archived = [
      for (final chat in archivedLatestFirst(
        all.where((chat) => !project.putAway(chat)),
      ))
        (
          chat: chat.id,
          rows: [
            builtArchived.row(
              _ArchivedRow(
                key: ValueKey(chat.id),
                chat: chat,
                members: membersOf(chat, found).length,
              ),
            ),
          ],
        ),
    ];
    builtArchived.done();
    return ProjectTree(
      project: project.id,
      // What Find finds stands from its top.
      of: finding ? null : ProjectPage.overview,
      side: phone ? TreeFaces.phoneSide : ProjectTree.drawnSide,
      over: switch (project.gone) {
        final gone? => ProjectGoneCard(project: project, gone: gone),
        null => null,
      },
      first: [
        if (waits || routines.isNotEmpty)
          WaitsInPlace(
            key: const ValueKey('routines'),
            wait: wait,
            room: const EdgeInsets.symmetric(vertical: 12),
            held: onItsWayAfter,
            builder: (_) => GlideColumn(children: routineRows),
          ),
      ],
      groups: groups,
      archived: archived,
    );
  }
}

/// How many routines the Overview shows whole, and how many of more than
/// that before "N more" (routines.md, *In its project*).
const _routinesWhole = 4;
const _routinesFirst = 3;

/// Project [project]'s routines as its Overview has them, those [find] looks
/// for ([overviewRoutines]), and what they wait for until they're read. Asked
/// of the server only once a chat of it has one, as its row says.
({List<Routine> routines, ViewWait? wait}) _routinesIn(
  WidgetRef ref,
  ProjectId project,
  String find,
) {
  final any = ref.watch(
    chatsProvider.select(
      (chats) =>
          chats.value?.any(
            (chat) =>
                chat.projectId == project && chat.hasRoutines && !chat.archived,
          ) ??
          false,
    ),
  );
  if (!any) return (routines: const [], wait: null);
  final read = ref.watch(shownRoutinesProvider(project));
  return (
    routines: overviewRoutines(read.value ?? const [], find),
    wait: waitOf(
      read,
      reading: 'Reading the routines',
      failed: "Couldn't read the routines",
      again: () => ref.invalidate(projectRoutinesProvider(project)),
    ),
  );
}

/// The archived chats among [chats], the latest archived first, as a
/// project's Archived foot opens them.
List<Chat> archivedLatestFirst(Iterable<Chat> chats) => [
  for (final chat in chats)
    if (chat.archivedAt != null) chat,
]..sort((a, b) => b.archivedAt!.compareTo(a.archivedAt!));

/// A chat's rows in a [ProjectTree], by its [chat]: its own, then those
/// under it.
typedef TreeGroup = ({ChatId chat, List<Widget> rows});

/// The tree of a project's chats, the Overview's and its Terminals' (the
/// pause sheet's, app.css's `.ptree`): [first]'s rows, a group of their own
/// when there are any, then each of [groups], a line between
/// them, in a column that scrolls, [side] in from its sides and 960 wide at
/// the most. A row that comes
/// opens in at its place, and one that goes folds away (motion.md). Under
/// them, when [archived] holds any, their
/// foot, the list's own ([ArchivedFoot]), folded until you open it, which
/// opens their rows under it, and folds them back (polish.md, *14*);
/// another project's starts folded. It builds the rows on screen and a
/// little past it, however many the project has (A421). It stands where you
/// left it in the view it's [of] (A344, L713).
class ProjectTree extends HookConsumerWidget {
  const ProjectTree({
    super.key,
    required this.project,
    this.of,
    this.side = drawnSide,
    this.over,
    this.first = const [],
    required this.groups,
    this.archived = const [],
  });

  final ProjectId project;

  /// The project's view it keeps its place in; none from its top each time.
  final ProjectPage? of;

  /// How far in from its sides its rows stand, and how far as drawn.
  final double side;
  static const drawnSide = 24.0;

  /// What stands over them all, with no line under it, as the card of a
  /// project whose folder is gone; it opens in as it comes, and folds away.
  final Widget? over;

  final List<Widget> first;
  final List<TreeGroup> groups;
  final List<TreeGroup> archived;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final spots = ref.read(listSpotsProvider);
    final of = this.of;
    // The project whose archived chats are open, so that another's starts
    // folded.
    final openIn = useState<ProjectId?>(null);
    final open = openIn.value == project;
    final palette = Palette.of(context);
    final children = [
      if (over case final over?)
        KeyedSubtree(key: const ValueKey('over'), child: over),
      ...first,
      for (final (index, (:chat, :rows)) in groups.indexed) ...[
        if (index > 0 || first.isNotEmpty)
          PixelLine(
            key: ValueKey(('line', chat)),
            margin: const EdgeInsets.symmetric(horizontal: 6, vertical: 7),
            color: palette.line,
          ),
        ...rows,
      ],
      // Its archived chats under the rest (design page 17,
      // parchived), once their foot opens them, as the list's open
      // under its own ([ArchivedChats]): how many beside Archived,
      // the room being the window's, and the rows coming into
      // sight as they open (L362).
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
                  onTap: () => openIn.value = open ? null : project,
                ),
                Fold(
                  child: open
                      ? GlideColumn(
                          children: [
                            for (final (chat: _, :rows) in archived) ...rows,
                          ],
                        )
                      : null,
                ),
              ],
            ),
          ),
        ),
    ];
    // Its column 960 wide at the most, at the left, its room measured
    // outside the scroll view, as Notes' is ([ProjectNotes]).
    return LayoutBuilder(
      builder: (context, constraints) => GlideScrollView.slivers(
        spot: of == null ? null : spots.projectScrollOf(project, of),
        slivers: [
          SliverPadding(
            padding: EdgeInsets.fromLTRB(
              side,
              14,
              math.max(side, constraints.maxWidth - side - 960),
              14,
            ),
            sliver: GlideList(
              rows: of == null ? null : spots.projectRowsOf(project, of),
              children: children,
            ),
          ),
        ],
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

  /// Whether its tree hands it what it handed [other].
  bool handedAs(_ArchivedRow other) =>
      chat.drawsAs(other.chat) && members == other.members;

  /// The room its drawn columns take, each with its gap: when it was
  /// archived, Reopen and its menu.
  static const _columns = 10 + 240 + 10 + 92 + 10 + 28.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final now = useTime(ref.watch(clockProvider), archivedLabelChanges);
    final who = switch (members) {
      0 => ref.watch(agentProvider(chat.kind)).name,
      _ => 'coordinator and ${countLabel(members, 'member')}',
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
      menu: (context, _, asked) => ChatMenu(chat: chat.id, openOn: asked),
      child: LayoutBuilder(
        builder: (context, room) => TreeRowFrame(
          chat: chat,
          member: false,
          faces: TreeFaces.overviewOf(context),
          height: 44,
          lines: room.maxWidth >= TreeColumns._least + _columns ? 1 : 2,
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

/// How many of [columns], each as wide as it is with its gap, [room] holds,
/// in the order they stay: the first that doesn't fit takes those after it,
/// however little room they would need, so that a row that narrows loses
/// them in their order.
int columnsIn(double room, List<double> columns) {
  var left = room;
  var held = 0;
  for (final column in columns) {
    if (left < column) break;
    left -= column;
    held++;
  }
  return held;
}

/// What the Overview's rows show at their width (shell.md, *A project's
/// Overview*): each name whole, what it runs on, its state's word, what it's
/// on, and for how long. Narrower, what it runs on goes first, while why one
/// stopped and when it goes on still stand whole (L592), then the time, then
/// the word, and the name gives way last, once what it's on has only its
/// first words left, so that every row keeps the same columns at the same
/// places, whatever its agents do. On the phone, where an agent's row takes
/// two lines ([TreeRow]), a routine's is its name and when it runs next.
@immutable
class TreeColumns {
  const TreeColumns._({
    required this.name,
    required this.word,
    required this.time,
    required this.runsOn,
    required this.wide,
  });

  /// The columns of rows [width] wide whose widest name takes [name]
  /// ([widestName]): at least as drawn on the desktop, and on the [phone]
  /// no wider than it is; where hours are wider by [widens] than the
  /// drawing's ([hourWidens]).
  factory TreeColumns.at(
    double width, {
    required double name,
    required bool phone,
    double widens = 0,
  }) {
    final names = phone ? name : math.max(name, _name);
    final faces = phone ? TreeFaces.phone : TreeFaces.drawn;
    final left = width - faces.frame - names - _gap;
    const columns = [_gap + wordWidth, _gap + timeWidth, _gap + runsOnWidth];
    final held = phone ? 0 : columnsIn(left - _onBeside, columns);
    return TreeColumns._(
      name: left < _onLeast ? math.max(0, names + left - _onLeast) : names,
      word: held > 0,
      time: held > 1,
      runsOn: !phone && columnsIn(left - _onWhole - widens, columns) > 2,
      wide: held > 2,
    );
  }

  /// How wide the names' column is where [names] all stand whole, each a
  /// member's or not, set in [type] at the text's [scaler]: a chat's and a
  /// member's columns line up, so a member's name has less of it.
  static double widestName(
    Iterable<(String, bool member)> names,
    TextStyle type,
    TextScaler scaler,
  ) {
    final painter = TextPainter(
      textDirection: TextDirection.ltr,
      textScaler: scaler,
      maxLines: 1,
    );
    var widest = 0.0;
    for (final (name, member) in names) {
      painter
        ..text = TextSpan(text: name, style: type.merge(nameType(member)))
        ..layout();
      final width = painter.width.ceilToDouble() + (member ? hang : 0);
      widest = math.max(widest, width);
    }
    painter.dispose();
    return widest;
  }

  /// A name's type: a chat's and a routine's in bold, and a member's not.
  static TextStyle nameType(bool member) => TextStyle(
    fontSize: FontSizes.s,
    fontWeight: member ? null : FontWeight.w500,
  );

  /// How much further in a member's name starts than its chat's.
  static const hang = 26.0;

  static const _gap = 10.0;

  /// The names' column as drawn, which wider names widen.
  static const _name = 184.0;

  /// The room a row's drawn name takes, with its margins and its avatar.
  static final _least = TreeFaces.drawn.frame + _name + _gap;

  static const runsOnWidth = 124.0;
  static const wordWidth = 56.0;
  static const timeWidth = 46.0;

  /// The room what it's on keeps beside what it runs on, which goes to
  /// leave it: "Codex's usage limit ran out · resumes Sat 20:55" whole.
  static const _onWhole = 273.0;

  /// The room what it's on keeps beside another column, which goes to leave
  /// it: a few words.
  static const _onBeside = 120.0;

  /// The room what it's on keeps beside its name, which gives way to leave
  /// it: its first words.
  static const _onLeast = 96.0;

  /// How wide a chat's name's column is.
  final double name;

  final bool word;
  final bool time;
  final bool runsOn;

  /// Whether a row has room for every column beside a few words, as a
  /// routine's, which says no agent's stop, asks of it.
  final bool wide;
}

/// An agent's row in the Overview's tree (design page 118's `.ptree.ov.n2
/// .pt-r`): its avatar and its name, a chat's in bold or a member's in its
/// team; what it runs on, its model and effort, else its agent's name; hc's
/// word for it; what it's on ([_OnWords]); and for how long it has been so,
/// each column there while the row's width has room for it ([TreeColumns]).
///
/// On the phone (design page 123's `.ov2`) it takes two lines: its name and,
/// at its end, for how long; and under them what it's on, whole but for its
/// end where it's longer than the row.
///
/// A member's row hangs under its chat's. Tapping a row opens that agent's
/// chat, a member's in place; a right-click, or a long press on the phone,
/// opens its chat's menu.
class TreeRow extends HookConsumerWidget {
  const TreeRow({
    super.key,
    required this.chat,
    this.coordinator,
    this.first = false,
    required this.name,
  });

  final Chat chat;

  /// Its chat's coordinator, when it is a member.
  final Chat? coordinator;

  /// Whether it's the first member under its chat.
  final bool first;

  /// How wide its tree's widest name is ([TreeColumns.widestName]).
  final double name;

  /// Whether its tree hands it what it handed [other]: of a member's
  /// coordinator, the name its team has it by alone, so that the coordinator's
  /// own lines build none of its members' rows.
  bool handedAs(TreeRow other) =>
      chat.drawsAs(other.chat) &&
      (coordinator == null) == (other.coordinator == null) &&
      _named == other._named &&
      first == other.first &&
      name == other.name;

  String get _named => switch (coordinator) {
    null => chat.name,
    final coordinator => teamNameOf(chat, coordinator),
  };

  /// How tall the phone's two lines stand, a member's and a chat's, and how
  /// far under its chat's face the first member's line starts, in the
  /// screen's points (page 123's `.ov2`).
  static const _phoneMember = 48 / PhoneShell.zoom;
  static const _phoneChat = 54 / PhoneShell.zoom;
  static const _underFace = 7 / PhoneShell.zoom;

  /// The phone's two lines' type: its name, with for how long beside it,
  /// and what it's on.
  static const _nameLine = TextStyle(
    fontSize: FontSizes.m,
    height: 20 / 14.5,
    fontWeight: FontWeight.w500,
  );
  static const _timeType = TextStyle(
    fontSize: 11.5,
    fontFeatures: [FontFeature.tabularFigures()],
  );
  static const _onLine = TextStyle(fontSize: FontSizes.s, height: 19 / 13.4);

  /// The room between its name and the time, at the least.
  static const _gap = 10 / PhoneShell.zoom;

  /// How tall the phone's row of a [member] or a chat stands, taller by as
  /// much as its two lines are at the text's [scaler].
  static double _phoneHeight(TextScaler scaler, {required bool member}) {
    double linesAt(TextScaler scaler) => [
      _nameLine,
      _onLine,
    ].fold(0, (sum, type) => sum + scaler.scale(type.fontSize!) * type.height!);
    return (member ? _phoneMember : _phoneChat) +
        linesAt(scaler) -
        linesAt(TextScaler.noScaling);
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final coordinator = this.coordinator;
    final member = coordinator != null;
    final ended = hasEnded(chat);
    final agent = ref.watch(agentProvider(chat.kind));
    final since = standsSince(chat);
    final now = useTime(
      ref.watch(clockProvider),
      (now) => since == null ? null : waitLabelChanges(since, now),
    );
    final word = isStarting(chat) ? '' : StatusWord.of(chat, ended: ended).$1;
    final muted = TextStyle(color: palette.ink3);
    final named = _named;
    final soFar = since == null ? '' : spanLabel(now.difference(since));
    void open() => ref.read(openChatIdProvider.notifier).open(chat.id);
    final phone = FormFactor.of(context) == FormFactor.phone;
    // A right-click on it opens its chat's menu, the one its chat's ⋯
    // does, under the pointer, and on the phone a long press its sheet
    // (navigation.md, *Doors, menus and keys*, rule 2): a member's its
    // own, a coordinator's its team's.
    return RightClickMenu(
      menu: (context, _, asked) => ChatMenu(chat: chat.id, openOn: asked),
      child: phone
          ? _onPhone(
              context,
              named: named,
              soFar: soFar,
              agent: agent,
              ended: ended,
              open: open,
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                final columns = TreeColumns.at(
                  constraints.maxWidth,
                  name: name,
                  phone: false,
                  widens: hourWidens(context, muted),
                );
                return TreeRowFrame(
                  chat: chat,
                  member: member,
                  height: member ? 26 : 30,
                  hangFrom: 8,
                  ring: palette.page,
                  dim: ended,
                  onTap: open,
                  children: [
                    SizedBox(
                      width: math.max(
                        0,
                        columns.name - (member ? TreeColumns.hang : 0),
                      ),
                      child: Text(
                        named,
                        style: TreeColumns.nameType(member).copyWith(
                          // A chat's muted until its agent titles it.
                          color: switch (member) {
                            true => null,
                            false when chat.titled => palette.ink,
                            false => palette.ink3,
                          },
                        ),
                      ),
                    ),
                    if (columns.runsOn) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: TreeColumns.runsOnWidth,
                        child: Text(
                          chat.runsOn?.label ?? agent.name,
                          style: muted,
                        ),
                      ),
                    ],
                    if (columns.word) ...[
                      const SizedBox(width: 10),
                      SizedBox(width: TreeColumns.wordWidth, child: Text(word)),
                    ],
                    const SizedBox(width: 10),
                    Expanded(
                      child: _OnWords(chat: chat, agent: agent),
                    ),
                    if (columns.time) ...[
                      const SizedBox(width: 10),
                      SizedBox(
                        width: TreeColumns.timeWidth,
                        child: Text(
                          soFar,
                          textAlign: TextAlign.end,
                          style: muted.copyWith(
                            fontFeatures: const [FontFeature.tabularFigures()],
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

  /// Its two lines on the phone: [named] and [soFar], how long it has been
  /// so, then what it's on.
  Widget _onPhone(
    BuildContext context, {
    required String named,
    required String soFar,
    required AgentDescriptor agent,
    required bool ended,
    required VoidCallback open,
  }) {
    final palette = Palette.of(context);
    final scaler = MediaQuery.textScalerOf(context);
    final member = coordinator != null;
    double heightOf({required bool member}) =>
        _phoneHeight(scaler, member: member);
    return TreeRowFrame(
      chat: chat,
      member: member,
      faces: TreeFaces.phone,
      height: heightOf(member: member),
      // From the face it hangs under: its chat's, or the one before it's.
      hangFrom: first
          ? (heightOf(member: false) - TreeFaces.phone.chat) / 2 - _underFace
          : heightOf(member: true) / 2,
      ring: palette.page,
      dim: ended,
      onTap: open,
      children: [
        Expanded(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              WidthBuilder(
                builder: (context, width) {
                  final least = lineWidthOf(context, named, style: _nameLine);
                  // Where both don't fit, as with larger text on a narrow
                  // phone, the time gives way to the name, unless that one
                  // is cut without it too.
                  final timed =
                      least > width ||
                      least +
                              _gap +
                              lineWidthOf(context, soFar, style: _timeType) <=
                          width;
                  return Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Expanded(
                        child: Text(
                          named,
                          style: _nameLine.copyWith(
                            // A chat's muted until its agent titles it.
                            color: member || chat.titled
                                ? palette.ink
                                : palette.ink3,
                          ),
                        ),
                      ),
                      if (timed) ...[
                        const SizedBox(width: _gap),
                        Text(
                          soFar,
                          style: _timeType.copyWith(color: palette.ink3),
                        ),
                      ],
                    ],
                  );
                },
              ),
              DefaultTextStyle.merge(
                style: _onLine.copyWith(color: palette.ink3),
                child: _OnWords(chat: chat, agent: agent, keepsWhen: true),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Since when [chat]'s agent stands as it does, as its project's Overview
/// says how long (shell.md): since its launch while its start shows
/// ([Chat.starting]; A487); since it paused; since its turn began while it's
/// at work; since what holds it stopped it, as a usage limit; since it waits
/// on you, or stopped; else since its turn was over, however it ended. Null
/// for one that has had none.
DateTime? standsSince(Chat chat) => switch (chat) {
  Chat(starting: true) => chat.startingSince,
  Chat(:final pausedAt?) => pausedAt,
  Chat(turnOpen: true) => chat.turnSince ?? chat.since,
  Chat(interrupted: Interruption(:final since?)) => since,
  Chat(approvals: [final asked, ...]) => asked.requestedAt,
  Chat(state: AgentState.stopped) ||
  Chat(word: 'blocked') => chat.since ?? chat.turnOverAt,
  _ => chat.turnOverAt,
};

/// What [chat]'s agent, [agent], is on, on one line of its row in its
/// project's Overview (shell.md): that it starts, or why it stands still, and
/// when it goes on, in the words its chat says it, else its unit, by its name
/// and title, or the one it reviews, else its chat's headline, or its last
/// words.
class _OnWords extends HookConsumerWidget {
  const _OnWords({
    required this.chat,
    required this.agent,
    this.keepsWhen = false,
  });

  final Chat chat;
  final AgentDescriptor agent;

  /// Whether when one that stopped goes on stays whole where its words are
  /// longer than the row, why it stopped ending short before it, as on the
  /// phone (A505).
  final bool keepsWhen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hours = Hours.of(context);
    final wait = chat.atWork ? null : chat.limitWait;
    final interruption = chat.atWork ? null : chat.interrupted;
    final now = useTime(
      ref.watch(clockProvider),
      (now) =>
          limitWaitChange(wait, now) ??
          interruptionWordsChange(interruption, now),
    );
    // An act of yours on it on its way past its wait says so in its place
    // (A426's answer 1).
    final late = ref.watch(chatActLateProvider(chat.id));
    // The chats its headline or its last words name by their numbers, while
    // they name any, as its row in Chats reads them.
    final words = chat.headline ?? chat.latest ?? '';
    final named = chatNumbers.hasMatch(words)
        ? ref.watch(chatNamesProvider)
        : ChatNames.none;
    // Why it stopped, [why], and when it goes on.
    Widget stopped(String? why, String? when) =>
        keepsWhen && why != null && when != null
        ? EndCut(why, kept: ' · $when')
        : Text([?why, ?when].join(' · '));
    return switch (chat) {
      _ when late => Text('On its way', style: TextStyle(color: palette.ink3)),
      Chat(:final switchingTo?) => MessageLine(switchingLabel(switchingTo)),
      Chat(state: AgentState.stopped, stop: _?) => Text(
        stopReasonOf(chat, agent),
      ),
      Chat(starting: true) => Text(underWay(startingLabel)),
      _ when wait != null => stopped(
        limitWaitWords(wait, code: false),
        limitWaitWhen(wait, now, hours),
      ),
      _ when interruption != null && !interruption.waitsForYou =>
        switch (interruptionSays(interruption, agent, now, hours)) {
          (:final why, :final next) => stopped(why, next),
        },
      Chat(:final unit?) => Text.rich(
        TextSpan(
          children: [
            TextSpan(
              text: unit.name,
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: 11.5,
                fontWeight: FontWeight.w500,
                color: palette.ink2,
              ),
            ),
            TextSpan(
              text: unit.reviews
                  ? '  Reviews: ${unit.title}'
                  : '  ${unit.title}',
            ),
          ],
        ),
      ),
      _ => MessageLine(words, chats: named),
    };
  }
}

/// How large the faces of a tree's rows are, and where they, the words after
/// them and the line a member hangs from stand, from a row's start: a chat's
/// face, [chat] wide, [side] in; a member's, [member] wide, [memberSide] in;
/// each with its gap before its words.
@immutable
class TreeFaces {
  const TreeFaces._({
    required this.chat,
    required this.gap,
    required this.member,
    required this.memberSide,
    required this.memberGap,
    required this.line,
    required this.lineWidth,
    required this.end,
  });

  /// As drawn everywhere but in the phone's Overview (app.css's `.pt-r`).
  static const drawn = TreeFaces._(
    chat: 24,
    gap: 10,
    member: 16,
    memberSide: 40,
    memberGap: 10,
    line: 17,
    lineWidth: 12,
    end: 8,
  );

  /// The phone's Overview's, in the screen's points (design page 123's
  /// `.ov2`).
  static const phone = TreeFaces._(
    chat: 32 / PhoneShell.zoom,
    gap: 12 / PhoneShell.zoom,
    member: 22 / PhoneShell.zoom,
    memberSide: side + 28 / PhoneShell.zoom,
    memberGap: 11 / PhoneShell.zoom,
    line: side + 16 / PhoneShell.zoom,
    lineWidth: 9 / PhoneShell.zoom,
    end: side,
  );

  /// How far in from the screen's sides the phone's Overview's rows start,
  /// whose faces stand 16 of its points in.
  static const phoneSide = 16 / PhoneShell.zoom - side;

  /// Those of [context]'s project's Overview.
  static TreeFaces overviewOf(BuildContext context) =>
      switch (FormFactor.of(context)) {
        FormFactor.phone => phone,
        FormFactor.desktop => drawn,
      };

  final double chat;
  final double gap;
  final double member;
  final double memberSide;
  final double memberGap;

  /// Where the line a member hangs from stands, and how far along to its
  /// face it goes.
  final double line;
  final double lineWidth;

  /// The room at a row's end.
  final double end;

  /// How far in a row's face stands from its start.
  static const side = 6.0;

  /// What a chat's row takes beside its words: its margins and its face,
  /// with its gap.
  double get frame => side + chat + gap + end;
}

/// An agent's row in a tree of chats with their members under them (app.css's
/// `.pt-r`), the Overview's ([TreeRow]), Pause all's sheet's and the
/// project's Terminals' ([ProjectTerminals]): on the hover's ground while
/// the pointer rests on it, its avatar, a chat's, or for a [member] its
/// team's, or its [lead] in the avatar's place, as a terminal's icon
/// (`.pt-r.t`), hanging from its chat's by a line that starts [hangFrom]
/// above it, then [children] in the row's type. With [onTap] a tap does
/// that.
class TreeRowFrame extends HookWidget {
  const TreeRowFrame({
    super.key,
    this.chat,
    this.lead,
    required this.member,
    this.faces = TreeFaces.drawn,
    required this.height,
    this.lines = 1,
    required this.hangFrom,
    required this.ring,
    required this.children,
    this.dim = false,
    this.onTap,
  }) : assert((chat == null) != (lead == null));

  /// The chat whose avatar it starts with, when it has no [lead].
  final Chat? chat;

  /// What stands in its avatar's place, when it has no [chat].
  final Widget? lead;

  /// Whether it is a member's row, under its chat's.
  final bool member;

  /// How large its face is, and where it and its words stand.
  final TreeFaces faces;

  /// How tall it is at 100 %, around its [lines], one or two: as tall as
  /// they need where the phone's text is larger ([TextSize]).
  final double height;
  final int lines;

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
    final height = TextSize.box(
      context,
      this.height,
      fontSize: FontSizes.s,
      height: Fonts.height,
      under: lines > 1 ? FontSizes.s : null,
    );
    Widget row = StateFade(
      on: hovered.value,
      builder: (context, t, row) => Container(
        height: height,
        padding: EdgeInsets.only(
          left: member ? faces.memberSide : TreeFaces.side,
          right: faces.end,
        ),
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
                left: faces.line - faces.memberSide,
                top: -hangFrom,
                width: faces.lineWidth,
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
                  width: member ? faces.member : faces.chat,
                  child: Center(
                    child: switch ((lead, chat)) {
                      (final lead?, _) => lead,
                      (null, final chat?) when member => MemberAvatar(
                        face: faceOf(chat),
                        ring: ring,
                        dim: dim,
                        size: faces.member,
                      ),
                      (null, final chat?) => ChatAvatar(
                        chat: chat,
                        size: faces.chat,
                        ring: ring,
                      ),
                      (null, null) => const SizedBox.shrink(),
                    },
                  ),
                ),
                SizedBox(width: member ? faces.memberGap : faces.gap),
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
    return tap == null
        ? row
        // A row, whose menu is said of it from outside.
        : TouchTarget(apart: false, child: Semantics(button: true, child: row));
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
/// which keeps its place while you write in it, as a new one's. Your notes
/// alone: the flags its chats' agents wrote are retired, and Find neither
/// shows nor counts one (state-r3/p4 A; flags.md).
List<Note> notesFound(Notes notes, String find) => [
  for (final note in notes.notes)
    if (!note.isFlag &&
        (note.id == notes.open || findsIn(find, [note.title, note.text])))
      note,
];

/// What project [ProjectId]'s Overview's Find looks for, while its
/// Overview shows on the phone (L391).
final overviewFindProvider = NotifierProvider.autoDispose
    .family<FindText, String, ProjectId>((_) => FindText());

/// [chats] as the Overview's Find narrows them to those looking for [find]
/// (L391): a chat or an agent whose name, its name in its team, or role
/// holds it, with its team around it ([teamsFound]); all of them while it
/// looks for nothing.
List<Chat> overviewFound(List<Chat> chats, String find) {
  if (find.trim().isEmpty) return chats;
  return teamsFound(chats, (chat) => _overviewHolds(chat, chats, find));
}

/// Whether [chat]'s name, its name in its team, or its role holds what
/// [find] looks for.
bool _overviewHolds(Chat chat, List<Chat> chats, String find) =>
    findsIn(find, namesOf(chat, chats));

/// The Overview's Find, in the phone's app bar over it (L391; navigation.md,
/// *Doors, menus and keys*, the phone: every list Find): "Find", whole at
/// rest beside Overview, which already says what it finds, its chats,
/// agents and routines, and how many of them hold what it looks for while
/// it looks.
class OverviewFind extends ConsumerWidget {
  const OverviewFind({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(overviewFindProvider(project.id));
    final (:routines, :wait) = _routinesIn(ref, project.id, find);
    final found = ref.watch(
      chatsProvider.select((listed) {
        if (find.trim().isEmpty || !listed.hasValue) return null;
        final chats = [
          for (final chat in listed.value ?? const <Chat>[])
            if (chat.projectId == project.id) chat,
        ];
        return chats.where((chat) => _overviewHolds(chat, chats, find)).length;
      }),
    );
    return FindField(
      hint: 'Find',
      text: find,
      onChanged: ref.read(overviewFindProvider(project.id).notifier).look,
      // Counted once all it looks in is read (loading.md, *No empty state
      // before the view knows*).
      found: found == null || wait != null ? null : found + routines.length,
      maxWidth: double.infinity,
    );
  }
}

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
/// finds show ([notesFound]). With none, Ruddr's face at rest says so
/// (github.md, *A view that holds nothing says so with its face at rest*;
/// A474), until one comes. A new note opens in at its place, and one
/// that goes folds away, as one Find leaves out does (motion.md). Your
/// notes alone: the flags its chats' agents wrote are retired, and none
/// shows (state-r3/p4 A; flags.md).
///
/// It builds only the cards on screen and a little past it, however many
/// notes it holds ([GlideList]; A161).
class ProjectNotes extends HookConsumerWidget {
  const ProjectNotes({super.key, required this.project});

  final Project project;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final notes = ref.watch(notesProvider(project.id));
    final yours = notesFound(notes, ref.watch(notesFindProvider(project.id)));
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
      _ => const ViewNone('No notes yet'),
    };
    // They stand where you left them, what Find finds from its top (A344,
    // L713).
    final finding = ref.watch(notesFindProvider(project.id)).trim().isNotEmpty;
    final spots = ref.read(listSpotsProvider);
    final scroll = useWheelGlideController(
      spot: finding
          ? null
          : spots.projectScrollOf(project.id, ProjectPage.notes),
    );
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
                  GlideList(
                    rows: finding
                        ? null
                        : spots.projectRowsOf(project.id, ProjectPage.notes),
                    gap: 2,
                    // The note open stays built as it scrolls away.
                    keepsAlive: true,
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
/// Every note's actions are Copy, Send to an agent, Post as an issue, where
/// its project has a repository on GitHub ([PostIssueSheet]), Move to
/// another project, where there's another (S501), its menu the projects
/// but its own ([ProjectChoiceMenu]), and Delete.
class NoteCard extends HookConsumerWidget {
  const NoteCard({
    super.key,
    required this.note,
    required this.open,
    this.focused = false,
  });

  final Note note;

  /// Whether it is the note open.
  final bool open;

  /// Whether its title takes the focus as it comes, as a new note's does.
  final bool focused;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final notifier = ref.read(notesProvider(note.project).notifier);
    final hovered = useState(false);
    // Whether Send to an agent's sheet is open, or Post's, or Move's menu.
    final sending = useState(false);
    final posting = useState(false);
    final moving = useState(false);
    final movable = ref.watch(
      projectsProvider.select(
        (all) =>
            all.value?.any((project) => project.id != note.project) ?? false,
      ),
    );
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
    final refused = useState<String?>(null);
    // Those the server never takes, which its foot says at rest too (A585).
    final never = refusedAmong([for (final image in note.images) ?image.image]);
    // What another device writes in it shows, its title as its text does, but
    // where you've typed one since ([NoteTitleBox]).
    if (title.text != note.title) {
      title.value = takenIn(title.value, note.title, focus: titleFocus);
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
      child: FieldDrag(
        child: TextField(
          textCapitalization: sentenceCapitalization,
          controller: controller,
          focusNode: focusNode,
          selectionWidthStyle: BoxWidthStyle.tight,
          contextMenuBuilder: fieldMenu,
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
          mouseCursor: open
              ? SystemMouseCursors.text
              : SystemMouseCursors.click,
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
    final acting =
        hovered.value || open || sending.value || posting.value || moving.value;
    final titleLine =
        MediaQuery.textScalerOf(context).scale(FontSizes.m) * Fonts.height;
    final buttons = Row(
      mainAxisSize: MainAxisSize.min,
      spacing: _actionsGap,
      children: [
        CopyButton(text: noteWordsOf(note), label: 'Copy', ghost: true),
        Popover(
          sheetWidth: SendNoteSheet.width,
          onOpen: (shown) => sending.value = shown,
          anchor: (context, toggle) => IconButtonGhost(
            glyph: Glyphs.message,
            label: SendNoteSheet.title,
            small: true,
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
              small: true,
              onPressed: () {
                PostIssueSheet.opens(ref, note);
                toggle();
              },
            ),
            panel: (context, close) => PostIssueSheet(note: note, close: close),
          ),
        if (movable)
          Popover(
            toEnd: true,
            onOpen: (shown) => moving.value = shown,
            anchor: (context, toggle) => IconButtonGhost(
              glyph: Glyphs.folder,
              label: 'Move to another project',
              small: true,
              onPressed: toggle,
            ),
            panel: (context, close) => ProjectChoiceMenu(
              chosen: null,
              leaves: note.project,
              onChosen: (project) {
                notifier.moveTo(note.id, project.id);
                close();
              },
            ),
          ),
        IconButtonGhost(
          glyph: Glyphs.trash,
          label: 'Delete',
          firstClickOnly: true,
          small: true,
          onPressed: () => notifier.delete(note.id),
        ),
      ],
    );
    final actions = PositionedDirectional(
      top: _padding.top + (titleLine - _action) / 2,
      end: _padding.end,
      child: ShownFade(shown: acting, child: buttons),
    );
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
          if (!sending.value && !posting.value && !moving.value)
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
          child: TouchTarget.heard(
            apart: !open,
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
                      color: palette.hover.withValues(
                        alpha: palette.hover.a * t,
                      ),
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
                                Expanded(
                                  child: field(
                                    controller: title,
                                    focusNode: titleFocus,
                                    style: titleStyle,
                                    hint: 'Title',
                                    action: TextInputAction.next,
                                    onDone: textFocus.requestFocus,
                                    onChanged: (value) =>
                                        notifier.writeTitle(note.id, value),
                                  ),
                                ),
                                const SizedBox(width: 12),
                                // The day's place keeps the room its actions
                                // take there, the day at its end.
                                Container(
                                  constraints: BoxConstraints(
                                    minWidth:
                                        (posts ? 4 : 3) * _action +
                                        (posts ? 3 : 2) * _actionsGap,
                                  ),
                                  alignment: AlignmentDirectional.centerEnd,
                                  child: ShownFade(
                                    shown: !acting,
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
                              draft: NoteWordsBox(note.project, note.id),
                              // Its hint shows while it is open and empty, as
                              // a new note's does.
                              hint: open ? 'Note' : '',
                              look: BoxLook.note,
                              // Its images wait as chips over its words while
                              // it is open, its clip at its foot (L114).
                              clip: false,
                              pick: pick.value,
                              onRefused: (why) => refused.value = why,
                              chips: open,
                              send: BoxSend.none,
                              enterSends: false,
                              ground: palette.page.withValues(alpha: 0),
                              growsUp: false,
                              focus: textFocus,
                              // Its project's files, whichever chat is open,
                              // `$` waiting for the chat you send it to.
                              lists: listsForChat(
                                ref,
                                null,
                                project: note.project,
                              ),
                              cursor: open
                                  ? SystemMouseCursors.text
                                  : SystemMouseCursors.click,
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
                            // the note dialog's (design page 20; L114), which
                            // stays while it says why a picture never goes.
                            Fold(
                              child: !open && never == null
                                  ? null
                                  : Padding(
                                      padding: const EdgeInsets.only(top: 6),
                                      child: Row(
                                        children: [
                                          AttachButton(
                                            onPressed: () {
                                              refused.value = null;
                                              pick.value = Object();
                                            },
                                            refused: refused.value ?? never,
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

/// A note's images at rest, under its words, as a message's are under its
/// (L114): each its picture, once it comes, and the number its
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
            if (image.image case final own?)
              YourShot(
                key: ValueKey(index),
                image: own,
                number: marked.contains(index + 1) ? index + 1 : null,
              ),
        ],
      ),
    );
  }
}
