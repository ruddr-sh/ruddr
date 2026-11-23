import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart' show ProjectId;
import '../model/role.dart';
import '../widgets/fold.dart';
import '../widgets/popover.dart';
import 'roles_view.dart';

// The roles a chat picks its role from (the shell page, new, note 5; A119;
// L215): New chat's role chip opens them as a menu, and an agent's card
// holds them as its first row.

/// The roles a chat can take in a project ([rolesToTake]), as New chat
/// offers them, read once what Roles and teams wrote has landed; none
/// while the server can't be reached. Each reading is the latest while a
/// card or a menu shows them.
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

/// The roles an existing chat can be given, as its agent's card lists them
/// (L215): No role, null, at their head, then Coordinator while [roles] has
/// it, then the others in their order, each by its name.
List<String?> rolesToGive(List<Role> roles) => [
  null,
  if (roles.any((role) => role.name == Role.coordinator)) Role.coordinator,
  for (final role in roles)
    if (role.name != Role.coordinator) role.name,
];

/// How the role [name] reads among the roles: its label, or No role for
/// null.
String roleLabelOf(String? name) =>
    name == null ? 'No role' : Role.labelOf(name);

/// The roles a new chat can take, as New chat's role chip's menu: Coordinator,
/// while [roles] has it or isn't read yet, the role a new chat starts in
/// unless you choose another, then No role, then a line over the others by
/// their labels, [chosen] marked, a pick telling [onChosen] the role's name,
/// or null for No role. A role that comes or goes while it shows opens or
/// folds away in place.
class RoleMenuPanel extends StatelessWidget {
  const RoleMenuPanel({
    super.key,
    required this.roles,
    required this.chosen,
    required this.onChosen,
    this.sheetTitle,
  });

  /// The roles to offer, in their order; null while the server hasn't
  /// said.
  final List<Role>? roles;

  /// The chosen role's name; null for No role.
  final String? chosen;

  final ValueChanged<String?> onChosen;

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
    MenuItem item(String? role) => MenuItem(
      label: roleLabelOf(role),
      chosen: chosen == role,
      onTap: () => onChosen(role),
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
      children: [
        Fold(child: coordinator ? item(Role.coordinator) : null),
        item(null),
        lineOver([for (final role in others) item(role.name)]),
      ],
    );
  }
}
