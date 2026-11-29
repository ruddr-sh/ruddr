import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/tokens.dart';
import '../widgets/tip.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import 'on_its_way.dart' show ViewFailed, WaitFace, useOnItsWay;
import 'time.dart' show clockProvider;
import 'out_of_reach.dart';
import 'new_team.dart' show steadySeed;
import 'project_colour.dart';
import 'project_view.dart' show homeShortened;
import 'rail_state.dart';

// New project (agents.md, *A project of your own*; design page 17's round
// 2): a folder of yours made a project before any agent runs there, with
// its name and the colour its agents' avatars are drawn in.

/// What New project shows while its sheet is open.
@immutable
class NewProject {
  const NewProject({
    required this.colour,
    required this.draw,
    this.folders,
    this.failure,
    this.askedAt,
    this.folder,
    this.typing = false,
    this.typed = '',
    this.completions = const [],
    this.highlighted = 0,
    this.name,
    this.hovered,
    this.creating = false,
    this.refusal,
    this.noFolder = false,
  });

  /// The repositories on this machine with no project yet, as the server
  /// lists them: null while they're on their way, and none once it
  /// couldn't look for them, [failure].
  final List<ProjectFolder>? folders;

  /// Why the server couldn't list them, while it couldn't; null while they
  /// come or came.
  final Object? failure;

  /// When they were asked for, as it opened or looked again, from which
  /// their wait holds ([useOnItsWay]); null for none asked.
  final DateTime? askedAt;

  /// Whether they're on their way, which the folder's field and its list
  /// say once it has held a while ([unlistedOf]).
  bool get looking => folders == null;

  /// What the folder's field and its list say where the repositories will
  /// stand while there are none to choose (agents.md, *While they're on
  /// their way*; loading.md): that they're on their way, once they've been
  /// on it a while, [long] ([useOnItsWay]), or that the server couldn't
  /// look for them; null otherwise.
  String? unlistedOf({required bool long}) => switch ((folders, failure)) {
    (_, _?) => "Couldn't look for your repositories",
    (null, _) when long => 'Looking for your repositories…',
    _ => null,
  };

  /// The folder chosen, the list's first as it comes; null for none yet.
  final ProjectFolder? folder;

  /// Whether the field is a path you type (Another folder…), and what you
  /// typed in it, the folders under it that complete it, and the one of
  /// them ↑ and ↓ move to, the first as they come.
  final bool typing;
  final String typed;
  final List<String> completions;
  final int highlighted;

  /// The name you gave it; null while it takes its folder's.
  final String? name;

  /// The colour picked, and the one tried as you rest on its swatch.
  final Color colour;
  final Color? hovered;

  /// How many times six faces were drawn, which a pick adds to.
  final int draw;

  /// Whether Create the project is on its way, and what the server said
  /// when it refused it.
  final bool creating;
  final String? refusal;

  /// Whether Create found no folder at the one [chosen] (L243): the sheet
  /// offers to make it, and Create, pressed again, confirms it. Choosing
  /// or typing another folder takes it back.
  final bool noFolder;

  /// The folder Create the project takes: the one chosen, or while you
  /// type, the folder highlighted, else the path as typed.
  String? get chosen => switch ((typing, folder)) {
    (true, _) => _trimmed(
      completions.isEmpty ? typed : completions[highlighted],
    ),
    (false, final folder?) => folder.folder,
    _ => null,
  };

  /// The name it takes: the one you gave it, else its folder's.
  String get folderName => switch (chosen) {
    final path? => _nameOf(path),
    null => '',
  };

  /// The colour its faces are drawn in: the one tried, else the pick.
  Color get shown => hovered ?? colour;

  /// The six faces' seeds, new with each draw.
  List<String> get faces => [
    for (var face = 0; face < 6; face++) steadySeed('new project $draw $face'),
  ];

  static String? _trimmed(String path) {
    final trimmed = path.trim().replaceFirst(RegExp(r'(?<=.)/+$'), '');
    return trimmed.isEmpty ? null : trimmed;
  }

  static String _nameOf(String path) =>
      path.substring(path.lastIndexOf('/') + 1);

  /// What a copyWith leaves as it is.
  static const _same = Object();

  NewProject copyWith({
    Object? folders = _same,
    Object? failure = _same,
    DateTime? askedAt,
    Object? folder = _same,
    bool? typing,
    String? typed,
    List<String>? completions,
    int? highlighted,
    Object? name = _same,
    Color? colour,
    Object? hovered = _same,
    int? draw,
    bool? creating,
    Object? refusal = _same,
    bool? noFolder,
  }) => NewProject(
    folders: identical(folders, _same)
        ? this.folders
        : folders as List<ProjectFolder>?,
    failure: identical(failure, _same) ? this.failure : failure,
    askedAt: askedAt ?? this.askedAt,
    folder: identical(folder, _same) ? this.folder : folder as ProjectFolder?,
    typing: typing ?? this.typing,
    typed: typed ?? this.typed,
    completions: completions ?? this.completions,
    highlighted: highlighted ?? this.highlighted,
    name: identical(name, _same) ? this.name : name as String?,
    colour: colour ?? this.colour,
    hovered: identical(hovered, _same) ? this.hovered : hovered as Color?,
    draw: draw ?? this.draw,
    creating: creating ?? this.creating,
    refusal: identical(refusal, _same) ? this.refusal : refusal as String?,
    noFolder: noFolder ?? this.noFolder,
  );
}

/// New project's sheet while it's open; null while it isn't.
final newProjectProvider = NotifierProvider<NewProjectNotifier, NewProject?>(
  NewProjectNotifier.new,
);

/// What a reading of New project's is for: the folders it offers, those
/// that complete the path typed, or the project Create makes.
enum _NewProjectRead { folders, completions, create }

class NewProjectNotifier extends Notifier<NewProject?> {
  /// Its reads (SPEC §12.5), each the newest asked of its kind, for the
  /// sheet still open as it was asked: the folders to offer; the folders
  /// that complete the path typed, while that path is still the one typed
  /// and no folder was chosen since; and the project Create makes. An
  /// answer for one before lands nowhere.
  late final _reads = KeyedReads<_NewProjectRead>(
    (read) => switch (read) {
      _NewProjectRead.completions => state?.typed,
      _NewProjectRead.folders || _NewProjectRead.create => null,
    },
  );

  @override
  NewProject? build() => null;

  /// Opens it: its folder the list's first as the list comes, or a path to
  /// type when there is none; its colour the first swatch no project
  /// holds; six faces in it.
  void open() {
    final projects = ref.read(projectsProvider).value ?? const <Project>[];
    _reads.dropAll();
    state = NewProject(
      colour: firstFreeSwatch(projects),
      draw: 0,
      askedAt: ref.read(clockProvider).now(),
    );
    unawaited(_readFolders());
  }

  /// Looks for the folders again, after the server couldn't.
  void lookAgain() {
    final now = state;
    if (now == null || now.failure == null) return;
    state = now.copyWith(
      folders: null,
      failure: null,
      askedAt: ref.read(clockProvider).now(),
    );
    unawaited(_readFolders());
  }

  /// Reads the folders to offer. One the server fails to list leaves none,
  /// the field saying so, and its list why, with Another folder… still in
  /// it.
  Future<void> _readFolders() async {
    final read = _reads.begin(_NewProjectRead.folders);
    final List<ProjectFolder> folders;
    try {
      folders = await ref.read(backendProvider).projectFolders();
    } catch (error) {
      final now = state;
      if (!ref.mounted || !read.lands || now == null) return;
      state = now.copyWith(folders: const <ProjectFolder>[], failure: error);
      return;
    }
    final now = state;
    if (!ref.mounted || !read.lands || now == null) return;
    state = now.folder != null || now.typing
        ? now.copyWith(folders: folders)
        : now.copyWith(
            folders: folders,
            folder: folders.firstOrNull,
            typing: folders.isEmpty,
          );
  }

  /// Chooses [folder] from the list. A completion still on its way lands
  /// nowhere.
  void choose(ProjectFolder folder) {
    _reads.drop(_NewProjectRead.completions);
    state = state?.copyWith(
      folder: folder,
      typing: false,
      refusal: null,
      noFolder: false,
    );
  }

  /// Another folder…: the field turns into a path you type.
  void another() => state = state?.copyWith(
    typing: true,
    typed: '',
    completions: const [],
    highlighted: 0,
    refusal: null,
    noFolder: false,
  );

  /// Takes [typed] as the path, and asks for the folders that complete it.
  /// Until they come, those listed for the path before that still complete
  /// this one stay, the one highlighted kept if it does; the others go,
  /// and every answer asked for before lands nowhere.
  void type(String typed) {
    final now = state;
    if (now == null) return;
    // The server completes with the folders right in the typed path's own
    // folder: those listed stay only while that folder is theirs.
    final still = [
      if (typed.isNotEmpty && _parentOf(typed) == _parentOf(now.typed))
        for (final path in now.completions)
          if (path.startsWith(typed)) path,
    ];
    final highlighted = now.completions.isEmpty
        ? -1
        : still.indexOf(now.completions[now.highlighted]);
    state = now.copyWith(
      typed: typed,
      completions: still,
      highlighted: math.max(0, highlighted),
      refusal: null,
      noFolder: false,
    );
    if (typed.isEmpty) return _reads.drop(_NewProjectRead.completions);
    unawaited(_complete(typed));
  }

  /// The folder [typed] names a folder in, as the server reads it: up to
  /// its last `/`, and `~` your home's.
  static String _parentOf(String typed) =>
      typed == '~' ? '~/' : typed.substring(0, typed.lastIndexOf('/') + 1);

  Future<void> _complete(String typed) async {
    final read = _reads.begin(_NewProjectRead.completions);
    var completions = const <String>[];
    try {
      completions = await ref.read(backendProvider).completeFolder(typed);
    } catch (_) {
      // None to offer.
    }
    final now = state;
    if (!ref.mounted || !read.lands || now == null || !now.typing) return;
    // The folder highlighted stays so, if it is still there.
    final highlighted = now.completions.isEmpty
        ? -1
        : completions.indexOf(now.completions[now.highlighted]);
    state = now.copyWith(
      completions: completions,
      highlighted: math.max(0, highlighted),
    );
  }

  /// Moves the highlight [by] folders, ↑ and ↓, round from either end.
  void move(int by) {
    final now = state;
    if (now == null || now.completions.isEmpty) return;
    final count = now.completions.length;
    state = now.copyWith(highlighted: (now.highlighted + by) % count);
  }

  /// Tab: the folder highlighted, with a `/` after it so that its own
  /// folders complete next; null with none.
  String? completed() {
    final now = state;
    if (now == null || now.completions.isEmpty) return null;
    final path = '${now.completions[now.highlighted]}/';
    type(path);
    return path;
  }

  /// Enter: chooses the folder highlighted, or the path as typed when none
  /// is.
  void enter() {
    if (state?.chosen case final path?) _choosePath(path);
  }

  /// A click or a touch on a folder that completes the path chooses it.
  void chooseCompletion(String path) {
    if (NewProject._trimmed(path) case final trimmed?) _choosePath(trimmed);
  }

  void _choosePath(String path) =>
      choose(ProjectFolder(name: NewProject._nameOf(path), folder: path));

  /// Escape while you type: back to the folder chosen before.
  void back() {
    final now = state;
    if (now == null || now.folder == null) return;
    state = now.copyWith(typing: false, refusal: null, noFolder: false);
  }

  /// Names it [name]; blank, it takes its folder's.
  void rename(String name) => state = state?.copyWith(name: name);

  /// Tries [colour] on its faces while you rest on its swatch; null as you
  /// leave the swatches.
  void tryColour(Color? colour) => state = state?.copyWith(hovered: colour);

  /// Picks [colour], drawing six new faces in it.
  void pick(Color colour) {
    final now = state;
    if (now == null) return;
    state = now.copyWith(colour: colour, hovered: null, draw: now.draw + 1);
  }

  /// Create the project: the server makes it, or answers the project that
  /// holds its folder already. A folder that isn't there is offered to be
  /// made ([NewProject.noFolder]), and made, then the project, as Create
  /// is pressed again (L243). Null when it refuses, its words kept for the
  /// sheet's foot, and null too once the sheet that asked has closed, for
  /// nothing to open: the project made comes at the rail's foot all the
  /// same. Anything else the server answers, as a dropped connection, lets
  /// Create be pressed again, the foot saying the server didn't take it,
  /// and comes on.
  Future<Project?> create() async {
    final now = state;
    final folder = now?.chosen;
    if (now == null || folder == null || now.creating) return null;
    final asked = _reads.begin(_NewProjectRead.create);
    bool asking() => ref.mounted && asked.lands && state != null;
    state = now.copyWith(creating: true, refusal: null);
    try {
      final name = now.name?.trim() ?? '';
      final project = await ref
          .read(backendProvider)
          .makeProject(
            folder,
            name: name.isEmpty ? now.folderName : name,
            colour: now.colour,
            makeFolder: now.noFolder,
          );
      return asking() ? project : null;
    } on NoFolder {
      if (asking()) state = state?.copyWith(creating: false, noFolder: true);
      return null;
    } on Refused catch (refused) {
      if (asking()) {
        state = state?.copyWith(creating: false, refusal: refused.reason);
      }
      return null;
    } catch (_) {
      if (asking()) {
        state = state?.copyWith(
          creating: false,
          refusal: "the server didn't take it",
        );
      }
      rethrow;
    }
  }

  /// Leaves it, as it closes: what it asked for and is still on its way
  /// lands nowhere.
  void leave() {
    _reads.dropAll();
    state = null;
  }
}

/// New project's sheet as + opens it, growing from it: [asked] opens it
/// each time it changes.
class NewProjectPopover extends ConsumerWidget {
  const NewProjectPopover({super.key, required this.asked});

  final int asked;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Popover(
    sheetWidth: NewProjectSheet.width,
    openOn: asked,
    onOpen: (open) {
      if (!open) ref.read(newProjectProvider.notifier).leave();
    },
    anchor: (context, toggle) => const SizedBox.shrink(),
    panel: (context, close) => NewProjectSheet(close: close),
  );
}

/// New project at the foot of the rail's projects (`.prj.nw`), after the
/// last, folding with them ([ProjectList]): a plus where a project's dot is, its words muted,
/// in ink on the raised hover. It opens the sheet, growing from it.
class NewProjectRow extends HookConsumerWidget {
  const NewProjectRow({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final sizes = Sizes.of(context);
    final hovered = useState(false);
    return Popover(
      sheetWidth: NewProjectSheet.width,
      onOpen: (open) {
        if (!open) ref.read(newProjectProvider.notifier).leave();
      },
      anchor: (context, toggle) {
        void opened() {
          ref.read(newProjectProvider.notifier).open();
          toggle();
        }

        return TouchTarget(
          child: Semantics(
            button: true,
            label: 'New project',
            onTap: opened,
            excludeSemantics: true,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              onEnter: (_) => hovered.value = true,
              onExit: (_) => hovered.value = false,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: opened,
                child: StateFade(
                  on: hovered.value,
                  builder: (context, t, _) => Container(
                    height: sizes.menuRow,
                    padding: sizes.projectRowPadding,
                    decoration: BoxDecoration(
                      color: palette.hoverRaised.withValues(
                        alpha: palette.hoverRaised.a * t,
                      ),
                      borderRadius: BorderRadius.circular(sizes.rowRadius),
                    ),
                    child: Row(
                      children: [
                        Glyph(Glyphs.plus, size: 8, color: palette.ink3),
                        SizedBox(width: sizes.projectRowSpacing),
                        Expanded(
                          child: Text(
                            'New project',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: sizes.rowName,
                              color: Color.lerp(palette.ink3, palette.ink, t),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        );
      },
      panel: (context, close) => NewProjectSheet(close: close),
    );
  }
}

/// New project's sheet (design page 17's round 2, `.sheet.np`): its
/// folder, its name, its colour and six faces in it, then the line that
/// says the colour can change later, Cancel and Create the project, which
/// puts the project at the rail's foot, open on its Overview, whose New
/// chat starts one in its folder.
class NewProjectSheet extends ConsumerWidget {
  const NewProjectSheet({super.key, required this.close});

  final VoidCallback close;

  /// How wide it is over the window, as drawn.
  static const width = 600.0;

  /// How many faces stand in its one row, [across] wide: as many of the
  /// six as fit, five at the most on the phone (the owner, 2026-11-15, L143:
  /// "my screen fits 5"), one at least.
  static int facesIn(double across, {required bool phone}) => math.max(
    1,
    math.min(phone ? 5 : 6, ((across + _faceGap) / (_face + _faceGap)).floor()),
  );

  /// A face's size, and the room between two.
  static const _face = 40.0;
  static const _faceGap = 10.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(newProjectProvider);
    if (shown == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    final notifier = ref.read(newProjectProvider.notifier);
    final projects = ref.watch(projectsProvider).value ?? const <Project>[];
    final phone = FormFactor.of(context) == FormFactor.phone;
    Future<void> create() async {
      final Project? project;
      try {
        project = await notifier.create();
      } catch (error, stack) {
        FlutterError.reportError(
          FlutterErrorDetails(
            exception: error,
            stack: stack,
            library: 'ruddr',
            context: ErrorDescription('while making a project'),
          ),
        );
        return;
      }
      // Closed meanwhile, it opens nothing.
      if (project == null || !context.mounted) return;
      close();
      ref.read(railProvider.notifier).openProject(project.id, overview: !phone);
    }

    final refusal = shown.refusal;
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 14,
        children: [
          Row(
            spacing: 10,
            children: [
              Glyph(Glyphs.folder, size: 16, color: palette.ink),
              Text(
                'New project',
                style: TextStyle(
                  fontSize: FontSizes.l,
                  fontWeight: FontWeight.w600,
                  height: Fonts.height,
                  color: palette.ink,
                ),
              ),
            ],
          ),
          // Its fields scroll between its head and its foot once the
          // window, or the room the keyboard leaves, has no more for them,
          // as New team's rows do, gliding on the wheel.
          Flexible(
            child: GlideScrollView(
              bars: BarsAt.both,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: 14,
                children: [
                  _Field(
                    label: 'Folder',
                    child: shown.typing
                        ? _PathField(shown: shown)
                        : _FolderField(shown: shown),
                  ),
                  _Field(
                    label: 'Name',
                    child: _NameField(shown: shown),
                  ),
                  _Field(
                    label: 'Colour',
                    child: Swatches(
                      picked: shown.colour,
                      held: heldColours(projects),
                      onTry: notifier.tryColour,
                      onPick: notifier.pick,
                    ),
                  ),
                  _Field(
                    label: 'Faces',
                    // New faces cross-fade in over the old with each pick,
                    // in one row, as many as fit ([facesIn]).
                    child: LayoutBuilder(
                      builder: (context, room) => _CrossFade(
                        alignment: Alignment.topLeft,
                        child: Row(
                          key: ValueKey(shown.draw),
                          spacing: _faceGap,
                          children: [
                            for (final seed in shown.faces.take(
                              facesIn(room.maxWidth, phone: phone),
                            ))
                              Avatar(
                                seed: seed,
                                colors: AvatarPalettes.familyOf(shown.shown),
                                size: _face,
                              ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Row(
              spacing: 8,
              children: [
                Expanded(
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 260),
                      child: Text(
                        refusal ??
                            (shown.noFolder
                                ? 'No folder at ${shown.chosen} yet'
                                : 'The colour of the project is used by its '
                                      'avatars and can be changed later.'),
                        style: TextStyle(
                          fontSize: FontSizes.xs,
                          height: 1.4,
                          color: refusal == null
                              ? palette.ink3
                              : palette.negative,
                        ),
                      ),
                    ),
                  ),
                ),
                Button(
                  label: 'Cancel',
                  look: ButtonLook.ghost,
                  onPressed: close,
                ),
                Button(
                  label: shown.noFolder
                      ? 'Create the folder and project'
                      : 'Create the project',
                  look: ButtonLook.ink,
                  onPressed: shown.chosen == null || shown.creating
                      ? null
                      : create,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

/// One of the sheet's fields (`.np .fld`): its label in a column of its
/// own, muted, then what it holds.
class _Field extends StatelessWidget {
  const _Field({required this.label, required this.child});

  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SizedBox(
          width: 70,
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(
              label,
              style: TextStyle(
                fontSize: FontSizes.s,
                color: Palette.of(context).ink3,
              ),
            ),
          ),
        ),
        Expanded(child: child),
      ],
    );
  }
}

/// [child], cross-fading in over the one before it as its key changes, as
/// a small change of state does (motion.md), both at [alignment].
class _CrossFade extends StatelessWidget {
  const _CrossFade({required this.alignment, required this.child});

  final Alignment alignment;
  final Widget child;

  @override
  Widget build(BuildContext context) => AnimatedSwitcher(
    duration: Motion.of(context).short,
    switchInCurve: Motion.curve,
    switchOutCurve: Motion.reverseCurve,
    layoutBuilder: (current, previous) =>
        Stack(alignment: alignment, children: [...previous, ?current]),
    child: child,
  );
}

/// The face on its way while New project's folders are ([WaitFace]), the
/// first of its own faces, [size] big (agents.md): working as a working
/// agent's avatar does, or under reduced motion standing still in its
/// ring; and still while the server can't be reached, as every face on
/// its way is (loading.md).
class _LookingFace extends ConsumerWidget {
  const _LookingFace({super.key, required this.shown, required this.size});

  final NewProject shown;
  final double size;

  @override
  Widget build(BuildContext context, WidgetRef ref) => WaitFace(
    seed: shown.faces.first,
    colors: AvatarPalettes.familyOf(shown.shown),
    size: size,
    working: !ref.watch(serverReachProvider.select((reach) => reach.lost)),
  );
}

/// The folder chosen (`.fsel`): its icon, its name over its path, and a
/// chevron, in a line that takes the accent while its list is open. A
/// click opens the others (`.fmenu`), each a name and a path, the chosen
/// one checked, Another folder… at their foot. While there are none to
/// choose, it says why, muted ([NewProject.unlisted]): once they've been
/// on their way half a second, one of the faces working where the folder's
/// icon will stand. As the first comes, it cross-fades in over them.
class _FolderField extends HookConsumerWidget {
  const _FolderField({required this.shown});

  final NewProject shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final open = useState(false);
    final folder = shown.folder;
    final long = useOnItsWay(
      folder == null && shown.looking ? true : null,
      held: switch (shown.askedAt) {
        final at? => ref.read(clockProvider).now().difference(at),
        null => Duration.zero,
      },
    );
    final unlisted = folder == null
        ? shown.unlistedOf(long: long != null)
        : null;
    final looking = long != null;
    final notifier = ref.read(newProjectProvider.notifier);
    return LayoutBuilder(
      builder: (context, room) => Popover(
        onOpen: (opened) => open.value = opened,
        anchor: (context, toggle) => TouchTarget(
          child: Semantics(
            button: true,
            expanded: open.value,
            label: 'Folder',
            value: folder?.name ?? unlisted,
            onTap: toggle,
            excludeSemantics: true,
            child: MouseRegion(
              cursor: SystemMouseCursors.click,
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onTap: toggle,
                child: StateFade(
                  on: open.value,
                  builder: (context, t, _) => Container(
                    constraints: const BoxConstraints(minHeight: 40),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(Radii.control),
                      border: Border.all(
                        color: Color.lerp(palette.line2, palette.accent, t)!,
                        width: 1 + .5 * t,
                      ),
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        _CrossFade(
                          alignment: Alignment.center,
                          child: looking
                              ? _LookingFace(
                                  key: const ValueKey('face'),
                                  shown: shown,
                                  size: 16,
                                )
                              : Glyph(
                                  key: const ValueKey('icon'),
                                  Glyphs.folder,
                                  size: 16,
                                  color: palette.ink3,
                                ),
                        ),
                        Expanded(
                          // A folder changes in place, as you choose
                          // another; the line glides to its two lines as
                          // the first comes over the words.
                          child: GlideSize(
                            child: _CrossFade(
                              alignment: Alignment.centerLeft,
                              child: switch ((folder, unlisted)) {
                                (final folder?, _) => _NameOverPath(
                                  key: const ValueKey('folder'),
                                  name: folder.name,
                                  path: homeShortened(folder.folder),
                                ),
                                (null, final words?) => Text(
                                  words,
                                  key: ValueKey(words),
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: TextStyle(
                                    fontSize: FontSizes.s,
                                    color: palette.ink3,
                                  ),
                                ),
                                (null, null) => const SizedBox.shrink(),
                              },
                            ),
                          ),
                        ),
                        Glyph(
                          Glyphs.chevronDown,
                          size: 14,
                          color: palette.ink3,
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
        panel: (context, close) => _FolderMenu(
          width: room.maxWidth,
          long: long != null,
          onChosen: (folder) {
            close();
            notifier.choose(folder);
          },
          onAnother: () {
            close();
            notifier.another();
          },
        ),
      ),
    );
  }
}

/// A folder's name over its path, in the mono type, muted.
class _NameOverPath extends StatelessWidget {
  const _NameOverPath({super.key, required this.name, required this.path});

  final String name;
  final String path;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 1,
      children: [
        Text(
          name,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
        ),
        Text(
          path,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: Fonts.mono,
            fontSize: FontSizes.xs,
            height: 1.3,
            color: palette.ink3,
          ),
        ),
      ],
    );
  }
}

/// The folders to choose from (`.fmenu`), as wide as the field: the
/// repositories with no project yet, the chosen one checked, then Another
/// folder…. It reads them itself, as they come. While there are none to
/// choose, a line above Another folder… says why, as the field does; as
/// they come, it folds away while their rows open in place (motion.md).
class _FolderMenu extends ConsumerWidget {
  const _FolderMenu({
    required this.width,
    required this.long,
    required this.onChosen,
    required this.onAnother,
  });

  final double width;

  /// Whether the folders have been on their way a while, as the field
  /// holds it ([useOnItsWay]).
  final bool long;
  final ValueChanged<ProjectFolder> onChosen;
  final VoidCallback onAnother;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(newProjectProvider);
    final folders = shown?.folders ?? const <ProjectFolder>[];
    final unlisted = shown?.unlistedOf(long: long);
    final failed = switch (shown?.failure) {
      final error? => ViewFailed.of(
        "Couldn't look for your repositories",
        error,
        again: ref.read(newProjectProvider.notifier).lookAgain,
      ),
      null => null,
    };
    Widget group(List<Widget> items) => Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [...items, const MenuDivider()],
    );
    return MenuPanel(
      width: width,
      children: [
        Fold(
          child: switch ((shown, unlisted)) {
            (final shown?, final words?) => group([
              _CrossFade(
                alignment: Alignment.centerLeft,
                child: switch (failed) {
                  // Why it couldn't, a click looking again unless trying
                  // again can't change it (loading.md).
                  ViewFailed(:final why, :final again?) => Tip(
                    key: ValueKey(words),
                    tip: 'Try again',
                    child: MenuItem(label: words, detail: why, onTap: again),
                  ),
                  ViewFailed(:final why) => MenuItem(
                    key: ValueKey(words),
                    label: words,
                    detail: why,
                  ),
                  null => MenuItem.line(
                    key: ValueKey(words),
                    label: words,
                    lead: long && shown.looking
                        ? (size) => _LookingFace(shown: shown, size: size)
                        : null,
                  ),
                },
              ),
            ]),
            _ => null,
          },
        ),
        Fold(
          child: folders.isEmpty
              ? null
              : group([
                  for (final folder in folders)
                    MenuItem(
                      place: true,
                      glyph: Glyphs.folder,
                      label: folder.name,
                      detail: homeShortened(folder.folder),
                      chosen: folder == shown?.folder,
                      onTap: () => onChosen(folder),
                    ),
                ]),
        ),
        MenuItem(
          glyph: Glyphs.plus,
          label: 'Another folder…',
          onTap: onAnother,
        ),
      ],
    );
  }
}

/// Another folder… (`.fpath`): a path you type, in the mono type in the
/// accent's line, `~` your home, the folders under it completing it in a
/// list under it as you type. ↑ and ↓ move through them, Tab writes the
/// one highlighted, Enter chooses it, or the path as typed when none is,
/// and Escape goes back to the folder chosen before.
class _PathField extends HookConsumerWidget {
  const _PathField({required this.shown});

  final NewProject shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final notifier = ref.read(newProjectProvider.notifier);
    final field = useTextEditingController(text: shown.typed);
    final focus = useFocusNode();
    void complete() {
      final path = notifier.completed();
      if (path == null) return;
      field.value = TextEditingValue(
        text: path,
        selection: TextSelection.collapsed(offset: path.length),
      );
    }

    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 6,
      children: [
        CallbackShortcuts(
          bindings: {
            const SingleActivator(LogicalKeyboardKey.arrowDown): () =>
                notifier.move(1),
            const SingleActivator(LogicalKeyboardKey.arrowUp): () =>
                notifier.move(-1),
            const SingleActivator(LogicalKeyboardKey.tab): complete,
            const SingleActivator(LogicalKeyboardKey.enter): notifier.enter,
            const SingleActivator(LogicalKeyboardKey.numpadEnter):
                notifier.enter,
            if (shown.folder != null)
              const SingleActivator(LogicalKeyboardKey.escape): notifier.back,
          },
          child: Container(
            height: 40,
            padding: const EdgeInsets.symmetric(horizontal: 10),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(Radii.control),
              border: Border.all(color: palette.accent, width: 1.5),
            ),
            child: Row(
              children: [
                Glyph(Glyphs.folder, size: 16, color: palette.ink3),
                const SizedBox(width: 10),
                Expanded(
                  child: Material(
                    type: MaterialType.transparency,
                    child: TextField(
                      controller: field,
                      focusNode: focus,
                      autofocus: true,
                      maxLines: 1,
                      onChanged: notifier.type,
                      onSubmitted: (_) => notifier.enter(),
                      cursorColor: palette.ink,
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: FontSizes.xs,
                        letterSpacing: 0,
                        height: 1.2,
                        color: palette.ink,
                      ),
                      decoration: InputDecoration(
                        isCollapsed: true,
                        contentPadding: EdgeInsets.zero,
                        border: InputBorder.none,
                        hintText: "A folder's path, ~ for your home",
                        hintStyle: TextStyle(
                          fontFamily: Fonts.ui,
                          fontSize: FontSizes.s,
                          color: palette.ink3,
                        ),
                        hintFadeDuration: Duration.zero,
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
        if (shown.completions.isNotEmpty)
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(
              color: palette.surface,
              borderRadius: BorderRadius.circular(Radii.control),
              border: Border.all(color: palette.line),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 1,
              children: [
                for (final (index, path) in shown.completions.indexed)
                  _Completion(
                    path: path,
                    highlighted: index == shown.highlighted,
                    onTap: () => notifier.chooseCompletion(path),
                  ),
              ],
            ),
          ),
      ],
    );
  }
}

/// A folder that completes the path (`.fcomp .fo`), in the mono type; the
/// one highlighted on the raised hover, Tab at its end, and kept in sight
/// as ↑ and ↓ move to it, as @'s list keeps its row.
class _Completion extends StatelessWidget {
  const _Completion({
    required this.path,
    required this.highlighted,
    required this.onTap,
  });

  final String path;
  final bool highlighted;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) =>
      KeptInSight(kept: highlighted, child: _row(context));

  Widget _row(BuildContext context) {
    final palette = Palette.of(context);
    return TouchTarget(
      child: Semantics(
        button: true,
        selected: highlighted,
        label: path,
        onTap: onTap,
        excludeSemantics: true,
        child: MouseRegion(
          cursor: SystemMouseCursors.click,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTap: onTap,
            child: Container(
              constraints: const BoxConstraints(minHeight: 28),
              padding: const EdgeInsets.symmetric(horizontal: 10),
              decoration: BoxDecoration(
                color: highlighted ? palette.hoverRaised : null,
                borderRadius: BorderRadius.circular(Radii.control),
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      path,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: FontSizes.xs,
                        height: 1.3,
                        color: palette.ink,
                      ),
                    ),
                  ),
                  if (highlighted)
                    Text(
                      'Tab',
                      style: TextStyle(
                        fontFamily: Fonts.mono,
                        fontSize: 10.5,
                        fontWeight: FontWeight.w500,
                        height: 1,
                        color: palette.ink3,
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Its name (`.inp2`): its folder's until you change it, and while you
/// type a path, the name of the folder it would take, muted.
class _NameField extends HookConsumerWidget {
  const _NameField({required this.shown});

  final NewProject shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final field = useTextEditingController();
    final named = shown.name != null;
    // Its folder's, while you haven't named it: none to show while you
    // type a path, which shows it muted.
    final folderName = shown.typing ? '' : shown.folderName;
    useEffect(() {
      if (!named && field.text != folderName) field.text = folderName;
      return null;
    }, [named, folderName]);
    return Container(
      height: 32,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control),
        border: Border.all(color: palette.line2),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: field,
          maxLines: 1,
          onChanged: ref.read(newProjectProvider.notifier).rename,
          cursorColor: palette.ink,
          style: TextStyle(
            fontSize: FontSizes.s,
            letterSpacing: 0,
            height: 1.2,
            color: palette.ink,
          ),
          decoration: InputDecoration(
            isCollapsed: true,
            contentPadding: EdgeInsets.zero,
            border: InputBorder.none,
            hintText: shown.folderName,
            hintStyle: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
            hintFadeDuration: Duration.zero,
          ),
        ),
      ),
    );
  }
}
