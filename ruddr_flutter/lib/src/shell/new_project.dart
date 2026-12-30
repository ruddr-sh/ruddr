import 'dart:async';
import 'dart:math' as math;
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/project.dart';
import '../theme/form_factor.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/floating.dart' show RouteTitle;
import '../widgets/labeled_field.dart';
import '../widgets/own_menu.dart';
import '../widgets/tip.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/cross_fade.dart';
import '../widgets/buttons.dart';
import '../widgets/fold.dart';
import '../widgets/glide_size.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import 'folder_path.dart';
import 'on_its_way.dart' show ViewFailed, WaitFace, useOnItsWay;
import 'time.dart' show clockProvider;
import 'out_of_reach.dart';
import 'new_team.dart' show steadySeed;
import 'project_colour.dart';
import 'project_view.dart' show homeShortened;
import 'rail_state.dart';
import 'sent_once.dart' show sendOnce;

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
    this.path = const FolderPath(),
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

  /// Whether the field is a path you type (Another folder…), and that path
  /// as it stands in it.
  final bool typing;
  final FolderPath path;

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
  /// type, the row ↑ or ↓ moved to, else the path as typed, never a folder
  /// it only begins (L697).
  String? get chosen => typing ? path.chosen : folder?.folder;

  /// The name it takes: the one you gave it, else its folder's.
  String get folderName => switch (chosen) {
    final path? => FolderPath.nameOf(path),
    null => '',
  };

  /// The colour its faces are drawn in: the one tried, else the pick.
  Color get shown => hovered ?? colour;

  /// The six faces' seeds, new with each draw.
  List<String> get faces => [
    for (var face = 0; face < 6; face++) steadySeed('new project $draw $face'),
  ];

  /// What a copyWith leaves as it is.
  static const _same = Object();

  NewProject copyWith({
    Object? folders = _same,
    Object? failure = _same,
    DateTime? askedAt,
    Object? folder = _same,
    bool? typing,
    FolderPath? path,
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
    path: path ?? this.path,
    name: identical(name, _same) ? this.name : name as String?,
    colour: colour ?? this.colour,
    hovered: identical(hovered, _same) ? this.hovered : hovered as Color?,
    draw: draw ?? this.draw,
    creating: creating ?? this.creating,
    refusal: identical(refusal, _same) ? this.refusal : refusal as String?,
    noFolder: noFolder ?? this.noFolder,
  );
}

/// New project's sheet, from its opening until its close has ended; null
/// while it isn't open.
final newProjectProvider = NotifierProvider<NewProjectNotifier, NewProject?>(
  NewProjectNotifier.new,
);

/// What a reading of New project's is for: the folders it offers, or the
/// project Create makes.
enum _NewProjectRead { folders, create }

class NewProjectNotifier extends Notifier<NewProject?> {
  /// Its reads (SPEC §12.5), each the newest asked of its kind, for the
  /// sheet still open as it was asked: the folders to offer, and the project
  /// Create makes. An answer for one before lands nowhere.
  final _reads = KeyedReads<_NewProjectRead>();

  /// Those of the path typed, while it's still the one typed and no folder
  /// was chosen since.
  late final _path = FolderPathReads(
    backend: () => ref.read(backendProvider),
    path: () => ref.mounted && (state?.typing ?? false) ? state!.path : null,
    takes: (path) => state = state?.copyWith(path: path),
  );

  @override
  NewProject? build() => null;

  /// Opens it: its folder the list's first as the list comes, or a path to
  /// type when there is none; its colour the first swatch no project
  /// holds; six faces in it.
  void open() {
    final projects = ref.read(projectsProvider).value ?? const <Project>[];
    _dropReads();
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
    _path.drop();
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
    path: const FolderPath(),
    refusal: null,
    noFolder: false,
  );

  /// Takes [written] as the path, and asks for the folders that complete it
  /// ([FolderPathReads.type]); every answer asked for before lands nowhere.
  void type(String written) {
    state = state?.copyWith(refusal: null, noFolder: false);
    _path.type(written);
  }

  /// Moves the highlight [by] a row, ↑ and ↓ ([FolderPath.movedBy]).
  void move(int by) {
    final now = state;
    if (now == null) return;
    state = now.copyWith(path: now.path.movedBy(by));
  }

  /// Tab: writes the row it completes with ([FolderPath.tabbed]), a `/`
  /// after it so that its own folders complete next.
  void complete() {
    if (state?.path.completed case final path?) type(path);
  }

  /// Enter: chooses the row highlighted, or the path as typed while none
  /// is.
  void enter() => _chooseRow(state?.path.entered);

  /// A click or a touch on the row [at] under the path chooses its folder.
  void chooseOffered(int at) => _chooseRow(state?.path.rowAt(at));

  /// The one to be made needs no Create to find it missing first, so the
  /// sheet offers to make it at once.
  void _chooseRow(FolderRow? row) {
    if (row == null) return;
    final (:folder, :made) = row;
    choose(ProjectFolder(name: FolderPath.nameOf(folder), folder: folder));
    if (made) state = state?.copyWith(noFolder: true);
  }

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
  /// same. An answer lost on the way, as to a dropped connection, goes
  /// again, Create still creating, until the server answers (A338): it
  /// answers the project of a folder it holds already, so it makes one.
  Future<Project?> create() async {
    final now = state;
    final folder = now?.chosen;
    if (now == null || folder == null || now.creating) return null;
    final asked = _reads.begin(_NewProjectRead.create);
    bool asking() => ref.mounted && asked.lands && state != null;
    state = now.copyWith(creating: true, refusal: null);
    final backend = ref.read(backendProvider);
    try {
      final name = now.name?.trim() ?? '';
      final project = await sendOnce(
        backend.reach,
        () => backend.makeProject(
          folder,
          name: name.isEmpty ? now.folderName : name,
          colour: now.colour,
          makeFolder: now.noFolder,
        ),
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
    }
  }

  /// Leaves it, as its sheet closes: what it asked for and is still on its
  /// way lands nowhere, and what it shows stays as its sheet goes away
  /// whole, until it has gone ([gone]; A241, round 4).
  void leave() => _dropReads();

  void _dropReads() {
    _reads.dropAll();
    _path.drop();
  }

  /// Its sheet has gone, its close ended: it goes with it.
  void gone() {
    _dropReads();
    state = null;
  }
}

/// New project's sheet (design page 17's round 2, `.sheet.np`): its
/// folder, its name, its colour and six faces in it, then the line that
/// says the colour can change later, Cancel and Create the project, which
/// puts the project at the rail's foot, open on its Overview. Projects' +
/// opens it, growing from it ([RailPlus]).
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
    final says = Text(
      refusal ??
          (shown.noFolder
              ? 'No folder at ${shown.chosen} yet'
              : 'The colour of the project is used by its avatars and can be '
                    'changed later.'),
      style: TextStyle(
        fontSize: FontSizes.xs,
        height: 1.4,
        color: refusal == null ? palette.ink3 : palette.negative,
      ),
    );
    final cancel = Button(
      label: 'Cancel',
      look: ButtonLook.ghost,
      onPressed: close,
    );
    final start = Button(
      label: shown.noFolder
          ? 'Create the folder and project'
          : 'Create the project',
      look: ButtonLook.ink,
      onPressed: shown.chosen == null || shown.creating ? null : create,
    );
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
              RouteTitle(
                child: Text(
                  'New project',
                  style: TextStyle(
                    fontSize: FontSizes.l,
                    fontWeight: FontWeight.w600,
                    height: Fonts.height,
                    color: palette.ink,
                  ),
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
                    textField: shown.typing,
                    child: shown.typing
                        ? FolderPathField(
                            path: shown.path,
                            onType: notifier.type,
                            onMove: notifier.move,
                            onTab: notifier.complete,
                            onEnter: notifier.enter,
                            onChosen: notifier.chooseOffered,
                            onEscape: shown.folder == null
                                ? null
                                : notifier.back,
                          )
                        : _FolderField(shown: shown),
                  ),
                  _Field(
                    label: 'Name',
                    textField: true,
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
                      builder: (context, room) => CrossFade(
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
            // With the phone's text larger, its words over its buttons,
            // which leave them too little beside them (A496).
            child: TextSize.larger(context)
                ? Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 12,
                    children: [
                      says,
                      FootButtons(children: [cancel, start]),
                    ],
                  )
                : Row(
                    spacing: 8,
                    children: [
                      Expanded(
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ConstrainedBox(
                            constraints: const BoxConstraints(maxWidth: 260),
                            child: says,
                          ),
                        ),
                      ),
                      cancel,
                      start,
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
  const _Field({
    required this.label,
    this.textField = false,
    required this.child,
  });

  final String label;
  final bool textField;
  final Widget child;

  /// How wide the labels' column is, and how much of it the longest takes
  /// at 100 %, which grows with the phone's text (A496).
  static const _column = 70.0;
  static const _longest = 46.0;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 12,
      children: [
        SizedBox(
          width: math.max(
            _column,
            _longest * TextSize.times(context, FontSizes.s),
          ),
          child: Padding(
            padding: const EdgeInsets.only(top: 8),
            child: ExcludeSemantics(
              excluding: textField,
              child: Text(
                label,
                style: TextStyle(
                  fontSize: FontSizes.s,
                  color: Palette.of(context).ink3,
                ),
              ),
            ),
          ),
        ),
        Expanded(
          child: textField ? LabeledField(label: label, child: child) : child,
        ),
      ],
    );
  }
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
                    decoration: ControlDecoration(
                      border: Border.all(
                        color: Color.lerp(palette.line2, palette.accent, t)!,
                        width: 1 + .5 * t,
                      ),
                    ),
                    child: Row(
                      spacing: 10,
                      children: [
                        CrossFade(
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
                            child: CrossFade(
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
              CrossFade(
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
    final tall = TextSize.box(context, 32, height: 1.2);
    return Container(
      height: tall,
      padding: const EdgeInsets.symmetric(horizontal: 10),
      alignment: Alignment.centerLeft,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(Radii.control(tall)),
        border: Border.all(color: palette.line2),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: TextField(
          controller: field,
          selectionWidthStyle: BoxWidthStyle.tight,
          contextMenuBuilder: fieldMenu,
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
