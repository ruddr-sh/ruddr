import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/project.dart';
import '../model/project_numbers.dart';
import 'chat_pages.dart' show heldPagesWaitingProvider, projectPagesProvider;
import 'kept_follow.dart';
import 'list_groups.dart' show Standing;
import 'project_terminals.dart' show projectTerminalsProvider;
import 'project_work.dart' show workWaitingProvider;
import 'rail_state.dart' show openProjectProvider;

// The numbers a project's views show in the rail and on Home (A440;
// shell.md, *A Projects view*): the server's, whose lists are read only as
// the views that draw their rows open. Decisions' alone is counted in the
// app, whose list of them every window follows whole from its start, so
// that your answer shows on it in its press (A425).

/// The numbers each project's watch last told, by its id, kept in memory
/// for the window's life, as its lists are ([projectsKeptProvider]):
/// Projects shows them in its first frame, and the server's brings what
/// moved. Nothing goes to the device's disk.
final numbersKeptProvider = Provider<Map<ProjectId, ProjectNumbers?>>(
  (_) => {},
);

/// Project [key]'s numbers, as the server tells them (S621), followed while
/// its views show them; null from a server from before it, which counts
/// none.
final projectNumbersProvider = NotifierProvider.autoDispose
    .family<ProjectNumbersFollow, AsyncValue<ProjectNumbers?>, ProjectId>(
      ProjectNumbersFollow.new,
    );

/// Follows project [key]'s numbers from those it last told
/// ([numbersKeptProvider]), as its lists are followed ([KeptFollow]).
class ProjectNumbersFollow extends KeptFollow<ProjectId, ProjectNumbers?> {
  ProjectNumbersFollow(super.key);

  @override
  Map<ProjectId, ProjectNumbers?> get kept => ref.read(numbersKeptProvider);

  @override
  Stream<ProjectNumbers?> follow() => ref
      .watch(backendProvider)
      .watchProjectNumbers(key)
      .map((numbers) => numbers?.over(kept[key]));
}

/// Follows the numbers of the project open in Projects for the rail and
/// Home, in Chats too: a few numbers, so that going to Projects shows them
/// as they are now from its first frame, and reads nothing as it glides.
final openNumbersProvider = Provider.autoDispose<void>((ref) {
  final open = ref.watch(openProjectProvider.select((project) => project?.id));
  if (open != null) ref.listen(projectNumbersProvider(open), (_, _) {});
});

/// What project [id]'s [number] is, as the server tells it: [unknown] until
/// it does, as for a project just opened; from a server that counts none,
/// [counted], the app's own count of the list, as before S621.
T _numberOf<T>(
  Ref ref,
  ProjectId id, {
  required T? Function(ProjectNumbers numbers) number,
  required T Function() unknown,
  required T Function() counted,
}) {
  final (:told, :value) = ref.watch(
    projectNumbersProvider(id).select(
      (numbers) => switch (numbers) {
        AsyncValue(hasValue: true, value: final numbers?) => (
          told: true,
          value: number(numbers),
        ),
        AsyncValue(hasValue: true) => (told: false, value: null),
        _ => (told: true, value: null),
      },
    ),
  );
  return told ? value ?? unknown() : counted();
}

/// How many of project [ProjectId]'s pages wait on you, as its Pages view's
/// row counts them, under Waiting on you in its list, as a chat's door
/// counts its own (L121); until the server says, those its live chats hold,
/// in its first frame (S173).
final projectPagesWaitingProvider = Provider.autoDispose.family<int, ProjectId>(
  (ref, project) => _numberOf(
    ref,
    project,
    number: (numbers) => numbers.pages,
    unknown: () => ref.watch(heldPagesWaitingProvider(project)),
    counted: () =>
        ref
            .watch(projectPagesProvider(project))
            .own[Standing.waiting]
            ?.length ??
        0,
  ),
);

/// How many rows of project [ProjectId]'s work wait on you, as Code's row
/// among its views counts them ([workWaitingProvider]).
final projectWorkWaitingProvider = Provider.autoDispose.family<int, ProjectId>(
  (ref, project) => _numberOf(
    ref,
    project,
    number: (numbers) => numbers.work,
    unknown: () => 0,
    counted: () => ref.watch(workWaitingProvider(project)),
  ),
);

/// Whether one of project [ProjectId]'s terminals printed since you last
/// looked at it, which its Terminals' dot says, as a chat's door's does.
final projectTerminalsUnseenProvider = Provider.autoDispose
    .family<bool, ProjectId>(
      (ref, project) => _numberOf(
        ref,
        project,
        number: (numbers) => numbers.printed,
        unknown: () => false,
        counted: () => ref.watch(
          projectTerminalsProvider(project).select(
            (listed) => listed.value?.any((each) => each.unseen) ?? false,
          ),
        ),
      ),
    );
