import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../shell/count_label.dart';
import '../shell/find_field.dart';
import '../shell/on_its_way.dart';
import '../shell/roles_view.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart' show SheetSizes;
import '../widgets/wheel_glide.dart';
import 'page_screen.dart';

// Roles and teams on the phone (agents.md, *On the phone*; design page 68,
// Roles and teams): a screen of its own over the new chat whose Role opened
// it, a role's or a team's over it, and a role's instructions full screen
// over that, each sliding in from the right and Back taking it off, up one
// level, to the new chat at last.

/// [rolesViewProvider]'s state while it [shows] what a screen of it shows,
/// else the last that did: what the screen shows as it slides out.
RolesAndTeams? _keptWhile(
  WidgetRef ref,
  ObjectRef<RolesAndTeams?> kept,
  bool Function(RolesAndTeams shown) shows,
) {
  final shown = ref.watch(rolesViewProvider);
  if (shown != null && shows(shown)) kept.value = shown;
  return kept.value;
}

/// Roles and teams' screen (page 68's `#ph-list`): the desktop's two lists,
/// Roles then Teams, each grouped by where it lives and with + to make one
/// ([TemplateList]), Find in its app bar, as every list has it on the
/// phone; its face while they're read. Back leaves a name's field first,
/// then the screen, back to the new chat.
class RolesScreen extends HookConsumerWidget {
  const RolesScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = _keptWhile(ref, useRef(null), (_) => true);
    if (shown == null) return const SizedBox.shrink();
    final views = ref.read(rolesViewProvider.notifier);
    final find = ref.watch(templatesFindProvider);
    return PopScope(
      canPop: shown.naming == null,
      onPopInvokedWithResult: (popped, _) {
        if (!popped) views.stopNaming();
      },
      child: ListScreen(
        stays: shown.naming != null,
        title: 'Roles and teams',
        detail: null,
        find: const TemplatesFind(),
        child: WaitsFor(
          wait: templatesWait(ref, shown),
          builder: (_) => TemplateList(shown: shown, find: find),
        ),
      ),
    );
  }
}

/// Find in Roles and teams' app bar on the phone: "Find a role or team",
/// which looks among their names as you type, how many it found while it
/// looks, and × clearing it ([templatesFound]).
class TemplatesFind extends ConsumerWidget {
  const TemplatesFind({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final find = ref.watch(templatesFindProvider);
    final shown = ref.watch(rolesViewProvider);
    final found = shown == null || find.trim().isEmpty
        ? null
        : templatesFound(shown, find);
    return FindField(
      hint: 'Find a role or team',
      text: find,
      onChanged: ref.read(templatesFindProvider.notifier).look,
      found: found == null ? null : found.roles.length + found.teams.length,
      maxWidth: double.infinity,
    );
  }
}

/// What is picked in Roles and teams, on its own screen over the lists: a
/// role's ([_RoleScreen]) or a team's ([_TeamScreen]), its name in the app
/// bar and Duplicate at its end, which goes back to the lists with the
/// copy's name to give at the head of its group, as the desktop gives it.
class TemplateScreen extends HookConsumerWidget {
  const TemplateScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = _keptWhile(
      ref,
      useRef(null),
      (shown) => shown.picked != null,
    );
    final picked = shown?.picked;
    if (shown == null || picked == null) return const SizedBox.shrink();
    final views = ref.read(rolesViewProvider.notifier);
    return ListScreen(
      title: picked.team ? shown.team?.label ?? picked.name : picked.name,
      detail: null,
      actions: [
        IconButtonGhost(
          glyph: Glyphs.copy,
          label: 'Duplicate',
          small: false,
          onPressed: () => views
            ..up()
            ..startNaming(place: picked.place, team: picked.team, copy: picked),
        ),
      ],
      child: picked.team
          ? _TeamScreen(shown: shown)
          : _RoleScreen(shown: shown),
    );
  }
}

/// A role on its own screen (page 68's `#ph-role`): where it lives, as a
/// chip that moves it and its file, then what it runs on, a tap raising
/// its card, its instructions as far as they fit, Edit opening them full
/// screen, and who runs in it.
class _RoleScreen extends ConsumerWidget {
  const _RoleScreen({required this.shown});

  final RolesAndTeams shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final file = shown.file;
    final views = ref.read(rolesViewProvider.notifier);
    return GlideScrollView(
      padding: const EdgeInsets.fromLTRB(
        SheetSizes.side,
        4,
        SheetSizes.side,
        24,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TemplatePlaceLine(shown: shown, path: file?.role.path),
          if (file != null) ...[
            _Field(
              label: 'Runs on',
              child: Align(
                alignment: Alignment.centerLeft,
                child: RoleRunsOn(role: file.role, onRunOn: views.runOn),
              ),
            ),
            _Field(
              label: 'Its instructions',
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  RoleInstructionsPeek(body: file.body, onEdit: views.edit),
                  UnsavedLine(shown.unsaved),
                ],
              ),
            ),
            _Field(
              label: 'In use by',
              child: RoleInUse(shown: shown, role: file.role),
            ),
          ] else
            WaitsFor(
              wait: roleFileWait(ref, shown),
              expand: false,
              builder: (_) => const SizedBox(),
            ),
        ],
      ),
    );
  }
}

/// A part of a role's screen under its label (page 68's `.fld`).
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 22),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Text(
          label,
          style: TextStyle(
            fontSize: FontSizes.m,
            color: Palette.of(context).ink3,
          ),
        ),
        child,
      ],
    ),
  );
}

/// A team template on its own screen (page 68's `#ph-tmpl`): where it
/// lives, how many agents it starts, then its agents as New team's rows,
/// each change written to its file at once, as its foot says.
class _TeamScreen extends StatelessWidget {
  const _TeamScreen({required this.shown});

  final RolesAndTeams shown;

  @override
  Widget build(BuildContext context) {
    final team = shown.team;
    final said = TextStyle(
      fontSize: FontSizes.m,
      color: Palette.of(context).ink3,
    );
    const side = EdgeInsets.symmetric(horizontal: SheetSizes.side);
    return GlideScrollView(
      padding: const EdgeInsets.only(top: 4, bottom: 24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: side,
            child: TemplatePlaceLine(shown: shown, path: team?.path),
          ),
          if (team != null) ...[
            Padding(
              padding: side.copyWith(top: 16, bottom: 8),
              child: Text(
                '${countLabel(team.size, 'agent')}, '
                'each in its role',
                style: said,
              ),
            ),
            TemplateRows(shown: shown),
            Padding(
              padding: side.copyWith(top: 8),
              child: Text(
                'Each change is written to its file at once.',
                style: said,
              ),
            ),
          ],
        ],
      ),
    );
  }
}

/// A role's instructions full screen (page 68's `#ph-edit`), over its
/// screen: its name's instructions in the app bar, Done at its end, which
/// writes what you typed to its file at once; Back leaves them as they
/// were, what you typed going. While its file changed where you typed, the
/// line under them says so, and Done waits for what you choose there
/// ([UnsavedLine]; A569).
class RoleInstructionsScreen extends HookConsumerWidget {
  const RoleInstructionsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = _keptWhile(
      ref,
      useRef(null),
      (shown) => shown.editing && shown.file != null,
    );
    final file = shown?.file;
    if (shown == null || file == null) return const SizedBox.shrink();
    final views = ref.read(rolesViewProvider.notifier);
    return ListScreen(
      title: "${file.role.name}'s instructions",
      detail: null,
      actions: [
        Button(
          label: 'Done',
          look: ButtonLook.ink,
          onPressed: shown.unsaved == null ? views.keep : null,
        ),
      ],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: RoleInstructions(
              key: ValueKey((file.role.name, file.role.placed)),
              body: file.body,
              onWrite: views.type,
            ),
          ),
          UnsavedLine(
            shown.unsaved,
            padding: const EdgeInsets.fromLTRB(
              SheetSizes.side,
              0,
              SheetSizes.side,
              12,
            ),
          ),
        ],
      ),
    );
  }
}
