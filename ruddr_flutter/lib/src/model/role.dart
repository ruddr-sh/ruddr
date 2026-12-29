import 'package:flutter/foundation.dart';

import 'chat.dart';

/// Where a role or a team template lives (agents.md, *Two places*; S101):
/// the project's own, in its repository, or yours everywhere, in Ruddr's
/// folder.
enum TemplatePlace { project, yours }

/// When a role's agents start fresh, as its file's `starts-fresh:` says
/// (S125, SPEC §19; agents.md, *Starts fresh*): never, as an agent starts;
/// on a skills change, Codex's; or between units.
enum StartsFresh { never, onSkillsChange, betweenUnits }

/// The roles an agent can take in a project, as New chat's and New team's
/// menus offer them: the project's own, then yours that none of them
/// replaces, each by name.
List<Role> rolesToTake(List<Role> roles) => [
  for (final place in TemplatePlace.values)
    for (final role in roles)
      if (role.placed == place && !role.replaced) role,
];

/// A role a new chat's agent can start in (SPEC §19): a file, `<name>.md`,
/// the project's own or yours, which names the agent it runs on unless Runs
/// on picks another, and the model and effort it runs on, unless you pick
/// others (picker.md, *A new chat*).
@immutable
class Role {
  const Role({
    required this.name,
    required this.agent,
    this.model,
    this.effort,
    this.place,
    this.path,
    this.replaced = false,
    this.skillsOff,
    this.toolsOff,
    this.connectorsOff,
    this.featuresOff,
    this.startsFresh,
    this.lane,
    this.reviewer,
  });

  /// The coordinator's name: the role a new chat starts in unless you choose
  /// another, while the server has it (shell.md, *A chat in any role*).
  static const coordinator = 'coordinator';

  /// What a role's or a team template's name can be, an hc name, since
  /// members are named after their role (SPEC §20): 1 to 32 of a-z 0-9 - _.
  static final namePattern = RegExp(r'^[a-z0-9_-]{1,32}$');

  /// Its file's name without `.md`: 1 to 32 of a-z 0-9 - _.
  final String name;

  /// The agent its file names, which Runs on shows once you choose it.
  final AgentKind agent;

  /// The model its file names for [agent], by its name as the agent's card
  /// shows it, which the server gives (S98: `opus` is Opus); null for none.
  /// Each of [model] and [effort] stands alone: a file can name either
  /// without the other.
  final String? model;

  /// The effort its file names for [agent]; null for none.
  final String? effort;

  /// Where its file lives; null from a server before S101, whose roles are
  /// all yours.
  final TemplatePlace? place;

  /// Its file's path, on the server's machine; null from a server before
  /// S101.
  final String? path;

  /// Whether the project's own role of its name takes its place in the
  /// project it was listed for, as the list strikes it: yours only.
  final bool replaced;

  /// What its agents leave out, as its file says (S121, S124, SPEC §19):
  /// the skills its `skills-off:` names, the tools its `tools-off:` names,
  /// Claude's alone, with `connectors: off` Claude's claude.ai connectors
  /// or Codex's apps, and the features its `features-off:` names, Codex's
  /// alone; null for a key its file leaves out. The app shows none of them
  /// yet: it carries them as it reads them into what it writes, a
  /// duplicate included.
  final List<String>? skillsOff;
  final List<String>? toolsOff;
  final bool? connectorsOff;
  final List<String>? featuresOff;

  /// When its agents start fresh, as its file's `starts-fresh:` says
  /// (S125); null for a file that leaves it out, which is never, and for
  /// one the app can't read. The app shows it nowhere yet: it carries it as
  /// it reads it into what it writes, a duplicate included, and the server
  /// keeps the file's for a null.
  final StartsFresh? startsFresh;

  /// The lane of the units its members build, and the member who reviews
  /// them, as its file's `lane:` and `reviewer:` say (agents-cli/p1 2);
  /// null for a key its file leaves out. The app shows neither: it carries
  /// them as it reads them into what it writes, a duplicate included, and
  /// the server keeps the file's for a null.
  final String? lane;
  final String? reviewer;

  /// Where it lives, yours when the server doesn't say.
  TemplatePlace get placed => place ?? TemplatePlace.yours;

  /// Its name as the role chip and its menu write it.
  String get label => labelOf(name);

  /// The role [name] as the role chip and its menu write it: its file's
  /// name, with a capital first letter.
  static String labelOf(String name) =>
      name.isEmpty ? name : '${name[0].toUpperCase()}${name.substring(1)}';

  /// What a copyWith leaves as it is.
  static const _same = Object();

  Role copyWith({
    String? name,
    AgentKind? agent,
    Object? model = _same,
    Object? effort = _same,
    TemplatePlace? place,
    Object? path = _same,
    bool? replaced,
  }) => Role(
    name: name ?? this.name,
    agent: agent ?? this.agent,
    model: identical(model, _same) ? this.model : model as String?,
    effort: identical(effort, _same) ? this.effort : effort as String?,
    place: place ?? this.place,
    path: identical(path, _same) ? this.path : path as String?,
    replaced: replaced ?? this.replaced,
    skillsOff: skillsOff,
    toolsOff: toolsOff,
    connectorsOff: connectorsOff,
    featuresOff: featuresOff,
    startsFresh: startsFresh,
    lane: lane,
    reviewer: reviewer,
  );

  @override
  bool operator ==(Object other) =>
      other is Role &&
      other.name == name &&
      other.agent == agent &&
      other.model == model &&
      other.effort == effort &&
      other.place == place &&
      other.path == path &&
      other.replaced == replaced &&
      listEquals(other.skillsOff, skillsOff) &&
      listEquals(other.toolsOff, toolsOff) &&
      other.connectorsOff == connectorsOff &&
      listEquals(other.featuresOff, featuresOff) &&
      other.startsFresh == startsFresh &&
      other.lane == lane &&
      other.reviewer == reviewer;

  @override
  int get hashCode => Object.hash(
    name,
    agent,
    model,
    effort,
    place,
    path,
    replaced,
    Object.hashAll(skillsOff ?? const []),
    Object.hashAll(toolsOff ?? const []),
    connectorsOff,
    Object.hashAll(featuresOff ?? const []),
    startsFresh,
    lane,
    reviewer,
  );

  @override
  String toString() =>
      'Role(${[name, agent.name, ?model, ?effort, ?place?.name, if (replaced) 'replaced'].join(', ')})';
}

/// A file Roles and teams edits, a role's or a team template's, as it was
/// read (A569). Two are the same as they hold the same: [version] and
/// [changedAt] say which reading it is, never what it holds.
sealed class TemplateFile {
  /// What tells what its file held from anything else it may hold: a save
  /// that gives it back is refused once the file changed ([Backend.saveRole]).
  /// [none] for one with no file yet; null from a server before A569, which
  /// writes over whatever is there.
  String? get version;

  /// When its file was last written; null from a server before A569.
  DateTime? get changedAt;

  /// Where it lives, yours when the server doesn't say.
  TemplatePlace get placed;

  /// The [version] of one with no file.
  static const none = '';
}

/// A role as Roles and teams edits it (agents.md, *A role*): what it runs
/// on and where it lives, and its body, the instructions its agent gets at
/// every launch.
@immutable
class RoleFile implements TemplateFile {
  const RoleFile({
    required this.role,
    required this.body,
    this.version,
    this.changedAt,
  });

  final Role role;
  final String body;
  @override
  final String? version;
  @override
  final DateTime? changedAt;

  @override
  TemplatePlace get placed => role.placed;

  /// What a copyWith leaves as it is.
  static const _same = Object();

  RoleFile copyWith({
    Role? role,
    String? body,
    Object? version = _same,
    Object? changedAt = _same,
  }) => RoleFile(
    role: role ?? this.role,
    body: body ?? this.body,
    version: identical(version, _same) ? this.version : version as String?,
    changedAt: identical(changedAt, _same)
        ? this.changedAt
        : changedAt as DateTime?,
  );

  @override
  bool operator ==(Object other) =>
      other is RoleFile && other.role == role && other.body == body;

  @override
  int get hashCode => Object.hash(role, body);

  @override
  String toString() => 'RoleFile($role, ${body.length} chars)';
}

/// One agent of a team template (agents.md, *Templates*; S101): its role,
/// and what it runs on, its role's unless given here; a member's name, its
/// handle in the team, else its role's, numbered when taken.
@immutable
class TeamAgent {
  const TeamAgent({
    this.name,
    this.role,
    this.agent,
    this.model,
    this.effort,
    this.seed,
  });

  final String? name;

  /// Its role, by name; none for a coordinator with no role.
  final String? role;

  /// What it runs on, where the template names it.
  final AgentKind? agent;
  final String? model;
  final String? effort;

  /// The seed its face is drawn from, which New team shows and its chat
  /// keeps (S108); null where none was drawn.
  final String? seed;

  /// What a copyWith leaves as it is.
  static const _same = Object();

  TeamAgent copyWith({
    Object? name = _same,
    Object? role = _same,
    Object? agent = _same,
    Object? model = _same,
    Object? effort = _same,
    Object? seed = _same,
  }) => TeamAgent(
    name: identical(name, _same) ? this.name : name as String?,
    role: identical(role, _same) ? this.role : role as String?,
    agent: identical(agent, _same) ? this.agent : agent as AgentKind?,
    model: identical(model, _same) ? this.model : model as String?,
    effort: identical(effort, _same) ? this.effort : effort as String?,
    seed: identical(seed, _same) ? this.seed : seed as String?,
  );

  @override
  bool operator ==(Object other) =>
      other is TeamAgent &&
      other.name == name &&
      other.role == role &&
      other.agent == agent &&
      other.model == model &&
      other.effort == effort &&
      other.seed == seed;

  @override
  int get hashCode => Object.hash(name, role, agent, model, effort, seed);

  @override
  String toString() =>
      'TeamAgent(${[?name, ?role, ?agent?.name, ?model, ?effort, ?seed].join(', ')})';
}

/// A team template (agents.md, *Templates*; S101): an architecture, its
/// coordinator and each member in its role, never a kind of team built in;
/// the project's own or yours.
@immutable
class TeamTemplate implements TemplateFile {
  const TeamTemplate({
    required this.name,
    required this.coordinator,
    this.members = const [],
    this.about = '',
    this.place,
    this.path,
    this.replaced = false,
    this.version,
    this.changedAt,
  });

  /// Its file's name without `.md`: 1 to 32 of a-z 0-9 - _.
  final String name;
  final TeamAgent coordinator;
  final List<TeamAgent> members;

  /// What the team is for: its file's body.
  final String about;

  /// Where its file lives; null for one not written yet.
  final TemplatePlace? place;
  final String? path;

  /// Whether the project's own template of its name takes its place in the
  /// project it was listed for: yours only.
  final bool replaced;
  @override
  final String? version;
  @override
  final DateTime? changedAt;

  @override
  TemplatePlace get placed => place ?? TemplatePlace.yours;

  /// How many agents it starts: its coordinator and its members.
  int get size => 1 + members.length;

  /// Its name as New team and Roles and teams write it: its file's, its
  /// dashes spaces, with a capital first letter, as `build-team` is Build
  /// team.
  String get label => labelOf(name);

  /// [name] as [label] writes a template's.
  static String labelOf(String name) =>
      Role.labelOf(name.replaceAll(RegExp('[-_]'), ' '));

  /// What a copyWith leaves as it is.
  static const _same = Object();

  TeamTemplate copyWith({
    String? name,
    TeamAgent? coordinator,
    List<TeamAgent>? members,
    String? about,
    TemplatePlace? place,
    Object? path = _same,
    bool? replaced,
    Object? version = _same,
    Object? changedAt = _same,
  }) => TeamTemplate(
    name: name ?? this.name,
    coordinator: coordinator ?? this.coordinator,
    members: members ?? this.members,
    about: about ?? this.about,
    place: place ?? this.place,
    path: identical(path, _same) ? this.path : path as String?,
    replaced: replaced ?? this.replaced,
    version: identical(version, _same) ? this.version : version as String?,
    changedAt: identical(changedAt, _same)
        ? this.changedAt
        : changedAt as DateTime?,
  );

  @override
  bool operator ==(Object other) =>
      other is TeamTemplate &&
      other.name == name &&
      other.coordinator == coordinator &&
      listEquals(other.members, members) &&
      other.about == about &&
      other.place == place &&
      other.path == path &&
      other.replaced == replaced;

  @override
  int get hashCode => Object.hash(
    name,
    coordinator,
    Object.hashAll(members),
    about,
    place,
    path,
    replaced,
  );

  @override
  String toString() =>
      'TeamTemplate($name, $coordinator, $members${place == null ? '' : ', ${place!.name}'}${replaced ? ', replaced' : ''})';
}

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

/// The names [team]'s members start with, in their order: each as the
/// template names it, else after its role, numbered when another before it
/// has the name, its coordinator's among them.
List<String> memberNamesOf(TeamTemplate team) {
  final taken = {team.coordinator.name ?? Role.coordinator};
  return [
    for (final member in team.members)
      () {
        final name = numberedName(
          member.name ?? member.role ?? 'member',
          taken,
        );
        taken.add(name);
        return name;
      }(),
  ];
}
