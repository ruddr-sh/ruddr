import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'agent_card.dart';
import 'bring_in.dart';
import 'chat_name.dart';
import 'new_chat.dart';
import 'open_chat.dart';
import 'roles_view.dart';
import 'on_its_way.dart';

// New team (agents.md, *Templates*; design page 17, A team; agents/p4 A):
// a team from a template, the project's own first, then yours everywhere,
// or empty, each of its agents as the app draws an agent, started at once,
// each member idle in its role.

/// One agent of a team as a sheet or a pane shows it: [agent] with its
/// name, its role, what it runs on and its face; known by [key] as its row
/// opens, moves and folds away.
@immutable
class TeamRow {
  const TeamRow(this.key, this.agent);

  final int key;

  /// Its name, role and face, the agent it runs on, and the model and
  /// effort the template names or you picked, each null for its role's,
  /// else its agent's own.
  final TeamAgent agent;

  /// The agent it stands on, given the registry, [agents] ([agentOn]; A147's
  /// ruling): the one the template or its role's file names, or you picked,
  /// else the registry's default; while the registry is read, none, which
  /// the row draws as an agent it doesn't describe, and Start waits for.
  AgentKind kindIn(Agents? agents) =>
      agentOn(agent.agent, agents) ?? AgentKind.unknown;

  TeamRow withAgent(TeamAgent agent) => TeamRow(key, agent);

  @override
  bool operator ==(Object other) =>
      other is TeamRow && other.key == key && other.agent == agent;

  @override
  int get hashCode => Object.hash(key, agent);
}

/// The team templates New team starts from in a project: the project's
/// own, then yours that none of them replaces, each by name (p4 A).
List<TeamTemplate> templatesToStart(List<TeamTemplate> teams) => [
  for (final place in TemplatePlace.values)
    for (final team in teams)
      if (team.placed == place && !team.replaced) team,
];

/// [name], or with the first number from 2 that makes it none of [taken],
/// as the server names a member after its role, within a name's 32.
String numberedName(String name, Set<String> taken) {
  if (!taken.contains(name)) return name;
  for (var number = 2; ; number++) {
    final suffix = '-$number';
    final stem = name.length + suffix.length > 32
        ? name.substring(0, 32 - suffix.length)
        : name;
    if (!taken.contains('$stem$suffix')) return '$stem$suffix';
  }
}

/// [name] as you typed it, made a member's name: lower case, its spaces
/// dashes; null when it can't be one, as with no letter or digit, or more
/// than 32.
String? memberNameOf(String name) {
  final made = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
  return Role.namePattern.hasMatch(made) ? made : null;
}

/// The rows of [team], or of a team with its coordinator alone when null:
/// its coordinator first, named so unless the template names it, then its
/// members, each named as the template names it, else after its role,
/// numbered when taken; each on the agent the template names, else its
/// role's, else [first], the registry's first (A147), with a face drawn by
/// [seed], and its keys from [key] on.
List<TeamRow> rowsOf(
  TeamTemplate? team,
  List<Role> roles, {
  required String Function(int index, TeamAgent agent) seed,
  required int key,
}) {
  final lead =
      team?.coordinator ??
      TeamAgent(
        role: roles.any((role) => role.name == Role.coordinator)
            ? Role.coordinator
            : null,
      );
  final agents = [lead, ...?team?.members];
  final taken = <String>{};
  final rows = <TeamRow>[];
  for (final (index, agent) in agents.indexed) {
    final name = index == 0
        ? agent.name ?? Role.coordinator
        : numberedName(agent.name ?? agent.role ?? 'member', taken);
    taken.add(name);
    rows.add(
      TeamRow(
        key + index,
        agent.copyWith(
          name: name,
          agent: agent.agent ?? _roleIn(roles, agent.role)?.agent,
          seed: agent.seed ?? seed(index, agent),
        ),
      ),
    );
  }
  return rows;
}

Role? _roleIn(List<Role> roles, String? name) =>
    rolesToTake(roles).where((role) => role.name == name).firstOrNull;

/// What [row] runs on, standing on [kind], given its agent's [lists]: what
/// the template names or you picked, else what its role's file names for
/// its agent, else its agent's own, as a new chat's third chip finds it;
/// none for an effort its model doesn't take ([AgentModels.effortAt]).
({String? model, String? effort}) runsOnOf(
  TeamRow row,
  AgentKind kind,
  List<Role> roles,
  AgentModels? lists,
) {
  final file = _roleIn(roles, row.agent.role);
  final named = file?.agent == kind ? file : null;
  final model = row.agent.model ?? named?.model ?? lists?.own?.model;
  final effort = row.agent.effort ?? named?.effort ?? lists?.own?.effort;
  return (
    model: model,
    effort: lists == null ? effort : lists.effortAt(model, effort),
  );
}

/// A face's seed that stays the same for [text], drawn as a chat's are
/// (`a` and three of 0-9a-z), for an agent with no chat yet whose face
/// should hold still, as a template's in Roles and teams.
String steadySeed(String text) {
  var hash = 0x811c9dc5;
  for (final unit in text.codeUnits) {
    hash = ((hash ^ unit) * 0x01000193) & 0xffffffff;
  }
  const digits = '0123456789abcdefghijklmnopqrstuvwxyz';
  return 'a${[for (var i = 0; i < 3; i++) digits[(hash >> (i * 8)) % 36]].join()}';
}

/// What New team shows while its sheet is open.
@immutable
class NewTeam {
  const NewTeam({
    this.project,
    this.folder,
    this.roles,
    this.templates,
    this.from,
    this.chosen = false,
    this.rows = const [],
    this.failure,
  });

  /// The project it starts in, the one New chat would take, and its
  /// folder; null with none known.
  final Project? project;
  final String? folder;

  /// The roles its agents can take, and the templates it can start from,
  /// as the server lists them for its project: null until they come.
  final List<Role>? roles;
  final List<TeamTemplate>? templates;

  /// The template its rows come from; null for none, empty.
  final TeamTemplate? from;

  /// Whether you chose [from], which the templates coming leave as it is.
  final bool chosen;

  /// Its agents, its coordinator first: none until its [roles] come, as
  /// each row is drawn from its role, so that nothing stands, changes or
  /// starts before them (A234).
  final List<TeamRow> rows;

  /// Why its roles and templates couldn't be read, while they couldn't;
  /// null while they come or came.
  final Object? failure;

  /// What a copyWith leaves as it is.
  static const _same = Object();

  NewTeam copyWith({
    List<Role>? roles,
    List<TeamTemplate>? templates,
    Object? from = _same,
    bool? chosen,
    List<TeamRow>? rows,
    Object? failure = _same,
  }) => NewTeam(
    project: project,
    folder: folder,
    roles: roles ?? this.roles,
    templates: templates ?? this.templates,
    from: identical(from, _same) ? this.from : from as TeamTemplate?,
    chosen: chosen ?? this.chosen,
    rows: rows ?? this.rows,
    failure: identical(failure, _same) ? this.failure : failure,
  );
}

/// New team, while its sheet is open; null while it isn't.
final newTeamProvider = NotifierProvider<NewTeamNotifier, NewTeam?>(
  NewTeamNotifier.new,
);

class NewTeamNotifier extends Notifier<NewTeam?> {
  /// The next row's key.
  var _keys = 0;

  /// Its reads of the roles and templates (SPEC §12.5): only the newest
  /// lands, in the sheet it was read for, so that what the server answers
  /// for an earlier opening leaves the sheet as it is.
  final _reads = KeyedReads<Symbol>();

  /// The chat each team you started opens in, once the list holds it.
  ChatId? _opening;

  @override
  NewTeam? build() {
    ref.listen(chatsProvider, (_, chats) => _settle(chats.value));
    return null;
  }

  /// Opens it in the project New chat would take, its rows those of the
  /// first of the server's templates, the project's own first, once its
  /// roles and they come.
  void open() {
    final (:project, :from) = startsIn(
      ref,
      viewing: ref.read(rolesViewProvider)?.project,
    );
    _show(NewTeam(project: project, folder: project?.folder ?? from?.folder));
  }

  /// Opens it on [template], or Empty with none, picked in a new chat's
  /// Role (navigation.md, *One + per page*): in that chat's [project] and
  /// [folder], its rows the template's once its roles come, read for
  /// [project] itself.
  void openOn(
    TeamTemplate? template, {
    required Project project,
    required String? folder,
  }) => _show(
    NewTeam(project: project, folder: folder, from: template, chosen: true),
  );

  /// Shows [team], reading its project's roles and templates again.
  void _show(NewTeam team) {
    state = team;
    ref.invalidate(agentModelsProvider);
    unawaited(_read(team.project?.id));
  }

  List<TeamRow> _rowsOf(TeamTemplate? team, List<Role> roles) {
    final draw = ref.read(seedProvider);
    final rows = rowsOf(team, roles, seed: (_, _) => draw(), key: _keys);
    _keys += rows.length;
    return rows;
  }

  /// Reads its roles and templates again, after they couldn't be read.
  void readAgain() {
    final team = state;
    if (team == null) return;
    state = team.copyWith(failure: null);
    unawaited(_read(team.project?.id));
  }

  /// Reads [project]'s roles and templates, once what Roles and teams
  /// wrote has landed, so that they're never older
  /// than a change made there; one that fails says why in From's place,
  /// its rows waiting meanwhile. Its rows are made as its roles first come,
  /// from the template you chose or it opened on, else from their first;
  /// a later reading leaves them as they are.
  Future<void> _read(ProjectId? project) async {
    final read = _reads.begin(#lists);
    final backend = ref.read(backendProvider);
    final List<Role> roles;
    final List<TeamTemplate> teams;
    try {
      await ref.read(rolesViewProvider.notifier).landed;
      (roles, teams) = (
        await backend.roles(project: project),
        await backend.teams(project: project),
      );
    } catch (error) {
      final now = state;
      if (ref.mounted && read.lands && now != null) {
        state = now.copyWith(failure: error);
      }
      return;
    }
    final now = state;
    if (!ref.mounted || !read.lands || now == null) return;
    final templates = templatesToStart(teams);
    if (now.roles != null) {
      state = now.copyWith(roles: roles, templates: templates);
      return;
    }
    final from = now.chosen ? now.from : templates.firstOrNull;
    state = now.copyWith(
      roles: roles,
      templates: templates,
      from: from,
      rows: _rowsOf(from, roles),
    );
  }

  /// Starts from [template] instead, or empty with none: its rows at once,
  /// or as its roles come.
  void startFrom(TeamTemplate? template) {
    final team = state;
    if (team == null) return;
    final roles = team.roles;
    state = team.copyWith(
      from: template,
      chosen: true,
      rows: roles == null ? null : _rowsOf(template, roles),
    );
  }

  void _change(int key, TeamAgent Function(TeamAgent agent) change) {
    final team = state;
    if (team == null) return;
    state = team.copyWith(
      rows: [
        for (final row in team.rows)
          row.key == key ? row.withAgent(change(row.agent)) : row,
      ],
    );
  }

  /// Names the agent [key] [name], made a member's name, unless it can't be
  /// one or another agent of the team has it.
  void rename(int key, String name) {
    final made = memberNameOf(name);
    final team = state;
    if (made == null || team == null) return;
    if (team.rows.any((row) => row.key != key && row.agent.name == made)) {
      return;
    }
    _change(key, (agent) => agent.copyWith(name: made));
  }

  /// Puts the agent [key] in the role [name], or none, on the agent its
  /// file names, in place of a pick.
  void chooseRole(int key, String? name) {
    final roles = state?.roles ?? const <Role>[];
    _change(
      key,
      (agent) => agent.copyWith(
        role: name,
        agent: _roleIn(roles, name)?.agent ?? agent.agent,
        model: null,
        effort: null,
      ),
    );
  }

  /// Runs the agent [key] on [kind], on what its role names for it, else
  /// its own, in place of a pick; the agent it stands on already leaves it
  /// as it is.
  void runOn(int key, AgentKind kind) => _change(
    key,
    (agent) => agentOn(agent.agent, ref.read(agentsProvider).value) == kind
        ? agent
        : agent.copyWith(agent: kind, model: null, effort: null),
  );

  /// Runs the agent [key] on [model], at [effort] where it names one
  /// ([TeamRows.onModel]): `''` for none, as a model that takes none.
  void pickModel(int key, String model, String? effort) => _change(
    key,
    (agent) => agent.copyWith(model: model, effort: effort ?? agent.effort),
  );

  void pickEffort(int key, String effort) =>
      _change(key, (agent) => agent.copyWith(effort: effort));

  /// Leaves the member [key] out of this start; its coordinator stays.
  void leaveOut(int key) {
    final team = state;
    if (team == null || team.rows.firstOrNull?.key == key) return;
    state = team.copyWith(
      rows: [
        for (final row in team.rows)
          if (row.key != key) row,
      ],
    );
  }

  /// Adds a member in the role [name], named after it, numbered when taken.
  void add(String name) {
    final team = state;
    if (team == null) return;
    final roles = team.roles ?? const <Role>[];
    state = team.copyWith(
      rows: [
        ...team.rows,
        TeamRow(
          _keys++,
          TeamAgent(
            name: numberedName(name, {
              for (final row in team.rows) ?row.agent.name,
            }),
            role: name,
            agent: _roleIn(roles, name)?.agent,
            seed: ref.read(seedProvider)(),
          ),
        ),
      ],
    );
  }

  /// Closes it, as Cancel does.
  void leave() {
    _reads.drop(#lists);
    state = null;
  }

  /// Starts the team in its folder, its coordinator, then each member,
  /// idle, each in its role, and opens its coordinator's chat once the list
  /// holds it. The server's refusal is reported.
  void start() {
    final team = state;
    final folder = team?.folder;
    if (team == null || folder == null) return;
    state = null;
    unawaited(
      _launch(team, folder).then(
        (chat) {
          if (!ref.mounted) return;
          _opening = chat;
          _settle(ref.read(chatsProvider).value);
        },
        onError: (Object error, StackTrace stack) => FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while starting a team'),
          ),
        ),
      ),
    );
  }

  /// Starts [team] in [folder], each row on the agent it stands on: the one
  /// the template or its role's file names, or you picked, else the
  /// registry's default, read once it has come ([launchAgentOf]; A147).
  Future<ChatId> _launch(NewTeam team, String folder) async {
    final [lead, ...members] = [
      for (final row in team.rows)
        row.agent.copyWith(agent: await launchAgentOf(ref, row.agent.agent)),
    ];
    return ref
        .read(backendProvider)
        .startTeam(
          folder,
          TeamTemplate(
            name: team.from?.name ?? 'team',
            coordinator: lead,
            members: members,
            about: team.from?.about ?? '',
          ),
        );
  }

  /// Opens the coordinator's chat of the team you started once the list
  /// holds it.
  void _settle(List<Chat>? chats) {
    final chat = _opening;
    if (chat == null || !(chats ?? const []).any((each) => each.id == chat)) {
      return;
    }
    _opening = null;
    ref.read(openChatIdProvider.notifier).open(chat);
  }
}

/// New team's sheet over the window, opening as [asked] changes from where
/// it stands, which takes no room: from +; or as [asks] asks, from the
/// control that asked: a team in a new chat's Role (navigation.md, *One +
/// per page*).
class NewTeamPopover extends ConsumerWidget {
  const NewTeamPopover({super.key, this.asked, this.asks});

  final int? asked;
  final PopoverAsks? asks;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    sheetWidth: NewTeamSheet.width,
    openOn: asked,
    asks: asks,
    onOpen: (open) {
      if (!open) ref.read(newTeamProvider.notifier).leave();
    },
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => NewTeamSheet(close: close),
  );
}

/// New team's sheet (design page 17, A team): From, the template's chip,
/// how many agents it starts or empty; each agent as the app draws one, its
/// face, name, role and what it runs on, ✕ leaving a member out of this
/// start; Add a member, or a session of yours brought in as one; and
/// Start the team, its members idle until the coordinator gives them work.
class NewTeamSheet extends ConsumerWidget {
  const NewTeamSheet({super.key, required this.close});

  final VoidCallback close;

  /// How wide it is over the window, as drawn.
  static const width = 560.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(newTeamProvider);
    if (team == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final notifier = ref.read(newTeamProvider.notifier);
    final roles = team.roles ?? const <Role>[];
    final from = team.from;
    // How many it starts: the template's own until its rows come.
    final count = team.roles == null ? from?.size ?? 1 : team.rows.length;
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          const SheetHead(glyph: Glyphs.team, title: 'New team'),
          // From (`.tplr`): the template's chip, and what it starts.
          DefaultTextStyle.merge(
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            child: Row(
              spacing: 10,
              children: [
                const Text('From'),
                Popover(
                  anchor: (context, toggle) => HeaderChip(
                    label: from?.label ?? 'Empty',
                    detail: from == null ? null : _whose(from, team.project),
                    outlined: true,
                    onTap: toggle,
                  ),
                  panel: (context, close) => _TemplateMenu(
                    onChosen: (template) {
                      notifier.startFrom(template);
                      close();
                    },
                  ),
                ),
                Expanded(
                  child: _FromSays(
                    reading: team.templates == null,
                    failed: switch (team.failure) {
                      final error? => ViewFailed.of(
                        "Couldn't read the roles",
                        error,
                        again: notifier.readAgain,
                      ),
                      null => null,
                    },
                    child: Text(
                      from == null
                          ? 'its coordinator, adding each member'
                          : '$count agents, each in its role · or empty, '
                                'adding each',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                ),
              ],
            ),
          ),
          // Its rows scroll between From and its foot once the window has
          // no more room for them, as a template's do in Roles and teams,
          // gliding on the wheel (L132).
          Flexible(
            child: GlideScrollView(
              bars: BarsAt.both,
              child: TeamRows(
                rows: team.rows,
                roles: roles,
                colors: AvatarPalettes.of(
                  team.project?.palette ?? ProjectPalette.teal,
                ),
                onRename: notifier.rename,
                onRole: notifier.chooseRole,
                onKind: notifier.runOn,
                onModel: notifier.pickModel,
                onEffort: notifier.pickEffort,
                onLeaveOut: notifier.leaveOut,
                onAdd: notifier.add,
                onBringIn: () {
                  close();
                  ref.read(bringInProvider.notifier).open();
                },
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        'Members start idle, each in its role, until the '
                        'coordinator gives them work.',
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          height: 1.4,
                          color: palette.ink3,
                        ),
                      ),
                    ),
                  ),
                ),
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  onPressed: close,
                ),
                Button(
                  label: 'Start the team',
                  look: ButtonLook.ink,
                  // It waits for the roles, which its rows' agents come
                  // from (A234).
                  onPressed: team.folder == null || team.roles == null
                      ? null
                      : () {
                          notifier.start();
                          close();
                        },
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Whose [template] is, after its name on its chip: the project's, as
  /// `herdr's`, or yours.
  static String _whose(TeamTemplate template, Project? project) =>
      switch (template.placed) {
        TemplatePlace.project => "${project?.name ?? 'the project'}'s",
        TemplatePlace.yours => 'yours',
      };
}

/// The From chip's menu: the templates New team starts from, the
/// project's own first, then yours, then Empty. It reads them itself.
class _TemplateMenu extends ConsumerWidget {
  const _TemplateMenu({required this.onChosen});

  final ValueChanged<TeamTemplate?> onChosen;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = ref.watch(newTeamProvider);
    final templates = team?.templates ?? const <TeamTemplate>[];
    return MenuPanel(
      width: 240,
      children: [
        for (final template in templates)
          MenuItem(
            label: template.label,
            detail: NewTeamSheet._whose(template, team?.project),
            chosen:
                team?.from?.name == template.name &&
                team?.from?.placed == template.placed,
            onTap: () => onChosen(template),
          ),
        if (templates.isNotEmpty) const MenuDivider(),
        MenuItem(
          label: 'Empty',
          detail: 'Its coordinator, adding each member',
          chosen: team?.from == null,
          onTap: () => onChosen(null),
        ),
      ],
    );
  }
}

/// A team's agents as rows (design page 17's `.tm`): each as the app draws
/// an agent, its face, its name, which a click turns into a field, its role
/// and what it runs on, each a chip opening its menu or card, and ✕ leaving
/// a member out, its coordinator first, with none; then Add a member,
/// which picks a role, and with [onBringIn], a session of yours brought in
/// as one. A row that comes opens in at its place, and one left out folds
/// away (motion.md, *Lists*). New team's, and a team template's in Roles
/// and teams.
class TeamRows extends StatelessWidget {
  const TeamRows({
    super.key,
    required this.rows,
    required this.roles,
    required this.colors,
    required this.onRename,
    required this.onRole,
    required this.onKind,
    required this.onModel,
    required this.onEffort,
    required this.onLeaveOut,
    required this.onAdd,
    this.onBringIn,
  });

  final List<TeamRow> rows;

  /// The roles its agents can take, as the server lists them.
  final List<Role> roles;

  /// Its faces' colours: its project's.
  final List<Color> colors;

  final void Function(int key, String name) onRename;
  final void Function(int key, String? role) onRole;
  final void Function(int key, AgentKind kind) onKind;

  /// A model picked for the agent [key], with the effort that goes with
  /// it, null where that's the one it shows, or `''` for none, as one
  /// that takes none has ([AgentModels.effortWith]): both at once.
  final void Function(int key, String model, String? effort) onModel;
  final void Function(int key, String effort) onEffort;
  final ValueChanged<int> onLeaveOut;
  final ValueChanged<String> onAdd;
  final VoidCallback? onBringIn;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final taking = rolesToTake(roles);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        GlideColumn(
          gap: 2,
          children: [
            for (final (index, row) in rows.indexed)
              TeamRowView(
                key: ValueKey(row.key),
                row: row,
                lead: index == 0,
                roles: roles,
                colors: colors,
                onRename: (name) => onRename(row.key, name),
                onRole: (role) => onRole(row.key, role),
                onKind: (kind) => onKind(row.key, kind),
                onModel: (model, effort) => onModel(row.key, model, effort),
                onEffort: (effort) => onEffort(row.key, effort),
                onLeaveOut: () => onLeaveOut(row.key),
              ),
          ],
        ),
        const SizedBox(height: 12),
        // Add a member (`.tm-add`), and a session of yours as one.
        SizedBox(
          height: 32,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Popover(
                  anchor: (context, toggle) => _Link(
                    glyph: Glyphs.plus,
                    label: 'Add a member',
                    color: palette.ink2,
                    onTap: taking.isEmpty ? null : toggle,
                  ),
                  panel: (context, close) => MenuPanel(
                    width: 232,
                    children: [
                      for (final role in taking)
                        MenuItem(
                          label: role.name,
                          onTap: () {
                            close();
                            onAdd(role.name);
                          },
                        ),
                    ],
                  ),
                ),
                const Spacer(),
                if (onBringIn case final bringIn?)
                  _Link(
                    label: 'or bring in a session as one ›',
                    color: palette.ink3,
                    onTap: bringIn,
                  ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// Words that do something when clicked, an icon before them when given,
/// darker as the pointer rests on them.
class _Link extends HookWidget {
  const _Link({
    this.glyph,
    required this.label,
    required this.color,
    required this.onTap,
  });

  final GlyphData? glyph;
  final String label;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final glyph = this.glyph;
    return Semantics(
      button: true,
      label: label,
      excludeSemantics: true,
      onTap: onTap,
      child: MouseRegion(
        cursor: onTap == null ? MouseCursor.defer : SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: StateFade(
            on: hovered.value && onTap != null,
            builder: (context, t, _) {
              final ink = Color.lerp(color, palette.ink, t)!;
              return Row(
                mainAxisSize: MainAxisSize.min,
                spacing: 8,
                children: [
                  if (glyph != null) Glyph(glyph, size: 14, color: ink),
                  Text(
                    label,
                    style: TextStyle(fontSize: FontSizes.s, color: ink),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// One agent of a team (`.tm-r`): its face, its name, its role's chip,
/// what it runs on, the picker's own chip, and ✕ for a member, on the
/// hover's ground as the pointer rests on it.
class TeamRowView extends HookConsumerWidget {
  const TeamRowView({
    super.key,
    required this.row,
    required this.lead,
    required this.roles,
    required this.colors,
    required this.onRename,
    required this.onRole,
    required this.onKind,
    required this.onModel,
    required this.onEffort,
    required this.onLeaveOut,
  });

  final TeamRow row;

  /// Whether it is the team's coordinator, which stays.
  final bool lead;
  final List<Role> roles;
  final List<Color> colors;
  final ValueChanged<String> onRename;
  final ValueChanged<String?> onRole;
  final ValueChanged<AgentKind> onKind;

  /// A model picked, with its effort, as [TeamRows.onModel] has it.
  final void Function(String model, String? effort) onModel;
  final ValueChanged<String> onEffort;
  final VoidCallback onLeaveOut;

  /// Its columns' widths: the face and the name as drawn, and the role 20 px
  /// narrower than page 17's `.tm-r`, where what runs on overflows its own
  /// column into the ✕'s, so that it reads whole here, `Claude · Opus ·
  /// xhigh` too; the widest role's chip, implementer, still fits.
  static const _face = 24.0, _name = 150.0, _role = 130.0, _gap = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final editing = useState(false);
    final field = useTextEditingController();
    final focus = useFocusNode(debugLabel: 'Team member name');
    final agent = row.agent;
    final name = agent.name ?? '';
    final kind = row.kindIn(ref.watch(agentsProvider).value);
    final lists = listsFor(ref, kind);
    final (:model, :effort) = runsOnOf(row, kind, roles, lists);

    void keep() {
      if (!editing.value) return;
      editing.value = false;
      if (field.text != name) onRename(field.text);
    }

    final keeping = useRef(keep)..value = keep;
    useEffect(() {
      void moved() {
        if (!focus.hasFocus) keeping.value();
      }

      focus.addListener(moved);
      return () => focus.removeListener(moved);
    }, [focus]);

    final nameStyle = TextStyle(
      fontSize: FontSizes.s,
      fontWeight: FontWeight.w500,
      color: palette.ink,
    );
    final named = editing.value
        ? Align(
            alignment: Alignment.centerLeft,
            child: NameField(
              field: field,
              focus: focus,
              style: nameStyle,
              ringed: true,
              onKeep: keep,
              onLeave: () => editing.value = false,
            ),
          )
        : MouseRegion(
            cursor: SystemMouseCursors.text,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () {
                field.value = TextEditingValue(
                  text: name,
                  selection: TextSelection.collapsed(offset: name.length),
                );
                editing.value = true;
              },
              child: Text(
                name,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: nameStyle,
              ),
            ),
          );
    final taking = rolesToTake(roles);
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, child) => DecoratedBox(
          decoration: ControlDecoration(
            color: palette.hover.withValues(alpha: palette.hover.a * t),
          ),
          child: child,
        ),
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Avatar(
                  seed: agent.seed ?? steadySeed(name),
                  colors: colors,
                  size: _face,
                ),
                const SizedBox(width: _gap),
                SizedBox(width: _name, child: named),
                const SizedBox(width: _gap),
                SizedBox(
                  width: _role,
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Popover(
                      anchor: (context, toggle) => HeaderChip(
                        label: agent.role ?? 'No role',
                        outlined: true,
                        small: true,
                        onTap: toggle,
                      ),
                      panel: (context, close) => MenuPanel(
                        width: 232,
                        children: [
                          for (final role in taking)
                            MenuItem(
                              label: role.name,
                              chosen: agent.role == role.name,
                              onTap: () {
                                close();
                                onRole(role.name);
                              },
                            ),
                          if (lead) ...[
                            if (taking.isNotEmpty) const MenuDivider(),
                            MenuItem(
                              label: 'No role',
                              chosen: agent.role == null,
                              onTap: () {
                                close();
                                onRole(null);
                              },
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: _gap),
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: Popover(
                      gap: 10,
                      anchor: (context, toggle) => HeaderChip(
                        label: runsOnLine(
                          ref.watch(agentProvider(kind)),
                          model,
                          effort,
                        ),
                        outlined: true,
                        small: true,
                        onTap: toggle,
                      ),
                      panel: (context, close) => RunsOnCard(
                        kind: kind,
                        lists: lists,
                        model: model,
                        effort: effort,
                        onKind: onKind,
                        // Its effort too, where the model doesn't take
                        // the one it shows (picker.md, *Effort*).
                        onModel: (picked, taken) =>
                            onModel(picked, taken == effort ? null : taken),
                        onEffort: onEffort,
                        foot: TextSpan(
                          text: lead
                              ? 'For its coordinator, from its start.'
                              : 'For this member, from its start.',
                        ),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: _gap),
                SizedBox(
                  width: 24,
                  child: lead
                      ? null
                      : IconButtonGhost(
                          glyph: Glyphs.x,
                          label: 'Leave $name out',
                          color: palette.ink4,
                          onPressed: onLeaveOut,
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// What From says it starts, [child], until the templates it starts from
/// have been on their way a while, [reading]: the piece's line, "Reading
/// the roles", in its place until they come (loading.md); or, once they
/// couldn't be read, [failed], what failed and why. Its rows take members
/// meanwhile, as while the server can't be reached.
class _FromSays extends HookWidget {
  const _FromSays({
    required this.reading,
    required this.failed,
    required this.child,
  });

  final bool reading;
  final ViewFailed? failed;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final failed = this.failed;
    final long = useOnItsWay(reading ? true : null) != null;
    if (failed != null) return OnItsWayLine.failed(failed);
    return long ? const OnItsWayLine(what: 'Reading the roles') : child;
  }
}
