import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../theme/palette.dart';
import '../theme/tokens.dart';
import '../widgets/avatar.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/glyph.dart';
import '../widgets/popover.dart';
import '../widgets/shown_fade.dart';
import 'chat_name.dart';
import 'on_its_way.dart' show onItsWayAfter;
import 'new_team.dart' show steadySeed;
import 'project_view.dart' show homeShortened, projectCounts;

// A project's rename (agents.md, *Rename*; projects/p1 A; A111): its name
// in place in its Overview's head, and on the phone under the Overview's
// title; the sheet that asks first; Renaming… while it runs; and a
// refusal's words under the field.

/// Asks a project's name to open as its field, as Rename… in its menu, F2
/// and a refusal do: the project, until its name in its Overview's head
/// takes the ask ([ProjectName]).
final projectRenameAskProvider = NotifierProvider<ProjectRenameAsk, ProjectId?>(
  ProjectRenameAsk.new,
);

class ProjectRenameAsk extends Notifier<ProjectId?> {
  @override
  ProjectId? build() => null;

  /// Asks [project]'s name to open as its field.
  void ask(ProjectId project) => state = project;

  /// [project]'s name took the ask.
  void taken(ProjectId project) {
    if (state == project) state = null;
  }
}

/// A rename of a project as you asked it: the name asked while the server
/// hasn't answered, or the server's words on the latest refusal, with the
/// name it refused, until the field takes them away.
@immutable
class RenameAsked {
  const RenameAsked.asked(String this.asked) : refused = null;

  const RenameAsked.refused(String name, String words)
    : asked = null,
      refused = (name: name, words: words);

  final String? asked;
  final ({String name, String words})? refused;

  @override
  bool operator ==(Object other) =>
      other is RenameAsked && other.asked == asked && other.refused == refused;

  @override
  int get hashCode => Object.hash(asked, refused);
}

/// Each project's rename as you asked it, by project ([RenameAsked]).
final projectRenamesProvider =
    NotifierProvider<ProjectRenames, Map<ProjectId, RenameAsked>>(
      ProjectRenames.new,
    );

class ProjectRenames extends Notifier<Map<ProjectId, RenameAsked>> {
  /// Each project's latest rename (SPEC §12.5): only its answer settles
  /// what shows.
  final _renames = KeyedReads<ProjectId>();

  @override
  Map<ProjectId, RenameAsked> build() => const {};

  /// Renames [project] [name] on the server. Its new name shows at once,
  /// while the server renames it, as a chat's kept name does; a refusal
  /// brings back the name it had, and opens its field again holding [name],
  /// with the server's words under it. Anything else is reported.
  Future<void> rename(ProjectId project, String name) async {
    _set(project, RenameAsked.asked(name));
    final asked = _renames.begin(project);
    try {
      await ref.read(backendProvider).renameProject(project, name);
      if (!ref.mounted || !asked.lands) return;
      _set(project, null);
    } on Refused catch (refusal) {
      if (!ref.mounted || !asked.lands) return;
      _set(project, RenameAsked.refused(name, refusal.reason));
      ref.read(projectRenameAskProvider.notifier).ask(project);
    } catch (error, stack) {
      if (ref.mounted && asked.lands) _set(project, null);
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription('while renaming a project'),
        ),
      );
    }
  }

  /// Takes [project]'s refusal away, as you typed in its field or it
  /// closed.
  void read(ProjectId project) {
    if (state[project]?.refused != null) _set(project, null);
  }

  void _set(ProjectId project, RenameAsked? asked) => state = {
    for (final MapEntry(:key, :value) in state.entries)
      if (key != project) key: value,
    project: ?asked,
  };
}

/// The name [project] takes while its rename runs: the one you asked, until
/// the server answers, else the server's; null while none runs.
final projectRenamingProvider = Provider.family<String?, ProjectId>((
  ref,
  project,
) {
  final asked = ref.watch(
    projectRenamesProvider.select((renames) => renames[project]?.asked),
  );
  return asked ??
      ref.watch(
        projectsProvider.select(
          (projects) => projects.value
              ?.where((each) => each.id == project)
              .firstOrNull
              ?.renaming
              ?.name,
        ),
      );
});

/// A project's name, which a click or a tap turns into a field in its
/// place ([NameInPlace]) to rename it with its folder (agents.md,
/// *Rename*): in its Overview's head, and on the phone under the Overview's
/// title. Enter on a new name, or the focus leaving it, asks first in
/// [RenameSheet]; a blank one, or the name as it is, changes nothing.
/// While it renames, the new name shows. A refusal opens the field again
/// holding what you typed, the server's words under it until you type or
/// it closes. Rename… in its menu and F2 open the field as a click does
/// ([projectRenameAskProvider]).
class ProjectName extends HookConsumerWidget {
  const ProjectName({
    super.key,
    required this.project,
    required this.style,
    this.shownStyle,
  });

  final Project project;

  /// The name's type, which the field keeps.
  final TextStyle style;

  /// The name's type while it shows, when it differs.
  final TextStyle? shownStyle;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final id = this.project.id;
    final project =
        ref.watch(
          projectsProvider.select(
            (projects) =>
                projects.value?.where((each) => each.id == id).firstOrNull,
          ),
        ) ??
        this.project;
    final renaming = ref.watch(projectRenamingProvider(id));
    final refused = ref.watch(
      projectRenamesProvider.select((renames) => renames[id]?.refused),
    );
    final renames = ref.read(projectRenamesProvider.notifier);
    final asks = ref.read(projectRenameAskProvider.notifier);
    // The name the sheet asks about, and each time it was asked for.
    final asking = useState('');
    final sheet = useState(0);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Flexible(
          child: NameInPlace(
            name: renaming ?? project.name,
            opening: refused?.name ?? project.name,
            unchanged: project.name,
            style: style,
            shownStyle: shownStyle,
            refusal: refused?.words,
            onEdited: () => renames.read(id),
            onKeep: (typed) {
              if (typed.isEmpty) return;
              asking.value = typed;
              sheet.value++;
            },
            asked: ref.watch(
              projectRenameAskProvider.select((ask) => ask == id),
            ),
            onAskTaken: () => asks.taken(id),
          ),
        ),
        Popover(
          sheetWidth: RenameSheet.width,
          openOn: sheet.value,
          anchor: (context, toggle) => const SizedBox.shrink(),
          panel: (context, close) =>
              RenameSheet(project: id, name: asking.value, close: close),
        ),
      ],
    );
  }
}

/// What a project's rename asks first (agents.md, *Rename*): Rename herdr
/// to ruddr, the folder's new path, in the same parent, your home as ~, and
/// that its agents pause while it moves and resume there as they ran, as
/// many as its Overview counts, none saying nothing; Cancel, or Escape,
/// and Rename, which renames it. It reads the project itself.
class RenameSheet extends ConsumerWidget {
  const RenameSheet({
    super.key,
    required this.project,
    required this.name,
    required this.close,
  });

  final ProjectId project;

  /// The name it takes.
  final String name;
  final VoidCallback close;

  /// How wide it is over the window.
  static const width = 440.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final project = ref.watch(
      projectsProvider.select(
        (projects) => projects.value
            ?.where((each) => each.id == this.project)
            .firstOrNull,
      ),
    );
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    if (project == null) return const SizedBox.shrink();
    final phone = Popover.inSheet(context);
    final from = project.folder;
    final to = '${from.substring(0, from.lastIndexOf('/'))}/$name';
    final agents = projectCounts(chats, project.id).agents;
    final pause = switch (agents) {
      0 => null,
      1 => 'Its agent pauses while it moves, and resumes there as it ran.',
      _ =>
        'Its $agents agents pause while it moves, and resume there as they '
            'ran.',
    };
    final lead = TextStyle(
      fontSize: FontSizes.s,
      height: 1.5,
      color: palette.ink3,
    );
    return SheetPanel(
      width: width,
      padding: const EdgeInsets.fromLTRB(18, 16, 18, 16),
      // Its words wrap, whatever the name it rose from cuts to one line.
      child: DefaultTextStyle(
        style: DefaultTextStyle.of(context).style,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            SheetHead(
              glyph: Glyphs.rename,
              title: 'Rename ${project.name} to $name',
            ),
            Text(
              homeShortened(to),
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: FontSizes.s,
                height: 1.5,
                color: palette.ink2,
              ),
            ),
            if (pause != null) Text(pause, style: lead),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.end,
                spacing: 8,
                children: [
                  Button(
                    label: 'Cancel',
                    look: ButtonLook.ghost,
                    tall: phone,
                    onPressed: close,
                  ),
                  Button(
                    label: 'Rename',
                    look: ButtonLook.primary,
                    tall: phone,
                    onPressed: () {
                      close();
                      unawaited(
                        ref
                            .read(projectRenamesProvider.notifier)
                            .rename(project.id, name),
                      );
                    },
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

/// Renaming…, muted, in [style], where a project's rename shows while it
/// runs (agents.md, *Rename*): its row at the rail's foot, its chats' heads
/// and its Overview's head; while it waits for the server's work in its
/// folder, what it waits for instead ([renamingWords], L199). Once it has
/// shown [onItsWayAfter], a face in the project's colour works at the
/// words' end, as New project's does while its folders are on their way,
/// fading in.
class RenamingWords extends HookConsumerWidget {
  const RenamingWords({super.key, required this.project, required this.style});

  final ProjectId project;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final long = useState(false);
    useEffect(() {
      final timer = Timer(onItsWayAfter, () => long.value = true);
      return timer.cancel;
    }, const []);
    final palette = ref.watch(
      projectsProvider.select(
        (projects) => projects.value
            ?.where((each) => each.id == project)
            .firstOrNull
            ?.palette,
      ),
    );
    final waitsFor = ref.watch(
      projectsProvider.select(
        (projects) => projects.value
            ?.where((each) => each.id == project)
            .firstOrNull
            ?.renaming
            ?.waitsFor,
      ),
    );
    final size = (style.fontSize ?? FontSizes.s) + 4;
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Flexible(
          child: Text(
            renamingWords(waitsFor),
            maxLines: 1,
            softWrap: false,
            overflow: TextOverflow.ellipsis,
            style: style,
          ),
        ),
        if (palette != null)
          ShownFade(
            shown: long.value,
            child: Avatar(
              seed: steadySeed('project ${project.value}'),
              colors: AvatarPalettes.of(palette),
              size: size,
              working: long.value,
            ),
          ),
      ],
    );
  }
}

/// What a rename says while it runs: what it waits for, as "Renaming once
/// A126's land ends", "Renaming once A126 and L190's land ends" or
/// "Renaming once S148's review ends" (L199); Renaming… while it waits for
/// nothing, or before the server says.
String renamingWords(FolderWork? waitsFor) {
  if (waitsFor == null) return 'Renaming…';
  final kind = switch (waitsFor.kind) {
    FolderWorkKind.land => 'land',
    FolderWorkKind.review => 'review',
  };
  final units = waitsFor.units;
  final whose = switch (units.length) {
    0 => 'a $kind',
    1 => "${units.single}'s $kind",
    _ =>
      "${units.sublist(0, units.length - 1).join(', ')} and "
          "${units.last}'s $kind",
  };
  return 'Renaming once $whose ends';
}

/// A chat's project by its name, in [style], as the chat's head shows it,
/// after its name on the desktop and under it on the phone: while the
/// project renames, the name it takes, then Renaming… ([RenamingAfter]).
class ChatProjectName extends ConsumerWidget {
  const ChatProjectName({super.key, required this.chat, required this.style});

  final Chat chat;
  final TextStyle style;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = chat.projectId;
    final renaming = project == null
        ? null
        : ref.watch(projectRenamingProvider(project));
    return RenamingAfter(
      chat: chat,
      style: style,
      child: Text(
        renaming ?? chat.project,
        maxLines: 1,
        softWrap: false,
        overflow: TextOverflow.ellipsis,
        style: style,
      ),
    );
  }
}

/// [child] in a chat's head, then, while the chat's project renames,
/// Renaming… in [style], muted ([RenamingWords]): after the project's name,
/// and after a member's title, whose head names no project, on the desktop
/// and the phone alike.
class RenamingAfter extends ConsumerWidget {
  const RenamingAfter({
    super.key,
    required this.chat,
    required this.style,
    required this.child,
  });

  final Chat chat;
  final TextStyle style;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final project = chat.projectId;
    if (project == null ||
        ref.watch(projectRenamingProvider(project)) == null) {
      return child;
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      spacing: 6,
      children: [
        Flexible(child: child),
        Flexible(
          child: RenamingWords(
            project: project,
            style: style.copyWith(color: Palette.of(context).ink3),
          ),
        ),
      ],
    );
  }
}
