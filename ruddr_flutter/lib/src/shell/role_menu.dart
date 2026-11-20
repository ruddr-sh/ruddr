import 'package:flutter/widgets.dart';

import '../model/role.dart';
import '../widgets/fold.dart';
import '../widgets/popover.dart';

// The role list a chat picks its role from (the shell page, new, note 5;
// A119): New chat's role chip opens it, and so does Role… in a chat's menu.

/// The roles a chat can take, as a menu: Coordinator, while [roles] has it
/// or isn't read yet, No role, and the others by their labels, [chosen]
/// marked, a pick telling [onChosen] the role's name, or null for No role.
/// New chat's heads it with Coordinator, the role a new chat starts in
/// unless you choose another, then No role, then a line over the others;
/// Role…'s, [noRoleFirst], has No role at its head, then a line over
/// Coordinator and the others. A role that comes or goes while it shows
/// opens or folds away in place.
class RoleMenuPanel extends StatelessWidget {
  const RoleMenuPanel({
    super.key,
    required this.roles,
    required this.chosen,
    required this.onChosen,
    this.noRoleFirst = false,
    this.sheetTitle,
  });

  /// The roles to offer, in their order; null while the server hasn't
  /// said.
  final List<Role>? roles;

  /// The chosen role's name; null for No role.
  final String? chosen;

  final ValueChanged<String?> onChosen;

  /// Whether No role heads it, as Role… has it.
  final bool noRoleFirst;

  /// What titles it as the phone's sheet ([MenuPanel.sheetTitle]).
  final Widget? sheetTitle;

  /// How wide it is.
  static const width = 232.0;

  @override
  Widget build(BuildContext context) {
    final roles = this.roles;
    final coordinator =
        roles == null || roles.any((role) => role.name == Role.coordinator);
    final others = [
      for (final role in roles ?? const <Role>[])
        if (role.name != Role.coordinator) role,
    ];
    MenuItem item(String? role, String label) => MenuItem(
      label: label,
      chosen: chosen == role,
      onTap: () => onChosen(role),
    );
    final noRole = item(null, 'No role');
    final coordinatorItem = item(
      Role.coordinator,
      Role.labelOf(Role.coordinator),
    );
    // A line over [items], folding away with none.
    Widget lineOver(List<MenuItem> items) => Fold(
      child: items.isEmpty
          ? null
          : Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [const MenuDivider(), ...items],
            ),
    );
    return MenuPanel(
      width: width,
      sheetTitle: sheetTitle,
      children: noRoleFirst
          ? [
              noRole,
              lineOver([
                if (coordinator) coordinatorItem,
                for (final role in others) item(role.name, role.label),
              ]),
            ]
          : [
              Fold(child: coordinator ? coordinatorItem : null),
              noRole,
              lineOver([
                for (final role in others) item(role.name, role.label),
              ]),
            ],
    );
  }
}
