import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../phone/app_bar.dart' show HeadTitleGap;
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/as_it_stood.dart';
import '../widgets/glyph.dart';
import '../widgets/head_link.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/width_builder.dart';

// The repository a project reads on GitHub (S673, A471; github.md, *Which
// repository a project reads*; design page 115): named in its PRs' head,
// after the project, and in its Issues' (A493), and a door to your fork and
// its source once its folder holds both. A pick in either is the project's.

/// Project [ProjectId]'s two repositories' counts of open pull requests,
/// read from GitHub as the door's menu opens, and again at each opening:
/// none kept once it closes.
final openPullsProvider = FutureProvider.autoDispose
    .family<List<RepositoryPulls>, ProjectId>(
      (ref, project) => ref.watch(backendProvider).openPulls(project),
    );

/// What comes after a view's name in [project]'s PRs' head (page 115's
/// head): the project's name, then the repository it reads, in [style]. A
/// project with one repository on GitHub reads it as plain words; one
/// whose folder holds your fork and its source ([Project.gitHubFork])
/// names the one it reads as a door to the two ([RepositoryDoor]). Short
/// of room, the repository's name ends in … first, down to a few letters,
/// then the project's as far, then the project's goes, the door standing
/// alone with its ⌄; where even the door can't, they are plain words again,
/// which end in …. With [named] false, as in the desktop's Issues' head
/// (page 106's), the repository stands alone, its project's name only where
/// it has none.
class ProjectRepository extends StatelessWidget {
  const ProjectRepository({
    super.key,
    required this.project,
    required this.style,
    this.named = true,
  });

  final Project project;
  final TextStyle style;

  /// Whether its project's name stands before it.
  final bool named;

  /// Its words, as plain words would read them: `harbor ·
  /// harbor-dev/harbor`, or `harbor-dev/harbor` when not [named].
  static String wordsOf(Project project, {bool named = true}) => named
      ? [project.name, ?project.gitHub].join(' · ')
      : project.gitHub ?? project.name;

  /// How much wider than [wordsOf] it stands whole: a door's room before
  /// its name, and its ⌄ and the room before that; none for plain words.
  static double moreThanWords(Project project) =>
      project.gitHubFork == null || project.gitHub == null
      ? 0
      : RepositoryDoor.lead + RepositoryDoor.chevronRoom;

  @override
  Widget build(BuildContext context) {
    final repository = project.gitHub;
    Widget words(String text) => Text(
      text,
      maxLines: 1,
      softWrap: false,
      overflow: TextOverflow.ellipsis,
      style: style,
    );
    if (project.gitHubFork == null || repository == null) {
      return words(wordsOf(project, named: named));
    }
    // Words may run into the gap before the phone's next control; the door,
    // which a tap wouldn't reach there, stays out of it.
    final gap = HeadTitleGap.of(context);
    return WidthBuilder(
      builder: (context, room) {
        final width = room - gap;
        if (width < RepositoryDoor.least) {
          return words(wordsOf(project, named: named));
        }
        final door = Padding(
          padding: EdgeInsetsDirectional.only(end: gap),
          child: RepositoryDoor(
            project: project.id,
            repository: repository,
            style: style,
          ),
        );
        // What the door at its least leaves the project's name.
        final left = width - RepositoryDoor.lead - RepositoryDoor.least;
        if (!named || left < RepositoryDoor.leastName) return door;
        return Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: left),
              child: words('${project.name} · '),
            ),
            // Its ground, reaching past its name, starts after the ·, never
            // over it (page 115's `.rpo`, its name 5 px in from plain
            // words').
            const SizedBox(width: RepositoryDoor.lead),
            Flexible(child: door),
          ],
        );
      },
    );
  }
}

/// The name of [repository], the one project [project] reads of its two,
/// as a door (page 115's `.rpo`): its name, then ⌄, on the raised hover's
/// ground as the pointer rests on it and while its menu is open. A click
/// opens the two ([RepositoryMenu]), under it on the desktop, in a sheet on
/// the phone, where it takes a control's touch ([TouchTarget]); Esc or a
/// click outside closes it, as the app's other menus.
class RepositoryDoor extends HookWidget {
  const RepositoryDoor({
    super.key,
    required this.project,
    required this.repository,
    required this.style,
  });

  final ProjectId project;
  final String repository;
  final TextStyle style;

  /// How far after where plain words would start its name starts, so that
  /// its ground, reaching past its name, stands clear of the words before
  /// it.
  static const lead = 5.0;

  /// Its ⌄'s size.
  static const _chevron = 11.0;

  /// The room between its name and its ⌄.
  static const _gap = 4.0;

  /// How much wider it stands than its name.
  static const chevronRoom = _gap + _chevron;

  /// How narrow a name here goes: a few letters and their ….
  static const leastName = 32.0;

  /// How narrow it goes: its name at its least, and its ⌄.
  static const least = leastName + chevronRoom;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final open = useState(false);
    return Popover(
      onOpen: (opened) => open.value = opened,
      anchor: (context, toggle) => TouchTarget(
        // The link in it is a screen reader's by itself.
        apart: false,
        child: HeadLink(
          label: '$repository, the repository it reads',
          open: open.value,
          onPressed: toggle,
          child: Row(
            mainAxisSize: MainAxisSize.min,
            spacing: _gap,
            children: [
              Flexible(
                child: Text(
                  repository,
                  maxLines: 1,
                  softWrap: false,
                  overflow: TextOverflow.ellipsis,
                  style: style.copyWith(color: palette.ink2),
                ),
              ),
              Glyph(Glyphs.chevronDown, size: _chevron, color: palette.ink3),
            ],
          ),
        ),
      ),
      panel: (context, close) => RepositoryMenu(project: project, close: close),
    );
  }
}

/// The door's menu (page 115's `.rpm`; page 116's sheet): the source of
/// your fork, then your fork, each with what it is, gh's default in this
/// folder on the one gh reads, and how many pull requests it has open,
/// which fade in as they come; the one the project reads checked. A click
/// on the other reads it, for every device: its lanes wait as the view's
/// do while they're read. It reads the project as it changes, so that a
/// pick made on another device moves its check while it's open.
class RepositoryMenu extends HookConsumerWidget {
  const RepositoryMenu({super.key, required this.project, required this.close});

  final ProjectId project;
  final VoidCallback close;

  /// How wide it is on the desktop.
  static const width = 372.0;

  /// What [repository] is of [fork]'s two, as its row says under its name.
  static String whatOf(GitHubFork fork, String repository) => [
    repository == fork.source ? 'The source of your fork' : 'Your fork',
    if (repository == fork.ghDefault) "The GitHub CLI's default in this folder",
  ].join(' · ');

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final listed = ref.watch(
      projectsProvider.select(
        (projects) =>
            projects.value?.where((each) => each.id == project).firstOrNull,
      ),
    );
    final its = useAsItStood(listed, leaving: listed?.gitHubFork == null);
    final counts = {
      for (final each
          in ref.watch(openPullsProvider(project)).value ?? const [])
        each.repository: each.open,
    };
    final fork = its?.gitHubFork;
    if (its == null || fork == null) return const SizedBox.shrink();
    return MenuPanel(
      width: width,
      children: [
        for (final repository in fork.both)
          MenuItem(
            label: repository,
            detail: whatOf(fork, repository),
            chosen: repository == its.gitHub,
            trailing: _OpenCount(open: counts[repository]),
            onTap: () {
              close();
              if (repository == its.gitHub) return;
              ref
                  .read(backendProvider)
                  .pickGitHub(project, repository)
                  .ignore();
            },
          ),
      ],
    );
  }
}

/// How many pull requests a repository has open, at its row's end (page
/// 115's `.rpi .n`): "74 open", fading in as it comes; nothing while it's
/// on its way or GitHub can't say.
class _OpenCount extends HookWidget {
  const _OpenCount({required this.open});

  final int? open;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    // The last count it had, which stays as it fades out.
    final last = useRef<int?>(null);
    if (open case final open?) last.value = open;
    final shown = last.value;
    return Padding(
      padding: const EdgeInsets.only(left: 12),
      child: ShownFade(
        shown: open != null,
        child: Text(
          shown == null ? '' : '$shown open',
          maxLines: 1,
          softWrap: false,
          style: TextStyle(
            fontSize: Popover.inSheet(context) ? FontSizes.s : FontSizes.xs,
            color: palette.ink3,
            fontFeatures: const [FontFeature.tabularFigures()],
          ),
        ),
      ),
    );
  }
}
