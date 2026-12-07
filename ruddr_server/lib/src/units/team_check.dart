import 'dart:math' show max;

import '../generated/protocol.dart' show TemplatePlace;
import '../roles/roles.dart' show RoleRead;
import 'team_settings.dart';

/// What `ruddr team check` prints (agents-cli/p1 2; SPEC §20; design page
/// 46, `team`): after an edit of `team.yaml` or a role, what it read, then
/// each of [members], by its name in the team and the role it runs in, a
/// line with its units' lane and reviewer and where they come from
/// ([memberLane]), then a line for each role whose file is both yours and
/// its project's and differs between them, by how many lines.
///
/// [teamYaml] is whether the file is there, [teamYamlRefusal] why it
/// can't be read as it is now ([TeamSettings.refusal]), [workflow] the
/// settings as read, and [roles] each role file in both places
/// ([Roles.readEach]), the project's before yours.
///
/// Throws [TeamCheckRefused] naming each file it can't read: `team.yaml`,
/// with its line, and each role file whose frontmatter isn't one, or whose
/// lane is none of the settings'.
String teamCheck({
  required bool teamYaml,
  required String? teamYamlRefusal,
  required TeamWorkflow workflow,
  required List<RoleRead> roles,
  required List<({String name, String? role})> members,
}) {
  final refusals = [
    if (teamYamlRefusal case final why?) 'team.yaml: $why',
    for (final read in roles)
      if (read.refusal case final why?)
        '${read.shown}: $why'
      else if (read.file?.role.lane case final lane?
          when !workflow.lanes.containsKey(lane))
        '${read.shown}: lane $lane is none of '
            '${workflow.lanes.keys.join(', ')}',
  ];
  if (refusals.isNotEmpty) throw TeamCheckRefused(refusals);
  // A member's role is its project's when the project has one, else
  // yours, as its launch reads it; [roles] lists the project's first.
  final byName = <String, RoleRead>{};
  for (final read in roles) {
    byName.putIfAbsent(read.name, () => read);
  }
  final rows = [
    for (final (:name, :role) in members)
      () {
        final (:lane, :reviewer, :from) = memberLane(
          workflow,
          name,
          role: role == null ? null : byName[role]?.file?.role,
        );
        final reviewed = workflow.lanes[lane]?.byCoordinator ?? false
            ? 'your gate'
            : reviewer == null
            ? 'no reviewer'
            : 'reviewed by $reviewer';
        return (name, '$lane · $reviewed', from.words);
      }(),
  ];
  final differing = [
    for (final read in roles)
      if (read.place == TemplatePlace.project)
        if (roles.where(
              (yours) =>
                  yours.place == TemplatePlace.yours && yours.name == read.name,
            )
            case final yours when yours.isNotEmpty)
          if (linesDiffering(yours.first.text, read.text) case final lines
              when lines > 0)
            (
              '${read.name}.md',
              'yours and the project\'s differ: '
                  '$lines line${lines == 1 ? '' : 's'}',
            ),
  ];
  final nameWidth = [
    for (final (name, _, _) in rows) name.length,
    for (final (name, _) in differing) name.length,
  ].fold(0, max);
  final laneWidth = [for (final (_, lane, _) in rows) lane.length].fold(0, max);
  final count = roles.length;
  return [
    teamYaml
        ? 'read team.yaml and $count role${count == 1 ? '' : 's'}'
        : 'read $count role${count == 1 ? '' : 's'}, and no team.yaml: '
              'the fallback\'s lanes',
    for (final (name, lane, from) in rows)
      '${name.padRight(nameWidth)}   ${lane.padRight(laneWidth)}   $from',
    for (final (name, differ) in differing)
      '${name.padRight(nameWidth)}   $differ',
  ].join('\n');
}

/// Why `ruddr team check` refused: each file it can't read, a line each,
/// with why.
final class TeamCheckRefused implements Exception {
  const TeamCheckRefused(this.files);

  final List<String> files;

  @override
  String toString() => files.join('\n');
}

/// How many lines differ between [a] and [b], each a file's text: those
/// one has that the other hasn't, both ways, as `git diff --stat` counts
/// them, by their longest common run of lines in order.
int linesDiffering(String a, String b) {
  final left = a.replaceAll('\r\n', '\n').split('\n');
  final right = b.replaceAll('\r\n', '\n').split('\n');
  // The longest common subsequence's length, one row at a time.
  var previous = List.filled(right.length + 1, 0);
  for (final line in left) {
    final current = List.filled(right.length + 1, 0);
    for (var j = 0; j < right.length; j++) {
      current[j + 1] = line == right[j]
          ? previous[j] + 1
          : max(previous[j + 1], current[j]);
    }
    previous = current;
  }
  final common = previous[right.length];
  return left.length - common + right.length - common;
}
