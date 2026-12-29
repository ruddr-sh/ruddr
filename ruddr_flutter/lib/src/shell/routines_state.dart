import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/routine.dart';
import 'kept_follow.dart';

// A chat's routines as the app holds them (S682; routines.md): what the
// server tells of each project's, kept for the window's life, with what you
// asked of one over it until the server says it.

/// What each project's routines last were, by its id, and by none those of
/// the chats in no project, for the window's life ([KeptFollow]).
final _routinesKeptProvider = Provider<Map<ProjectId?, List<Routine>>>(
  (_) => {},
);

/// Project [ProjectId]'s routines, every chat's of it, as the server tells
/// them; with none, those of the chats in no project.
final projectRoutinesProvider = NotifierProvider.autoDispose
    .family<ProjectRoutines, AsyncValue<List<Routine>>, ProjectId?>(
      ProjectRoutines.new,
    );

class ProjectRoutines extends KeptFollow<ProjectId?, List<Routine>> {
  ProjectRoutines(super.key);

  @override
  Map<ProjectId?, List<Routine>> get kept => ref.read(_routinesKeptProvider);

  @override
  Stream<List<Routine>> follow() {
    final asks = ref.read(routineAsksProvider.notifier);
    return ref.watch(backendProvider).watchRoutines(key).map((listed) {
      asks._told(key, listed);
      return listed;
    });
  }
}

/// Project [ProjectId]'s routines, or with none those of the chats in no
/// project, in the order the server tells them, each as your switch last
/// left it, and one you deleted gone from the click.
final shownRoutinesProvider = Provider.autoDispose
    .family<AsyncValue<List<Routine>>, ProjectId?>((ref, project) {
      final asks = ref.watch(routineAsksProvider);
      return ref
          .watch(projectRoutinesProvider(project))
          .whenData((listed) => _asAsked(listed, asks));
    });

/// [listed] as you [asks]: each as your switch last left it, and one you
/// deleted gone.
List<Routine> _asAsked(List<Routine> listed, Map<RoutineId, RoutineAsk> asks) =>
    List.unmodifiable([
      for (final routine in listed)
        ...switch (asks[routine.id]) {
          null => [routine],
          RoutineAsk(gone: true) => const <Routine>[],
          RoutineAsk(:final active) => [routine.turned(active: active)],
        },
    ]);

/// Whether a chat with [routines] stands them in a list, which one opened from
/// it goes back to: two or more; a chat with one alone opens it at once
/// (routines.md, *In its chat*).
bool listsRoutines(List<Routine>? routines) => (routines?.length ?? 0) > 1;

/// Chat [ChatId]'s routines of [shownRoutinesProvider]'s, on and off; on
/// their way until the server says.
final chatRoutinesProvider = Provider.autoDispose
    .family<AsyncValue<List<Routine>>, ChatId>((ref, chat) {
      final row = ref.watch(
        chatsProvider.select(
          (chats) => switch (chats.value
              ?.where((each) => each.id == chat)
              .firstOrNull) {
            final row? => (project: row.projectId),
            null => null,
          },
        ),
      );
      if (row == null) return const AsyncLoading();
      return ref
          .watch(shownRoutinesProvider(row.project))
          .whenData(
            (listed) => List.unmodifiable([
              for (final routine in listed)
                if (routine.chat == chat) routine,
            ]),
          );
    });

/// What the server says goes with chat [ChatId] as it's deleted (S745),
/// asked anew at each question, none of an earlier one's kept: null, once,
/// from a server from before it.
final _routinesWithProvider = StreamProvider.autoDispose
    .family<List<Routine>?, ChatId>(
      (ref, chat) => ref.watch(backendProvider).watchRoutinesWith(chat),
      retry: (_, _) => null,
    );

/// The routines that go with chat [ChatId] as it's deleted (L620; S745;
/// routines.md, *When its chat goes*): its own and, a coordinator's, its
/// members' with them, on and off, an archived chat's too, as the server
/// alone says; one you deleted gone from the click. On their way until it
/// says, and none from a server from before S745, which can't.
final routinesWithProvider = Provider.autoDispose
    .family<AsyncValue<List<Routine>>, ChatId>((ref, chat) {
      final asks = ref.watch(routineAsksProvider);
      return ref
          .watch(_routinesWithProvider(chat))
          .whenData((told) => _asAsked(told ?? const [], asks));
    });

/// The routine of [listed], a chat's, that its panel or its sheet opens for
/// [name]: the one so named, else the chat's only one; none for their list
/// (routines.md, *In its chat*).
Routine? openedRoutine(List<Routine> listed, String? name) =>
    listed.where((each) => each.name == name).firstOrNull ??
    (listed.length == 1 ? listed.single : null);

/// What you asked of a routine, until the server says it: its switch at
/// [active], or, [gone], its Delete; [project] is the one whose routines
/// hold it. [taken] once the server took the call.
@immutable
class RoutineAsk {
  const RoutineAsk({
    required this.project,
    this.active = true,
    this.gone = false,
    this.taken = false,
  });

  final ProjectId? project;
  final bool active;
  final bool gone;
  final bool taken;
}

/// What you asked of each routine that the server hasn't said yet, by its
/// id: the app shows it from the click.
final routineAsksProvider =
    NotifierProvider<RoutineAsks, Map<RoutineId, RoutineAsk>>(RoutineAsks.new);

class RoutineAsks extends Notifier<Map<RoutineId, RoutineAsk>> {
  @override
  Map<RoutineId, RoutineAsk> build() => const {};

  /// Holds [ask] of [routine] until the server says it, in place of an
  /// earlier one.
  void ask(RoutineId routine, RoutineAsk ask) =>
      state = {...state, routine: ask};

  /// The server took [ask] of [routine]: what it tells next stands, whatever
  /// it says.
  void took(RoutineId routine, RoutineAsk ask) {
    if (!identical(state[routine], ask)) return;
    final told = ref.read(projectRoutinesProvider(ask.project)).value;
    if (told != null && _says(told, routine, ask)) return drop(routine, ask);
    state = {
      ...state,
      routine: RoutineAsk(
        project: ask.project,
        active: ask.active,
        gone: ask.gone,
        taken: true,
      ),
    };
  }

  /// Lets go of [ask] of [routine], refused or undone: the routine stands as
  /// the server tells it. A later ask of it stays.
  void drop(RoutineId routine, RoutineAsk ask) {
    if (!identical(state[routine], ask)) return;
    state = {
      for (final MapEntry(:key, :value) in state.entries)
        if (key != routine) key: value,
    };
  }

  /// The server told [project]'s routines, [listed]: each ask it says, or
  /// had taken, goes.
  void _told(ProjectId? project, List<Routine> listed) {
    for (final MapEntry(key: routine, value: ask) in state.entries.toList()) {
      if (ask.project != project) continue;
      if (ask.taken || _says(listed, routine, ask)) drop(routine, ask);
    }
  }

  /// Whether [listed] holds [routine] as [ask] has it.
  static bool _says(List<Routine> listed, RoutineId routine, RoutineAsk ask) {
    final told = listed.where((each) => each.id == routine).firstOrNull;
    return ask.gone ? told == null : told?.active == ask.active;
  }
}
