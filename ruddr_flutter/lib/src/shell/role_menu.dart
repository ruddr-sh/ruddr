import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/count_label.dart';
import '../model/project.dart' show ProjectId;
import '../model/role.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/still_bars.dart';
import 'new_team.dart' show templatesToStart;
import 'roles_view.dart';

// The roles a chat picks its role from (the shell page, new, note 5; A119;
// L215): an agent's card's Role row opens them as a dropdown (picker.md,
// *The card has four rows*; A140).

/// The roles a chat can take in a project ([rolesToTake]), as an agent's
/// card offers them, read once what Roles and teams wrote has landed; none
/// while the server can't be reached. Each reading is the latest while a
/// card shows them.
final rolesToTakeProvider = FutureProvider.autoDispose
    .family<List<Role>, ProjectId?>((ref, project) async {
      final backend = ref.watch(backendProvider);
      final landed = ref.read(rolesViewProvider.notifier).landed;
      try {
        await landed;
        return rolesToTake(await backend.roles(project: project));
      } catch (_) {
        return const [];
      }
    }, retry: (_, _) => null);

/// The team templates a new chat's Role offers under the roles, in
/// [project] (navigation.md, *One + per page*): those New team starts from
/// there ([templatesToStart]), read once what Roles and teams wrote has
/// landed, as the roles a card offers are ([rolesToTakeProvider]), and
/// again as a template is written ([templateWritesProvider]); none while
/// the server can't be reached.
final teamsToStartProvider = FutureProvider.autoDispose
    .family<List<TeamTemplate>, ProjectId>((ref, project) async {
      final backend = ref.watch(backendProvider);
      ref.watch(templateWritesProvider);
      final landed = ref.read(rolesViewProvider.notifier).landed;
      try {
        await landed;
        return templatesToStart(await backend.teams(project: project));
      } catch (_) {
        return const [];
      }
    }, retry: (_, _) => null);

/// The roles a chat can be given, as its agent's card lists them
/// (picker.md, *Role*): No role, null, at their head unless it can't be
/// given [none], as a team's member can't, then [roles] in their order,
/// the project's then yours ([rolesToTake]), each by its name; while they
/// aren't read yet ([roles] null), [ahead], as Coordinator, the role a new
/// chat starts in, none without it.
List<String?> rolesToGive(
  List<Role>? roles, {
  bool none = true,
  String? ahead,
}) => [
  if (none) null,
  if (roles == null) ?ahead,
  for (final role in roles ?? const <Role>[]) role.name,
];

/// How the role [name] reads among the roles: its label, or No role for
/// null.
String roleLabelOf(String? name) =>
    name == null ? 'No role' : Role.labelOf(name);

/// The roles an agent's card's Role row opens as its dropdown (design page
/// 28's `.ddm`): No role unless it offers [none], then the project's roles
/// and yours ([rolesToGive]), each by its label, [chosen] checked, a pick
/// telling [onChosen] the role's name, or null for No role; then, under a
/// line, a new chat's [teams], each with how many agents it starts, and
/// Empty after them, its coordinator alone, even with no template, a pick
/// telling [onTeam] the template, null for Empty (design page 63, rule 7);
/// then, under a line, Roles and teams…, which opens it
/// ([onRolesAndTeams]), none without it. While the roles are read, it
/// offers [ahead], and shows still bars where the rest will be
/// ([readingBars]; loading.md, *Motion*; A345). A role or a team that comes
/// opens in at its place, fading in over where the bars stood, one that
/// goes folds away, fading, as the bars do, and one that moves, as
/// Coordinator once they're read, glides there. On the phone it is a sheet
/// at the phone's sizes (design page 68, `#role-sheet`).
class RoleMenuPanel extends StatelessWidget {
  const RoleMenuPanel({
    super.key,
    this.width = RoleMenuPanel.least,
    required this.roles,
    this.none = true,
    this.ahead,
    this.unread = false,
    required this.chosen,
    required this.onChosen,
    this.teams,
    this.onTeam,
    required this.onRolesAndTeams,
  });

  /// How wide it is, as wide as the row it drops from.
  final double width;

  /// The roles to offer, in their order; null while the server hasn't
  /// said.
  final List<Role>? roles;

  /// Whether No role heads them ([rolesToGive]).
  final bool none;

  /// The role it offers while [roles] are read ([rolesToGive]), above the
  /// still bars where the rest will be.
  final String? ahead;

  /// Whether [roles] couldn't be read, as while the server can't be
  /// reached: nothing more comes, so no still bars stand for them (A345).
  final bool unread;

  /// The chosen role's name; null for No role.
  final String? chosen;

  final ValueChanged<String?> onChosen;

  /// The team templates it offers under the roles, in their order, Empty
  /// after them; none, nor Empty, while null.
  final List<TeamTemplate>? teams;

  /// Told the team picked, null for Empty.
  final ValueChanged<TeamTemplate?>? onTeam;

  final VoidCallback? onRolesAndTeams;

  /// How wide it is at the least.
  static const least = 232.0;

  /// How many still bars stand where the roles will be while they're read:
  /// as many as the roles Ruddr ships, less the one [ahead].
  static const readingBars = 3;

  @override
  Widget build(BuildContext context) {
    final rolesAndTeams = onRolesAndTeams;
    final teams = this.teams;
    return MenuPanel(
      width: width,
      children: [
        GlideColumn(
          // What comes as it's read fades in (loading.md, *Motion*).
          fades: true,
          children: [
            for (final role in rolesToGive(roles, none: none, ahead: ahead))
              MenuItem(
                key: ValueKey(role),
                label: roleLabelOf(role),
                chosen: chosen == role,
                onTap: () => onChosen(role),
              ),
            // Where the roles will be while they're read, under the one
            // ahead, in line with the items' words; they fold away, fading,
            // as the roles open in.
            if (roles == null && !unread)
              _ReadingBars(
                key: const ValueKey(#reading),
                count: readingBars - (ahead == null ? 0 : 1),
              ),
            // The line over the teams opens in with them and folds away
            // with them.
            if (teams != null) ...[
              const MenuDivider(key: ValueKey(#teams)),
              for (final team in teams)
                MenuItem(
                  key: ValueKey((team.placed, team.name)),
                  glyph: Glyphs.team,
                  label: team.label,
                  trailing: _Starts(team.size),
                  onTap: () => onTeam?.call(team),
                ),
              // As New team's From offers it.
              MenuItem(
                key: const ValueKey(#empty),
                glyph: Glyphs.team,
                label: 'Empty',
                detail: 'Starts with the coordinator alone',
                onTap: () => onTeam?.call(null),
              ),
            ],
          ],
        ),
        if (rolesAndTeams != null) ...[
          const MenuDivider(),
          MenuItem(label: 'Roles and teams…', onTap: rolesAndTeams),
        ],
      ],
    );
  }
}

/// [count] still bars where a dropdown's roles will be while they're read
/// ([RoleMenuPanel.readingBars]), a row each, in line with its items'
/// words.
class _ReadingBars extends StatelessWidget {
  const _ReadingBars({super.key, required this.count});

  final int count;

  @override
  Widget build(BuildContext context) => StillBars(
    count: count,
    rowHeight: MenuItem.heightOf(context),
    start: MenuItem.wordsStartOf(context),
  );
}

/// How many agents a team starts, beside its name where a key's name
/// stands (`.menu.roles .menu-i .k`), at the phone's size in its sheet
/// (design page 68's `.it .n`).
class _Starts extends StatelessWidget {
  const _Starts(this.count);

  final int count;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(left: 12),
    child: Text(
      countLabel(count, 'agent'),
      style: TextStyle(
        fontSize: Popover.inSheet(context) ? FontSizes.m : FontSizes.xs,
        color: Palette.of(context).ink3,
      ),
    ),
  );
}
