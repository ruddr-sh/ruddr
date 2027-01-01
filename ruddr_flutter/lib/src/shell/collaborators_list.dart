import 'package:flutter/foundation.dart' show mapEquals;
import 'package:flutter/widgets.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/pull_request.dart';
import '../theme/palette.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/buttons.dart';
import '../widgets/github_face.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/key_stops.dart' show KeyList;
import '../widgets/popover.dart';
import '../widgets/rested_row.dart';
import '../widgets/shown_fade.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_or_none.dart' show WholeOrElse;
import 'chat_name.dart' show NameField, NameFieldLook;
import 'kept_follow.dart';
import 'on_its_way.dart';
import 'project_prs.dart' show projectPullRequestsProvider;

// A project's Collaborators list (A385; the GitHub page's Collaborators;
// design page 98's sheet): the logins whose pull requests go to its
// Collaborators lane, from GitHub's author association and as you add
// them, in a sheet its PRs view's head opens.

/// What project [ProjectId]'s Collaborators list last told, for the
/// window's life, which its sheet opens on ([KeptFollow]).
final collaboratorsKeptProvider = Provider<Map<ProjectId, List<Collaborator>>>(
  (_) => {},
);

/// Project [ProjectId]'s Collaborators list, as the server tells it, read
/// while its sheet shows, what it last told standing from its first frame.
final projectCollaboratorsProvider = NotifierProvider.autoDispose
    .family<
      ProjectCollaboratorsFollow,
      AsyncValue<List<Collaborator>>,
      ProjectId
    >(ProjectCollaboratorsFollow.new);

/// Follows project [key]'s Collaborators list while something reads it,
/// from what it last told ([collaboratorsKeptProvider]), as its pull
/// requests are followed ([KeptFollow]).
class ProjectCollaboratorsFollow
    extends KeptFollow<ProjectId, List<Collaborator>> {
  ProjectCollaboratorsFollow(super.key);

  @override
  Map<ProjectId, List<Collaborator>> get kept =>
      ref.read(collaboratorsKeptProvider);

  @override
  Stream<List<Collaborator>> follow() =>
      ref.watch(backendProvider).watchCollaborators(key);
}

/// Collaborators list at the end of a project's PRs view's head (design
/// page 98's head, `.btn.sm.ghost`), which opens its sheet over the window
/// ([CollaboratorsSheet]). In a head short of room it is its glyph alone,
/// with its words as its tip, all at once, before the lanes' switch leaves
/// the head (A385). In the phone's app bar ([appBar]) it is its glyph, at
/// the bar's buttons' size, and its sheet the phone's (github.md, *Pull
/// requests on the phone*).
class CollaboratorsButton extends StatelessWidget {
  const CollaboratorsButton({
    super.key,
    required this.project,
    this.appBar = false,
  });

  final ProjectId project;

  /// Whether it is in the phone's app bar.
  final bool appBar;

  /// Its words, and its tip.
  static const label = 'Collaborators list';

  /// How wide it stands in a head, whole.
  static double widthIn(BuildContext context) =>
      Button.widthOf(context, label, small: true, glyph: Glyphs.people);

  @override
  Widget build(BuildContext context) => Popover(
    sheetWidth: CollaboratorsSheet.width,
    anchor: (context, toggle) {
      final glyph = IconButtonGhost(
        glyph: Glyphs.people,
        label: label,
        small: !appBar,
        onPressed: toggle,
      );
      if (appBar) return glyph;
      return WholeOrElse(
        between: false,
        whole: Button(
          label: label,
          glyph: Glyphs.people,
          look: ButtonLook.ghost,
          small: true,
          onPressed: toggle,
        ),
        instead: glyph,
      );
    },
    panel: (context, close) =>
        CollaboratorsSheet(project: project, close: close),
  );
}

/// A project's Collaborators list as its sheet (design page 98's
/// `.sheet.cl`): its head and what the list does, then From GitHub, the
/// members by how many pull requests each has open, the most first, then
/// Added by you, in the order you added them, with Add a login… under
/// them, and Done at its foot. Done, Esc and a click outside close it, Esc
/// in Add a login… too. Each row's ✕ takes its login off the list, a
/// member's as an added login's (page 98's n10 and n18), and Enter in Add a
/// login… adds what it holds, a member you took off among them. Each moves
/// the login's pull requests between the lanes, which redraw, Community
/// being everyone the list doesn't hold, and a row that comes or goes opens
/// in or folds away ([GlideColumn]). Until its list is first read, the
/// wait's face stands in its groups' place, and leaves as they rise in
/// ([WaitsFor]; loading.md).
class CollaboratorsSheet extends HookConsumerWidget {
  const CollaboratorsSheet({
    super.key,
    required this.project,
    required this.close,
  });

  final ProjectId project;
  final VoidCallback close;

  /// How wide it is over the window.
  static const width = 560.0;

  /// Its head.
  static const title = 'Collaborators';

  /// The room between its groups, and between its last and its foot.
  static const _between = 14.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final read = ref.watch(projectCollaboratorsProvider(project));
    final list = read.value ?? const [];
    final wait = waitOf(
      read,
      reading: 'Reading the Collaborators list',
      failed: "Couldn't read the Collaborators list",
      again: () => ref.invalidate(projectCollaboratorsProvider(project)),
    );
    final open = ref.watch(
      projectPullRequestsProvider(
        project,
      ).select((read) => _OpenPulls.of(read.value?.rows ?? const [])),
    );
    int openOf(Collaborator login) => open.of(login.login);
    final members =
        [
          for (final login in list)
            if (login.place != CollaboratorPlace.added) login,
        ]..sort((a, b) {
          final more = openOf(b).compareTo(openOf(a));
          return more != 0
              ? more
              : a.login.toLowerCase().compareTo(b.login.toLowerCase());
        });
    final added = [
      for (final login in list)
        if (login.place == CollaboratorPlace.added) login,
    ];
    final backend = ref.read(backendProvider);
    Widget row(Collaborator login) => CollaboratorRow(
      key: ValueKey(login.login),
      login: login,
      open: openOf(login),
      onRemove: () => backend.removeCollaborator(project, login.login),
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          const SheetHead(title: title),
          const SizedBox(height: 3),
          Text(
            "This project's PRs by these logins go to Collaborators, and "
            "everyone else's to Community.",
            style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
          ),
          // Until its list is read, the wait's face in the groups' place,
          // and the groups rising in as it goes (loading.md).
          Flexible(
            child: WaitsFor(
              wait: wait,
              expand: false,
              frame: (face) => Padding(
                padding: const EdgeInsets.only(top: _between),
                child: face,
              ),
              builder: (_) => GlideScrollView(
                bars: BarsAt.head,
                controller: Popover.scrollOf(context),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    const SizedBox(height: _between),
                    const _GroupHead(
                      title: 'From GitHub',
                      detail: 'Members, owners and collaborators with open PRs',
                    ),
                    _Rows([for (final login in members) row(login)]),
                    const SizedBox(height: _between),
                    const _GroupHead(
                      title: 'Added by you',
                      detail: 'dependabot starts here',
                    ),
                    _Rows([for (final login in added) row(login)]),
                    const SizedBox(height: 6),
                    _AddLogin(
                      onAdd: (login) => backend.addCollaborator(project, login),
                      onLeave: close,
                    ),
                  ],
                ),
              ),
            ),
          ),
          const SizedBox(height: _between),
          Row(
            children: [
              const Spacer(),
              Button(
                label: 'Done',
                look: ButtonLook.primary,
                small: true,
                onPressed: close,
              ),
            ],
          ),
        ],
      ),
    );
  }
}

/// A group's head in the sheet (design page 98's `.shd`): what its rows
/// are, then, in the smaller type, where they come from.
class _GroupHead extends StatelessWidget {
  const _GroupHead({required this.title, required this.detail});

  final String title;
  final String detail;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Padding(
      padding: const EdgeInsets.only(bottom: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.baseline,
        textBaseline: TextBaseline.alphabetic,
        spacing: 8,
        children: [
          Text(
            title,
            style: TextStyle(
              fontSize: FontSizes.s,
              fontWeight: FontWeight.w600,
              color: palette.ink2,
            ),
          ),
          Flexible(
            child: Text(
              detail,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(fontSize: FontSizes.xs, color: palette.ink3),
            ),
          ),
        ],
      ),
    );
  }
}

/// How many pull requests each login has open, as a project's rows read:
/// equal while its counts are, so that a row's pin or CI changing leaves
/// the sheet be.
@immutable
final class _OpenPulls {
  const _OpenPulls(this._byLogin);

  factory _OpenPulls.of(List<PullRequest> rows) {
    final open = <String, int>{};
    for (final row in rows) {
      open[row.author] = (open[row.author] ?? 0) + 1;
    }
    return _OpenPulls(open);
  }

  final Map<String, int> _byLogin;

  /// How many [login] has open.
  int of(String login) => _byLogin[login] ?? 0;

  @override
  bool operator ==(Object other) =>
      other is _OpenPulls && mapEquals(other._byLogin, _byLogin);

  @override
  int get hashCode => Object.hashAllUnordered(
    _byLogin.entries.map((each) => Object.hash(each.key, each.value)),
  );
}

/// A group's rows, 2 apart (design page 98's `.sh-s`): one that comes opens
/// in, one that goes folds away, and one whose place changes glides there
/// (motion.md; [GlideColumn]).
class _Rows extends StatelessWidget {
  const _Rows(this.rows);

  final List<Widget> rows;

  @override
  Widget build(BuildContext context) =>
      KeyList.whole(child: GlideColumn(gap: 2, children: rows));
}

/// A login's row in the Collaborators list (design page 98's `.pk`): its
/// avatar, its login, "you" after yours, how many pull requests it has
/// open, "none open" for none, then its ✕, which takes it off the list, a
/// member from GitHub as a login you added (page 98's n10 and n18). Its ✕
/// shows only as the pointer rests on the row, on the hover's ground, and
/// fades in and out with it (page 98's n23; motion.md), its room kept so
/// that its count stays where it is.
class CollaboratorRow extends HookWidget {
  const CollaboratorRow({
    super.key,
    required this.login,
    required this.open,
    required this.onRemove,
  });

  final Collaborator login;

  /// How many of the project's pull requests it has open.
  final int open;

  final VoidCallback onRemove;

  /// How tall it is.
  static const height = 30.0;

  /// Its avatar's size.
  static const faceSize = 20.0;

  /// Its count's words: how many open, or none.
  static String countOf(int open) => open == 0 ? 'none open' : '$open open';

  /// Its ✕'s tip.
  static String removeTip(String login) => 'Remove $login from collaborators';

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, height);
    final hovered = useState(false);
    final mono = TextStyle(fontFamily: Fonts.mono, color: palette.ink);
    return RestedRow(
      onRest: (rests) => hovered.value = rests,
      child: SizedBox(
        height: tall,
        child: Stack(
          children: [
            // The hover's ground.
            Positioned.fill(
              child: ShownFade(
                shown: hovered.value,
                child: DecoratedBox(
                  decoration: ControlDecoration(color: palette.hover),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(left: 6, right: 4),
              child: Row(
                spacing: 10,
                children: [
                  GitHubFace(
                    login: login.login,
                    url: login.avatarUrl,
                    size: faceSize,
                  ),
                  Expanded(
                    child: Text.rich(
                      TextSpan(
                        text: login.login,
                        children: [
                          if (login.you)
                            TextSpan(
                              text: ' you',
                              style: TextStyle(color: palette.ink3),
                            ),
                        ],
                      ),
                      maxLines: 1,
                      softWrap: false,
                      overflow: TextOverflow.ellipsis,
                      style: mono.copyWith(fontSize: 12),
                    ),
                  ),
                  Text(
                    countOf(open),
                    maxLines: 1,
                    style: mono.copyWith(fontSize: 11.5, color: palette.ink3),
                  ),
                  SizedBox.square(
                    dimension: IconButtonGhost.sideOf(small: true),
                    child: IconButtonGhost(
                      glyph: Glyphs.x,
                      label: removeTip(login.login),
                      firstClickOnly: true,
                      color: palette.ink3,
                      shown: hovered.value,
                      onPressed: onRemove,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Add a login… under Added by you (design page 98's `.inp-like`): Enter
/// adds what it holds, and it empties for the next; Esc closes the sheet
/// through [onLeave], as it does anywhere in it.
class _AddLogin extends HookWidget {
  const _AddLogin({required this.onAdd, required this.onLeave});

  final ValueChanged<String> onAdd;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final field = useTextEditingController();
    final focus = useFocusNode();
    return NameField(
      field: field,
      focus: focus,
      look: NameFieldLook.inWell,
      autofocus: false,
      hint: 'Add a login…',
      style: TextStyle(fontSize: FontSizes.s, color: palette.ink),
      onKeep: () {
        final login = field.text.trim();
        field.clear();
        if (login.isNotEmpty) onAdd(login);
      },
      onLeave: onLeave,
    );
  }
}
