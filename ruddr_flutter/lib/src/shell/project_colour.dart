import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_colorpicker/flutter_colorpicker.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/wire.dart' show colourOfHex, hexOfColour;
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart';
import '../widgets/field_drag.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/own_menu.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/tip.dart';
import 'pc_press.dart' show pcPressProvider;

// A project's colour (agents.md, *A project of your own*; design page 17's
// round 2): the swatches New project picks from, and its Overview's dot,
// which opens them again to change it.

/// Asks a project's colour to open, as Colour… in its menu does: the
/// project, until its dot in its Overview's head takes the ask
/// ([ProjectColourDot]).
final projectColourAskProvider = NotifierProvider<ProjectColourAsk, ProjectId?>(
  ProjectColourAsk.new,
);

class ProjectColourAsk extends Notifier<ProjectId?> {
  @override
  ProjectId? build() => null;

  /// Asks [project]'s colour to open.
  void ask(ProjectId project) => state = project;

  /// [project]'s dot took the ask.
  void taken(ProjectId project) {
    if (state == project) state = null;
  }
}

/// The colours [projects] hold, but [except]'s, each project's main colour
/// by that colour, with the name of the first project that holds it, as
/// the swatches ring them.
Map<Color, String> heldColours(List<Project> projects, {ProjectId? except}) {
  final held = <Color, String>{};
  for (final project in projects) {
    if (project.id == except) continue;
    held.putIfAbsent(AvatarPalettes.dotOf(project.palette), () => project.name);
  }
  return held;
}

/// The first swatch, in their order, that none of [projects] holds; the
/// first when they hold them all.
Color firstFreeSwatch(List<Project> projects) {
  final held = heldColours(projects);
  return AvatarPalettes.swatches
      .map((swatch) => swatch.colour)
      .firstWhere(
        (colour) => !held.containsKey(colour),
        orElse: () => AvatarPalettes.swatches.first.colour,
      );
}

/// [colour]'s swatch's name, or "your colour" for one that isn't a
/// swatch's.
String colourName(Color colour) =>
    AvatarPalettes.swatches
        .where((swatch) => swatch.colour == colour)
        .firstOrNull
        ?.name ??
    'your colour';

/// The swatches (design page 17's round 2's `.swcs`): a project's own
/// colour first when it has one, [current], with a line after it, then the
/// twelve, rose to slate, without it, then the one that takes any colour.
/// The one [picked] is ringed in its colour. One another project holds,
/// in [held], carries a small ring at its foot, and that project's name on
/// hover; you can still take it. Resting on one tries it, and leaving the
/// row ends the try; a click picks it.
class Swatches extends StatelessWidget {
  const Swatches({
    super.key,
    required this.picked,
    this.current,
    this.held = const {},
    required this.onTry,
    required this.onPick,
  });

  final Color picked;
  final Color? current;
  final Map<Color, String> held;

  /// Tries the colour rested on; null as the pointer leaves the row.
  final ValueChanged<Color?> onTry;
  final ValueChanged<Color> onPick;

  /// How far apart they stand.
  static const gap = 9.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final current = this.current;
    final swatched = AvatarPalettes.swatches.any(
      (swatch) => swatch.colour == picked,
    );
    return MouseRegion(
      onExit: (_) => onTry(null),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(2, 5, 0, 2),
        child: Wrap(
          spacing: gap,
          runSpacing: gap,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (current != null) ...[
              Swatch(
                colour: current,
                tip: 'Current: ${colourName(current)}',
                picked: picked == current,
                onTry: onTry,
                onPick: onPick,
              ),
              // The line after the current one (`.swsep`).
              Container(
                width: 1,
                height: 18,
                margin: const EdgeInsets.symmetric(horizontal: 2),
                color: palette.line2,
              ),
            ],
            for (final swatch in AvatarPalettes.swatches)
              if (swatch.colour != current)
                Swatch(
                  colour: swatch.colour,
                  tip: switch (held[swatch.colour]) {
                    final project? => "$project's ${swatch.name}",
                    null => swatch.name,
                  },
                  held: held.containsKey(swatch.colour),
                  picked: picked == swatch.colour,
                  onTry: onTry,
                  onPick: onPick,
                ),
            AnyColour(
              picked: swatched || picked == current ? null : picked,
              onTry: onTry,
              onPick: onPick,
            ),
          ],
        ),
      ),
    );
  }
}

/// A swatch (`.swc`): a circle of [colour], 22 px, its edge a little
/// darker; picked, ringed in its colour past a gap of the surface, and
/// hovered, ringed at 40% of it; [held] by another project, a small ring at
/// its foot. Its ring comes and goes as a small change of state does
/// (motion.md).
class Swatch extends HookWidget {
  const Swatch({
    super.key,
    required this.colour,
    required this.tip,
    this.held = false,
    required this.picked,
    required this.onTry,
    required this.onPick,
  });

  final Color colour;

  /// Its name, or whose it is, on hover.
  final String tip;
  final bool held;
  final bool picked;
  final ValueChanged<Color?> onTry;
  final ValueChanged<Color> onPick;

  /// How wide it is.
  static const size = 22.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: picked,
        label: tip,
        onTap: () => onPick(colour),
        excludeSemantics: true,
        child: Tip(
          tip: tip,
          onPhone: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            onEnter: (_) {
              hovered.value = true;
              onTry(colour);
            },
            onExit: (_) => hovered.value = false,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: () => onPick(colour),
              child: StateFade(
                on: picked,
                builder: (context, chosen, _) => StateFade(
                  on: hovered.value,
                  builder: (context, hover, _) =>
                      _circle(palette, ring: math.max(chosen, .4 * hover)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  /// Its circle, ringed at [ring] of its colour, with its mark when held.
  Widget _circle(Palette palette, {required double ring}) => SizedBox.square(
    dimension: size,
    child: Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned.fill(
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: colour,
              shape: BoxShape.circle,
              border: Border.all(color: const Color(0x1F000000)),
              boxShadow: [
                BoxShadow(
                  color: colour.withValues(alpha: ring),
                  spreadRadius: 4,
                ),
                BoxShadow(
                  color: palette.surface.withValues(alpha: ring > 0 ? 1 : 0),
                  spreadRadius: 2,
                ),
              ],
            ),
          ),
        ),
        if (held)
          // The ring at its foot (`.swc.held::after`).
          Positioned(
            right: -3,
            bottom: -3,
            width: 9,
            height: 9,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: palette.surface,
                shape: BoxShape.circle,
                border: Border.all(color: palette.ink3, width: 2),
              ),
            ),
          ),
      ],
    ),
  );
}

/// The last swatch, which takes any colour (`.swc.cust`): every hue around
/// it. A click opens a colour's area and its hue over a `#rrggbb` field,
/// the library's (flutter_colorpicker). A drag in them tries the colour as
/// resting on a swatch does, letting go picks it, and so does a colour
/// typed whole. Ringed in the colour it took while that is the pick.
class AnyColour extends StatelessWidget {
  const AnyColour({
    super.key,
    required this.picked,
    required this.onTry,
    required this.onPick,
  });

  /// The colour it took, while it is the one picked; null otherwise.
  final Color? picked;
  final ValueChanged<Color?> onTry;
  final ValueChanged<Color> onPick;

  /// The hues around it, as the page's conic gradient goes.
  static const _hues = [
    Color(0xFFE05555),
    Color(0xFFE0B040),
    Color(0xFF6BBF59),
    Color(0xFF3FB6C8),
    Color(0xFF4F6BD8),
    Color(0xFFB055C8),
    Color(0xFFE05555),
  ];

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final picked = this.picked;
    return Popover(
      anchor: (context, toggle) => TouchTarget(
        child: Semantics(
          button: true,
          selected: picked != null,
          label: 'Any colour',
          onTap: toggle,
          excludeSemantics: true,
          child: Tip(
            tip: 'Any colour',
            onPhone: true,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => onTry(null),
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: toggle,
                child: StateFade(
                  on: picked != null,
                  builder: (context, ring, _) => SizedBox.square(
                    dimension: Swatch.size,
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const SweepGradient(
                          colors: _hues,
                          transform: GradientRotation(-math.pi / 2),
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: (picked ?? palette.surface).withValues(
                              alpha: ring,
                            ),
                            spreadRadius: 4,
                          ),
                          BoxShadow(
                            color: palette.surface.withValues(
                              alpha: ring > 0 ? 1 : 0,
                            ),
                            spreadRadius: 2,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
      panel: (context, close) => AnyColourPanel(
        colour: picked ?? AvatarPalettes.swatches.first.colour,
        onTry: onTry,
        onPick: onPick,
      ),
    );
  }
}

/// What the swatch of any colour opens: flutter_colorpicker's area of a
/// hue's saturations and values, its hue slider under it, and the colour's
/// `#rrggbb`, which takes one typed whole.
class AnyColourPanel extends HookWidget {
  const AnyColourPanel({
    super.key,
    required this.colour,
    required this.onTry,
    required this.onPick,
  });

  /// The colour it opens on.
  final Color colour;
  final ValueChanged<Color?> onTry;
  final ValueChanged<Color> onPick;

  /// How wide it is, and how tall its area.
  static const width = 232.0;
  static const _area = 140.0;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final shown = useState(HSVColor.fromColor(colour));
    final field = useTextEditingController(text: hexOfColour(colour));
    void tried(HSVColor hsv) {
      shown.value = hsv;
      final colour = hsv.toColor();
      field.text = hexOfColour(colour);
      onTry(colour);
    }

    // Letting go of the area or the slider picks what it stands on.
    void letGo(PointerUpEvent _) => onPick(shown.value.toColor());
    return PopPanel(
      width: width,
      children: [
        Listener(
          onPointerUp: letGo,
          // A box inside its panel, 12 in from its side: the panel's
          // corner less that (look.md, *Corners*).
          child: ClipRRect(
            borderRadius: BorderRadius.circular(Radii.inside(Radii.float, 12)),
            child: SizedBox(
              height: _area,
              child: ColorPickerArea(
                shown.value,
                tried,
                PaletteType.hsvWithHue,
              ),
            ),
          ),
        ),
        Listener(
          onPointerUp: letGo,
          child: SizedBox(
            height: 28,
            child: ColorPickerSlider(TrackType.hue, shown.value, tried),
          ),
        ),
        Container(
          height: 28,
          padding: const EdgeInsets.symmetric(horizontal: 8),
          alignment: Alignment.centerLeft,
          decoration: BoxDecoration(
            color: palette.well,
            borderRadius: BorderRadius.circular(Radii.control(28)),
          ),
          foregroundDecoration: BoxDecoration(
            borderRadius: BorderRadius.circular(Radii.control(28)),
            border: Border.all(color: palette.line),
          ),
          child: Material(
            type: MaterialType.transparency,
            child: FieldDrag(
              child: TextField(
                controller: field,
                selectionWidthStyle: BoxWidthStyle.tight,
                contextMenuBuilder: fieldMenu,
                maxLines: 1,
                inputFormatters: [
                  FilteringTextInputFormatter.allow(RegExp(r'[#0-9a-fA-F]')),
                  LengthLimitingTextInputFormatter(7),
                ],
                onChanged: (typed) {
                  final colour = colourOfHex(
                    typed.startsWith('#') ? typed : '#$typed',
                  );
                  if (colour == null) return;
                  shown.value = HSVColor.fromColor(colour);
                  onPick(colour);
                },
                cursorColor: palette.ink,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: FontSizes.s,
                  letterSpacing: 0,
                  height: 1.2,
                  color: palette.ink,
                ),
                decoration: const InputDecoration(
                  isCollapsed: true,
                  contentPadding: EdgeInsets.zero,
                  border: InputBorder.none,
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}

/// A project's dot in its Overview's head (`.ov-h .big`): its main colour,
/// [size] across, ringed in the raised hover. A click, or a touch, opens
/// its colour (`.pop.cl`): the swatches, its own first and picked, a line
/// after it. Resting on one tries it on every avatar of its agents, in the
/// rail and in its chats, each keeping its face; a click picks it, which
/// stays tried while it shows, and its own takes it back. Leaving it, in
/// any way, with another picked keeps that one, for every device; there
/// are no buttons. On the phone, it is the phone's sheet, a touch picking.
/// Colour… in the project's menu opens it as a click does
/// ([projectColourAskProvider]), once it shows.
class ProjectColourDot extends HookConsumerWidget {
  const ProjectColourDot({super.key, required this.project, this.size = 14});

  final Project project;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    // As the projects have it now, a colour tried on it too.
    final project =
        ref.watch(
          projectsProvider.select(
            (projects) => projects.value
                ?.where((each) => each.id == this.project.id)
                .firstOrNull,
          ),
        ) ??
        this.project;
    // Its own colour as it opened, not as a try draws it, and the pick.
    final own = useState<Color?>(null);
    final picked = useState<Color?>(null);
    final tries = ref.read(triedPaletteProvider.notifier);
    final current = AvatarPalettes.dotOf(project.palette);
    // Each time its colour opens, the try it makes is that opening's: a
    // save that ends after it was opened again ends only its own.
    final opening = useRef<Object?>(null);
    // Colour… in its menu opens it once it shows, as a click does.
    final asked = ref.watch(
      projectColourAskProvider.select((ask) => ask == this.project.id),
    );
    final opens = useState(0);
    useEffect(() {
      if (!asked) return null;
      final id = this.project.id;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!context.mounted) return;
        ref.read(projectColourAskProvider.notifier).taken(id);
        opens.value++;
      });
      return null;
    }, [asked]);
    // Gone while its colour is open, as its Overview gives way to another
    // project's, it ends the try, after the frame that takes it away.
    useEffect(() {
      final id = this.project.id;
      return () {
        if (opening.value case final by?) {
          Future.microtask(() => tries.end(id, by: by));
        }
      };
    }, [this.project.id]);
    void tryOn(Color? colour) {
      final shown = colour ?? picked.value;
      final mine = own.value;
      final by = opening.value;
      if (by == null) return;
      if (shown == null || mine == null || shown == mine) {
        tries.end(project.id, by: by);
        return;
      }
      tries.tryOn(project.id, ProjectPalette.of(shown), by: by);
    }

    return Popover(
      openOn: opens.value == 0 ? null : opens.value,
      onOpen: (open) {
        if (open) {
          opening.value = Object();
          own.value = current;
          picked.value = current;
          return;
        }
        final by = opening.value;
        final mine = own.value;
        final kept = picked.value;
        opening.value = null;
        own.value = null;
        picked.value = null;
        if (by == null) return;
        if (mine == null || kept == null || kept == mine) {
          tries.end(project.id, by: by);
          return;
        }
        // The try holds until the projects draw the colour kept, or it didn't
        // go, which the toast says.
        unawaited(
          ref
              .read(pcPressProvider)
              .goes(
                (backend) => backend.setProjectColour(project.id, kept),
                "while keeping a project's colour",
                of: project.name,
              )
              .whenComplete(() => tries.end(project.id, by: by)),
        );
      },
      anchor: (context, toggle) => TouchTarget(
        child: Semantics(
          button: true,
          label: "${project.name}'s colour",
          onTap: toggle,
          excludeSemantics: true,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              behavior: HitTestBehavior.opaque,
              onTap: toggle,
              child: Container(
                width: size,
                height: size,
                margin: const EdgeInsets.all(4),
                decoration: BoxDecoration(
                  color: current,
                  shape: BoxShape.circle,
                  boxShadow: [
                    BoxShadow(color: palette.hoverRaised, spreadRadius: 4),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      panel: (context, close) => _ColourPanel(
        project: project,
        own: own.value ?? current,
        picked: picked.value ?? current,
        onTry: tryOn,
        onPick: (colour) {
          picked.value = colour;
          tryOn(null);
        },
      ),
    );
  }
}

/// A project's colour (`.pop.cl`): its name's colour, then the swatches,
/// [own] first, [picked] ringed.
class _ColourPanel extends ConsumerWidget {
  const _ColourPanel({
    required this.project,
    required this.own,
    required this.picked,
    required this.onTry,
    required this.onPick,
  });

  final Project project;
  final Color own;
  final Color picked;
  final ValueChanged<Color?> onTry;
  final ValueChanged<Color> onPick;

  /// How wide it is, as drawn.
  static const width = 446.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    return PopPanel(
      width: width,
      children: [
        RouteTitle(
          child: Text(
            "${project.name}'s colour",
            style: const TextStyle(
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
        Swatches(
          current: own,
          picked: picked,
          held: heldColours(projects, except: project.id),
          onTry: onTry,
          onPick: onPick,
        ),
      ],
    );
  }
}
