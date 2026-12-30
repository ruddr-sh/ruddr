import 'dart:io';

import 'package:io/io.dart' show shellSplit;
import 'package:yaml/yaml.dart';
import 'package:yaml_edit/yaml_edit.dart' show YamlEditor, wrapAsYamlNode;

import '../generated/protocol.dart' show AgentRole;
import '../team/branches.dart';
import '../word_list.dart';
import 'part_paths.dart' show partFilesEnding;

export 'part_paths.dart' show partHas;

/// A lane of the team's settings (S79): who reviews a unit in it, the
/// coordinator's gate, whose every done wakes it, or its member's
/// reviewer; who may rewrite its tests; what of a reviewer's review wakes
/// the coordinator, beside what wakes it in every lane; and whether, from a
/// third review on, a blocker that repeats what an earlier round fixed
/// parks the unit as the owner's question.
typedef Lane = ({
  bool byCoordinator,
  String? tests,
  bool wakesOnPass,
  bool wakesOnThirdRound,
  bool parksRepeats,
});

/// A member's line in `team.yaml`: the lane and the reviewer of the units
/// it builds, each null where it names none, which its role's file then
/// gives ([memberLane]).
typedef MemberDefaults = ({String? lane, String? reviewer});

/// Where a member's lane and reviewer come from (agents-cli/p1 2; SPEC
/// §19, Units), as `ruddr team check` says it: its line in `team.yaml`,
/// which overrides its role; its role's file; or neither, the standard
/// lane with no reviewer.
enum LaneSource {
  teamYaml('team.yaml overrides'),
  role('from its role'),
  fallback('the fallback');

  const LaneSource(this.words);

  /// How `ruddr team check` says it.
  final String words;
}

/// The lane and the reviewer of member [member]'s units, and where they
/// come from (agents-cli/p1 2; SPEC §19, Units): each its line's in
/// [workflow]'s `members:`, else its [role]'s file's, the one it runs in,
/// else the standard lane and no reviewer.
({String lane, String? reviewer, LaneSource from}) memberLane(
  TeamWorkflow workflow,
  String member, {
  required AgentRole? role,
}) {
  final line = workflow.members[member];
  final lane = line?.lane ?? role?.lane;
  final reviewer = line?.reviewer ?? role?.reviewer;
  return (
    lane: lane ?? 'standard',
    reviewer: reviewer,
    // A member's line names a lane or a reviewer, or it isn't read.
    from: line != null
        ? LaneSource.teamYaml
        : (lane ?? reviewer) != null
        ? LaneSource.role
        : LaneSource.fallback,
  );
}

/// How a project's units land (S80; design page 10, Our workflow, as
/// settings): the branch a land commits on; the branches its remote takes
/// the landed commit as, `main` following `projects` here; the guard a
/// check runs under, a command handed `<log> <command…>`; the project's
/// check, run before a land's own, a shell's script; and the script run
/// after a land, a command handed its commit and its units. A command
/// handed words is one a shell runs with them after its own, such as
/// `GUARD_PROFILE=small guarded-test.sh` or `~/after-land.sh`. [teams]
/// are the coordinators' teams that land on their own ([TeamLand]), by
/// their coordinators' chats' names (S134). [parts] are what its patches
/// touch, in the order their checks run (S227; [LandPartSetting]).
/// [checkers] check its lands, a pool, in the order the settings give them
/// (S280; [LandChecker]): none for the one here, as before ([checkerHere]).
/// With [prs], `prs: true`, each land of one unit on its branch, and each
/// commit of yours, goes by pull request, as `--pr` sends one (S425;
/// lands.md): a team on a branch of its own takes it no more than its
/// push; [prsAtOnce] of them run their CI at once on a branch, the rest
/// queued behind them (S670), as `prs_at_once` says, else
/// [prsAtOnceUnlessNamed]. Its project's checks run on GitHub, or, with
/// [prsHere], `checks: here`, on this PC's [checkers], which tell GitHub what
/// they came to (S885), as when GitHub runs none. Its [generators] write files of its own that no
/// patch's are merged into (S759; [LandGenerator]). Its [nightly] runs every
/// test at its branch's tip each night (S473; [LandNightly]), none when it
/// names none.
typedef ProjectLand = ({
  String branch,
  List<String> push,
  String? guard,
  String? check,
  String? after,
  Map<String, TeamLand> teams,
  List<LandPartSetting> parts,
  List<LandGenerator> generators,
  List<LandChecker> checkers,
  bool prs,
  int prsAtOnce,
  bool prsHere,
  LandNightly? nightly,
  LandTries? tries,
});

/// How many lands by pull request run their CI at once on a branch of a
/// project that names no `prs_at_once` (S670): two of a small part's fit the
/// 20 machines GitHub's free plan runs at once, and past that a run waits
/// for the machines another holds.
const prsAtOnceUnlessNamed = 2;

/// How a project's members run tests on GitHub's machines before a unit is
/// handed in, by `ruddr unit try` (S679; team/p33 A): the [workflow] a push
/// of a `try/` branch starts, its file's name in `.github/workflows/`, and
/// how many [machines] GitHub runs at once for the project (S692), as its
/// plan says, [tryMachines] unless named: the tries take what the lands'
/// jobs leave of them ([Tries]).
///
/// The workflow reads what to run from its branch's last commit's message:
/// after its title and a blank line, `machines <n>`, the most it may take,
/// then a test file or folder a line. It leaves its result as its artifact
/// [tryArtifact], as `.github/workflows/try.yml` does here.
typedef LandTries = ({String workflow, int machines});

/// How many machines GitHub runs at once for a project that names no other
/// number (S692): its free plan's 20, where its Team plan runs 60.
const tryMachines = 20;

/// A generator of a project's (S759): its name, a word of letters, digits
/// and `-`; the [paths] of the files it alone writes, as a part's
/// ([LandPartSetting]), which the project says and Ruddr never guesses; and
/// its [run], a shell's script run from the repository's root, which writes
/// them all from the sources there, the packages it reads fetched by it
/// too. Where a unit's patch conflicts with what it lands on in those files
/// alone, its sources are merged, and this writes the files again.
typedef LandGenerator = ({String name, List<String> paths, String run});

/// A project's nightly (S473; lands-speed/p5 C): every test its lands
/// leave out, run each night at its branch's tip, in a worktree of its
/// own, beside the checkers, so no land waits on it. It runs at [hour]
/// and [minute], the machine's local time, as `at: '02:00'` gives them;
/// its [files], the line that lists the files its tests run before they
/// start, a path a line from the folder it ends in, as a part's files line
/// does (S487), whose json reports alone say whether the night is clean
/// (the ruling on S473's round 3); its [tests], a shell's script run from
/// the worktree's top to its end whatever fails, each of its runs writing
/// its json report at `$RUDDR_TESTS_REPORT`; and its [rerun], the line
/// that runs one failing file again, given it, each by itself, its report
/// there too, none for none; under its [guard]
/// words, a member run's weight in them, the project's when it names none;
/// its share of the cores as `MAX_CPUS` and its test jobs as
/// `RUDDR_TEST_JOBS`, as a checker's, its guard's own and its tests'
/// when none.
typedef LandNightly = ({
  int hour,
  int minute,
  String files,
  String tests,
  String? rerun,
  String? guard,
  int? cores,
  int? jobs,
});

/// A checker of a project's lands (S280; SPEC §19, Checkers, a pool): its
/// name, a word of letters, digits and `-`; its share of the cores, which
/// its checks' guard is capped at, as `MAX_CPUS`, the guard's own when
/// none; its test jobs, which its checks read as `RUDDR_TEST_JOBS`, their
/// own when none; and the parts whose lands it takes, by their names, all
/// when none. A land that touches no part goes to any checker; one of a
/// project's checkers takes all its parts, so each land has one. Its
/// [guard] words run its checks in place of its project's, which they run
/// under when it names none (S281); its [host], another machine its checks
/// run on, reached over SSH, null for this one; and its [prepare], a shell
/// line its host runs in the shipped tree before each check there, as the
/// tools and packages its checks read (S438): what it exports holds for the
/// check, and one that fails sends the land back to check here, never
/// failing its unit; none without a host, null for none.
typedef LandChecker = ({
  String name,
  int? cores,
  int? jobs,
  List<String>? parts,
  String? guard,
  LandHost? host,
  String? prepare,
});

/// The other machine a checker checks on (S281; SPEC §19, Checkers, a
/// pool): its [address], an SSH destination, as `ssh` takes it, whose user
/// and key `~/.ssh/config` gives; the [folder] there its checks run in, from
/// its home unless it's absolute, which Ruddr makes a repository of its own,
/// so it's missing, empty or Ruddr's, with no quote or backslash, as a
/// shell's quotes take it whole; and the [load] its one minute load stays
/// under for it to take a land. Its checker checks under guard words, its
/// own or its project's, whose history its idle rule reads, by the
/// settings they lead with ([guardSettingsOf]).
typedef LandHost = ({String address, String folder, double load});

/// The checker that checks a project's lands when its settings list none
/// (S280): one here, with nothing of its own, which the lands of all such
/// projects share, one at a time, as before.
const LandChecker checkerHere = (
  name: 'here',
  cores: null,
  jobs: null,
  parts: null,
  guard: null,
  host: null,
  prepare: null,
);

/// A part of a project (S227; patches/c5): its name, a word of letters,
/// digits and `-`; the paths that are its, each a file or a folder from
/// the repository's root, as `ruddr_server/`, or the files under a folder
/// whose names end so, as `ruddr_server/lib/src/**/*.spy.yaml` (L477;
/// [partHas]); its check, a shell's
/// script that a land runs once a patch it lands touches one of them, after
/// the project's check; its tests, a shell's script run after its check,
/// last in the part, and its rerun, the line that runs again those of them
/// in the files it's given, in their company (S469; SPEC §19, *A check
/// that fails on tests alone*); its files, the line that prints its test
/// files, a path a line, as its rerun line takes them (S487); its
/// after-step, a command handed the land's last commit and its units,
/// which runs once that land landed; and the parts it reads, by their
/// names (S280): a commit that lands while a land of this part checks,
/// touching one of them, checks this part again before that land commits,
/// as one touching this part does.
///
/// With its files, its tests stop at their first failure (S487): the
/// check ends them, and the files that didn't pass whole, those its files
/// line prints and the report its tests write at `$RUDDR_TESTS_REPORT`,
/// dart test's json, doesn't show passing whole, run after their rerun
/// passes, so nothing of its part goes unchecked. Without them, its tests
/// run to their end whatever fails, and whoever writes its lines gives no
/// `--fail-fast`, in them or in a script they run. The server reads none
/// of it, as a shell's line can't be read for what it will do.
///
/// Its [guard] words, a command handed `<log> <command…>`, run its check
/// and its tests in place of its checker's or its project's (S537), each
/// step a guarded run of its own, sized from that step's last runs, so a
/// part whose tests take more than the others' takes a cap of its own
/// alone; none for theirs.
typedef LandPartSetting = ({
  String name,
  List<String> paths,
  String? check,
  String? tests,
  String? rerun,
  String? files,
  String? after,
  List<String> reads,
  String? guard,
});

/// How one coordinator's team's units land in its project (S134;
/// team/p12 A), each null where it names none: the branch it lands on, the
/// project's when none; the worktree that branch is checked out in, its
/// path from the repository's parent, as `kestrel-cloud`, the project's own
/// folder when none, and for a branch of its own a worktree of another
/// repository too, whose remote its push goes to (S571); the branches its
/// remote takes the landed commit as;
/// its check, the project's when none; and its after-land script, run in
/// its worktree. A team on a branch of its own pushes and runs after its
/// land only what it names; one on the project's branch, the project's
/// when it names none. Its check runs under the project's guard.
typedef TeamLand = ({
  String? branch,
  String? worktree,
  List<String>? push,
  String? check,
  String? after,
});

/// The team's workflow, as one instance's settings hold it (S79; design
/// page 10, Our workflow, as settings).
final class TeamWorkflow {
  const TeamWorkflow({
    required this.lanes,
    required this.members,
    required this.compactReviewer,
    required this.compactImplementer,
    required this.stall,
    this.projects = const {},
  });

  /// The lanes, by name.
  final Map<String, Lane> lanes;

  /// Each member's line, by its name in the team: what overrides its
  /// role's lane and reviewer ([memberLane]).
  final Map<String, MemberDefaults> members;

  /// Over how many tokens a reviewer compacts before a new unit's review:
  /// 0 always, null never.
  final int? compactReviewer;

  /// Over how many tokens an idle implementer compacts before its next
  /// unit: 0 always, null never.
  final int? compactImplementer;

  /// How long a unit's member may rest with no step before its
  /// coordinator is woken; null never.
  final Duration? stall;

  /// How each project's units land, by the project's name (S80).
  final Map<String, ProjectLand> projects;

  /// The workflow with no file: our lanes, no member's defaults, a
  /// reviewer compacted before each unit, an implementer over 250k before
  /// its next, a stall at 15 minutes, and no project to land in.
  static const fallback = TeamWorkflow(
    lanes: {
      'light': (
        byCoordinator: true,
        tests: null,
        wakesOnPass: false,
        wakesOnThirdRound: false,
        parksRepeats: false,
      ),
      'standard': (
        byCoordinator: false,
        tests: null,
        wakesOnPass: true,
        wakesOnThirdRound: true,
        parksRepeats: true,
      ),
      'shared': (
        byCoordinator: false,
        tests: 'reviewer',
        wakesOnPass: true,
        wakesOnThirdRound: true,
        parksRepeats: true,
      ),
    },
    members: {},
    compactReviewer: 0,
    compactImplementer: 250000,
    stall: Duration(minutes: 15),
  );
}

/// The team's settings (S79): [path], `team.yaml` in the server's folder
/// beside the roles, read again whenever it changed, so changing the
/// workflow needs no build or restart:
///
/// ```yaml
/// lanes:
///   light: { review: coordinator }
///   standard: { review: reviewer, wake: [pass, third round], repeats: park }
/// members:
///   server-implementer: { lane: standard, reviewer: server-reviewer }
///   light-implementer: { lane: light } # its role's reviewer kept
/// compact:
///   reviewer: before each unit
///   implementer: before its next, over 250k
/// stall: 15m
/// projects:
///   kestrel:
///     branch: projects
///     push: [projects, main]
///     check: …
///     prs: true # each land of one unit by pull request, CI on GitHub
///     prs_at_once: 4 # how many run their CI at once, 2 unless named
///     checks: here # by this PC's checkers, GitHub told what they came to; github unless named
///     parts: # by the paths a land's patches touch, in this order
///       server: { paths: [ruddr_server/], check: …, after: … }
///       generated: { paths: [ruddr_server/lib/src/generated/, 'ruddr_server/lib/src/**/*.spy.yaml'], check: … }
///       client: { paths: [ruddr_client/], check: … }
///       app: { paths: [ruddr_flutter/], check: …, reads: [client], guard: … }
///     generators: # what writes files no patch's are merged into, run again where two units meet in them
///       serverpod: { paths: [ruddr_server/lib/src/generated/, ruddr_client/lib/src/protocol/], run: 'cd ruddr_server && dart pub get --offline && dart run serverpod_cli --no-analytics generate' }
///     checkers: # a pool, each taking the oldest land it can check
///       here-1: { cores: 6, jobs: 8 }
///       here-2: { cores: 6, jobs: 8, parts: [server, client] }
///       mac: { host: ruddr-mac, folder: ruddr-checker, load: 3, jobs: 2, guard: …, prepare: … }
///     teams: # by the coordinator's chat's name
///       Payments: { branch: cloud, worktree: kestrel-cloud }
///     nightly: { at: '02:00', guard: …, cores: 5, jobs: 5, files: 'cd ruddr_server && ../tool/ci/nightly.sh --files', tests: tool/ci/nightly.sh, rerun: 'tool/ci/nightly.sh "$@"' }
/// ```
///
/// A file it can't read is refused, logged with its line, and the last
/// good one stays ([refusal]); with none yet, or no file,
/// [TeamWorkflow.fallback].
final class TeamSettings {
  TeamSettings({required this.path, void Function(String message)? log})
    : _log = log ?? ((_) {});

  final String path;
  final void Function(String message) _log;

  TeamWorkflow _workflow = TeamWorkflow.fallback;
  String? _refusal;

  /// What the file was when it was read: its modification time and size.
  String? _readAt;

  /// The workflow as the file holds it now, or the last good one.
  TeamWorkflow get current {
    _look();
    return _workflow;
  }

  /// Why the file as it is now is refused, as `line 3: …`; null when it's
  /// read, or missing.
  String? get refusal {
    _look();
    return _refusal;
  }

  void _look() {
    final stat = FileStat.statSync(path);
    final missing = stat.type == FileSystemEntityType.notFound;
    final now = missing
        ? 'missing'
        : '${stat.modified.microsecondsSinceEpoch}:${stat.size}';
    if (now == _readAt) return;
    final first = _readAt == null;
    _readAt = now;
    if (missing) {
      _refusal = null;
      // None at the first look is a first install's: install.sh puts it in
      // once the server answers, and says so itself where it can't (S952).
      if (!first) {
        _log('no team settings: $path is missing; the fallback holds');
      }
      _workflow = TeamWorkflow.fallback;
      return;
    }
    try {
      _workflow = parseTeamWorkflow(File(path).readAsStringSync());
      _refusal = null;
    } on Object catch (error) {
      // A file that can't be read is refused as one that can't be parsed.
      _refusal = switch (error) {
        TeamSettingsException(:final message) => message,
        FileSystemException(:final message, :final osError) =>
          'can\'t be read: $message'
              '${osError == null ? '' : ': ${osError.message}'}',
        _ => 'can\'t be read: $error',
      };
      _log('refused $path: $_refusal; the last good settings hold');
    }
  }
}

/// Why a team's settings can't be read, with the line it's on.
final class TeamSettingsException implements Exception {
  const TeamSettingsException(this.message);

  final String message;

  @override
  String toString() => message;
}

/// The workflow [text], a team.yaml, holds ([TeamSettings]).
///
/// Throws [TeamSettingsException] for text that isn't one: YAML that
/// doesn't parse, a key it doesn't know, a lane with no `review` or one
/// other than `coordinator` or `reviewer`, a `wake` other than `pass` and
/// `third round`, a member whose line names neither a lane nor a
/// reviewer, or a lane that isn't one, a compaction other than
/// `before each unit`, `over <n>k` or `never`, a stall other than
/// `<n>s`, `<n>m`, `<n>h` or `never`, a number in either over
/// 1000000000, a project with no branch, a branch, its own, a team's or
/// pushed, that isn't one's name, a team's worktree that isn't a path
/// from the repository's parent, a part that reads none of its project's
/// other parts, a generator with no paths or no `run`, a checker whose
/// cores or jobs aren't a whole number from 1, or that takes none of its
/// project's parts, or a project's checkers of which none takes all its
/// parts (S280); a checker's host that isn't an SSH destination, a host
/// with no folder, one whose folder holds a quote or a backslash, a host
/// with no load, a folder or a load with no host, a load that isn't a
/// number above 0, guard words that aren't a word, or a checker on a host
/// with no guard words, its own or its project's, or whose guard words set
/// a setting its idle rule reads after a command or by what only a shell
/// gives (S281).
TeamWorkflow parseTeamWorkflow(String text) {
  final Object? document;
  try {
    document = loadYaml(text);
  } on YamlException catch (error) {
    throw TeamSettingsException(
      'line ${error.span?.start.line == null ? '?' : error.span!.start.line + 1}: '
      '${error.message}',
    );
  }
  if (document is! YamlMap) {
    throw const TeamSettingsException('line 1: the settings are a map');
  }
  _known(document, const {'lanes', 'members', 'compact', 'stall', 'projects'});
  final lanes = <String, Lane>{};
  final lanesNode = document.nodes['lanes'];
  if (lanesNode == null) {
    lanes.addAll(TeamWorkflow.fallback.lanes);
  } else {
    for (final MapEntry(:key, :value) in _map(
      lanesNode,
      'lanes',
    ).nodes.entries) {
      lanes[_text(key, 'a lane')] = _lane(value, '$key');
    }
  }
  final members = <String, MemberDefaults>{};
  if (document.nodes['members'] case final node?) {
    for (final MapEntry(:key, :value) in _map(node, 'members').nodes.entries) {
      final fields = _map(value, '$key');
      _known(fields, const {'lane', 'reviewer'});
      final laneNode = fields.nodes['lane'];
      final reviewer = fields.nodes['reviewer'];
      if (laneNode == null && reviewer == null) {
        throw TeamSettingsException(
          '${_at(value)}: $key names neither a lane nor a reviewer: its '
          'role gives both, so leave it out',
        );
      }
      final lane = laneNode == null ? null : _text(laneNode, '$key\'s lane');
      if (lane != null && !lanes.containsKey(lane)) {
        throw TeamSettingsException(
          '${_at(laneNode!)}: $key\'s lane $lane is none '
          'of ${lanes.keys.join(', ')}',
        );
      }
      members[_text(key, 'a member')] = (
        lane: lane,
        reviewer: reviewer == null ? null : _text(reviewer, '$key\'s reviewer'),
      );
    }
  }
  var compactReviewer = TeamWorkflow.fallback.compactReviewer;
  var compactImplementer = TeamWorkflow.fallback.compactImplementer;
  if (document.nodes['compact'] case final node?) {
    final fields = _map(node, 'compact');
    _known(fields, const {'reviewer', 'implementer'});
    if (fields.nodes['reviewer'] case final reviewer?) {
      compactReviewer = _compaction(reviewer);
    }
    if (fields.nodes['implementer'] case final implementer?) {
      compactImplementer = _compaction(implementer);
    }
  }
  var stall = TeamWorkflow.fallback.stall;
  if (document.nodes['stall'] case final node?) stall = _stall(node);
  final projects = <String, ProjectLand>{};
  if (document.nodes['projects'] case final node?) {
    for (final MapEntry(:key, :value) in _map(node, 'projects').nodes.entries) {
      projects[_text(key, 'a project')] = _project(value, '$key');
    }
  }
  return TeamWorkflow(
    lanes: lanes,
    members: members,
    compactReviewer: compactReviewer,
    compactImplementer: compactImplementer,
    stall: stall,
    projects: projects,
  );
}

/// [text], a team.yaml ([TeamSettings]), with project [from]'s key under
/// `projects:` renamed [to] (S129; agents.md, Rename): that key's text
/// alone, the rest byte for byte, so its land holds under its new name.
/// Null when there's nothing to rename: no project [from], one named [to]
/// already, or text that isn't YAML or holds no `projects:` map.
String? withProjectRenamed(String text, String from, String to) {
  final Object? document;
  try {
    document = loadYaml(text);
  } on YamlException {
    return null;
  }
  if (document is! YamlMap) return null;
  final projects = document.nodes['projects'];
  if (projects is! YamlMap) return null;
  YamlNode? key;
  for (final each in projects.nodes.keys) {
    if (each is! YamlNode) continue;
    if (each.value == to) return null;
    if (each.value == from) key = each;
  }
  if (key == null) return null;
  return text.replaceRange(
    key.span.start.offset,
    key.span.end.offset,
    _yamlKey(to),
  );
}

/// [text], a team.yaml ([TeamSettings]), with member [from] renamed [to]
/// (S525): its line under `members:` moved over [to]'s, which goes, so the
/// member keeps its own lane and reviewer, and every `reviewer:` there
/// naming [from] names [to]; then each member of [pin] given [to] as its
/// reviewer, on its line, or a line of its own (S525's answer, 2). The
/// keys and names alone change, the rest byte for byte but the line that
/// goes and those added; a node an alias repeats changes once, where its
/// anchor stands. Blank [text] is settings with none of these yet. Null
/// when there's nothing to change, or for text that isn't YAML or a map,
/// or whose `members:` isn't one.
String? withMemberRenamed(
  String text,
  String from,
  String to, {
  Set<String> pin = const {},
}) {
  if (from == to) return null;
  if (text.trim().isEmpty) {
    if (pin.isEmpty) return null;
    return [
      'members:',
      for (final name in pin)
        '  ${_yamlKey(name)}: { reviewer: ${_yamlKey(to)} }',
      '',
    ].join('\n');
  }
  final Object? document;
  try {
    document = loadYaml(text);
  } on YamlException {
    return null;
  }
  if (document is! YamlMap) return null;
  final members = switch (document.nodes['members']) {
    null => YamlMap(),
    final YamlMap members => members,
    _ => null,
  };
  if (members == null) return null;
  bool names(YamlNode? node, String name) =>
      node is YamlScalar && node.value == name;
  final keys = members.nodes.keys.whereType<YamlNode>();
  final reviewers = [
    for (final value in members.nodes.values)
      if (value is YamlMap && names(value.nodes['reviewer'], from)) value,
  ];
  if (!keys.any((key) => names(key, from) || names(key, to)) &&
      reviewers.isEmpty &&
      pin.isEmpty) {
    return null;
  }
  // The new name's line goes first: an ended member's left over, which
  // would change the member's lane and reviewer.
  var renamed = keys.any((key) => names(key, to))
      ? (YamlEditor(text)..remove(['members', to])).toString()
      : text;
  final left = _membersIn(renamed) ?? YamlMap();
  // Each name once by where it starts: an alias gives its anchor's node,
  // and its span, again.
  final spans = {
    for (final key in left.nodes.keys.whereType<YamlNode>())
      if (names(key, from)) key.span.start.offset: key.span,
    for (final value in left.nodes.values)
      if (value is YamlMap)
        if (value.nodes['reviewer'] case final reviewer?
            when names(reviewer, from))
          reviewer.span.start.offset: reviewer.span,
  }.values.toList()..sort((a, b) => b.start.offset.compareTo(a.start.offset));
  // The last first, so each one's offsets hold; the name alone, as a plain
  // scalar's span in a flow map runs on over the spaces after it.
  for (final span in spans) {
    renamed = renamed.replaceRange(
      span.start.offset,
      span.start.offset + span.text.trimRight().length,
      _yamlKey(to),
    );
  }
  if (pin.isEmpty) return renamed;
  // A pinned member's line written as a flow map takes its reviewer after
  // its last value, as such a line is written by hand: the value's name
  // alone, as a plain scalar's span in a flow map runs on over the spaces
  // after it. The others go through the editor.
  final flows = <(int, String)>[];
  final others = <String>[];
  final lines = _membersIn(renamed);
  for (final name in pin) {
    if (lines?.nodes[name] case final YamlMap line
        when line.style == CollectionStyle.FLOW && line.nodes.isNotEmpty) {
      final last = line.nodes.values.last.span;
      flows.add((
        last.start.offset + last.text.trimRight().length,
        ', reviewer: ${_yamlKey(to)}',
      ));
    } else {
      others.add(name);
    }
  }
  flows.sort((a, b) => b.$1.compareTo(a.$1));
  for (final (at, words) in flows) {
    renamed = renamed.replaceRange(at, at, words);
  }
  if (others.isEmpty) return renamed;
  final editor = YamlEditor(renamed);
  final written = _membersIn(renamed);
  // A line of its own as the others are written, on one line.
  YamlNode line() => wrapAsYamlNode({
    'reviewer': to,
  }, collectionStyle: CollectionStyle.FLOW);
  for (final name in others) {
    if (written == null) {
      editor.update(['members'], {name: line()});
    } else if (written.nodes[name] is YamlMap) {
      editor.update(['members', name, 'reviewer'], to);
    } else {
      editor.update(['members', name], line());
    }
  }
  return editor.toString();
}

/// [text]'s `members:` map, or null for text that isn't YAML or holds
/// none.
YamlMap? _membersIn(String text) {
  final Object? document;
  try {
    document = loadYaml(text);
  } on YamlException {
    return null;
  }
  if (document is! YamlMap) return null;
  return switch (document.nodes['members']) {
    final YamlMap members => members,
    _ => null,
  };
}

/// [name] as a YAML key: plain when it's letters, digits, `_`, `.` and `-`
/// that YAML reads back as itself, as `herdlet`, though not `true` or
/// `1.5`; else double-quoted.
String _yamlKey(String name) {
  if (RegExp(r'^[A-Za-z0-9_][A-Za-z0-9_.-]*$').hasMatch(name) &&
      loadYaml(name) == name) {
    return name;
  }
  return '"${name.replaceAll(r'\', r'\\').replaceAll('"', r'\"')}"';
}

ProjectLand _project(YamlNode node, String name) {
  final fields = _map(node, 'project $name');
  _known(fields, const {
    'branch',
    'push',
    'guard',
    'check',
    'after',
    'parts',
    'generators',
    'teams',
    'checkers',
    'prs',
    'prs_at_once',
    'checks',
    'nightly',
    'tries',
  });
  final branch = fields.nodes['branch'];
  if (branch == null) {
    throw TeamSettingsException(
      '${_at(node)}: project $name names the branch it lands on: branch: '
      'projects',
    );
  }
  String? command(String key) => switch (fields.nodes[key]) {
    final node? => _text(node, 'project $name\'s $key'),
    null => null,
  };
  final teams = <String, TeamLand>{};
  if (fields.nodes['teams'] case final node?) {
    for (final MapEntry(:key, :value) in _map(
      node,
      'project $name\'s teams',
    ).nodes.entries) {
      final team = _text(key, 'a team');
      teams[team] = _team(value, team);
    }
  }
  final parts = <LandPartSetting>[];
  // Each part's line, for what it reads.
  final lines = <String, YamlNode>{};
  if (fields.nodes['parts'] case final node?) {
    for (final MapEntry(:key, :value) in _map(
      node,
      'project $name\'s parts',
    ).nodes.entries) {
      final part = _part(value, _name(key, 'part', 'server'));
      parts.add(part);
      lines[part.name] = value;
    }
  }
  final named = {for (final part in parts) part.name};
  for (final part in parts) {
    final others = named.where((each) => each != part.name);
    for (final read in part.reads) {
      if (!others.contains(read)) {
        throw TeamSettingsException(
          '${_at(lines[part.name]!)}: part ${part.name} reads another of '
          'project $name\'s parts, '
          '${others.isEmpty ? 'none listed' : others.join(', ')}, not $read',
        );
      }
    }
  }
  final generators = <LandGenerator>[];
  if (fields.nodes['generators'] case final node?) {
    for (final MapEntry(:key, :value) in _map(
      node,
      'project $name\'s generators',
    ).nodes.entries) {
      generators.add(_generator(value, _name(key, 'generator', 'serverpod')));
    }
  }
  final checkers = <LandChecker>[];
  if (fields.nodes['checkers'] case final node?) {
    for (final MapEntry(:key, :value) in _map(
      node,
      'project $name\'s checkers',
    ).nodes.entries) {
      final checker = _checker(value, _name(key, 'checker', 'here-1'), named);
      // Its idle rule reads its guard's history and settings (S281).
      if (checker.host != null) {
        final guard = checker.guard ?? command('guard');
        if (guard == null) {
          throw TeamSettingsException(
            '${_at(value)}: checker ${checker.name} checks on another '
            'machine under guard words, which its idle rule reads: give it '
            'guard:, or its project guard:',
          );
        }
        if (_unreadGuard(guard) case final why?) {
          throw TeamSettingsException(
            '${_at(value)}: checker ${checker.name}\'s guard words $why',
          );
        }
      }
      checkers.add(checker);
    }
    // A land of every part has a checker, so each land has one.
    if (named.isNotEmpty &&
        checkers.isNotEmpty &&
        !checkers.any(
          (checker) => checker.parts?.toSet().containsAll(named) ?? true,
        )) {
      throw TeamSettingsException(
        '${_at(node)}: project $name\'s checkers leave a land of '
        '${wordList(named.toList())} to none: one takes all its parts',
      );
    }
  }
  final prsHere = switch (fields.nodes['checks']) {
    null || YamlScalar(value: 'github') => false,
    YamlScalar(value: 'here') => true,
    final other => throw TeamSettingsException(
      '${_at(other)}: project $name\'s checks is github or here: where a '
      'land by pull request is checked',
    ),
  };
  // Its lands by pull request go to those on this PC alone (S885).
  if (prsHere &&
      checkers.isNotEmpty &&
      !checkers.any(
        (checker) =>
            checker.host == null &&
            (checker.parts?.toSet().containsAll(named) ?? true),
      )) {
    throw TeamSettingsException(
      '${_at(fields.nodes['checks']!)}: project $name checks its lands by '
      'pull request here, so one of its checkers on this PC takes all its '
      'parts',
    );
  }
  return (
    branch: _branchAt(branch, 'project $name\'s branch'),
    push: _pushOf(fields.nodes['push'], 'project $name') ?? const [],
    guard: command('guard'),
    check: command('check'),
    after: command('after'),
    teams: teams,
    parts: parts,
    generators: generators,
    checkers: checkers,
    prs: switch (fields.nodes['prs']) {
      null => false,
      final node => _flag(node, 'project $name\'s prs'),
    },
    prsAtOnce: switch (fields.nodes['prs_at_once']) {
      null => prsAtOnceUnlessNamed,
      final YamlScalar scalar
          when scalar.value is int && scalar.value as int > 0 =>
        _amount('${scalar.value}', scalar),
      final other => throw TeamSettingsException(
        '${_at(other)}: project $name\'s prs_at_once is a whole number from 1',
      ),
    },
    prsHere: prsHere,
    nightly: switch (fields.nodes['nightly']) {
      null => null,
      final node => _nightly(node, name),
    },
    tries: switch (fields.nodes['tries']) {
      null => null,
      final node => _tries(node, name),
    },
  );
}

/// How project [name]'s members run tests on GitHub's machines, as its
/// `tries:` line gives it (S679).
LandTries _tries(YamlNode node, String name) {
  final what = 'project $name\'s tries';
  final fields = _map(node, what);
  _known(fields, const {'workflow', 'machines'});
  return (
    workflow: switch (fields.nodes['workflow']) {
      YamlScalar(:final String value) when _workflow.hasMatch(value) => value,
      final other => throw TeamSettingsException(
        '${_at(other ?? node)}: $what name their workflow, a file in '
        '.github/workflows/: workflow: try.yml',
      ),
    },
    machines: switch (fields.nodes['machines']) {
      null => tryMachines,
      YamlScalar(:final int value) when value > 0 => value,
      final other => throw TeamSettingsException(
        '${_at(other)}: $what\' machines is a whole number from 1',
      ),
    },
  );
}

/// A workflow's file name, as `try.yml`.
final _workflow = RegExp(r'^[A-Za-z0-9._-]+\.ya?ml$');

/// Project [name]'s nightly, as its `nightly:` line gives it (S473).
LandNightly _nightly(YamlNode node, String name) {
  final what = 'project $name\'s nightly';
  final fields = _map(node, what);
  _known(fields, const {
    'at',
    'files',
    'tests',
    'rerun',
    'guard',
    'cores',
    'jobs',
  });
  String? text(String key) => switch (fields.nodes[key]) {
    final node? => _text(node, '$what\'s $key'),
    null => null,
  };
  int? count(String key) => switch (fields.nodes[key]) {
    null => null,
    final YamlScalar scalar
        when scalar.value is int && scalar.value as int > 0 =>
      _amount('${scalar.value}', scalar),
    final other => throw TeamSettingsException(
      '${_at(other)}: $what\'s $key is a whole number from 1',
    ),
  };
  final at = fields.nodes['at'];
  final time = switch (at?.value) {
    final String said => _clock.firstMatch(said),
    _ => null,
  };
  if (at == null || time == null) {
    throw TeamSettingsException(
      '${_at(at ?? node)}: $what runs at a time of day, its hours and '
      'minutes: at: \'02:00\'',
    );
  }
  final files = text('files');
  if (files == null) {
    throw TeamSettingsException(
      '${_at(node)}: $what names the line that lists its tests\' files, '
      'whose reports alone say a night is clean: files: '
      '\'cd ruddr_server && ../tool/ci/nightly.sh --files\'',
    );
  }
  final tests = text('tests');
  if (tests == null) {
    throw TeamSettingsException(
      '${_at(node)}: $what names the tests it runs: tests: '
      'tool/ci/nightly.sh',
    );
  }
  return (
    hour: int.parse(time[1]!),
    minute: int.parse(time[2]!),
    files: files,
    tests: tests,
    rerun: text('rerun'),
    guard: text('guard'),
    cores: count('cores'),
    jobs: count('jobs'),
  );
}

/// A time of day, its hours and minutes: `02:00`.
final _clock = RegExp(r'^([01][0-9]|2[0-3]):([0-5][0-9])$');

/// [node]'s `true` or `false`, as [what] (S425).
///
/// Throws [TeamSettingsException] for anything else.
bool _flag(YamlNode node, String what) => switch (node.value) {
  final bool flag => flag,
  _ => throw TeamSettingsException('${_at(node)}: $what is true or false'),
};

/// Checker [name], as its line under its project's `checkers:` gives it
/// (S280), the parts it takes among [parts], its project's.
LandChecker _checker(YamlNode node, String name, Set<String> parts) {
  final fields = _map(node, 'checker $name');
  _known(fields, const {
    'cores',
    'jobs',
    'parts',
    'guard',
    'host',
    'folder',
    'load',
    'prepare',
  });
  int? count(String key) => switch (fields.nodes[key]) {
    null => null,
    final YamlScalar scalar
        when scalar.value is int && scalar.value as int > 0 =>
      _amount('${scalar.value}', scalar),
    final other => throw TeamSettingsException(
      '${_at(other)}: checker $name\'s $key is a whole number from 1',
    ),
  };
  List<String>? taken;
  if (fields.nodes['parts'] case final listed?) {
    if (listed is! YamlList || listed.nodes.isEmpty) {
      throw TeamSettingsException(
        '${_at(listed)}: checker $name\'s parts are a list: [server]',
      );
    }
    taken = [
      for (final item in listed.nodes)
        switch (_text(item, 'a part')) {
          final part when parts.contains(part) => part,
          final part => throw TeamSettingsException(
            '${_at(item)}: checker $name takes its project\'s parts, '
            '${parts.isEmpty ? 'none listed' : parts.join(', ')}, not $part',
          ),
        },
    ];
  }
  return (
    name: name,
    cores: count('cores'),
    jobs: count('jobs'),
    parts: taken,
    guard: switch (fields.nodes['guard']) {
      final guard? => _text(guard, 'checker $name\'s guard'),
      null => null,
    },
    host: _host(fields, name),
    prepare: switch (fields.nodes['prepare']) {
      final prepare? => _text(prepare, 'checker $name\'s prepare'),
      null => null,
    },
  );
}

/// An SSH destination (S281): a host's name or address, a user before it
/// with `@`, never an option, as `-oProxyCommand=…` would be.
final _destination = RegExp(r'^[A-Za-z0-9_][A-Za-z0-9._@-]*$');

/// Checker [name]'s host, as its line's [fields] give it (S281): none
/// without `host:`, which `folder:`, `load:` and `prepare:` need (S438).
LandHost? _host(YamlMap fields, String name) {
  final address = fields.nodes['host'];
  if (address == null) {
    for (final key in const ['folder', 'load', 'prepare']) {
      if (fields.nodes[key] case final node?) {
        throw TeamSettingsException(
          '${_at(node)}: checker $name\'s $key is its host\'s: name its '
          'host, as ruddr-mac',
        );
      }
    }
    return null;
  }
  final destination = _text(address, 'checker $name\'s host');
  if (!_destination.hasMatch(destination)) {
    throw TeamSettingsException(
      '${_at(address)}: checker $name\'s host is an SSH destination, as '
      'ruddr-mac or you@mac.local, not $destination',
    );
  }
  final folder = switch (fields.nodes['folder']) {
    final node? => _text(node, 'checker $name\'s folder'),
    null => throw TeamSettingsException(
      '${_at(address)}: checker $name\'s host needs its folder there, as '
      'ruddr-checker',
    ),
  };
  // Never its home or its root, which a check resets and cleans.
  final there = _folderThere(folder);
  if (folder.startsWith('-') ||
      folder == '~' ||
      there.isEmpty ||
      there == '/' ||
      folder.contains(RegExp('[\n\'\\\\]'))) {
    throw TeamSettingsException(
      '${_at(fields.nodes['folder']!)}: checker $name\'s folder is a '
      'folder there, from its home or absolute, with no quote or '
      'backslash, as ruddr-checker, not $folder',
    );
  }
  final load = switch (fields.nodes['load']) {
    null => throw TeamSettingsException(
      '${_at(address)}: checker $name\'s host needs its load, the 1-minute '
      'load it takes a land under, as 3',
    ),
    YamlScalar(value: final num value) when value > 0 => value.toDouble(),
    final other => throw TeamSettingsException(
      '${_at(other)}: checker $name\'s load is a number above 0, as 3',
    ),
  };
  return (address: destination, folder: there, load: load);
}

/// [folder], a checker's folder on its host, as one spelling of it (S281):
/// from its home, as ssh starts there, without `~/`, and without empty or
/// `.` parts, so `checker`, `./checker` and `checker/` name one folder.
String _folderThere(String folder) {
  final absolute = folder.startsWith('/');
  final parts = [
    for (final part
        in (folder.startsWith('~/') ? folder.substring(2) : folder).split('/'))
      if (part.isNotEmpty && part != '.') part,
  ];
  return '${absolute ? '/' : ''}${parts.join('/')}';
}

/// The guard's settings a checker's idle rule reads on its host (S281;
/// `hostAsk`): its profile, its history's folder, its memory cap and the
/// memory it keeps free.
const guardSettingNames = {
  'GUARD_PROFILE',
  'GUARD_STATE',
  'MAX_MEMORY',
  'MIN_AVAILABLE_MB',
};

/// What [guard], a check's guard words, sets of [guardSettingNames] in its
/// leading assignments, by name (S281): its words as a POSIX shell splits
/// them (`shellSplit`), quotes taken off, never run, so nothing of them
/// runs where a checker is only asked. A name set twice keeps its last.
/// Words that don't split set none.
Map<String, String> guardSettingsOf(String guard) {
  final List<String> words;
  try {
    words = shellSplit(guard);
  } on FormatException {
    return const {};
  }
  return {
    for (final word in words.takeWhile(_assignment.hasMatch))
      if (guardSettingNames.contains(word.substring(0, word.indexOf('='))))
        word.substring(0, word.indexOf('=')): word.substring(
          word.indexOf('=') + 1,
        ),
  };
}

/// A shell's assignment word, its name then `=`.
final _assignment = RegExp(r'^[A-Za-z_][A-Za-z0-9_]*=');

/// Why [guard], a host checker's guard words, sets one of
/// [guardSettingNames] where its idle rule doesn't read it as its guard
/// does (S281; [guardSettingsOf]): past its leading assignments, as after
/// a command, or by what only a shell gives, an expansion, a command's
/// output or a home; or why its words don't split. Null when it reads
/// them all.
String? _unreadGuard(String guard) {
  final List<String> words;
  try {
    words = shellSplit(guard);
  } on FormatException catch (error) {
    return 'don\'t split as a shell splits them: ${error.message}';
  }
  final leading = words.takeWhile(_assignment.hasMatch).length;
  for (final (index, word) in words.indexed) {
    if (!_assignment.hasMatch(word)) continue;
    final name = word.substring(0, word.indexOf('='));
    if (!guardSettingNames.contains(name)) continue;
    final value = word.substring(name.length + 1);
    if (index >= leading) {
      return 'set $name after ${words[leading]}, where its idle rule doesn\'t '
          'read it: give the guard\'s settings first, as '
          'GUARD_PROFILE=small MAX_MEMORY=2G …/guarded-test.sh';
    }
    if (value.contains(RegExp(r'[$`]')) || value.startsWith('~')) {
      return 'set $name to $value, which its idle rule reads as written, '
          'never run: write it out';
    }
  }
  return null;
}

/// The name of a [kind], a part or a checker, [node] (S227; S280):
/// letters, digits and `-`, as a part's after-step's log is named by it,
/// and a land names the checker it's checked on; [example] shows one.
String _name(Object? node, String kind, String example) {
  final name = _text(node, 'a $kind');
  if (!RegExp(r'^[A-Za-z0-9-]+$').hasMatch(name)) {
    throw TeamSettingsException(
      '${node is YamlNode ? _at(node) : 'line ?'}: a $kind\'s name is '
      'letters, digits and -, as $example, not $name',
    );
  }
  return name;
}

/// The paths [node]'s [fields] list, [whose], as a part's: each a file, a
/// folder, or a folder's files by how their names end, from the
/// repository's root ([partHas]).
List<String> _paths(YamlMap fields, YamlNode node, String whose) {
  final listed = fields.nodes['paths'];
  if (listed is! YamlList || listed.nodes.isEmpty) {
    throw TeamSettingsException(
      '${_at(listed ?? node)}: $whose\'s paths are a list: '
      '[ruddr_server/]',
    );
  }
  return [
    for (final item in listed.nodes)
      switch (_text(item, 'a path')) {
        final path
            when path.startsWith('/') || path.split('/').contains('..') =>
          throw TeamSettingsException(
            '${_at(item)}: $whose\'s paths are from the repository\'s '
            'root, as ruddr_server/, not $path',
          ),
        final path when path.contains('*') && !partFilesEnding.hasMatch(path) =>
          throw TeamSettingsException(
            '${_at(item)}: $whose\'s paths name a folder\'s files by how '
            'their names end, as ruddr_server/lib/src/**/*.spy.yaml, not '
            '$path',
          ),
        final path => path,
      },
  ];
}

/// Generator [name], as its line under its project's `generators:` gives
/// it (S759).
LandGenerator _generator(YamlNode node, String name) {
  final fields = _map(node, 'generator $name');
  _known(fields, const {'paths', 'run'});
  return (
    name: name,
    paths: _paths(fields, node, 'generator $name'),
    run: switch (fields.nodes['run']) {
      final run? => _text(run, 'generator $name\'s run'),
      null => throw TeamSettingsException(
        '${_at(node)}: generator $name names what writes its files: run: '
        'cd ruddr_server && dart run serverpod_cli --no-analytics generate',
      ),
    },
  );
}

/// Part [name], as its line under its project's `parts:` gives it (S227).
LandPartSetting _part(YamlNode node, String name) {
  final fields = _map(node, 'part $name');
  _known(fields, const {
    'paths',
    'check',
    'tests',
    'rerun',
    'files',
    'after',
    'reads',
    'guard',
  });
  final paths = _paths(fields, node, 'part $name');
  String? text(String key) => switch (fields.nodes[key]) {
    final node? => _text(node, 'part $name\'s $key'),
    null => null,
  };
  final reads = fields.nodes['reads'];
  if (reads != null && reads is! YamlList) {
    throw TeamSettingsException(
      '${_at(reads)}: part $name\'s reads are a list: [client]',
    );
  }
  if (fields.nodes['rerun'] case final node? when text('tests') == null) {
    throw TeamSettingsException(
      '${_at(node)}: part $name\'s rerun runs some of its tests again: '
      'give it its tests too',
    );
  }
  if (fields.nodes['files'] case final node? when text('rerun') == null) {
    throw TeamSettingsException(
      '${_at(node)}: part $name\'s files are what its tests run after their '
      'first failure, through its rerun line: give it its tests and its '
      'rerun too',
    );
  }
  return (
    name: name,
    paths: paths,
    check: text('check'),
    tests: text('tests'),
    rerun: text('rerun'),
    files: text('files'),
    after: text('after'),
    reads: [
      if (reads is YamlList)
        for (final item in reads.nodes) _text(item, 'a part'),
    ],
    guard: text('guard'),
  );
}

/// Team [name]'s land, as its line under its project's `teams:` gives it
/// (S134).
TeamLand _team(YamlNode node, String name) {
  final fields = _map(node, 'team $name');
  _known(fields, const {'branch', 'worktree', 'push', 'check', 'after'});
  String? text(String key) => switch (fields.nodes[key]) {
    final node? => _text(node, 'team $name\'s $key'),
    null => null,
  };
  final worktree = text('worktree');
  if (worktree != null && worktree.startsWith('/')) {
    throw TeamSettingsException(
      '${_at(fields.nodes['worktree']!)}: team $name\'s worktree is its path '
      'from the repository\'s parent, as kestrel-cloud, not $worktree',
    );
  }
  return (
    branch: switch (fields.nodes['branch']) {
      final node? => _branchAt(node, 'team $name\'s branch'),
      null => null,
    },
    worktree: worktree,
    push: _pushOf(fields.nodes['push'], 'team $name'),
    check: text('check'),
    after: text('after'),
  );
}

/// [node]'s branch, by git's rule, as the CLI's server takes one.
String _branchAt(YamlNode node, String what) {
  final branch = _text(node, what);
  if (!isBranchName(branch)) {
    throw TeamSettingsException('${_at(node)}: $branch is no branch\'s name');
  }
  return branch;
}

/// The branches [node], [whose] `push`, names; null for no node.
List<String>? _pushOf(YamlNode? node, String whose) {
  if (node == null) return null;
  if (node is! YamlList) {
    throw TeamSettingsException(
      '${_at(node)}: $whose\'s push is a list: [projects, main]',
    );
  }
  return [for (final item in node.nodes) _branchAt(item, 'a branch')];
}

Lane _lane(YamlNode node, String name) {
  final fields = _map(node, 'lane $name');
  _known(fields, const {'review', 'tests', 'wake', 'repeats'});
  final review = fields.nodes['review'];
  if (review == null) {
    throw TeamSettingsException(
      '${_at(node)}: lane $name names who reviews: review: reviewer, or '
      'review: coordinator',
    );
  }
  final reviewer = _text(review, 'lane $name\'s review');
  if (reviewer != 'coordinator' && reviewer != 'reviewer') {
    throw TeamSettingsException(
      '${_at(review)}: lane $name\'s review is coordinator or reviewer, not '
      '$reviewer',
    );
  }
  final wakes = <String>{};
  if (fields.nodes['wake'] case final wake?) {
    if (wake is! YamlList) {
      throw TeamSettingsException(
        '${_at(wake)}: lane $name\'s wake is a list: [pass, third round]',
      );
    }
    for (final item in wake.nodes) {
      final what = _text(item, 'a wake');
      if (what != 'pass' && what != 'third round') {
        throw TeamSettingsException(
          '${_at(item)}: a wake is pass or third round, not $what',
        );
      }
      wakes.add(what);
    }
  }
  final repeats = fields.nodes['repeats'];
  if (repeats != null && _text(repeats, 'repeats') != 'park') {
    throw TeamSettingsException(
      '${_at(repeats)}: lane $name\'s repeats is park, or left out',
    );
  }
  final tests = fields.nodes['tests'];
  return (
    byCoordinator: reviewer == 'coordinator',
    tests: tests == null ? null : _text(tests, 'lane $name\'s tests'),
    wakesOnPass: wakes.contains('pass'),
    wakesOnThirdRound: wakes.contains('third round'),
    parksRepeats: repeats != null,
  );
}

final _over = RegExp(r'^(?:before its next, )?over (\d+)k$');

/// The largest number a compaction or a stall takes, so none overflows.
const _largest = 1000000000;

/// [digits] as a number, at most [_largest]. Throws
/// [TeamSettingsException] at [node]'s line for a larger one.
int _amount(String digits, YamlNode node) => switch (int.tryParse(digits)) {
  final amount? when amount <= _largest => amount,
  _ => throw TeamSettingsException(
    '${_at(node)}: $digits is more than $_largest',
  ),
};

int? _compaction(YamlNode node) {
  final text = _text(node, 'a compaction');
  if (text == 'before each unit') return 0;
  if (text == 'never') return null;
  if (_over.firstMatch(text) case final match?) {
    return _amount(match[1]!, node) * 1000;
  }
  throw TeamSettingsException(
    '${_at(node)}: a compaction is before each unit, over <n>k or never, '
    'not $text',
  );
}

final _duration = RegExp(r'^(\d+)([smh])$');

Duration? _stall(YamlNode node) {
  final text = _text(node, 'stall');
  if (text == 'never') return null;
  if (_duration.firstMatch(text) case final match?) {
    final amount = _amount(match[1]!, node);
    return switch (match[2]) {
      's' => Duration(seconds: amount),
      'm' => Duration(minutes: amount),
      _ => Duration(hours: amount),
    };
  }
  throw TeamSettingsException(
    '${_at(node)}: stall is <n>s, <n>m, <n>h or never, not $text',
  );
}

YamlMap _map(Object? node, String what) {
  final value = node is YamlNode && node is! YamlMap ? null : node;
  if (value is YamlMap) return value;
  throw TeamSettingsException(
    '${node is YamlNode ? _at(node) : 'line ?'}: $what is a map',
  );
}

String _text(Object? node, String what) {
  final value = node is YamlScalar ? node.value : node;
  if (value is String && value.trim().isNotEmpty) return value.trim();
  throw TeamSettingsException(
    '${node is YamlNode ? _at(node) : 'line ?'}: $what is a word',
  );
}

void _known(YamlMap map, Set<String> keys) {
  for (final key in map.nodes.keys) {
    final name = key is YamlScalar ? key.value : key;
    if (!keys.contains(name)) {
      throw TeamSettingsException(
        '${key is YamlNode ? _at(key) : 'line ?'}: no setting $name; '
        'one of ${keys.join(', ')}',
      );
    }
  }
}

String _at(YamlNode node) => 'line ${node.span.start.line + 1}';
