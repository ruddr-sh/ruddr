import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:crypto/crypto.dart';
import 'package:yaml/yaml.dart';

import '../agents/agent_programs.dart';
import '../decisions/ref_follow.dart';
import '../file_watch.dart';
import '../generated/protocol.dart';
import '../held_read.dart';
import '../refusals.dart';
import '../serial.dart';
import '../tells_in_order.dart';
import '../whole_file.dart';

/// A role as its file holds it: what the app sees, and the body its agent
/// gets as its own instructions, trimmed, empty when it has none.
typedef RoleFile = ({AgentRole role, String body});

/// A role's file as `ruddr team check` reads it ([Roles.readEach]): its
/// name, its place, its path as the check shows it, its text, and the
/// role it holds, or, null, why it can't be read as one, [refusal].
typedef RoleRead = ({
  String name,
  TemplatePlace place,
  String shown,
  String text,
  RoleFile? file,
  String? refusal,
});

/// A role's or a team template's file as it was read: its name without
/// `.md`, its text, where it lives, its path, and when it was last written.
typedef _TemplateText = ({
  String name,
  String text,
  TemplatePlace place,
  String path,
  DateTime changedAt,
});

/// What a folder of roles or of team templates holds, as last read (S808):
/// its files' marks, by which a change to any of them is told, one that
/// can't be read as what it is too, and each that can, in no order.
typedef _Folder<T> = ({String marks, List<T> files});

/// The roles a new chat's agent can start in (SPEC §19), and the team
/// templates a new team starts from (S101; agents.md, Templates): one
/// Markdown file each, `<name>.md`, in two places, the project's own, in
/// its repository's `.agents/roles/` and `.agents/teams/`, beside the
/// skills its agents share, and yours everywhere, in [directory] and
/// [teams], Ruddr's folders. In its project, the project's takes the place
/// of yours of the same name. A role is shaped like an hc template,
/// frontmatter then body:
///
/// ```md
/// ---
/// agent: claude
/// model: opus
/// effort: max
/// ---
/// You coordinate this chat's work…
/// ```
///
/// `agent` is `claude`, `codex` or `antigravity`; `model` and `effort` may be
/// left out, and other keys are ignored. Four more say what its agents
/// leave out (S121, S124), and a role without them leaves out nothing:
///
/// ```md
/// skills-off: dataviz, pdf, xlsx
/// tools-off: Workflow, Artifact
/// connectors: off
/// features-off: plugins, image_generation, multi_agent
/// ```
///
/// `skills-off`, `tools-off` and `features-off` name skills, tools and
/// Codex's features, comma-separated, each in its agent's own names;
/// `connectors: off` leaves out Claude's claude.ai connectors, Codex's
/// apps and Grok's grok.com connectors (LeftOut). Claude takes no
/// features, Codex no tools, Grok its tools and connectors alone, and
/// Antigravity its tools alone, as agy's own deny rules (S386): a key its
/// agent doesn't take stays in the file, and its descriptor says so
/// (AgentCan). A launch reads its role's file itself, so an edit counts from
/// the next one, with no restart; the lists the app shows are held, and
/// read again as a file changes (S808). An edit to those keys relaunches who runs in
/// the role at their next idle moment (§8.6), at once for one already idle
/// when Roles and teams wrote it ([written]).
///
/// One more says when its agents start fresh (S125; StartsFresh), and a
/// role without it never does:
///
/// ```md
/// starts-fresh: between-units
/// ```
///
/// `never`, `on-skills-change`, Codex's, which stays in a Claude role's
/// file and reads as never there, or `between-units`. It's read where it
/// counts, as a skills change or a unit reaches the agent, so an edit
/// counts from then, with no relaunch.
///
/// Two more give its members' units their lane and reviewer
/// (agents-cli/p1 2; SPEC §19, Units), which a member's line in
/// `team.yaml` overrides ([memberLane]), read as a unit is added or moved:
///
/// ```md
/// lane: standard
/// reviewer: server-reviewer
/// ```
final class Roles {
  Roles({
    required this.directory,
    this.teams,
    this.every = const Duration(seconds: 2),
    this.settle = const Duration(milliseconds: 100),
    this.hearsWrites = tellsWrites,
    void Function(String message)? log,
  }) : _log = log ?? ((_) {});

  /// Your role files' folder, Ruddr's `roles/`.
  final String directory;

  /// Your team templates' folder, Ruddr's `teams/`; null for a server that
  /// keeps none of yours.
  final String? teams;

  /// How often a folder no watch can start on is looked at instead.
  final Duration every;

  /// Whether a watch of a folder hears every write there ([tellsWrites]):
  /// one whose doesn't is read at each ask.
  final Future<bool> Function(String folder) hearsWrites;

  /// How long after a write [watch] tells it: a file written in two steps is
  /// told once, whole.
  final Duration settle;
  final void Function(String message) _log;

  /// The writes to each file, by its path, one after another: none goes in
  /// between another's look at the file and its write (A569).
  final _writes = KeyedSerial<String>('role files');

  final _written = StreamController<String>.broadcast();

  /// The name of each role this server wrote or moved, as Roles and teams
  /// saves, duplicates and moves them (S121): Relaunches looks at the
  /// role's running agents at once, so one already idle whose role's keys
  /// changed what it leaves out relaunches then. A hand edit of a file comes
  /// on none: it
  /// counts at the agent's next event.
  Stream<String> get written => _written.stream;

  /// A role's name, an hc name, since members are named after their role
  /// (§20): 1 to 32 of a-z 0-9 - _. A team template's name alike.
  static final namePattern = RegExp(r'^[a-z0-9_-]{1,32}$');

  /// The folder of the roles of the project in [project], its folder.
  static String projectRoles(String project) => '$project/.agents/roles';

  /// The folder of the team templates of the project in [project].
  static String projectTeams(String project) => '$project/.agents/teams';

  /// Every role, by name, yours, and with [project], a project's folder,
  /// the project's own first among those of a name, yours of that name
  /// marked replaced. A file that isn't one, by its name or what it holds,
  /// is left out and logged; no folder is no roles. As last read, which is
  /// read again as a file changes (S808).
  Future<List<AgentRole>> list({String? project}) async {
    final [own, yours] = await Future.wait([
      if (project == null)
        Future.value(const <RoleFile>[])
      else
        _heldRoles(projectRoles(project), TemplatePlace.project),
      _heldRoles(directory, TemplatePlace.yours),
    ]);
    final names = {for (final (:role, body: _) in own) role.name};
    return [
      for (final (:role, body: _) in own) role,
      for (final (:role, body: _) in yours)
        role.copyWith(replaced: names.contains(role.name)),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  /// Each folder of roles and of team templates asked for, by its path,
  /// held until a file in it changes, comes or goes (S808).
  final _roles = <String, HeldRead<_Folder<RoleFile>>>{};
  final _teams = <String, HeldRead<_Folder<TeamTemplate>>>{};
  var _closed = false;

  /// The path of each of those whose files changed, once they're read
  /// again: what [watch] tells from.
  final _moved = TellsInOrder<String>();

  Future<List<RoleFile>> _heldRoles(String folder, TemplatePlace place) async =>
      (await _rolesHeld(folder, place).now).files;

  Future<List<TeamTemplate>> _heldTeams(
    String folder,
    TemplatePlace place,
  ) async => (await _teamsHeld(folder, place).now).files;

  HeldRead<_Folder<RoleFile>> _rolesHeld(String folder, TemplatePlace place) =>
      _roles[folder] ??= _held(folder, place, 'role', _parseRole);

  HeldRead<_Folder<TeamTemplate>> _teamsHeld(
    String folder,
    TemplatePlace place,
  ) => _teams[folder] ??= _held(folder, place, 'team template', _parseTeam);

  /// What [folder] of [place] holds, each a [what] read by [parse]
  /// ([_all]), read again once a file's mark there changed.
  HeldRead<_Folder<T>> _held<T>(
    String folder,
    TemplatePlace place,
    String what,
    T Function(_TemplateText read) parse,
  ) {
    _Folder<T>? last;
    final held = HeldRead<_Folder<T>>(
      follow: (moved) => RefFollow.folder(
        path: folder,
        hears: hearsWrites,
        every: every,
        moved: moved,
        failed: (error) => _log(
          'could not watch $folder (${error.runtimeType}): it is looked '
          'at every ${every.inSeconds} s',
        ),
      ),
      read: () async {
        final marks = await _marksIn(folder);
        return last?.marks == marks
            ? last!
            : last = (
                marks: marks,
                files: await _all(folder, place, what, parse),
              );
      },
      changed: (was, now) {
        if (was.marks != now.marks) _moved.add(folder);
      },
    );
    // Asked as the server stops, it follows nothing (S930).
    if (_closed) unawaited(held.close());
    return held;
  }

  /// Holds what the project in [project], a folder, has of its own no more,
  /// as it has left it.
  void letGo(String project) {
    for (final held in [
      ?_roles.remove(projectRoles(project)),
      ?_teams.remove(projectTeams(project)),
    ]) {
      unawaited(held.close());
    }
  }

  /// Follows no folder more: what's asked from then on is read ([_held]).
  Future<void> close() async {
    _closed = true;
    final held = [..._roles.values, ..._teams.values];
    _roles.clear();
    _teams.clear();
    await Future.wait([for (final each in held) each.close()]);
  }

  /// Tells each time a file of a role or a team template changed, came or
  /// went, yours, and with [project], a project's folder, its own (A569),
  /// whoever wrote it, once [list] and [teamTemplates] have it; and once at
  /// first, as one may have changed since it was read.
  Stream<void> watch({String? project}) {
    final teams = this.teams;
    Future<String> marks() async => [
      for (final MapEntry(key: folder, value: place) in {
        directory: TemplatePlace.yours,
        if (project != null) projectRoles(project): TemplatePlace.project,
      }.entries)
        (await _rolesHeld(folder, place).now).marks,
      for (final MapEntry(key: folder, value: place) in {
        ?teams: TemplatePlace.yours,
        if (project != null) projectTeams(project): TemplatePlace.project,
      }.entries)
        (await _teamsHeld(folder, place).now).marks,
    ].join('\n');
    final folders = {
      directory,
      ?teams,
      if (project != null) ...[projectRoles(project), projectTeams(project)],
    };
    final told = StreamController<void>();
    StreamSubscription<String>? moves;
    var looking = Future<void>.value();
    Timer? settling;
    String? before;
    Future<void> look() async {
      final now = await marks();
      if (now == before || told.isClosed) return;
      before = now;
      told.add(null);
    }

    told
      ..onListen = () {
        moves = _moved.stream.where(folders.contains).listen((_) {
          settling ??= Timer(settle, () {
            settling = null;
            looking = looking.then((_) => look());
          });
        });
        looking = look();
      }
      ..onCancel = () async {
        unawaited(told.close());
        settling?.cancel();
        await moves?.cancel();
      };
    return told.stream;
  }

  /// What tells a change to any file `<name>.md` in [folder]: the mark of
  /// each ([fileMark]), by its path; none for no folder.
  static Future<String> _marksIn(String folder) async {
    final marks = await Future.wait([
      for (final FileSystemEntity(:path) in await _entriesIn(folder))
        if (path.endsWith('.md')) fileMark(path).then((mark) => '$path $mark'),
    ]);
    return (marks..sort()).join('\n');
  }

  /// What's in [folder]: nothing where it isn't there, or is no folder, as
  /// a link that git wrote on Windows as a file with its target in it.
  static Future<List<FileSystemEntity>> _entriesIn(String folder) async {
    try {
      return await Directory(folder).list().toList();
    } on PathNotFoundException {
      return const [];
    } on FileSystemException catch (error) {
      if (error.osError?.errorCode == _notAFolder) return const [];
      rethrow;
    }
  }

  /// ENOTDIR, Linux's and macOS's alike.
  static const _notAFolder = 20;

  /// Each role file in both places, the project's in [project], its
  /// folder, when given, then yours, as `ruddr team check` reads them
  /// (agents-cli/p1 2): its name, its place, its path as the check shows
  /// it ([shownPath]), its text, and the role it holds, or why it can't be
  /// read as one. A file whose name isn't a role's is left out, as [list]
  /// leaves it out.
  Future<List<RoleRead>> readEach({String? project}) async => [
    if (project != null)
      ...await _all(
        projectRoles(project),
        TemplatePlace.project,
        'role',
        _readOf,
      ),
    ...await _all(directory, TemplatePlace.yours, 'role', _readOf),
  ];

  /// The path a role file [name] of [place] shows as, from the folder its
  /// place is in: `roles/<name>.md`, yours, in Ruddr's folder, or
  /// `.agents/roles/<name>.md`, a project's, in its repository.
  static String shownPath(TemplatePlace place, String name) =>
      place == TemplatePlace.project
      ? '.agents/roles/$name.md'
      : 'roles/$name.md';

  static RoleRead _readOf(_TemplateText read) {
    RoleFile? file;
    String? refusal;
    try {
      file = _parseRole(read);
    } on FormatException catch (error) {
      refusal = error.message;
    }
    return (
      name: read.name,
      place: read.place,
      shown: shownPath(read.place, read.name),
      text: read.text,
      file: file,
      refusal: refusal,
    );
  }

  /// The role [name] as its file holds it now: with [project], the
  /// project's own when it has one, else yours.
  ///
  /// Throws [AgentException] `invalid` for a name that isn't a role's, a
  /// role with no file, or one whose file can't be read as a role.
  Future<RoleFile> read(String name, {String? project}) async {
    _checkName(name, 'role');
    if (project != null) {
      final own = await _roleIn(
        projectRoles(project),
        TemplatePlace.project,
        name,
      );
      if (own != null) return own;
    }
    return await _roleIn(directory, TemplatePlace.yours, name) ??
        (throw _invalid('no role $name'));
  }

  /// The role [name] of [place] as Roles and teams edits it, its body
  /// whole; [project] names the project's folder for its own.
  ///
  /// Throws [AgentException] `invalid` as [read] does, and for the
  /// project's own with no [project].
  Future<RoleTemplate> template(
    String name,
    TemplatePlace place, {
    String? project,
  }) async {
    _checkName(name, 'role');
    return await _readIn(
          _rolesOf(place, project),
          place,
          'role',
          name,
          (read) {
            final (:role, :body) = _parseRole(read);
            return RoleTemplate(
              role: role,
              body: body,
              version: _versionOf(read.text),
              changedAt: read.changedAt,
            );
          },
        ) ??
        (throw _invalid('no role $name ${_where(place)}'));
  }

  /// Writes [template] where its role's place says, a new role or one
  /// changed: what it runs on in its frontmatter, then its body. What its
  /// agents leave out (S121, S124), and when they start fresh (S125), is
  /// [template]'s role's, as are its members' lane and reviewer
  /// (agents-cli/p1 2), and for each key it leaves null, as an app from
  /// before S121, S124, S125 or L349 does, the file's there; an unknown
  /// [AgentRole.startsFresh], one an older app couldn't read, too. It
  /// reaches who runs in the role at their next launch, and its name goes
  /// on [written]. Returns it as its file holds it now.
  ///
  /// Throws [AgentException] `invalid` for a name that isn't a role's, an
  /// agent the server doesn't run, a place that's neither, or the
  /// project's own with no [project]; and `changed`, writing nothing, for
  /// one read before its file changed ([_writeOver]).
  Future<RoleTemplate> write(RoleTemplate template, {String? project}) async {
    final role = template.role;
    _checkName(role.name, 'role');
    if (programOf(role.agent) == null) {
      throw _invalid('a role runs on $agentNames');
    }
    final place = role.place ?? TemplatePlace.yours;
    final folder = _rolesOf(place, project);
    final path = '$folder/${role.name}.md';
    return _writes.run(path, () async {
      AgentRole? kept;
      try {
        kept = (await _roleIn(folder, place, role.name))?.role;
      } on AgentException {
        // A file that can't be read as a role keeps nothing.
      }
      await _writeOver(
        path,
        'role ${role.name}',
        template.version,
        roleText(
          role.copyWith(
            skillsOff: role.skillsOff ?? kept?.skillsOff,
            toolsOff: role.toolsOff ?? kept?.toolsOff,
            connectorsOff: role.connectorsOff ?? kept?.connectorsOff,
            featuresOff: role.featuresOff ?? kept?.featuresOff,
            startsFresh: switch (role.startsFresh) {
              null || StartsFresh.unknown => kept?.startsFresh,
              final given => given,
            },
            lane: role.lane ?? kept?.lane,
            reviewer: role.reviewer ?? kept?.reviewer,
          ),
          template.body,
        ),
      );
      _roles[folder]?.moved();
      _written.add(role.name);
      return this.template(role.name, place, project: project);
    });
  }

  /// Writes [text] to [path], [what]'s file, over the [version] it was read
  /// at ([_versionOf]), '' where there was none; over whatever is there for
  /// a null one, an older app's (A569). One that holds [text] already, as
  /// after a save whose answer was lost, is left as it is.
  ///
  /// Throws [AgentException] `changed`, writing nothing, when the file
  /// holds something else than it did.
  static Future<void> _writeOver(
    String path,
    String what,
    String? version,
    String text,
  ) async {
    if (version != null) {
      String? there;
      try {
        there = await File(path).readAsString();
      } on PathNotFoundException {
        // None there.
      }
      if (there == text) return;
      if (version != (there == null ? '' : _versionOf(there))) {
        throw AgentException(
          kind: AgentErrorKind.changed,
          message: '$what changed since it was read',
        );
      }
    }
    await writeFileWhole(path, text);
  }

  /// What tells a file's [text] from any other's (A569).
  static String _versionOf(String text) =>
      sha256.convert(utf8.encode(text)).toString();

  /// Moves role [name] from [from] to [to], its file and its path with it
  /// (agents.md, A role: a chip that moves the file), its name going on
  /// [written], as which file its agents read may change. Returns it as it
  /// stands there.
  ///
  /// Throws [AgentException] `invalid` for a name that isn't a role's, no
  /// such role in [from], one of that name in [to] already, the same place
  /// twice, or no [project].
  Future<RoleTemplate> move(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required String project,
  }) async {
    _checkName(name, 'role');
    await _move(
      name,
      'role',
      from: from,
      to: to,
      folderOf: (place) => _rolesOf(place, project),
    );
    for (final place in [from, to]) {
      _roles[_rolesOf(place, project)]?.moved();
    }
    _written.add(name);
    return template(name, to, project: project);
  }

  /// Every team template, by name, as [list] lists the roles.
  Future<List<TeamTemplate>> teamTemplates({String? project}) async {
    final teams = this.teams;
    final [own, yours] = await Future.wait([
      if (project == null)
        Future.value(const <TeamTemplate>[])
      else
        _heldTeams(projectTeams(project), TemplatePlace.project),
      if (teams == null)
        Future.value(const <TeamTemplate>[])
      else
        _heldTeams(teams, TemplatePlace.yours),
    ]);
    final names = {for (final team in own) team.name};
    return [
      ...own,
      for (final team in yours)
        team.copyWith(replaced: names.contains(team.name)),
    ]..sort((a, b) => a.name.compareTo(b.name));
  }

  /// The team template [name], as [read] reads a role: with [project], the
  /// project's own when it has one, else yours.
  ///
  /// Throws [AgentException] `invalid` for a name that isn't one, or no
  /// such template, or one that can't be read.
  Future<TeamTemplate> teamTemplate(String name, {String? project}) async {
    _checkName(name, 'team template');
    if (project != null) {
      final own = await _teamIn(
        projectTeams(project),
        TemplatePlace.project,
        name,
      );
      if (own != null) return own;
    }
    final teams = this.teams;
    return (teams == null
            ? null
            : await _teamIn(teams, TemplatePlace.yours, name)) ??
        (throw _invalid('no team template $name'));
  }

  /// The agent a team template's [agent] runs on, as New team starts it:
  /// its own, else its role's, read as [read] reads it with [project];
  /// null for one with neither, a coordinator in no role.
  ///
  /// Throws what [read] throws for its role.
  Future<AgentKind?> agentOf(
    TeamTemplateAgent agent, {
    String? project,
  }) async =>
      agent.agent ??
      switch (agent.role) {
        final role? => (await read(role, project: project)).role.agent,
        null => null,
      };

  /// Writes [template] where its place says, as Save as a template and
  /// Roles and teams do. Returns it as its file holds it now.
  ///
  /// Throws [AgentException] `invalid` for a name that isn't one, a
  /// member with neither a name nor a role, or a place this server can't
  /// write: the project's own with no [project], or yours with no [teams];
  /// and `changed` as [write] does.
  Future<TeamTemplate> writeTeam(
    TeamTemplate template, {
    String? project,
  }) async {
    _checkName(template.name, 'team template');
    for (final member in template.members) {
      if (member.role == null) {
        throw _invalid('each member of a team template has a role');
      }
      if (member.name case final name?) _checkName(name, 'member');
    }
    final place = template.place ?? TemplatePlace.yours;
    final folder = _teamsOf(place, project);
    final path = '$folder/${template.name}.md';
    return _writes.run(path, () async {
      await _writeOver(
        path,
        'team template ${template.name}',
        template.version,
        teamText(template),
      );
      _teams[folder]?.moved();
      return (await _teamIn(folder, place, template.name))!;
    });
  }

  /// Moves team template [name] from [from] to [to], as [move] moves a
  /// role. Returns it as it stands there.
  Future<TeamTemplate> moveTeam(
    String name, {
    required TemplatePlace from,
    required TemplatePlace to,
    required String project,
  }) async {
    _checkName(name, 'team template');
    await _move(
      name,
      'team template',
      from: from,
      to: to,
      folderOf: (place) => _teamsOf(place, project),
    );
    for (final place in [from, to]) {
      _teams[_teamsOf(place, project)]?.moved();
    }
    return (await _teamIn(_teamsOf(to, project), to, name))!;
  }

  Future<RoleFile?> _roleIn(String folder, TemplatePlace place, String name) =>
      _readIn(folder, place, 'role', name, _parseRole);

  Future<TeamTemplate?> _teamIn(
    String folder,
    TemplatePlace place,
    String name,
  ) => _readIn(folder, place, 'team template', name, _parseTeam);

  String _rolesOf(TemplatePlace place, String? project) => switch (place) {
    TemplatePlace.project => projectRoles(_projectOf(project)),
    TemplatePlace.yours => directory,
    TemplatePlace.unknown => throw _invalid(
      'a role is the project\'s or yours',
    ),
  };

  String _teamsOf(TemplatePlace place, String? project) => switch (place) {
    TemplatePlace.project => projectTeams(_projectOf(project)),
    TemplatePlace.yours =>
      teams ?? (throw _invalid('this server keeps no team templates')),
    TemplatePlace.unknown => throw _invalid(
      'a team template is the project\'s or yours',
    ),
  };

  static String _projectOf(String? project) =>
      project ?? (throw _invalid('name the project whose own it is'));

  static String _where(TemplatePlace place) => switch (place) {
    TemplatePlace.project => 'of the project\'s',
    _ => 'of yours',
  };

  Future<void> _move(
    String name,
    String what, {
    required TemplatePlace from,
    required TemplatePlace to,
    required String Function(TemplatePlace place) folderOf,
  }) async {
    if (from == to) throw _invalid('$name is ${_where(to)} already');
    final source = File('${folderOf(from)}/$name.md');
    final target = File('${folderOf(to)}/$name.md');
    if (!await source.exists()) {
      throw _invalid('no $what $name ${_where(from)}');
    }
    if (await target.exists()) {
      throw _invalid(
        '$name is ${_where(to)} already: there is a $what of '
        'that name there',
      );
    }
    await target.parent.create(recursive: true);
    try {
      await source.rename(target.path);
    } on FileSystemException {
      // Across file systems: copied whole, then the first one goes.
      await writeFileWhole(target.path, await source.readAsString());
      await source.delete();
    }
  }

  /// What [folder] of [place] holds, each a [what] read by [parse]; a file
  /// that isn't one is left out and logged, the project's by its path.
  Future<List<T>> _all<T>(
    String folder,
    TemplatePlace place,
    String what,
    T Function(_TemplateText read) parse,
  ) async {
    final entries = await _entriesIn(folder);
    // All at once: each read comes back through the server's one loop some
    // five times, and one after another they'd wait for it as often.
    final found = await Future.wait([
      for (final entry in entries)
        if (entry is! Directory) _readAs(entry.path, place, what, parse),
    ]);
    return [for (final (:value) in found.nonNulls) value];
  }

  /// The file at [path], a [what] of [place]'s folder, read by [parse]; null
  /// for one that isn't one, by its name or what it holds, logged.
  Future<({T value})?> _readAs<T>(
    String path,
    TemplatePlace place,
    String what,
    T Function(_TemplateText read) parse,
  ) async {
    final file = path.substring(path.lastIndexOf('/') + 1);
    final shown = place == TemplatePlace.project ? path : file;
    final name = file.endsWith('.md')
        ? file.substring(0, file.length - 3)
        : null;
    if (name == null || !namePattern.hasMatch(name)) {
      _log(
        'left out $shown: a $what is <name>.md, its name 1 to 32 of '
        'a-z 0-9 - _',
      );
      return null;
    }
    try {
      return (value: parse(await _textOf(name, place, path)));
    } on Object catch (error) {
      _log('left out $shown: ${_reason(error)}');
      return null;
    }
  }

  /// The [what] [name] in [folder] of [place], read by [parse]; null when
  /// it has no file there.
  ///
  /// Throws [AgentException] `invalid` for one that can't be read.
  Future<T?> _readIn<T>(
    String folder,
    TemplatePlace place,
    String what,
    String name,
    T Function(_TemplateText read) parse,
  ) async {
    final path = '$folder/$name.md';
    try {
      return parse(await _textOf(name, place, path));
    } on PathNotFoundException {
      return null;
    } on Object catch (error) {
      _log('could not read $what $path: ${_reason(error)}');
      throw refusal(
        AgentErrorKind.invalid,
        '$what $name can\'t be read: ${_reason(error)}',
        says: 'The $what "$name" can\'t be read. Check its file for a mistake.',
      );
    }
  }

  static Future<_TemplateText> _textOf(
    String name,
    TemplatePlace place,
    String path,
  ) async => (
    name: name,
    text: await File(path).readAsString(),
    place: place,
    path: path,
    changedAt: (await FileStat.stat(path)).modified.toUtc(),
  );

  static RoleFile _parseRole(_TemplateText read) {
    final (:role, :body) = parseRole(read.name, read.text);
    return (
      role: role.copyWith(place: read.place, path: read.path),
      body: body,
    );
  }

  static TeamTemplate _parseTeam(_TemplateText read) =>
      parseTeam(read.name, read.text).copyWith(
        place: read.place,
        path: read.path,
        version: _versionOf(read.text),
        changedAt: read.changedAt,
      );

  static void _checkName(String name, String what) {
    if (!namePattern.hasMatch(name)) throw _invalid('not a $what name: $name');
  }

  static AgentException _invalid(String message) =>
      AgentException(kind: AgentErrorKind.invalid, message: message);

  static String _reason(Object error) => switch (error) {
    FormatException(:final message) => message,
    FileSystemException(:final message, :final osError) =>
      osError == null ? message : '$message: ${osError.message}',
    _ => '$error',
  };
}

/// The role [name] from its file's [text].
///
/// Throws [FormatException] for a text with no frontmatter, or whose
/// `agent` is missing or neither `claude` nor `codex`.
RoleFile parseRole(String name, String text) {
  final (:frontmatter, :body) = _split(text);
  final fields = <String, String>{};
  for (final line in frontmatter) {
    final trimmed = line.trim();
    if (trimmed.isEmpty || trimmed.startsWith('#')) continue;
    final colon = trimmed.indexOf(':');
    if (colon <= 0) {
      throw FormatException('not a key: value line in its frontmatter: $line');
    }
    fields[trimmed.substring(0, colon).trim()] = _unquoted(
      trimmed.substring(colon + 1).trim(),
    );
  }
  final agent = _agentOf(fields['agent']);
  if (agent == null) throw const FormatException('it names no agent');
  String? given(String key) => switch (fields[key]) {
    final value? when value.isNotEmpty => value,
    _ => null,
  };
  // What its agents leave out (S121, S124): names, comma-separated, none
  // for a key left out or empty. A comma within a name's brackets is the
  // name's own, as in a rule `write_file(a,b.csv)` (S386).
  List<String>? names(String key) => switch ([
    for (final name in _commaSeparated(given(key) ?? ''))
      if (name.trim().isNotEmpty) name.trim(),
  ]) {
    final names when names.isNotEmpty => names,
    _ => null,
  };
  return (
    role: AgentRole(
      name: name,
      agent: agent,
      model: given('model'),
      effort: given('effort'),
      skillsOff: names('skills-off'),
      toolsOff: names('tools-off'),
      connectorsOff: given('connectors')?.toLowerCase() == 'off' ? true : null,
      featuresOff: names('features-off'),
      startsFresh: switch (given('starts-fresh')?.toLowerCase()) {
        'never' => StartsFresh.never,
        'on-skills-change' => StartsFresh.onSkillsChange,
        'between-units' => StartsFresh.betweenUnits,
        // Left out, or what no Ruddr says: never.
        _ => null,
      },
      lane: given('lane'),
      reviewer: given('reviewer'),
    ),
    body: body,
  );
}

/// [text] split at each comma outside brackets, `()`, `[]` and `{}`: a
/// comma inside one is its name's own (S386), as agy's and Claude's rules
/// `Tool(target)` hold one.
List<String> _commaSeparated(String text) {
  final parts = <String>[];
  var depth = 0;
  var start = 0;
  for (var at = 0; at < text.length; at++) {
    switch (text[at]) {
      case '(' || '[' || '{':
        depth++;
      case ')' || ']' || '}':
        if (depth > 0) depth--;
      case ',' when depth == 0:
        parts.add(text.substring(start, at));
        start = at + 1;
    }
  }
  parts.add(text.substring(start));
  return parts;
}

/// [role]'s file, its frontmatter what it runs on, what its agents leave
/// out (S121, S124), when they start fresh (S125) and its members' lane
/// and reviewer (agents-cli/p1 2), then [body].
String roleText(AgentRole role, String body) => [
  '---',
  'agent: ${role.agent.name}',
  if (role.model case final model?) 'model: ${_quoted(model)}',
  if (role.effort case final effort?) 'effort: ${_quoted(effort)}',
  if (role.skillsOff case final skills? when skills.isNotEmpty)
    'skills-off: ${skills.join(', ')}',
  if (role.toolsOff case final tools? when tools.isNotEmpty)
    'tools-off: ${tools.join(', ')}',
  if (role.connectorsOff ?? false) 'connectors: off',
  if (role.featuresOff case final features? when features.isNotEmpty)
    'features-off: ${features.join(', ')}',
  ?switch (role.startsFresh) {
    StartsFresh.never => 'starts-fresh: never',
    StartsFresh.onSkillsChange => 'starts-fresh: on-skills-change',
    StartsFresh.betweenUnits => 'starts-fresh: between-units',
    null || StartsFresh.unknown => null,
  },
  if (role.lane case final lane?) 'lane: ${_quoted(lane)}',
  if (role.reviewer case final reviewer?) 'reviewer: ${_quoted(reviewer)}',
  '---',
  if (body.trim().isNotEmpty) body.trim(),
  '',
].join('\n');

/// The team template [name] from its file's [text]: frontmatter with its
/// `coordinator`, a map, and its `members`, a list of maps, each with
/// `name`, `role`, `agent`, `model` and `effort`, any left out; then its
/// body, what the team is for.
///
/// Throws [FormatException] for a text with no frontmatter, one that isn't
/// YAML, a member with no role, or an agent that's neither `claude` nor
/// `codex`.
TeamTemplate parseTeam(String name, String text) {
  final (:frontmatter, :body) = _split(text);
  final Object? yaml;
  try {
    yaml = loadYaml(frontmatter.join('\n'));
  } on YamlException catch (error) {
    throw FormatException('its frontmatter isn\'t YAML: ${error.message}');
  }
  final fields = yaml is YamlMap ? yaml : YamlMap();
  TeamTemplateAgent agentOf(Object? value, String what) {
    if (value != null && value is! YamlMap) {
      throw FormatException(
        '$what is a map of name, role, agent, model and '
        'effort',
      );
    }
    final map = value is YamlMap ? value : YamlMap();
    String? given(String key) => switch (map[key]) {
      final Object value when '$value'.trim().isNotEmpty => '$value'.trim(),
      _ => null,
    };
    final agent = given('agent');
    return TeamTemplateAgent(
      name: given('name'),
      role: given('role'),
      agent: agent == null
          ? null
          : _agentOf(agent) ??
                (throw FormatException(
                  '$what\'s agent is $agentNames, not $agent',
                )),
      model: given('model'),
      effort: given('effort'),
    );
  }

  final members = fields['members'];
  if (members != null && members is! YamlList) {
    throw const FormatException('its members are a list');
  }
  final listed = [
    for (final (index, member) in (members as YamlList? ?? YamlList()).indexed)
      agentOf(member, 'member ${index + 1}'),
  ];
  for (final (index, member) in listed.indexed) {
    if (member.role == null) {
      throw FormatException('member ${index + 1} has no role');
    }
  }
  return TeamTemplate(
    name: name,
    coordinator: agentOf(fields['coordinator'], 'its coordinator'),
    members: listed,
    about: body,
  );
}

/// [template]'s file: its coordinator and members in its frontmatter, then
/// what the team is for.
String teamText(TeamTemplate template) {
  List<String> fieldsOf(TeamTemplateAgent agent, String indent) => [
    for (final (key, value) in [
      ('name', agent.name),
      ('role', agent.role),
      ('agent', agent.agent?.name),
      ('model', agent.model),
      ('effort', agent.effort),
    ])
      if (value != null) '$indent$key: ${_quoted(value)}',
  ];
  final coordinator = fieldsOf(template.coordinator, '  ');
  return [
    '---',
    if (coordinator.isEmpty)
      'coordinator: {}'
    else ...[
      'coordinator:',
      ...coordinator,
    ],
    if (template.members.isEmpty)
      'members: []'
    else ...[
      'members:',
      for (final member in template.members)
        for (final (index, line) in fieldsOf(member, '    ').indexed)
          index == 0 ? '  - ${line.trimLeft()}' : line,
    ],
    '---',
    if (template.about.trim().isNotEmpty) template.about.trim(),
    '',
  ].join('\n');
}

/// [text]'s frontmatter's lines and its body, trimmed.
///
/// Throws [FormatException] for a text with no frontmatter.
({List<String> frontmatter, String body}) _split(String text) {
  final lines = text.replaceAll('\r\n', '\n').split('\n');
  if (lines.first.trimRight() != '---') {
    throw const FormatException('no frontmatter: the file starts with ---');
  }
  final end = lines.indexWhere((line) => line.trimRight() == '---', 1);
  if (end < 0) {
    throw const FormatException('its frontmatter has no closing ---');
  }
  return (
    frontmatter: lines.sublist(1, end),
    body: lines.sublist(end + 1).join('\n').trim(),
  );
}

/// The agent [name] names; null for none.
///
/// Throws [FormatException] for one that names no agent of the registry's
/// (agentPrograms), as `claude` and `codex` do.
AgentKind? _agentOf(String? name) => switch (name) {
  null || '' => null,
  final named =>
    programNamed(named)?.kind ??
        (throw FormatException(
          'its agent is $agentNames, not $named',
        )),
};

/// [value], quoted when YAML would read it as something else.
String _quoted(String value) =>
    RegExp(r'^[A-Za-z0-9][A-Za-z0-9._/-]*$').hasMatch(value) &&
        !const {
          'true',
          'false',
          'null',
          'yes',
          'no',
          'on',
          'off',
        }.contains(value.toLowerCase())
    ? value
    : "'${value.replaceAll("'", "''")}'";

/// [value] without one pair of matching quotes around it, a single-quoted
/// one's doubled quotes single again, as [_quoted] writes them.
String _unquoted(String value) {
  if (value.length >= 2) {
    final first = value[0];
    if ((first == '"' || first == "'") && value.endsWith(first)) {
      final inner = value.substring(1, value.length - 1);
      return first == "'" ? inner.replaceAll("''", "'") : inner;
    }
  }
  return value;
}
