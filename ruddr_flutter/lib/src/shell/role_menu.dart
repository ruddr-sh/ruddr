import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart' show ProjectId;
import '../model/role.dart';
import '../widgets/glide_column.dart';
import '../widgets/popover.dart';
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

/// The roles a chat can be given, as its agent's card lists them
/// (picker.md, *Role*): No role, null, at their head, then [roles] in
/// their order, the project's then yours ([rolesToTake]), each by its
/// name; while they aren't read yet ([roles] null), Coordinator, the role
/// a new chat starts in.
List<String?> rolesToGive(List<Role>? roles) => [
  null,
  if (roles == null) Role.coordinator,
  for (final role in roles ?? const <Role>[]) role.name,
];

/// How the role [name] reads among the roles: its label, or No role for
/// null.
String roleLabelOf(String? name) =>
    name == null ? 'No role' : Role.labelOf(name);

/// The roles an agent's card's Role row opens as its dropdown (design page
/// 28's `.ddm`): No role, then the project's roles and yours
/// ([rolesToGive]), each by its label, [chosen] checked, a pick telling
/// [onChosen] the role's name, or null for No role; then, under a line,
/// Roles and teams…, which opens it ([onRolesAndTeams]), none without it.
/// A role that comes opens in at its place, one that goes folds away, and
/// one that moves, as Coordinator once they're read, glides there.
class RoleMenuPanel extends StatelessWidget {
  const RoleMenuPanel({
    super.key,
    this.width = RoleMenuPanel.least,
    required this.roles,
    required this.chosen,
    required this.onChosen,
    required this.onRolesAndTeams,
  });

  /// How wide it is, as wide as the row it drops from.
  final double width;

  /// The roles to offer, in their order; null while the server hasn't
  /// said.
  final List<Role>? roles;

  /// The chosen role's name; null for No role.
  final String? chosen;

  final ValueChanged<String?> onChosen;
  final VoidCallback? onRolesAndTeams;

  /// How wide it is at the least.
  static const least = 232.0;

  @override
  Widget build(BuildContext context) {
    final rolesAndTeams = onRolesAndTeams;
    return MenuPanel(
      width: width,
      children: [
        GlideColumn(
          children: [
            for (final role in rolesToGive(roles))
              MenuItem(
                key: ValueKey(role),
                label: roleLabelOf(role),
                chosen: chosen == role,
                onTap: () => onChosen(role),
              ),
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
