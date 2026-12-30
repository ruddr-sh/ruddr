import 'package:flutter/widgets.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/fold.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/toggle_switch.dart';
import '../widgets/touch_target.dart';
import '../widgets/whole_pixels.dart';
import 'decision_view.dart' show ChoiceMark;
import 'projects_rail.dart' show ProjectDot;
import 'rail_choices.dart';
import 'rail_state.dart';

/// The list's filter (design page 1, *Filter and group*, notes 1 and 2): a
/// button in the rail's header, and in the phone's app bar over Home,
/// whose popover is titled Projects, with how many of them show, then
/// each project you use with its colour and its tick, in the order they were
/// made,
/// then Group by project. The ticks narrow the list of chats in Chats to
/// their projects, and Group by project splits it by them; Needs you always
/// shows everything, a hidden project's among it
/// ([neededThoughHiddenProvider]), and Projects stays the focused view of
/// one project. While it hides any, its button stands pressed, on the raised
/// ground as the chosen one of the app's other filters, and its tip names
/// what's hidden ([hiddenLabel]; L644).
/// Adding a project stays in +, and its colour in its Overview (the owner,
/// on the page).
///
/// It shows in Chats alone, whose list it narrows: going to Projects, it
/// folds away where it stands, fading, as Bring in does beside +, and opens
/// in there again coming back (motion.md, *Rail views*); its popover, open
/// as the view goes, closes (L512).
class ChatFilter extends ConsumerWidget {
  const ChatFilter({super.key, this.small = true, this.gap = 0});

  /// Whether it is the small icon button, as in the rail's header.
  final bool small;

  /// The room it keeps to what follows it, which folds away with it, as
  /// the phone's app bar sets its actions apart.
  final double gap;

  /// Its title, and its button's words.
  static const label = 'Filter and group';

  /// The popover's width, as the page draws it.
  static const width = 236.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects =
        ref.watch(railProvider.select((rail) => rail.view)) ==
        RailView.projects;
    final hidden = hiddenLabel(
      (ref.watch(projectsProvider).value ?? const <Project>[]).inUse,
      ref.watch(railChoicesProvider),
    );
    return Popover(
      closeOn: projects,
      anchor: (context, toggle) => Fold(
        axis: Axis.horizontal,
        fades: true,
        child: projects
            ? null
            : Padding(
                padding: EdgeInsets.only(right: gap),
                child: IconButtonGhost(
                  glyph: Glyphs.tune,
                  label: label,
                  tip: hidden,
                  pressed: hidden != null,
                  small: small,
                  onPressed: toggle,
                ),
              ),
      ),
      panel: (context, close) => const _FilterPanel(),
    );
  }
}

class _FilterPanel extends ConsumerWidget {
  const _FilterPanel();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final projects =
        (ref.watch(projectsProvider).value ?? const <Project>[]).inUse;
    final choices = ref.watch(railChoicesProvider);
    final kept = ref.read(railChoicesProvider.notifier);
    final line = PixelLine(
      color: palette.line,
      margin: const EdgeInsets.symmetric(vertical: 2),
    );
    return PopPanel(
      width: ChatFilter.width,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.baseline,
          textBaseline: TextBaseline.alphabetic,
          children: [
            const Expanded(
              child: RouteTitle(
                child: Text(
                  'Projects',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              shownLabel(projects, choices),
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ],
        ),
        for (final project in projects)
          _Tick(
            project: project,
            ticked: !choices.hidden.contains(project.id),
            onTap: () => kept.tick(project.id),
          ),
        line,
        ToggleSwitch(
          on: choices.grouped,
          label: 'Group by project',
          wordsFirst: true,
          onChanged: kept.group,
        ),
      ],
    );
  }
}

/// How many of [projects] the list shows by [choices], as the filter's
/// title says it: all shown, none shown, or how many of them.
String shownLabel(List<Project> projects, RailChoices choices) {
  final shown = projects
      .where((project) => !choices.hidden.contains(project.id))
      .length;
  return shown == projects.length
      ? 'all shown'
      : shown == 0
      ? 'none shown'
      : '$shown of ${projects.length} shown';
}

/// What the list hides of [projects] by [choices], as the filter's button
/// says it in its tip: the one hidden by its name, else how many; null with
/// none.
String? hiddenLabel(List<Project> projects, RailChoices choices) => switch ([
  for (final project in projects)
    if (choices.hidden.contains(project.id)) project.name,
]) {
  [] => null,
  [final name] => '$name is hidden',
  final names => '${names.length} projects are hidden',
};

/// A project in the filter (app.css's `.opt-l` with its `.pdot`): its tick,
/// its colour and its name, which a tap anywhere on ticks or unticks.
class _Tick extends StatelessWidget {
  const _Tick({
    required this.project,
    required this.ticked,
    required this.onTap,
  });

  final Project project;
  final bool ticked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    return TouchTarget(
      child: Semantics(
        checked: ticked,
        label: project.name,
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Row(
              spacing: 8,
              children: [
                SizedBox.square(
                  dimension: phone ? 16 : 14,
                  child: ChoiceMark(several: true, picked: ticked),
                ),
                ProjectDot(project.palette),
                Expanded(
                  child: Text(
                    project.name,
                    maxLines: 1,
                    softWrap: false,
                    overflow: TextOverflow.ellipsis,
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
