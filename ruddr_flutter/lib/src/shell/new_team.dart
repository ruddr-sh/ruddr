import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/count_label.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/ask_once.dart' show AskedWhy;
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/reported.dart';
import '../widgets/state_fade.dart';
import '../widgets/wheel_glide.dart';
import 'agent_card.dart';
import 'bring_in.dart';
import 'chat_name.dart';
import 'new_chat.dart';
import 'on_its_way.dart';
import 'open_chat.dart';
import 'pc_press.dart' show pcPressProvider;
import 'roles_view.dart';

// New team (agents.md, *Templates*; design page 17, A team; agents/p4 A):
// a team from a template, the project's own first, then yours everywhere,
// or empty, each of its agents as the app draws an agent, started at once,
// each member idle in its role.

/// One agent of a team as a sheet or a pane shows it: [agent] with its
/// name, its role, what it runs on and its face; known by [key] as its row
/// opens, moves and folds away.
@immutable
class TeamRow {
  const TeamRow(this.key, this.agent, {this.named});

  final int key;

  /// The agent its template names for it, whatever you picked since; null
  /// where it takes its role's.
  final AgentKind? named;

  /// Its name, role and face, the agent it runs on, and the model and
  /// effort the template names or you picked, each null for its role's,
  /// else its agent's own; in New team, a model you picked by the id its
  /// tab showed ([NewTeamNotifier.pickModel]; A350).
  final TeamAgent agent;

  /// It as it starts among [agents] ([agentOn]; A147's ruling, A652): on the
  /// agent the template or its role's file names, or you picked, while that's
  /// on the PC, else on the first that is, on that one's own model and effort
  /// where another was named; while the registry is read with none named, on
  /// none, which the row draws as an agent it doesn't describe, and Start
  /// waits for.
  TeamRow on(Agents? agents) {
    final named = agent.agent;
    final stands = agentOn(named, agents);
    if (stands == named) return this;
    return withAgent(
      named == null
          ? agent.copyWith(agent: stands)
          : agent.copyWith(agent: stands, model: null, effort: null),
    );
  }

  /// That the agent its template names, or else its role's file in [roles],
  /// isn't on the PC ([notHereLine]; A652); null where it's there.
  String? notHere(WidgetRef ref, Agents agents, List<Role> roles) {
    final role = _roleIn(roles, agent.role)?.agent;
    return notHereLine(
      ref,
      agents.notHere(named ?? role),
      whose: named == null || named == role ? 'role' : 'team',
    );
  }

  TeamRow withAgent(TeamAgent agent) => TeamRow(key, agent, named: named);

  /// This row on the agent its role's file names among [roles], where neither
  /// its template nor you named one.
  TeamRow inRole(List<Role> roles) => withAgent(
    agent.copyWith(agent: agent.agent ?? _roleIn(roles, agent.role)?.agent),
  );

  @override
  bool operator ==(Object other) =>
      other is TeamRow &&
      other.key == key &&
      other.agent == agent &&
      other.named == named;

  @override
  int get hashCode => Object.hash(key, agent, named);
}

/// The team templates New team starts from in a project: the project's
/// own, then yours that none of them replaces, each by name (p4 A).
List<TeamTemplate> templatesToStart(List<TeamTemplate> teams) => [
  for (final place in TemplatePlace.values)
    for (final team in teams)
      if (team.placed == place && !team.replaced) team,
];

/// [name] as you typed it, made a member's name: lower case, its spaces
/// dashes; null when it can't be one, as with no letter or digit, or more
/// than 32.
String? memberNameOf(String name) {
  final made = name.trim().toLowerCase().replaceAll(RegExp(r'\s+'), '-');
  return Role.namePattern.hasMatch(made) ? made : null;
}

/// What a name's field says of one [memberNameOf] can't make.
const namesTakeWords = 'Up to 32 letters, digits, - or _';

/// Why the agent [key] of [rows], a team's, can't be named what you [typed]:
/// no name is made of it ([memberNameOf]), or another has it; null as it can.
String? whyNoMemberName(List<TeamRow> rows, int key, String typed) {
  final made = memberNameOf(typed);
  if (made == null) return namesTakeWords;
  return rows.any((row) => row.key != key && row.agent.name == made)
      ? 'The team has an agent by that name'
      : null;
}

/// The rows of [team], or of a team with its coordinator alone when null:
/// its coordinator first, named so unless the template names it, then its
/// members, each named as the template names it, else after its role,
/// numbered when taken; each on the agent the template names, else its
/// role's ([TeamRow.inRole]), else the registry's first (A147), with a face
/// drawn by [seed], and its keys from [key] on.
List<TeamRow> rowsOf(
  TeamTemplate? team,
  List<Role> roles, {
  required String Function(int index, TeamAgent agent) seed,
  required int key,
}) => [
  for (final row in _namedRowsOf(team, roles, seed: seed, key: key))
    row.inRole(roles),
];

/// [rowsOf], each on the agent the template names alone, none for its
/// role's.
List<TeamRow> _namedRowsOf(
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
  final names = [
    lead.name ?? Role.coordinator,
    if (team != null) ...memberNamesOf(team),
  ];
  final rows = <TeamRow>[];
  for (final (index, agent) in agents.indexed) {
    rows.add(
      TeamRow(
        key + index,
        agent.copyWith(
          name: names[index],
          seed: agent.seed ?? seed(index, agent),
        ),
        named: agent.agent,
      ),
    );
  }
  return rows;
}

Role? _roleIn(List<Role> roles, String? name) =>
    rolesToTake(roles).where((role) => role.name == name).firstOrNull;

/// Whether [agent]'s role has no file among [roles], those its project can
/// take, as one whose file was deleted since its template was written: it
/// can't start in it, and its row says so (A569).
bool roleGone(TeamAgent agent, List<Role> roles) =>
    agent.role != null && _roleIn(roles, agent.role) == null;

/// What [row] runs on, standing on [kind], given its agent's [lists]: what
/// the template names or you picked, by its name in [lists] as they are now
/// ([AgentModels.nameOfPicked]; A350), else what its role's file names for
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
  final model = switch (row.agent.model) {
    final picked? => lists?.nameOfPicked(picked) ?? picked,
    null => named?.model ?? lists?.own?.model,
  };
  final effort = row.agent.effort ?? named?.effort ?? lists?.own?.effort;
  return (
    model: model,
    effort: lists == null ? effort : lists.effortForCard(model, effort),
  );
}

/// The effort [row]'s start names on [kind], as its card shows it
/// ([effortToName]).
String? effortNamedOf(
  TeamRow row,
  AgentKind kind,
  List<Role> roles,
  AgentModels? lists,
) {
  final file = _roleIn(roles, row.agent.role);
  return effortToName(
    lists,
    file: file?.agent == kind ? file : null,
    pickedModel: row.agent.model,
    pickedEffort: row.agent.effort,
    model: runsOnOf(row, kind, roles, lists).model,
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
    this.named = const [],
    this.failure,
    this.starting = false,
    this.refusal,
  });

  /// The project it starts in, its new chat's, and its folder; null with
  /// none known.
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

  /// Its agents as the template and you named them, its coordinator first,
  /// with no agent where a row runs on its role's: none until its [roles]
  /// come, as each row is drawn from its role, so that nothing stands, changes
  /// or starts before them (A234).
  final List<TeamRow> named;

  /// Its agents as they show and start, each on what its role's file says
  /// now, unless the template or you named another (L698).
  List<TeamRow> get rows => [
    for (final row in named) row.inRole(roles ?? const []),
  ];

  /// Why its roles and templates couldn't be read, while they couldn't;
  /// null while they come or came.
  final Object? failure;

  /// Whether Start is on its way to the server.
  final bool starting;

  /// Why the team didn't start, until Start is pressed again.
  final String? refusal;

  /// What a copyWith leaves as it is.
  static const _same = Object();

  NewTeam copyWith({
    List<Role>? roles,
    List<TeamTemplate>? templates,
    Object? from = _same,
    bool? chosen,
    List<TeamRow>? named,
    Object? failure = _same,
    bool? starting,
    Object? refusal = _same,
  }) => NewTeam(
    project: project,
    folder: folder,
    roles: roles ?? this.roles,
    templates: templates ?? this.templates,
    from: identical(from, _same) ? this.from : from as TeamTemplate?,
    chosen: chosen ?? this.chosen,
    named: named ?? this.named,
    failure: identical(failure, _same) ? this.failure : failure,
    starting: starting ?? this.starting,
    refusal: identical(refusal, _same) ? this.refusal : refusal as String?,
  );
}

/// New team, from its sheet's opening until its close has ended; null
/// while it isn't open.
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

  /// The watch of the files of the roles and templates it shows (A569).
  StreamSubscription<void>? _watch;

  @override
  NewTeam? build() {
    ref
      ..listen(chatsProvider, (_, chats) => _settle(chats.value))
      ..onDispose(_unwatch);
    return null;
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

  /// Shows [team], reading its project's roles and templates again, and then
  /// each time one of their files is written, comes or goes, so that a member
  /// whose role's file goes says so before you start it.
  void _show(NewTeam team) {
    state = team;
    ref.invalidate(agentModelsProvider);
    final project = team.project?.id;
    var reading = _read(project);
    _unwatch();
    _watch = ref
        .read(backendProvider)
        .watchRoles(project: project)
        .listen(
          (_) => reading = reading.then((_) async {
            // One that couldn't be read waits for your click.
            if (ref.mounted && state?.roles != null) await _read(project);
          }),
          onError: (Object error, StackTrace stack) =>
              reportError(error, stack, "while following the roles' files"),
        );
  }

  void _unwatch() {
    unawaited(_watch?.cancel());
    _watch = null;
  }

  List<TeamRow> _rowsOf(TeamTemplate? team, List<Role> roles) {
    final draw = ref.read(seedProvider);
    final rows = _namedRowsOf(team, roles, seed: (_, _) => draw(), key: _keys);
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
  /// a later reading leaves them as they are, but for what a row takes from
  /// its role ([NewTeam.rows]).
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
      // What came already stays.
      if (ref.mounted && read.lands && now != null && now.roles == null) {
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
      named: _rowsOf(from, roles),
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
      named: roles == null ? null : _rowsOf(template, roles),
    );
  }

  /// Makes [change] in the row [key], which keeps what its template names
  /// ([TeamRow.named]) unless [asNamed] is false, as in another role.
  void _change(
    int key,
    TeamAgent Function(TeamAgent agent) change, {
    bool asNamed = true,
  }) {
    final team = state;
    if (team == null) return;
    state = team.copyWith(
      named: [
        for (final row in team.named)
          if (row.key != key)
            row
          else if (asNamed)
            row.withAgent(change(row.agent))
          else
            TeamRow(key, change(row.agent)),
      ],
    );
  }

  /// The agent the row [key] stands on now; null while the registry, whose
  /// default it may stand on, is read.
  AgentKind? _kindOf(int key) => agentOn(
    state?.rows.where((row) => row.key == key).firstOrNull?.agent.agent,
    ref.read(agentsProvider).value,
  );

  /// Names the agent [key] [name], made a member's name, unless it can't be
  /// one or another agent of the team has it.
  void rename(int key, String name) {
    final team = state;
    if (team == null || whyNoMemberName(team.rows, key, name) != null) return;
    _change(key, (agent) => agent.copyWith(name: memberNameOf(name)));
  }

  /// Puts the agent [key] in the role [name], or none, on the agent its
  /// file names, in place of a pick; with none, on the agent it stands on.
  void chooseRole(int key, String? name) {
    final stays = name == null ? _kindOf(key) : null;
    _change(
      key,
      (agent) =>
          agent.copyWith(role: name, agent: stays, model: null, effort: null),
      asNamed: false,
    );
  }

  /// Runs the agent [key] on [kind], on what its role names for it, else
  /// its own, in place of a pick; the agent it stands on already leaves it
  /// as it is.
  void runOn(int key, AgentKind kind) {
    if (_kindOf(key) == kind) return;
    _change(
      key,
      (agent) => agent.copyWith(agent: kind, model: null, effort: null),
    );
  }

  /// Runs the agent [key] on [model], picked by its tab's name, and keeps
  /// it by the id that tab showed, where its agent's lists tell one
  /// ([AgentModels.pickOf]; A350), as it starts on it; a template's file,
  /// in Roles and teams, keeps the name. At [effort] where it names one
  /// ([TeamRows.onModel]): `''` for none, as a model that takes none. It
  /// stays on the agent whose model it is, whatever its role says next.
  void pickModel(int key, String model, String? effort) {
    final kind = _kindOf(key);
    final lists = kind == null ? null : listsNow(ref, kind);
    _pick(
      key,
      (agent) => agent.copyWith(
        agent: kind,
        model: lists?.pickOf(model) ?? model,
        effort: effort ?? agent.effort,
      ),
    );
  }

  /// Runs the agent [key] at [effort], on the agent whose effort it is, as
  /// [pickModel] does.
  void pickEffort(int key, String effort) {
    final kind = _kindOf(key);
    _pick(key, (agent) => agent.copyWith(agent: kind, effort: effort));
  }

  /// [change] on the row [key] as it stands, in its role ([TeamRow.on]), so
  /// that nothing named for an agent that isn't on the PC goes with a pick for
  /// the one it stands on.
  void _pick(int key, TeamAgent Function(TeamAgent agent) change) {
    final roles = state?.roles ?? const <Role>[];
    final agents = ref.read(agentsProvider).value;
    _change(
      key,
      (agent) => change(TeamRow(key, agent).inRole(roles).on(agents).agent),
    );
  }

  /// Leaves the member [key] out of this start; its coordinator stays.
  void leaveOut(int key) {
    final team = state;
    if (team == null || team.named.firstOrNull?.key == key) return;
    state = team.copyWith(
      named: [
        for (final row in team.named)
          if (row.key != key) row,
      ],
    );
  }

  /// Adds a member in the role [name], named after it, numbered when taken.
  void add(String name) {
    final team = state;
    if (team == null) return;
    state = team.copyWith(
      named: [
        ...team.named,
        TeamRow(
          _keys++,
          TeamAgent(
            name: numberedName(name, {
              for (final row in team.named) ?row.agent.name,
            }),
            role: name,
            seed: ref.read(seedProvider)(),
          ),
        ),
      ],
    );
  }

  /// Its sheet closes, as Cancel closes it: what it read for it and is
  /// still on its way lands nowhere, and what it shows stays as its sheet
  /// goes away whole, until it has gone ([gone]; A241, round 4).
  void leave() {
    _unwatch();
    _reads.dropAll();
  }

  /// Its sheet has gone, its close ended: it goes with it.
  void gone() {
    leave();
    state = null;
  }

  /// Starts the team in its folder, its coordinator, then each member,
  /// idle, each in its role, and opens its coordinator's chat once the list
  /// holds it. Answers whether the server took it, for its sheet to close: it
  /// keeps what you chose until then, and says why where it didn't go, as a
  /// question does with the PC out of reach ([PcPress.why]; L698). Once its
  /// sheet has closed, the toast says it.
  Future<bool> start() async {
    final team = state;
    final folder = team?.folder;
    if (team == null || folder == null || team.starting) return false;
    final press = ref.read(pcPressProvider);
    if (press.why case final why?) {
      state = team.copyWith(refusal: why);
      return false;
    }
    final asked = _reads.begin(#start);
    state = team.copyWith(starting: true, refusal: null);
    final ChatId chat;
    try {
      chat = await _launch(team, folder);
    } catch (error, stack) {
      reportError(error, stack, 'while starting a team');
      if (!ref.mounted) return false;
      final why =
          press.whyFailed(error) ??
          ["Couldn't start the team", ?whyOf(error)].join(' · ');
      if (asked.lands) {
        state = state?.copyWith(starting: false, refusal: why);
      } else {
        press.says(why);
      }
      return false;
    }
    if (!ref.mounted) return false;
    _opening = chat;
    _settle(ref.read(chatsProvider).value);
    return asked.lands;
  }

  /// Starts [team] in [folder], each row on the agent it stands on
  /// ([TeamRow.on]), read once the registry has come ([launchAgentOf]; A147);
  /// and at the effort its card shows ([effortNamedOf]; S716).
  Future<ChatId> _launch(NewTeam team, String folder) async {
    final kinds = [
      for (final row in team.rows) await launchAgentOf(ref, row.agent.agent),
    ];
    final agents = ref.read(agentsProvider).value;
    final roles = team.roles ?? const <Role>[];
    final [lead, ...members] = [
      for (final (at, row) in [
        for (final row in team.rows) row.on(agents),
      ].indexed)
        row.agent.copyWith(
          agent: kinds[at],
          effort: effortNamedOf(
            row,
            kinds[at],
            roles,
            listsNow(ref, kinds[at]),
          ),
        ),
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

/// New team's sheet over the window, opening as [asks] asks, from the
/// control that asked: a team in a new chat's Role, its one way in
/// (navigation.md, *One + per page*).
class NewTeamPopover extends ConsumerWidget {
  const NewTeamPopover({super.key, required this.asks});

  final PopoverAsks asks;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    sheetWidth: NewTeamSheet.width,
    // On the phone, as tall as its members need, up to the screen's top
    // (agents.md, *New team is a sheet*).
    toTop: true,
    asks: asks,
    onOpen: (open) {
      if (!open) ref.read(newTeamProvider.notifier).leave();
    },
    onGone: ref.read(newTeamProvider.notifier).gone,
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => NewTeamSheet(close: close),
  );
}

/// New team's sheet (design page 17, A team): From, the template's chip,
/// how many agents it starts or empty; each agent as the app draws one, its
/// face, name, role and what it runs on, ✕ leaving a member out of this
/// start; Add a member, or a session of yours brought in as one; and
/// Start the team, its members idle until the coordinator gives them work. It
/// closes once the server has taken the team; where it couldn't, it stays as
/// you left it, and says why (L698). A name still open in its field is taken
/// first, and one that can't be the agent's keeps the team from starting
/// (L726).
///
/// On the phone it is the phone's sheet (design page 68, `#ph-team`;
/// agents.md, *New team is a sheet*), as tall as its members need, at the
/// phone's sizes: From and its chip, how many agents under them, each
/// agent a row whose tap raises its card ([TeamRowView]), Add a member,
/// and Cancel and Start the team at its foot, under your thumb. Members
/// that need more room than the sheet has grow it to the screen's top, and
/// scroll there. A session brought in as a member stays on the desktop.
class NewTeamSheet extends HookConsumerWidget {
  const NewTeamSheet({super.key, required this.close});

  final VoidCallback close;

  /// How wide it is over the window, as drawn.
  static const width = 560.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final names = useMemoized(OpenNames.new);
    final team = ref.watch(newTeamProvider);
    if (team == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final phone = Popover.inSheet(context);
    final notifier = ref.read(newTeamProvider.notifier);
    final roles = team.roles ?? const <Role>[];
    final from = team.from;
    // How many it starts: the template's own until its rows come.
    final count = team.roles == null ? from?.size ?? 1 : team.rows.length;
    // While it starts, what it starts stays as it shows (L698).
    Widget stands(Widget child) =>
        IgnorePointer(ignoring: team.starting, child: child);
    final chip = stands(
      Popover(
        anchor: (context, toggle) => HeaderChip(
          label: from?.label ?? 'Empty',
          detail: from == null ? null : _whose(from, team.project),
          outlined: true,
          large: phone,
          // On the phone, on the page's ground in its sheet.
          ground: phone ? palette.page : null,
          onTap: toggle,
        ),
        panel: (context, close) => _TemplateMenu(
          onChosen: (template) {
            notifier.startFrom(template);
            close();
          },
        ),
      ),
    );
    // How many it starts (agents.md, *New team is a sheet*): Empty its
    // coordinator alone, until a member is added to it.
    final says = Text(
      switch ((from, count)) {
        (_, 1) => 'starts with the coordinator alone',
        (null, _) => '${countLabel(count, 'agent')}, each in its role',
        _ => '${countLabel(count, 'agent')}, each in its role · or start empty',
      },
      maxLines: TextSize.larger(context) ? null : 1,
      overflow: TextSize.larger(context)
          ? TextOverflow.clip
          : TextOverflow.ellipsis,
    );
    final rows = stands(
      OpenNamesScope(
        names: names,
        child: TeamRows(
          // Until its roles come, the face where its rows will come, or why
          // they couldn't be read (loading.md).
          wait: switch (team) {
            NewTeam(failure: final error?) => ViewFailed.of(
              "Couldn't read the roles",
              error,
              again: notifier.readAgain,
            ),
            NewTeam(templates: null) => const ViewReading('Reading the roles'),
            _ => null,
          },
          rows: team.rows,
          roles: roles,
          colors: AvatarPalettes.of(
            team.project?.palette ?? ProjectPalette.teal,
          ),
          // What each member's card says it's in: the template, else, empty,
          // the project, as a new chat's card says.
          inside: switch ((from, team.project)) {
            (final from?, _) => from.label,
            (null, final project?) => project.name,
            (null, null) => null,
          },
          onRename: notifier.rename,
          onRole: notifier.chooseRole,
          onKind: notifier.runOn,
          onModel: notifier.pickModel,
          onEffort: notifier.pickEffort,
          onLeaveOut: notifier.leaveOut,
          onAdd: notifier.add,
          // Bringing a session in as a member stays on the desktop, as Bring
          // in's drag does (agents.md, *On the phone*).
          onBringIn: phone
              ? null
              : () {
                  close();
                  ref.read(bringInProvider.notifier).open();
                },
        ),
      ),
    );
    final muted = TextStyle(
      fontSize: phone ? FontSizes.m : FontSizes.xs,
      height: 1.4,
      color: palette.ink3,
    );
    // Why it didn't start folds open under how its members start (L698).
    final idle = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Members start idle, each in its role, until the coordinator gives '
          'them work.',
          style: muted,
        ),
        AskedWhy(team.refusal, style: muted),
      ],
    );
    final cancel = Button(
      label: 'Cancel',
      look: ButtonLook.ghost,
      tall: phone,
      onPressed: close,
    );
    final start = Button(
      label: 'Start the team',
      look: ButtonLook.ink,
      tall: phone,
      // It waits for the roles, which its rows' agents come from (A234), and
      // for each agent whose role is gone to be given another, or left out
      // (A569); and while it's on its way, for the server to take it (L698).
      onPressed:
          team.folder == null ||
              team.roles == null ||
              team.starting ||
              team.rows.any((row) => roleGone(row.agent, roles))
          ? null
          : () async {
              if (!names.take()) return;
              if (await notifier.start() && context.mounted) close();
            },
    );
    if (phone) {
      const side = EdgeInsets.symmetric(horizontal: SheetSizes.side);
      // What it starts from scrolls with its rows where the phone's text is
      // larger, which on a phone on its side leaves them no room (A497).
      final larger = TextSize.larger(context);
      final from = [
        Padding(
          padding: side.copyWith(top: 14),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: SheetSizes.words, color: palette.ink3),
            child: Row(
              spacing: 12,
              children: [
                const Text('From'),
                Flexible(child: chip),
              ],
            ),
          ),
        ),
        Padding(
          padding: side.copyWith(top: 8, bottom: 8),
          child: DefaultTextStyle.merge(
            style: TextStyle(fontSize: FontSizes.m, color: palette.ink3),
            child: says,
          ),
        ),
      ];
      return SheetPanel(
        width: width,
        padding: EdgeInsets.zero,
        // Its rows run across it, their words the sheet's sides in.
        phoneSides: 0,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const Padding(
              padding: side,
              child: SheetHead(glyph: Glyphs.team, title: 'New team'),
            ),
            if (!larger) ...from,
            // Its rows scroll in the sheet once it stands at the screen's
            // top and still holds no more ([Popover.toTop]), a pull past
            // their top taking the sheet down ([Popover.scrollOf]), fading
            // at their foot while more stands below.
            Flexible(
              child: SheetFade(
                child: GlideScrollView(
                  bars: BarsAt.none,
                  controller: Popover.scrollOf(context),
                  child: larger
                      ? Column(
                          mainAxisSize: MainAxisSize.min,
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [...from, rows],
                        )
                      : rows,
                ),
              ),
            ),
            Padding(padding: side.copyWith(top: 6), child: idle),
            Padding(
              padding: side.copyWith(top: 16),
              child: FootButtons(children: [cancel, start]),
            ),
          ],
        ),
      );
    }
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
                chip,
                Expanded(child: says),
              ],
            ),
          ),
          // Its rows scroll between From and its foot once the window has
          // no more room for them, as a template's do in Roles and teams,
          // gliding on the wheel (L132).
          Flexible(
            child: GlideScrollView(bars: BarsAt.both, child: rows),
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
                      child: idle,
                    ),
                  ),
                ),
                cancel,
                start,
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// Whose [template] is, after its name on its chip: the project's, as
  /// `kestrel's`, or yours.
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
          detail: 'Starts with the coordinator alone',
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
/// and teams. While its rows are on their way, [wait], the face stands
/// where they'll come, over Add a member ([WaitsInPlace]). On the phone,
/// each row at the phone's sizes, its tap raising its card, which says it
/// is [inside] the team (design page 68, `#ph-team`), and Add a member a
/// row of its own, picking a role from a sheet.
class TeamRows extends StatelessWidget {
  const TeamRows({
    super.key,
    this.wait,
    required this.rows,
    required this.roles,
    required this.colors,
    this.inside,
    this.ofFile = false,
    required this.onRename,
    required this.onRole,
    required this.onKind,
    required this.onModel,
    required this.onEffort,
    required this.onLeaveOut,
    required this.onAdd,
    this.onBringIn,
  });

  /// What its rows wait for, while they're on their way; none once they
  /// came, or for rows that never wait.
  final ViewWait? wait;

  final List<TeamRow> rows;

  /// The roles its agents can take, as the server lists them.
  final List<Role> roles;

  /// Its faces' colours: its project's.
  final List<Color> colors;

  /// What its members are in, as their cards say it on the phone: its
  /// template's name, or its project's; none to say.
  final String? inside;

  /// Whether they're a template's file's, in Roles and teams, as it's
  /// written, rather than a team's that starts here (A652).
  final bool ofFile;

  final void Function(int key, String name) onRename;
  final void Function(int key, String? role) onRole;
  final void Function(int key, AgentKind kind) onKind;

  /// A model picked for the agent [key], by its tab's name, as a file
  /// keeps it, with the effort that goes with it, null where that's the one
  /// it shows, or `''` for none, as one
  /// that takes none has ([AgentModels.effortWith]): both at once.
  final void Function(int key, String model, String? effort) onModel;
  final void Function(int key, String effort) onEffort;
  final ValueChanged<int> onLeaveOut;
  final ValueChanged<String> onAdd;
  final VoidCallback? onBringIn;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final taking = rolesToTake(roles);
    final add = Popover(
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
    );
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Its rows where they'll come, the face over what it reads while
        // they're on their way (loading.md).
        WaitsInPlace(
          wait: wait,
          builder: (_) => GlideColumn(
            gap: phone ? 0 : 2,
            children: [
              for (final (index, row) in rows.indexed)
                TeamRowView(
                  key: ValueKey(row.key),
                  row: row,
                  lead: index == 0,
                  roles: roles,
                  colors: colors,
                  inside: inside,
                  ofFile: ofFile,
                  onRename: (name) => onRename(row.key, name),
                  refuses: (name) => whyNoMemberName(rows, row.key, name),
                  onRole: (role) => onRole(row.key, role),
                  onKind: (kind) => onKind(row.key, kind),
                  onModel: (model, effort) => onModel(row.key, model, effort),
                  onEffort: (effort) => onEffort(row.key, effort),
                  onLeaveOut: () => onLeaveOut(row.key),
                ),
            ],
          ),
        ),
        // Add a member, on the phone a row of its own (page 68's `.add`),
        // its roles a sheet.
        if (phone)
          SizedBox(
            height: SheetSizes.rowIn(context),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: SheetSizes.side),
              child: Align(alignment: Alignment.centerLeft, child: add),
            ),
          )
        else ...[
          const SizedBox(height: 12),
          // Add a member (`.tm-add`), and a session of yours as one.
          SizedBox(
            height: 32,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 6),
              child: Row(
                children: [
                  add,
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
      ],
    );
  }
}

/// Words that do something when clicked, an icon before them when given,
/// darker as the pointer rests on them; on the phone at its sizes, its
/// icon an icon's and its words a sheet's (design page 68's `.add`).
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
    final phone = FormFactor.of(context) == FormFactor.phone;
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
                spacing: phone ? SheetSizes.glyphGap : 8,
                children: [
                  if (glyph != null)
                    Glyph(
                      glyph,
                      size: phone ? SheetSizes.glyph : 14,
                      // On the phone, its icon in the third ink, as a
                      // sheet's are.
                      color: phone ? palette.ink3 : ink,
                    ),
                  Text(
                    label,
                    style: TextStyle(
                      fontSize: phone ? SheetSizes.words : FontSizes.s,
                      color: ink,
                    ),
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
///
/// On the phone (design page 68's `.mrow`), its face, its name, and its
/// role and what it runs on on one line, then ✕ for a member; a tap on it
/// raises its card, the new chat's card with its role ([RunsOnCard]): its
/// face and its name, which edits in place, [inside] the team, then its
/// role, agent, model and effort, each a tap. The row stands on the raised
/// hover's ground while its card shows.
///
/// One whose role has no file any more says so in the place of what it runs
/// on, [goneWords], in the refusals' colour, its role still to pick (A569).
class TeamRowView extends HookConsumerWidget {
  const TeamRowView({
    super.key,
    required this.row,
    required this.lead,
    required this.roles,
    required this.colors,
    this.inside,
    this.ofFile = false,
    required this.onRename,
    required this.refuses,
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

  /// What its card says it is in on the phone ([TeamRows.inside]).
  final String? inside;

  /// Whether it's a template's file's, as it's written ([TeamRows.ofFile]).
  final bool ofFile;

  final ValueChanged<String> onRename;

  /// Why a name you typed can't be its ([whyNoMemberName]); null as it can.
  final String? Function(String typed) refuses;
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

  /// Its face on the phone (design page 68's `.mrow .av`).
  static const _phoneFace = 36.0;

  /// What an agent's row, under its name, says while its role is gone
  /// ([roleGone]).
  static const goneWords = 'This role is gone. Choose another.';

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final agents = ref.watch(agentsProvider).value;
    final row = ofFile ? this.row : this.row.on(agents);
    final agent = row.agent;
    final name = agent.name ?? '';
    final kind = agent.agent ?? agents?.first ?? AgentKind.unknown;
    final notHere = ofFile
        ? null
        : row.notHere(ref, agents ?? Agents.none, roles);
    final lists = listsFor(ref, kind);
    final (:model, :effort) = runsOnOf(row, kind, roles, lists);

    final edit = useNameEdit(
      debugLabel: 'Team member name',
      refuses: (typed) => typed == name ? null : refuses(typed),
      onKeep: (typed) {
        if (typed != name) onRename(typed);
      },
    );
    final carded = useState(false);
    final seed = agent.seed ?? steadySeed(name);
    final taking = rolesToTake(roles);
    final gone = roleGone(agent, roles);
    final foot = TextSpan(
      text: lead
          ? 'For its coordinator, from its start.'
          : 'For this member, from its start.',
    );

    if (FormFactor.of(context) == FormFactor.phone) {
      return Popover(
        onOpen: (shown) => carded.value = shown,
        anchor: (context, toggle) => _PhoneRow(
          face: Avatar(
            seed: seed,
            colors: colors,
            size: _phoneFace,
            ring: palette.surface,
          ),
          name: name,
          // In no role, it says so, as the desktop's row does.
          says: gone
              ? goneWords
              : [
                  agent.role ?? 'No role',
                  runsOnLine(ref.watch(agentProvider(kind)), model, effort),
                ].join(' · '),
          refused: gone,
          raised: carded.value,
          onTap: toggle,
          onLeaveOut: lead ? null : onLeaveOut,
        ),
        panel: (context, close) => RunsOnCard(
          kind: kind,
          lists: lists,
          model: model,
          effort: effort,
          onKind: onKind,
          ofFile: ofFile,
          notHere: notHere,
          title: CardTitle(
            name: name,
            face: (size, ring) =>
                Avatar(seed: seed, colors: colors, size: size, ring: ring),
            where: switch (inside) {
              final inside? => 'in $inside',
              null => null,
            },
            onRename: onRename,
            refuses: refuses,
          ),
          // Its role, among those a member takes; the coordinator's, No
          // role too.
          role: RoleChoice(
            roles: taking,
            none: lead,
            chosen: agent.role,
            onChosen: onRole,
            onRolesAndTeams: null,
          ),
          onModel: (picked, taken) =>
              onModel(picked, taken == effort ? null : taken),
          onEffort: onEffort,
          foot: foot,
        ),
      );
    }

    final nameStyle = TextStyle(
      fontSize: FontSizes.s,
      fontWeight: FontWeight.w500,
      color: palette.ink,
    );
    final named = edit.draw(
      style: nameStyle,
      look: NameFieldLook.ringed,
      placed: (field) => Align(alignment: Alignment.centerLeft, child: field),
      shown: MouseRegion(
        cursor: SystemMouseCursors.text,
        child: Semantics(
          button: true,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: () => edit.open(
              TextEditingValue(
                text: name,
                selection: TextSelection.collapsed(offset: name.length),
              ),
            ),
            child: Text(
              name,
              maxLines: 1,
              softWrap: false,
              overflow: TextOverflow.ellipsis,
              style: nameStyle,
            ),
          ),
        ),
      ),
    );
    // On the sheet's surface, the raised hover (L512).
    final hover = StandingOn.hoverOf(context);
    return MouseRegion(
      onEnter: (_) => hovered.value = true,
      onExit: (_) => hovered.value = false,
      child: StateFade(
        on: hovered.value,
        builder: (context, t, child) => DecoratedBox(
          decoration: ControlDecoration(
            color: hover.withValues(alpha: hover.a * t),
          ),
          child: child,
        ),
        child: SizedBox(
          height: 36,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 6),
            child: Row(
              children: [
                Avatar(seed: seed, colors: colors, size: _face),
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
                    child: gone
                        ? Text(
                            goneWords,
                            // Two lines in its row, for a longer name.
                            maxLines: 2,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: FontSizes.xs,
                              height: 1.25,
                              color: palette.negative,
                            ),
                          )
                        : Popover(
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
                              ofFile: ofFile,
                              notHere: notHere,
                              // Its effort too, where the model doesn't take
                              // the one it shows (picker.md, *Effort*).
                              onModel: (picked, taken) => onModel(
                                picked,
                                taken == effort ? null : taken,
                              ),
                              onEffort: onEffort,
                              foot: foot,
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

/// A team's agent's row on the phone (design page 68's `.mrow`): its
/// [face], its [name] and what it [says], its role and what it runs on, on
/// one line under it, each ending in … where the row holds no more, then
/// ✕ leaving it out, for a member, [onLeaveOut]. What it says is in the
/// refusals' colour where it's [refused], as for one whose role is gone. A
/// tap on it, but on ✕, tells [onTap]; it stands on the raised hover's
/// ground while [raised], fading there and back as a hover does.
class _PhoneRow extends StatelessWidget {
  const _PhoneRow({
    required this.face,
    required this.name,
    required this.says,
    required this.refused,
    required this.raised,
    required this.onTap,
    required this.onLeaveOut,
  });

  final Widget face;
  final String name;
  final String says;
  final bool refused;
  final bool raised;
  final VoidCallback onTap;
  final VoidCallback? onLeaveOut;

  /// How tall it stands at least, and how much room its ✕ takes.
  static const _height = 60.0, _leave = 40.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final onLeaveOut = this.onLeaveOut;
    // Heard by the words it shows, its name once (A629).
    return Semantics(
      button: true,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: StateFade(
          on: raised,
          builder: (context, t, row) => ColoredBox(
            color: palette.hoverRaised.withValues(
              alpha: palette.hoverRaised.a * t,
            ),
            child: row,
          ),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              minHeight: TextSize.box(
                context,
                _height,
                fontSize: SheetSizes.words,
                height: Fonts.height,
                under: FontSizes.m,
              ),
            ),
            child: Padding(
              padding: const EdgeInsets.fromLTRB(SheetSizes.side, 8, 8, 8),
              child: Row(
                spacing: 12,
                children: [
                  face,
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      spacing: 2,
                      children: [
                        Text(
                          name,
                          maxLines: 1,
                          softWrap: false,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: SheetSizes.words,
                            fontWeight: FontWeight.w500,
                            color: palette.ink,
                          ),
                        ),
                        Text(
                          says,
                          // What's wrong reads whole, and its row grows.
                          maxLines: refused ? null : 1,
                          softWrap: refused,
                          overflow: refused ? null : TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: FontSizes.m,
                            color: refused ? palette.negative : palette.ink3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  SizedBox.square(
                    dimension: _leave,
                    child: onLeaveOut == null
                        ? null
                        : Center(
                            child: IconButtonGhost(
                              glyph: Glyphs.x,
                              label: 'Leave $name out',
                              small: false,
                              color: palette.ink3,
                              onPressed: onLeaveOut,
                            ),
                          ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
