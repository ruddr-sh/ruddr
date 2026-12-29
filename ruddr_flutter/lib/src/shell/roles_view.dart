import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/cut_line.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/held_here.dart';
import '../widgets/own_menu.dart';
import '../widgets/popover.dart';
import '../widgets/section_label.dart';
import '../widgets/selection_lines.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import 'agent_card.dart';
import 'bring_in.dart';
import 'chat_avatar.dart';
import 'chat_name.dart';
import 'find_field.dart' show FindText, findsIn;
import 'new_chat.dart';
import 'new_team.dart';
import 'open_chat.dart';
import 'project_view.dart';
import 'rail_state.dart';
import 'save_template.dart';
import 'read_selection.dart';
import 'on_its_way.dart';

// Roles and teams (agents.md, *Templates*; design page 17, Roles and teams):
// the templates new agents start from, roles and teams, in their two
// places, each edited where it stands.

/// A role or a team template, as the list picks it: its name, where it
/// lives, and which of the two it is.
typedef TemplateKey = ({String name, TemplatePlace place, bool team});

/// Where a name is being given: a new role or team, or a copy of one, at
/// the head of its place's group, the field starting with [start].
typedef Naming = ({
  TemplatePlace place,
  bool team,
  String start,
  TemplateKey? copy,
});

/// What Roles and teams shows while it is open.
@immutable
class RolesAndTeams {
  const RolesAndTeams({
    this.project,
    this.roles,
    this.teams,
    this.picked,
    this.file,
    this.naming,
    this.rowKeys,
    this.failure,
    this.fileFailure,
    this.editing = false,
  });

  /// Why the roles and teams couldn't be read, until they are: its pane
  /// says so, and reads them again on a click (loading.md).
  final Object? failure;

  /// Why the picked role's file couldn't be read, until it is: the role
  /// says so in its file's place, and reads it again on a click
  /// (loading.md).
  final Object? fileFailure;

  /// The project whose own it lists beside yours: the one New chat would
  /// take; null for none, yours alone.
  final Project? project;

  /// The roles and team templates, as the server lists them for
  /// [project]: null until they come.
  final List<Role>? roles;
  final List<TeamTemplate>? teams;

  /// What the list picked, and the picked role's file once read.
  final TemplateKey? picked;
  final RoleFile? file;

  /// Where a name is being given, if anywhere.
  final Naming? naming;

  /// Whether the picked role's instructions are open to edit, full screen,
  /// as on the phone (agents.md, *On the phone*).
  final bool editing;

  /// The keys of the picked team template's rows, its coordinator's first,
  /// which each keeps as the others come and go; null with none picked.
  final List<int>? rowKeys;

  /// The picked team template, if a team is picked.
  TeamTemplate? get team => switch (picked) {
    (:final name, :final place, team: true) =>
      teams
          ?.where((each) => each.name == name && each.placed == place)
          .firstOrNull,
    _ => null,
  };

  /// What the list and the pane know [key] by: its name, and its place too
  /// where both places hold one of its name, so that one moved to the
  /// other place stays itself, gliding there.
  Object knownAs(TemplateKey key) {
    final names = key.team
        ? [for (final team in teams ?? const <TeamTemplate>[]) team.name]
        : [for (final role in roles ?? const <Role>[]) role.name];
    final twice = names.where((name) => name == key.name).length > 1;
    return (key.team, key.name, twice ? key.place : null);
  }

  /// What a copyWith leaves as it is.
  static const _same = Object();

  RolesAndTeams copyWith({
    List<Role>? roles,
    List<TeamTemplate>? teams,
    Object? picked = _same,
    Object? file = _same,
    Object? naming = _same,
    Object? rowKeys = _same,
    Object? failure = _same,
    Object? fileFailure = _same,
    bool? editing,
  }) => RolesAndTeams(
    project: project,
    roles: roles ?? this.roles,
    teams: teams ?? this.teams,
    picked: identical(picked, _same) ? this.picked : picked as TemplateKey?,
    file: identical(file, _same) ? this.file : file as RoleFile?,
    naming: identical(naming, _same) ? this.naming : naming as Naming?,
    rowKeys: identical(rowKeys, _same) ? this.rowKeys : rowKeys as List<int>?,
    failure: identical(failure, _same) ? this.failure : failure,
    fileFailure: identical(fileFailure, _same) ? this.fileFailure : fileFailure,
    editing: editing ?? this.editing,
  );
}

/// Roles and teams in the chat area's place, while it is open; null while
/// it isn't. Roles and teams… at a Role's foot opens it, its one way in
/// (navigation.md, *One + per page*); opening a chat, a new one, a
/// project's view or Bring in leaves it, as Bring in is left. On the phone
/// it is a screen of its own over the new chat whose Role opened it, and
/// what it picks one over it ([RolesView.openOver]).
final rolesViewProvider = NotifierProvider<RolesView, RolesAndTeams?>(
  RolesView.new,
);

/// How many writes of the roles and the team templates were asked of
/// Roles and teams, or landed as a chat's Save as template: a reading of
/// them kept elsewhere, as a new chat's Role keeps its team templates and
/// its roles, reads them again as it changes (A234), once every write
/// asked has landed ([RolesView.landed]). So a new chat that starts while
/// one is on its way starts on what it wrote.
final templateWritesProvider = NotifierProvider<TemplateWrites, int>(
  TemplateWrites.new,
);

class TemplateWrites extends Notifier<int> {
  @override
  int build() => 0;

  /// A write was asked, or landed elsewhere.
  void wrote() => state++;
}

/// What a reading of [RolesView]'s is for: the roles and teams listed, or
/// the picked role's file.
enum _RolesRead { lists, file }

/// A role's [file] as you wrote it, in [project], which the server may not
/// have yet ([RolesView._unsaved]); each write its own.
class _Unsaved {
  _Unsaved(this.file, this.project);

  final RoleFile file;
  final ProjectId? project;
}

class RolesView extends Notifier<RolesAndTeams?> {
  /// How long after you stop writing in a role's instructions they are
  /// saved, as a note's are.
  static const saveAfter = Duration(seconds: 1);

  /// The instructions' save waiting for you to stop writing.
  Timer? _wait;

  /// What you wrote in the picked role that the server may not have: the
  /// newest of its file shown, in the project it was written in. It stays
  /// until its save lands, so that one that fails, as while the server
  /// can't be reached, goes again at the next save, as Done again does on
  /// the phone, to that role in that project; it goes once its role isn't
  /// picked there any more, its last save tried ([_flush]).
  _Unsaved? _unsaved;

  /// The one whose save is on its way.
  _Unsaved? _saving;

  /// The last of the writes asked for: a role's save or move, a team
  /// template's, or a copy's read and write. Each waits for the one before
  /// it to land, as the server writes a whole file and moves its path, so
  /// that an earlier one never lands over a later one.
  Future<void> _writes = Future.value();

  /// How many writes were ever asked for, and how many haven't landed: the
  /// lists read while one is on its way, or with one asked for since, are
  /// older than what shows, which the last write's read brings.
  var _asked = 0;
  var _writing = 0;

  /// How many changes you made to the roles and teams, written or not yet.
  var _changes = 0;

  /// Its reads, by what each is for (SPEC §12.5): the lists, at the project
  /// shown and the writes asked so far, and the picked role's file, at the
  /// project shown, what is picked and the changes made so far. Each lands
  /// only while it's its kind's newest, whatever order the server's answers
  /// come in, and while what it was read at still shows: in another
  /// project, another's role may have its name, and what shows after a
  /// change is newer than a reading asked before it.
  late final _reads = KeyedReads<_RolesRead>(
    (read) => switch (state) {
      null => null,
      final shown => switch (read) {
        _RolesRead.lists => (project: shown.project?.id, asked: _asked),
        _RolesRead.file => (
          project: shown.project?.id,
          picked: shown.picked,
          changes: _changes,
        ),
      },
    },
  );

  /// Whether the next read that lands picks the first role, as opening
  /// asks while a write it waits for is on its way.
  var _pickOnRead = false;

  /// The next key a team template's row takes.
  var _rowKeys = 0;

  /// Once every write asked so far has landed: a reading of the roles or
  /// the teams elsewhere, as New chat's and New team's, waits for it, so
  /// that it's never older than a change made here.
  Future<void> get landed => _writes;

  /// [write], once the writes asked before it have landed; what reads the
  /// roles and teams elsewhere reads them again, after it ([landed]).
  Future<T> _inTurn<T>(Future<T> Function() write) {
    _asked++;
    _writing++;
    _changes++;
    final written = _writes.then((_) => write()).whenComplete(() => _writing--);
    _writes = written.then<void>((_) {}, onError: (Object _) {});
    ref.read(templateWritesProvider.notifier).wrote();
    return written;
  }

  /// New keys for [team]'s rows, its coordinator's first.
  List<int> _keysFor(TeamTemplate team) => [
    for (var row = 0; row <= team.members.length; row++) _rowKeys++,
  ];

  /// A key for a row that comes, none of the others'.
  int newRowKey() => _rowKeys++;

  @override
  RolesAndTeams? build() {
    ref
      ..onDispose(() => _wait?.cancel())
      ..onDispose(HeldHere.join(() => _unsaved != null));
    return null;
  }

  /// Opens it at [chat]'s project, as its agent's card's roles are that
  /// project's and yours ([openAt]).
  void openFor(Chat chat) => openAt(projectOfChat(ref, chat));

  /// Opens it in the chat area's place, for [project], yours alone with
  /// none, leaving a new chat, the open chat, a project's view and Bring
  /// in; it reads the roles and teams afresh and picks the first role.
  void openAt(Project? project) {
    ref.read(newChatProvider.notifier).leave();
    ref.read(openChatIdProvider.notifier).close();
    ref.read(railProvider.notifier).leavePage();
    ref.read(bringInProvider.notifier).leave();
    _open(project, pick: true);
  }

  /// Opens it over what shows, for [project], as a new chat's Role does on
  /// the phone, where it's a screen of its own that Back takes off, back to
  /// the new chat (agents.md, *On the phone*): it leaves nothing, reads the
  /// roles and teams afresh and picks none, its lists alone showing.
  void openOver(Project? project) => _open(project, pick: false);

  void _open(Project? project, {required bool pick}) {
    _flush();
    state = RolesAndTeams(project: project);
    ref.invalidate(agentModelsProvider);
    _pickOnRead = pick;
    unawaited(_read());
  }

  /// Back from what is picked to the lists, as the phone's Back takes its
  /// screen off: saving what you wrote in its instructions, it picks none.
  void up() {
    final shown = state;
    if (shown == null || shown.picked == null) return;
    _flush();
    state = shown.copyWith(
      picked: null,
      file: null,
      fileFailure: null,
      rowKeys: null,
      editing: false,
    );
  }

  /// Opens the picked role's instructions to edit, full screen, as Edit
  /// does on the phone, once its file is read.
  void edit() {
    final shown = state;
    if (shown == null || shown.file == null) return;
    state = shown.copyWith(editing: true);
  }

  /// Writes [body] as the picked role's instructions at once, closing their
  /// full screen, as Done does on the phone.
  void keep(String body) {
    write(body);
    _flush();
    stopEditing();
  }

  /// Closes the instructions' full screen, writing nothing, as Back does on
  /// the phone: what you typed there goes.
  void stopEditing() {
    final shown = state;
    if (shown == null || !shown.editing) return;
    state = shown.copyWith(editing: false);
  }

  /// Leaves it, saving the instructions you were writing.
  void leave() {
    if (state == null) return;
    _flush();
    _pickOnRead = false;
    state = null;
  }

  /// A team saved as a template from Teams' + has come: reads the
  /// roles and teams again while it shows, and has what keeps a reading of
  /// them elsewhere read them again ([templateWritesProvider]).
  void reread() {
    ref.read(templateWritesProvider.notifier).wrote();
    if (state != null) unawaited(_read());
  }

  /// Reads them again after a read that failed: the first role is picked
  /// once they come only where opening it asked for that and none came
  /// since ([_pickOnRead]), as on the desktop, never on the phone, whose
  /// lists open with none picked.
  void readAgain() {
    final shown = state;
    if (shown == null) return;
    state = shown.copyWith(failure: null);
    unawaited(_read());
  }

  /// Reads the picked role's file again after a read that failed.
  void readFileAgain() {
    final shown = state;
    final picked = shown?.picked;
    if (shown == null || picked == null || picked.team) return;
    state = shown.copyWith(fileFailure: null);
    unawaited(_readFile(picked));
  }

  Backend get _backend => ref.read(backendProvider);

  /// Reads the roles and teams again, picking the first role, the
  /// project's own first, once a read lands while [_pickOnRead].
  Future<void> _read() async {
    final project = state?.project?.id;
    final read = _reads.begin(_RolesRead.lists);
    // A read begun while a write is on its way is older than that write:
    // the write's own read follows it.
    final current = _writing == 0;
    final List<Role> roles;
    final List<TeamTemplate> teams;
    try {
      (roles, teams) = (
        await _backend.roles(project: project),
        await _backend.teams(project: project),
      );
    } catch (error, stack) {
      _report(error, stack, 'while reading the roles and teams');
      final shown = state;
      if (ref.mounted && shown != null && read.lands) {
        state = shown.copyWith(failure: error);
      }
      return;
    }
    final shown = state;
    // Your changes on their way stand until they've all landed, and an
    // answer that comes late never takes back a newer one.
    if (!ref.mounted || shown == null || !current || !read.lands) return;
    final listed = shown.copyWith(roles: roles, teams: teams, failure: null);
    // A team picked keeps its rows' keys while it holds as many agents.
    state = switch (listed.team) {
      final team? when listed.rowKeys?.length != team.members.length + 1 =>
        listed.copyWith(rowKeys: _keysFor(team)),
      _ => listed,
    };
    if (!_pickOnRead) return;
    _pickOnRead = false;
    final first = [
      for (final place in TemplatePlace.values)
        for (final role in roles)
          if (role.placed == place) role,
    ].firstOrNull;
    if (first != null) {
      pick((name: first.name, place: first.placed, team: false));
    }
  }

  /// Picks [key], reading a role's file whole.
  void pick(TemplateKey key) {
    final shown = state;
    if (shown == null) return;
    _flush();
    final picked = shown.copyWith(
      picked: key,
      file: null,
      fileFailure: null,
      naming: null,
      editing: false,
    );
    state = picked.copyWith(
      rowKeys: switch (picked.team) {
        final team? => _keysFor(team),
        null => null,
      },
    );
    if (!key.team) unawaited(_readFile(key));
  }

  /// Reads [key]'s file, once the writes asked before have landed, so that
  /// it's never older than them. It lands only as the newest reading of a
  /// file, while [key] is picked in the project it was read for and no
  /// change was made since it was asked ([_reads]).
  Future<void> _readFile(TemplateKey key) async {
    final read = _reads.begin(_RolesRead.file);
    final project = state?.project?.id;
    final RoleFile file;
    try {
      await _writes;
      file = await _backend.roleFile(key.name, key.place, project: project);
    } catch (error, stack) {
      _report(error, stack, "while reading a role's file");
      final shown = state;
      if (ref.mounted && shown != null && read.lands) {
        state = shown.copyWith(fileFailure: error);
      }
      return;
    }
    final shown = state;
    if (!ref.mounted || shown == null || !read.lands) return;
    state = shown.copyWith(file: file, fileFailure: null);
  }

  /// Writes [body] as the picked role's instructions, saved a moment after
  /// you stop.
  void write(String body) {
    final shown = state;
    final file = shown?.file;
    if (shown == null || file == null || file.body == body) return;
    final written = file.copyWith(body: body);
    _changes++;
    state = shown.copyWith(file: written);
    _unsaved = _Unsaved(written, shown.project?.id);
    _wait?.cancel();
    _wait = Timer(saveAfter, _flush);
  }

  /// Saves what you wrote that the server may not have ([_unsaved]), at
  /// once, unless its save is on its way. Once that lands, it's saved; if
  /// it fails, it waits for the next while its role is picked where it was
  /// written, and goes otherwise.
  void _flush() {
    _wait?.cancel();
    _wait = null;
    final unsaved = _unsaved;
    if (unsaved == null || identical(unsaved, _saving)) return;
    _saving = unsaved;
    _save(
      unsaved.file,
      project: unsaved.project,
      landed: (saved) {
        if (identical(_saving, unsaved)) _saving = null;
        if (identical(_unsaved, unsaved) && (saved || !_picks(unsaved))) {
          _unsaved = null;
        }
      },
    );
  }

  /// Whether [unsaved]'s role is picked in the project it was written in.
  bool _picks(_Unsaved unsaved) {
    final shown = state;
    final role = unsaved.file.role;
    return shown != null &&
        shown.project?.id == unsaved.project &&
        shown.picked == (name: role.name, place: role.placed, team: false);
  }

  /// Writes [file] in [project], after the writes before it, and lists the
  /// roles again, as what they run on shows; [landed] told whether it was
  /// saved.
  void _save(
    RoleFile file, {
    required ProjectId? project,
    void Function(bool saved)? landed,
  }) {
    unawaited(
      _inTurn(() => _backend.saveRole(file, project: project)).then(
        (_) {
          landed?.call(true);
          return ref.mounted ? _read() : null;
        },
        onError: (Object error, StackTrace stack) {
          landed?.call(false);
          _report(error, stack, 'while saving a role');
          if (ref.mounted) unawaited(_read());
        },
      ),
    );
  }

  /// Has the picked role run on [kind], [model] and [effort], written to
  /// its file at once: another agent takes back its model and effort, and
  /// an [effort] of `''`, as a model that takes none has, takes back its
  /// effort.
  void runOn({AgentKind? kind, String? model, String? effort}) {
    final shown = state;
    final file = shown?.file;
    if (shown == null || file == null) return;
    final role = file.role;
    final changed = kind != null && kind != role.agent
        ? role.copyWith(agent: kind, model: null, effort: null)
        : role.copyWith(
            model: model ?? role.model,
            // `''`, none, as a model that takes none has, unwritten.
            effort: switch (effort) {
              null => role.effort,
              '' => null,
              final effort => effort,
            },
          );
    final written = file.copyWith(role: changed);
    state = shown.copyWith(file: written);
    // What you wrote before it goes first; this, which carries it, is the
    // newest the server may not have.
    _flush();
    _unsaved = _Unsaved(written, shown.project?.id);
    _flush();
  }

  /// Moves what is picked to [to], its file with it: the project's own
  /// or yours. It stands there at once, gliding to its place in the list,
  /// and its file moves once what you wrote in it is saved; refused, it
  /// goes back to where the server has it.
  void moveTo(TemplatePlace to) {
    final shown = state;
    final picked = shown?.picked;
    final project = shown?.project?.id;
    if (shown == null ||
        picked == null ||
        project == null ||
        picked.place == to) {
      return;
    }
    _flush();
    final from = picked.place;
    final moved = (name: picked.name, place: to, team: picked.team);
    bool isMoving(String name, TemplatePlace place) =>
        name == picked.name && place == from;
    // One of its name there already: the server refuses it, and it stays
    // where it is meanwhile, as the list holds one of a name in a place.
    final taken = picked.team
        ? (shown.teams ?? const <TeamTemplate>[]).any(
            (team) => team.name == picked.name && team.placed == to,
          )
        : (shown.roles ?? const <Role>[]).any(
            (role) => role.name == picked.name && role.placed == to,
          );
    final file = shown.file;
    if (!taken) {
      state = shown.copyWith(
        picked: moved,
        roles: picked.team
            ? null
            : [
                for (final role in shown.roles ?? const <Role>[])
                  isMoving(role.name, role.placed)
                      ? role.copyWith(place: to)
                      : role,
              ],
        teams: picked.team
            ? [
                for (final team in shown.teams ?? const <TeamTemplate>[])
                  isMoving(team.name, team.placed)
                      ? team.copyWith(place: to)
                      : team,
              ]
            : null,
        file: file?.copyWith(role: file.role.copyWith(place: to)),
      );
    }
    final asked = _inTurn<Object>(
      () => picked.team
          ? _backend.moveTeam(picked.name, from: from, to: to, project: project)
          : _backend.moveRole(
              picked.name,
              from: from,
              to: to,
              project: project,
            ),
    );
    unawaited(
      asked.then(
        (done) async {
          if (!ref.mounted) return;
          await _read();
          if (taken) {
            pick(moved);
            return;
          }
          // Its path as the server moved it, the words you see kept; the
          // file as it moved while none was read yet, as its reading,
          // asked before the move, never lands.
          final now = state;
          if (done is! RoleFile || now == null || now.picked != moved) return;
          final kept = now.file;
          state = now.copyWith(
            file: kept == null
                ? done
                : kept.copyWith(role: kept.role.copyWith(path: done.role.path)),
            fileFailure: null,
          );
        },
        onError: (Object error, StackTrace stack) async {
          _report(
            error,
            stack,
            picked.team
                ? 'while moving a team template'
                : 'while moving a role',
          );
          if (!ref.mounted) return;
          await _read();
          if (state?.picked == moved) pick(picked);
        },
      ),
    );
  }

  /// Opens a name's field at the head of [place]'s group: a new role, or
  /// team with [team], or a copy of [copy].
  void startNaming({
    required TemplatePlace place,
    required bool team,
    TemplateKey? copy,
  }) {
    final shown = state;
    if (shown == null) return;
    state = shown.copyWith(
      naming: (
        place: place,
        team: team,
        start: copy == null ? '' : '${copy.name}-copy',
        copy: copy,
      ),
    );
  }

  /// Closes the name's field, giving nothing.
  void stopNaming() {
    final shown = state;
    if (shown == null || shown.naming == null) return;
    state = shown.copyWith(naming: null);
  }

  /// Gives the name in the field: a new role on Claude with no model,
  /// effort or instructions, or a team of a coordinator alone, or a copy,
  /// written where the field stands, and picked. A name that can't be a
  /// file's, or one its place has already, leaves the field open.
  void name(String typed) {
    final shown = state;
    final naming = shown?.naming;
    if (shown == null || naming == null) return;
    final made = memberNameOf(typed);
    if (made == null) return;
    final taken = naming.team
        ? (shown.teams ?? const <TeamTemplate>[]).any(
            (team) => team.name == made && team.placed == naming.place,
          )
        : (shown.roles ?? const <Role>[]).any(
            (role) => role.name == made && role.placed == naming.place,
          );
    if (taken) return;
    // A copy takes what you wrote in what it copies, saved first.
    _flush();
    final project = shown.project?.id;
    final key = (name: made, place: naming.place, team: naming.team);
    // A new one runs on the registry's default, read once it has come
    // (A147); a copy on what it copies.
    Future<AgentKind> first() => launchAgentOf(ref, null);
    final Future<Object> asked;
    if (naming.team) {
      final copied = switch (naming.copy) {
        final copy? =>
          shown.teams
              ?.where(
                (team) => team.name == copy.name && team.placed == copy.place,
              )
              .firstOrNull,
        null => null,
      };
      asked = _inTurn(() async {
        final team =
            (copied ??
                    TeamTemplate(
                      name: made,
                      coordinator: TeamAgent(
                        role:
                            rolesToTake(
                              shown.roles ?? const [],
                            ).any((role) => role.name == Role.coordinator)
                            ? Role.coordinator
                            : null,
                        agent: await first(),
                      ),
                    ))
                .copyWith(
                  name: made,
                  place: naming.place,
                  path: null,
                  replaced: false,
                );
        return _backend.saveTeam(team, project: project);
      });
    } else {
      final copy = naming.copy;
      asked = _inTurn(() async {
        final file = copy == null
            ? RoleFile(
                role: Role(name: made, agent: await first()),
                body: '',
              )
            : await _backend.roleFile(copy.name, copy.place, project: project);
        return _backend.saveRole(
          file.copyWith(
            role: file.role.copyWith(
              name: made,
              place: naming.place,
              path: null,
              replaced: false,
            ),
          ),
          project: project,
        );
      });
    }
    state = shown.copyWith(naming: null);
    unawaited(
      asked.then(
        (_) async {
          if (!ref.mounted) return;
          await _read();
          pick(key);
        },
        onError: (Object error, StackTrace stack) => _report(
          error,
          stack,
          naming.team
              ? 'while writing a team template'
              : 'while writing a role',
        ),
      ),
    );
  }

  /// Writes the picked team template with [rows] as its agents, its
  /// coordinator first, at once, each row keeping its key as the others
  /// come and go.
  void changeRows(List<TeamRow> rows) {
    final shown = state;
    final team = shown?.team;
    if (shown == null || team == null || rows.isEmpty) return;
    final changed = team.copyWith(
      coordinator: rows.first.agent.copyWith(seed: null),
      members: [for (final row in rows.skip(1)) row.agent.copyWith(seed: null)],
    );
    state = shown.copyWith(
      teams: [
        for (final each in shown.teams ?? const <TeamTemplate>[])
          identical(each, team) ? changed : each,
      ],
      rowKeys: [for (final row in rows) row.key],
    );
    unawaited(
      _inTurn(
        () => _backend.saveTeam(changed, project: shown.project?.id),
      ).then(
        (_) => ref.mounted ? _read() : null,
        onError: (Object error, StackTrace stack) {
          _report(error, stack, 'while saving a team template');
          if (ref.mounted) unawaited(_read());
        },
      ),
    );
  }

  void _report(Object error, StackTrace stack, String doing) =>
      FlutterError.reportError(
        FlutterErrorDetails(
          exception: error,
          stack: stack,
          library: 'ruddr',
          context: ErrorDescription(doing),
        ),
      );
}

/// Roles and teams in the chat area's place (design page 17, Roles and
/// teams): the list, roles then teams, each in its two places, the
/// project's own then yours everywhere, the one of yours a project's
/// replaces struck; and what it picked, edited where it stands.
class RolesTeamsView extends ConsumerWidget {
  const RolesTeamsView({super.key});

  /// How wide the list is, as drawn.
  static const listWidth = 240.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(rolesViewProvider);
    if (shown == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    return ColoredBox(
      color: palette.page,
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            width: listWidth,
            decoration: BoxDecoration(
              color: palette.page,
              border: PixelBorder.of(
                context,
                right: BorderSide(color: palette.line),
              ),
            ),
            child: TemplateList(shown: shown),
          ),
          // Another role or team picked fades in as the one before fades
          // out; one moved to the other place stays (motion.md, the rule).
          Expanded(
            child: AnimatedSwitcher(
              duration: Motion.of(context).medium,
              switchInCurve: Motion.curve,
              switchOutCurve: Motion.reverseCurve,
              layoutBuilder: (current, previous) => Stack(
                fit: StackFit.expand,
                children: [...previous, ?current],
              ),
              child: KeyedSubtree(
                key: ValueKey(switch (shown.picked) {
                  final picked? => shown.knownAs(picked),
                  null => null,
                }),
                child: switch (shown.picked) {
                  // Until they're read, Ruddr's face once they've been on
                  // their way a while, and the first role fades in as it
                  // goes (loading.md).
                  null => WaitsFor(
                    wait: templatesWait(ref, shown),
                    builder: (_) => const SizedBox(),
                  ),
                  (team: true, name: _, place: _) => _TeamPane(shown: shown),
                  _ => _RolePane(shown: shown),
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// What Roles and teams' Find looks for on the phone, as you type it, while
/// its lists show (agents.md, *On the phone*: "and Find").
final templatesFindProvider = NotifierProvider.autoDispose<FindText, String>(
  FindText.new,
);

/// [shown]'s roles and team templates whose names hold what [find] looks
/// for, a team's by its label; all of them while it looks for nothing
/// ([findsIn]).
({List<Role> roles, List<TeamTemplate> teams}) templatesFound(
  RolesAndTeams shown,
  String find,
) => (
  roles: [
    for (final role in shown.roles ?? const <Role>[])
      if (findsIn(find, [role.name])) role,
  ],
  teams: [
    for (final team in shown.teams ?? const <TeamTemplate>[])
      if (findsIn(find, [team.label])) team,
  ],
);

/// What Roles and teams waits for until [shown]'s lists are read: their
/// reading, or why they couldn't be read, which reads them again (loading.md);
/// none once they came.
ViewWait? templatesWait(WidgetRef ref, RolesAndTeams shown) => switch (shown) {
  RolesAndTeams(roles: _?, teams: _?) => null,
  RolesAndTeams(:final failure?) => ViewFailed.of(
    "Couldn't read the roles",
    failure,
    again: ref.read(rolesViewProvider.notifier).readAgain,
  ),
  _ => const ViewReading('Reading the roles'),
};

/// What the picked role waits for until [shown]'s file is read: its
/// reading, or why it couldn't be read, which reads it again (loading.md);
/// none once it came.
ViewWait? roleFileWait(WidgetRef ref, RolesAndTeams shown) => switch (shown) {
  RolesAndTeams(file: _?) => null,
  RolesAndTeams(:final fileFailure?) => ViewFailed.of(
    "Couldn't read its file",
    fileFailure,
    again: ref.read(rolesViewProvider.notifier).readFileAgain,
  ),
  _ => const ViewReading('Reading its file'),
};

/// Roles and teams' list (`.rv-l`): Roles, then Teams, each with + for a
/// new one, under each its places' groups, the project's own by its name,
/// then yours under Everywhere. On the phone (design page 68, `#ph-list`)
/// it runs edge to edge at the phone's sizes, each row with › at its end,
/// and holds those [find] looks for alone, a group with none of them
/// folding away.
class TemplateList extends ConsumerWidget {
  const TemplateList({super.key, required this.shown, this.find = ''});

  final RolesAndTeams shown;

  /// What its Find looks for; nothing on the desktop, which has none.
  final String find;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final views = ref.read(rolesViewProvider.notifier);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final project = shown.project;
    final (:roles, :teams) = templatesFound(shown, find);
    // A new one goes to the project's own when one is in view.
    final newPlace = project == null
        ? TemplatePlace.yours
        : TemplatePlace.project;
    List<Widget> groups<T>({
      required bool team,
      required List<T> all,
      required TemplatePlace Function(T each) placeOf,
      required Widget Function(T each) item,
    }) => [
      for (final place in TemplatePlace.values)
        if (place != TemplatePlace.project || project != null) ...[
          if (all.any((each) => placeOf(each) == place) ||
              (shown.naming?.team == team && shown.naming?.place == place))
            _GroupLabel(
              key: ValueKey(('group', team, place)),
              place == TemplatePlace.project ? project!.name : 'Everywhere',
            ),
          ?_nameRowAt(team, place, views),
          for (final each in all)
            if (placeOf(each) == place) item(each),
        ],
    ];

    // Each row by what it's known as, so that one moved to the other place
    // glides there, a group's label opening in with its first row and
    // folding away with its last (motion.md, *Lists*). What the server
    // lists first shows at once. The wheel glides it (L132).
    return GlideScrollView(
      padding: phone
          ? const EdgeInsets.only(bottom: 14)
          : const EdgeInsets.fromLTRB(10, 14, 10, 14),
      child: GlideColumn(
        key: ValueKey(shown.roles != null && shown.teams != null),
        children: [
          _ListHead(
            key: const ValueKey('roles'),
            label: 'Roles',
            add: 'New role',
            onAdd: () => views.startNaming(place: newPlace, team: false),
          ),
          ...groups<Role>(
            team: false,
            all: roles,
            placeOf: (role) => role.placed,
            item: (role) => _ListItem(
              key: ValueKey(
                shown.knownAs((
                  name: role.name,
                  place: role.placed,
                  team: false,
                )),
              ),
              name: role.name,
              detail: role.replaced
                  ? 'replaced in ${project?.name}'
                  : _runsOnShort(
                      role.model,
                      role.effort,
                      ref.watch(agentProvider(role.agent)),
                    ),
              replaced: role.replaced,
              picked:
                  shown.picked ==
                  (name: role.name, place: role.placed, team: false),
              onTap: () => views.pick((
                name: role.name,
                place: role.placed,
                team: false,
              )),
            ),
          ),
          if (!phone) const SizedBox(key: ValueKey('between'), height: 10),
          _ListHead(
            key: const ValueKey('teams'),
            label: 'Teams',
            add: 'New team template',
            onAdd: () => views.startNaming(place: newPlace, team: true),
            menu: (plus, onEmpty) =>
                _NewTeamTemplate(plus: plus, onEmpty: onEmpty),
          ),
          ...groups<TeamTemplate>(
            team: true,
            all: teams,
            placeOf: (team) => team.placed,
            item: (team) => _ListItem(
              key: ValueKey(
                shown.knownAs((
                  name: team.name,
                  place: team.placed,
                  team: true,
                )),
              ),
              name: team.label,
              detail: team.replaced
                  ? 'replaced in ${project?.name}'
                  : '${team.size}',
              replaced: team.replaced,
              picked:
                  shown.picked ==
                  (name: team.name, place: team.placed, team: true),
              onTap: () =>
                  views.pick((name: team.name, place: team.placed, team: true)),
            ),
          ),
        ],
      ),
    );
  }

  /// The name's field at the head of [place]'s group of roles, or of teams
  /// with [team], while a name is being given there; null elsewhere.
  Widget? _nameRowAt(bool team, TemplatePlace place, RolesView views) {
    final naming = shown.naming;
    if (naming == null || naming.team != team || naming.place != place) {
      return null;
    }
    return _NameRow(
      key: ValueKey(('naming', naming)),
      start: naming.start,
      onName: views.name,
      onLeave: views.stopNaming,
    );
  }

  /// What a role runs on in the list, `astra · xhigh`: its model and its
  /// effort, either alone where the other isn't named, else its agent by
  /// its name.
  static String _runsOnShort(
    String? model,
    String? effort,
    AgentDescriptor agent,
  ) => switch ((model, effort)) {
    (null, null) => agent.name,
    _ => [?model, ?effort].join(' · '),
  };
}

/// A heading of the list (`.rv-l .hd`): Roles or Teams, and + at its end;
/// on the phone 40 high, 10 under what's above it, from the screen's side
/// (page 68's `.sh2`).
class _ListHead extends StatelessWidget {
  const _ListHead({
    super.key,
    required this.label,
    required this.add,
    required this.onAdd,
    this.menu,
  });

  final String label;

  /// What + does, for screen readers and its tip.
  final String add;
  final VoidCallback onAdd;

  /// What stands in +'s place when + opens a menu rather than [onAdd]
  /// alone, as Teams' does: given + pressing as asked, and [onAdd].
  final Widget Function(
    Widget Function(VoidCallback onPressed) plus,
    VoidCallback onAdd,
  )?
  menu;

  @override
  Widget build(BuildContext context) {
    final phone = FormFactor.of(context) == FormFactor.phone;
    Widget plus(VoidCallback onPressed) => IconButtonGhost(
      glyph: Glyphs.plus,
      label: add,
      small: !phone,
      color: phone ? Palette.of(context).ink2 : Palette.of(context).ink3,
      onPressed: onPressed,
    );
    final row = Row(
      children: [
        Expanded(child: SectionLabel(label, padding: EdgeInsets.zero)),
        menu?.call(plus, onAdd) ?? plus(onAdd),
      ],
    );
    return phone
        ? Padding(
            padding: const EdgeInsets.fromLTRB(SheetSizes.side, 10, 6, 0),
            child: SizedBox(height: 40, child: row),
          )
        : Padding(padding: const EdgeInsets.fromLTRB(10, 6, 2, 0), child: row);
  }
}

/// Teams' + (small-r4/p2 A; agents.md, *A chat's menu*): while a team runs,
/// a menu of Empty team, which names a new one as + did ([onEmpty]), then
/// under a line each running team by its coordinator's face and name, in
/// the chat list's order ([needsYouFirst]), which opens Save as a
/// template's sheet for it, as it was ([SaveTemplatePopover]; S101); with
/// none, + names an empty one at once. [plus] is +, pressing as asked.
class _NewTeamTemplate extends HookConsumerWidget {
  const _NewTeamTemplate({required this.plus, required this.onEmpty});

  final Widget Function(VoidCallback onPressed) plus;
  final VoidCallback onEmpty;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    // As they draw, so that a change elsewhere in the list builds none of it
    // (A181).
    final teams = ref
        .watch(
          chatsProvider.select((chats) {
            final all = chats.value ?? const <Chat>[];
            return DrawnChats([
              for (final chat in needsYouFirst(all))
                if (!chat.archived && savesAsTemplate(chat, all)) chat,
            ]);
          }),
        )
        .chats;
    final saving = useState(0);
    final team = useState<ChatId?>(null);
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (teams.isEmpty)
          plus(onEmpty)
        else
          Popover(
            toEnd: true,
            anchor: (context, toggle) => plus(toggle),
            panel: (context, close) => MenuPanel(
              children: [
                MenuItem(
                  label: 'Empty team',
                  onTap: () {
                    close();
                    onEmpty();
                  },
                ),
                const MenuDivider(),
                for (final each in teams)
                  MenuItem(
                    key: ValueKey(each.id),
                    label: each.name,
                    lead: (size) =>
                        ChatAvatar(chat: each, size: size, dot: false),
                    onTap: () {
                      close();
                      team.value = each.id;
                      saving.value++;
                    },
                  ),
              ],
            ),
          ),
        // Its sheet, built once a team is picked (A318), for the last one.
        AskedFor(
          asked: saving.value,
          builder: (context, asked) => switch (team.value) {
            final chat? => SaveTemplatePopover(chat: chat, asked: asked),
            null => const SizedBox.shrink(),
          },
        ),
      ],
    );
  }
}

/// A place's group's label (`.rv-l .sc`): the project's name, or
/// Everywhere.
class _GroupLabel extends StatelessWidget {
  const _GroupLabel(this.label, {super.key});

  final String label;

  @override
  Widget build(BuildContext context) {
    // On the phone, from the screen's side, as page 68's `.grp`.
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Padding(
      padding: phone
          ? const EdgeInsets.fromLTRB(SheetSizes.side, 6, SheetSizes.side, 4)
          : const EdgeInsets.fromLTRB(10, 6, 10, 2),
      child: Text(
        label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: phone ? 13 : FontSizes.xs,
          color: Palette.of(context).ink3,
        ),
      ),
    );
  }
}

/// A role or a team in the list (`.rv-i`): its name, and at its end what
/// it runs on or how many it starts; picked, on the raised hover's ground
/// in the medium weight; replaced, muted and struck, saying where. On the
/// phone (page 68's `.li`) a row 48 high from the screen's side, square,
/// at the phone's row sizes, with › at its end, as a tap opens it on its
/// own screen.
class _ListItem extends HookWidget {
  const _ListItem({
    super.key,
    required this.name,
    required this.detail,
    required this.replaced,
    required this.picked,
    required this.onTap,
  });

  final String name;
  final String detail;
  final bool replaced;
  final bool picked;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final hovered = useState(false);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final sizes = Sizes.of(context);
    return Semantics(
      button: true,
      selected: picked,
      label: name,
      onTap: onTap,
      excludeSemantics: true,
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => hovered.value = true,
        onExit: (_) => hovered.value = false,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: onTap,
          child: StateFade(
            on: picked,
            builder: (context, t, child) => StateFade(
              on: hovered.value,
              builder: (context, h, _) => Container(
                height: phone ? SheetSizes.rowIn(context) : 30,
                padding: phone
                    ? const EdgeInsets.only(left: SheetSizes.side, right: 12)
                    : const EdgeInsets.symmetric(horizontal: 10),
                decoration: sizes.rowDecoration(
                  Color.lerp(
                    palette.hover.withValues(alpha: palette.hover.a * h),
                    palette.hoverRaised,
                    t,
                  ),
                ),
                child: child,
              ),
            ),
            child: Row(
              spacing: phone ? 12 : 8,
              children: [
                Expanded(
                  child: Text(
                    name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: phone ? sizes.rowName : FontSizes.s,
                      fontWeight: picked ? FontWeight.w500 : FontWeight.w400,
                      color: replaced ? palette.ink3 : palette.ink,
                      decoration: replaced ? TextDecoration.lineThrough : null,
                      decorationColor: palette.ink4,
                    ),
                  ),
                ),
                Flexible(
                  flex: TextSize.larger(context) ? 1 : 0,
                  child: Text(
                    detail,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: phone ? sizes.rowText : FontSizes.xs,
                      color: palette.ink3,
                    ),
                  ),
                ),
                if (phone)
                  Glyph(Glyphs.chevronRight, size: 16, color: palette.ink4),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The field a new role's or team's name, or a copy's, is given in, at the
/// head of its place's group: Enter gives it, Esc leaves it.
class _NameRow extends HookWidget {
  const _NameRow({
    super.key,
    required this.start,
    required this.onName,
    required this.onLeave,
  });

  final String start;
  final ValueChanged<String> onName;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final field = useTextEditingController(text: start);
    final focus = useFocusNode(debugLabel: 'Template name');
    // On the phone, a row's height from the screen's side, in its words.
    final phone = FormFactor.of(context) == FormFactor.phone;
    return SizedBox(
      height: phone ? SheetSizes.rowIn(context) : 30,
      child: Padding(
        padding: phone
            ? const EdgeInsets.symmetric(horizontal: SheetSizes.side - 6)
            : const EdgeInsets.symmetric(horizontal: 4),
        child: Align(
          alignment: Alignment.centerLeft,
          child: NameField(
            field: field,
            focus: focus,
            look: NameFieldLook.ringed,
            style: TextStyle(
              fontSize: phone ? Sizes.of(context).rowName : FontSizes.s,
              color: palette.ink,
            ),
            onKeep: () => onName(field.text),
            onLeave: onLeave,
          ),
        ),
      ),
    );
  }
}

/// What is picked's head: where it lives and its name, which read as one
/// selection (`ReadSelection`; L179), copied a line each, its path whole
/// even when its line cuts it short ([CutLine]). Its place's chip and
/// Duplicate keep their presses.
class _Head extends StatelessWidget {
  const _Head({required this.shown, required this.path});

  final RolesAndTeams shown;
  final String? path;

  @override
  Widget build(BuildContext context) => ReadSelection(
    child: SelectionLines(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          TemplatePlaceLine(shown: shown, path: path),
          Transform.translate(
            offset: const Offset(0, -4),
            child: _Heading(shown: shown),
          ),
        ],
      ),
    ),
  );
}

/// Where what is picked lives (`.pthl`): its place's chip, which moves it
/// and its file to the other place, then its file's path; on the phone
/// (page 68's `.where`), at its sizes.
class TemplatePlaceLine extends ConsumerWidget {
  const TemplatePlaceLine({super.key, required this.shown, required this.path});

  final RolesAndTeams shown;
  final String? path;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final picked = shown.picked!;
    final path = this.path;
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Row(
      spacing: phone ? 10 : 8,
      children: [
        PlaceChip(
          place: picked.place,
          project: shown.project?.name,
          onChosen: ref.read(rolesViewProvider.notifier).moveTo,
        ),
        if (path != null)
          Expanded(
            child: CutLine(
              homeShortened(path),
              style: TextStyle(
                fontFamily: Fonts.mono,
                fontSize: phone ? 12 : FontSizes.xs,
                height: 1.3,
                color: palette.ink3,
              ),
            ),
          ),
      ],
    );
  }
}

/// Where a role or a team template lives, as its chip says it (`.pthl
/// .chip`): [project]'s own, by the project's name, or yours, Everywhere.
/// Its menu offers both, yours alone with no [project], and tells
/// [onChosen] the one you choose: Roles and teams moves what is picked
/// there, and Save as a template saves there.
class PlaceChip extends StatelessWidget {
  const PlaceChip({
    super.key,
    required this.place,
    required this.project,
    required this.onChosen,
  });

  final TemplatePlace place;

  /// The project's name; null with none.
  final String? project;
  final ValueChanged<TemplatePlace> onChosen;

  String _nameOf(TemplatePlace place) => switch (place) {
    TemplatePlace.project => project ?? 'the project',
    TemplatePlace.yours => 'Everywhere',
  };

  @override
  Widget build(BuildContext context) => Popover(
    anchor: (context, toggle) => HeaderChip(
      label: _nameOf(place),
      outlined: true,
      // On the phone, in its sheet or on its screen, as large as its other
      // chips.
      small:
          !Popover.inSheet(context) &&
          FormFactor.of(context) != FormFactor.phone,
      onTap: toggle,
    ),
    panel: (context, close) => MenuPanel(
      width: 232,
      children: [
        for (final each in TemplatePlace.values)
          if (each == TemplatePlace.yours || project != null)
            MenuItem(
              label: _nameOf(each),
              detail: switch (each) {
                TemplatePlace.project => 'In its repository',
                TemplatePlace.yours => "In Ruddr's folder",
              },
              chosen: place == each,
              onTap: () {
                close();
                onChosen(each);
              },
            ),
      ],
    ),
  );
}

/// What is picked's name, as large as a view's heading (`.rv-r .h`), and
/// Duplicate at its end.
class _Heading extends ConsumerWidget {
  const _Heading({required this.shown});

  final RolesAndTeams shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final picked = shown.picked!;
    return Row(
      spacing: 10,
      children: [
        Expanded(
          child: Text(
            picked.team ? TeamTemplate.labelOf(picked.name) : picked.name,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 20,
              fontWeight: FontWeight.w600,
              height: Fonts.height,
              color: palette.ink,
            ),
          ),
        ),
        Button(
          label: 'Duplicate',
          glyph: Glyphs.copy,
          look: ButtonLook.ghost,
          small: true,
          onPressed: () => ref
              .read(rolesViewProvider.notifier)
              .startNaming(
                place: picked.place,
                team: picked.team,
                copy: picked,
              ),
        ),
      ],
    );
  }
}

/// A role picked (`.rv-r`): where it lives, its name, what it runs on in
/// one line as an agent's avatar shows it on hover, which opens the
/// picker's card, its instructions, edited in place, and who runs in it.
class _RolePane extends ConsumerWidget {
  const _RolePane({required this.shown});

  final RolesAndTeams shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final file = shown.file;
    final views = ref.read(rolesViewProvider.notifier);
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _Head(shown: shown, path: file?.role.path),
          if (file != null) ...[
            Transform.translate(
              offset: const Offset(0, -4),
              child: Align(
                alignment: Alignment.centerLeft,
                child: RoleRunsOn(role: file.role, onRunOn: views.runOn),
              ),
            ),
            Padding(
              padding: const EdgeInsets.only(top: 4),
              child: Text(
                'Its instructions',
                style: TextStyle(fontSize: FontSizes.s, color: palette.ink3),
              ),
            ),
            Expanded(
              child: RoleInstructions(
                key: ValueKey((file.role.name, file.role.placed)),
                body: file.body,
                onWrite: views.write,
              ),
            ),
            RoleInUse(shown: shown, role: file.role),
          ] else
            Expanded(
              child: WaitsFor(
                wait: roleFileWait(ref, shown),
                builder: (_) => const SizedBox(),
              ),
            ),
        ],
      ),
    );
  }
}

/// What a role runs on, in one line (`.rline`), as resting on an agent's
/// avatar shows it: ink's ground, the page's words. A click opens the
/// picker's card, Runs on above the agent's rows, a pick written to the
/// role's file at once. On the phone (page 68's `.runs`) it is a control's
/// height, the agent's mark before its words, and a tap raises the card as
/// a sheet.
class RoleRunsOn extends HookConsumerWidget {
  const RoleRunsOn({super.key, required this.role, required this.onRunOn});

  final Role role;
  final void Function({AgentKind? kind, String? model, String? effort}) onRunOn;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final tall = TextSize.box(context, 36, fontSize: 14);
    final lists = listsFor(ref, role.agent);
    final agent = ref.watch(agentProvider(role.agent));
    final line = runsOnLine(agent, role.model, role.effort);
    final phone = FormFactor.of(context) == FormFactor.phone;
    // What its card shows it runs on: its file's, else its agent's own;
    // none for an effort its model doesn't take ([AgentModels.effortAt]).
    final model = role.model ?? lists?.own?.model;
    final inherited = role.effort ?? lists?.own?.effort;
    final effort = lists == null ? inherited : lists.effortAt(model, inherited);
    return Popover(
      gap: 10,
      anchor: (context, toggle) => TouchTarget(
        child: Semantics(
          button: true,
          label: line,
          excludeSemantics: true,
          onTap: toggle,
          child: MouseRegion(
            cursor: SystemMouseCursors.click,
            child: GestureDetector(
              onTap: toggle,
              child: phone
                  ? Container(
                      height: tall,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      decoration: ControlDecoration(color: palette.ink),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        spacing: 6,
                        children: [
                          Glyph(
                            agentMarkOf(agent),
                            size: 14,
                            color: palette.page,
                          ),
                          Flexible(
                            child: Text(
                              line,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: palette.page,
                              ),
                            ),
                          ),
                        ],
                      ),
                    )
                  : Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 5,
                      ),
                      decoration: ControlDecoration(color: palette.ink),
                      child: Text(
                        line,
                        maxLines: 1,
                        style: TextStyle(
                          fontSize: 11.5,
                          height: 1.35,
                          color: palette.page,
                        ),
                      ),
                    ),
            ),
          ),
        ),
      ),
      panel: (context, close) => RunsOnCard(
        kind: role.agent,
        lists: lists,
        model: model,
        effort: effort,
        onKind: (kind) => onRunOn(kind: kind),
        // The effort it shows stays unwritten, unless the model doesn't
        // take it (picker.md, *Effort*).
        onModel: (picked, taken) =>
            onRunOn(model: picked, effort: taken == effort ? null : taken),
        onEffort: (effort) => onRunOn(effort: effort),
        foot: const TextSpan(
          text:
              'Written to its file. Who runs in it takes it at their next '
              'launch.',
        ),
      ),
    );
  }
}

/// A role's instructions, its file's body (`.md`): in the well, in the
/// mono type, edited in place, saved a moment after you stop. On the phone
/// they take the whole screen to edit (page 68's `#ph-edit`): on the page,
/// at the editor's size, the cursor at their end and the keyboard up as
/// they open, [onWrite] told each change, which Done writes.
class RoleInstructions extends HookWidget {
  const RoleInstructions({
    super.key,
    required this.body,
    required this.onWrite,
  });

  final String body;
  final ValueChanged<String> onWrite;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final phone = FormFactor.of(context) == FormFactor.phone;
    final field = useTextEditingController.fromValue(
      TextEditingValue(
        text: body,
        selection: TextSelection.collapsed(offset: body.length),
      ),
    );
    return Container(
      padding: phone
          ? const EdgeInsets.fromLTRB(SheetSizes.side, 16, SheetSizes.side, 12)
          : const EdgeInsets.fromLTRB(16, 14, 16, 14),
      decoration: phone
          ? null
          : BoxDecoration(
              color: palette.well,
              borderRadius: BorderRadius.circular(Radii.card),
            ),
      child: Material(
        type: MaterialType.transparency,
        child: Semantics(
          label: 'Instructions',
          child: TextField(
            controller: field,
            selectionWidthStyle: BoxWidthStyle.tight,
            contextMenuBuilder: fieldMenu,
            autofocus: phone,
            maxLines: null,
            expands: true,
            textAlignVertical: TextAlignVertical.top,
            keyboardType: TextInputType.multiline,
            onChanged: onWrite,
            cursorColor: phone ? palette.accent : palette.ink,
            style: TextStyle(
              fontFamily: Fonts.mono,
              fontSize: phone ? 14 : 12.5,
              height: 1.65,
              color: phone ? palette.ink : palette.ink2,
            ),
            decoration: const InputDecoration(
              isCollapsed: true,
              contentPadding: EdgeInsets.zero,
              border: InputBorder.none,
            ),
          ),
        ),
      ),
    );
  }
}

/// A role's instructions as far as they fit (page 68's `.instr`), on the
/// phone: in the well, in the mono type, fading out at the foot while more
/// of them stand below, and Edit at its corner, which opens them whole to
/// edit ([onEdit]). The desktop's edit in place ([RoleInstructions]); the
/// phone's screen is too short for that beside the rest, so they show
/// still here.
class RoleInstructionsPeek extends StatelessWidget {
  const RoleInstructionsPeek({
    super.key,
    required this.body,
    required this.onEdit,
  });

  /// How tall it stands, as drawn.
  static const height = 230.0;

  final String body;
  final VoidCallback onEdit;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    return Container(
      height: height,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: palette.well,
        borderRadius: BorderRadius.circular(Radii.card),
      ),
      child: Stack(
        fit: StackFit.expand,
        children: [
          SheetFade(
            ground: palette.well,
            child: SingleChildScrollView(
              physics: const NeverScrollableScrollPhysics(),
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
              child: Text(
                body,
                style: TextStyle(
                  fontFamily: Fonts.mono,
                  fontSize: 13,
                  height: 1.6,
                  color: palette.ink,
                ),
              ),
            ),
          ),
          Positioned(
            right: 12,
            bottom: 12,
            child: Button(
              label: 'Edit',
              glyph: Glyphs.expand,
              onPressed: onEdit,
            ),
          ),
        ],
      ),
    );
  }
}

/// Who runs in a role (`.used`): each chat whose agent started in it, by
/// its face and its name, and that a change reaches them at their next
/// launch. The project's own's are its project's chats; yours, every other
/// chat's, but the picked project's where its own replaces it. On the
/// phone (page 68's `.uses`), under its screen's In use by, at the phone's
/// sizes.
class RoleInUse extends ConsumerWidget {
  const RoleInUse({super.key, required this.shown, required this.role});

  final RolesAndTeams shown;
  final Role role;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final palette = Palette.of(context);
    final chats = ref.watch(chatsProvider).value ?? const <Chat>[];
    final project = shown.project?.id;
    final using = [
      for (final chat in chats)
        if (chat.role == role.name &&
            !chat.archived &&
            switch (role.placed) {
              TemplatePlace.project => chat.projectId == project,
              TemplatePlace.yours =>
                !role.replaced || chat.projectId != project,
            })
          chat,
    ];
    final phone = FormFactor.of(context) == FormFactor.phone;
    final tall = TextSize.box(context, phone ? 32 : 26, fontSize: 14);
    final said = TextStyle(
      fontSize: phone ? 13 : FontSizes.s,
      color: palette.ink3,
    );
    final ground = phone ? palette.hoverRaised : palette.surface;
    return Wrap(
      spacing: 8,
      runSpacing: phone ? 8 : 6,
      crossAxisAlignment: WrapCrossAlignment.center,
      children: [
        // On the phone its screen says In use by over it.
        if (!phone || using.isEmpty)
          Text(
            using.isEmpty ? 'No one runs in it yet' : 'In use by',
            style: said,
          ),
        for (final chat in using)
          Container(
            height: tall,
            padding: EdgeInsets.fromLTRB(4, 0, phone ? 12 : 9, 0),
            decoration: BoxDecoration(
              color: ground,
              borderRadius: BorderRadius.circular(Radii.round),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              spacing: 6,
              children: [
                ChatAvatar(
                  chat: chat,
                  size: phone ? 24 : 18,
                  dot: false,
                  ring: ground,
                ),
                Flexible(
                  child: Text(
                    chat.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: phone ? 14 : FontSizes.s,
                      color: phone ? palette.ink : palette.ink2,
                    ),
                  ),
                ),
              ],
            ),
          ),
        Text('· a change reaches them at their next launch', style: said),
      ],
    );
  }
}

/// A team template picked: where it lives, its name, and its agents as New
/// team draws them, each change written to its file at once.
class _TeamPane extends ConsumerWidget {
  const _TeamPane({required this.shown});

  final RolesAndTeams shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = shown.team;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _Head(shown: shown, path: team?.path),
          if (team != null)
            Flexible(
              child: GlideScrollView(child: TemplateRows(shown: shown)),
            ),
        ],
      ),
    );
  }
}

/// The picked team template's agents as New team draws them ([TeamRows]),
/// its coordinator first, each change written to its file at once: on the
/// desktop in its pane, on the phone on its screen (page 68's `#ph-tmpl`),
/// a member's card saying it's in the template.
class TemplateRows extends ConsumerWidget {
  const TemplateRows({super.key, required this.shown});

  final RolesAndTeams shown;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = shown.team;
    final views = ref.read(rolesViewProvider.notifier);
    final roles = shown.roles ?? const <Role>[];
    if (team == null) return const SizedBox.shrink();
    final drawn = rowsOf(
      team,
      roles,
      seed: (index, agent) => steadySeed(
        '${team.name}/${index == 0 ? 'coordinator' : agent.name ?? agent.role}',
      ),
      key: 0,
    );
    // Each row by the key it keeps, so that one left out folds where it
    // stood while the others stay themselves.
    final keys = shown.rowKeys;
    final rows = keys == null || keys.length != drawn.length
        ? drawn
        : [
            for (final (index, row) in drawn.indexed)
              TeamRow(keys[index], row.agent),
          ];
    void change(int key, TeamAgent Function(TeamAgent agent) to) =>
        views.changeRows([
          for (final row in rows)
            row.key == key ? row.withAgent(to(row.agent)) : row,
        ]);
    return TeamRows(
      rows: rows,
      roles: roles,
      colors: AvatarPalettes.of(shown.project?.palette ?? ProjectPalette.teal),
      inside: team.label,
      onRename: (key, name) {
        final made = memberNameOf(name);
        if (made == null ||
            rows.any((row) => row.key != key && row.agent.name == made)) {
          return;
        }
        change(key, (agent) => agent.copyWith(name: made));
      },
      onRole: (key, role) => change(
        key,
        (agent) => agent.copyWith(
          role: role,
          agent:
              rolesToTake(
                roles,
              ).where((each) => each.name == role).firstOrNull?.agent ??
              agent.agent,
          model: null,
          effort: null,
        ),
      ),
      onKind: (key, kind) => change(
        key,
        (agent) => agentOn(agent.agent, ref.read(agentsProvider).value) == kind
            ? agent
            : agent.copyWith(agent: kind, model: null, effort: null),
      ),
      // Both at once, from the rows as they are, so that the effort
      // doesn't write over the model; none unwritten.
      onModel: (key, model, effort) => change(
        key,
        (agent) => agent.copyWith(
          model: model,
          effort: switch (effort) {
            null => agent.effort,
            '' => null,
            final effort => effort,
          },
        ),
      ),
      onEffort: (key, effort) =>
          change(key, (agent) => agent.copyWith(effort: effort)),
      onLeaveOut: (key) => views.changeRows([
        for (final row in rows)
          if (row.key != key) row,
      ]),
      onAdd: (role) => views.changeRows([
        ...rows,
        TeamRow(
          views.newRowKey(),
          TeamAgent(
            name: numberedName(role, {for (final row in rows) ?row.agent.name}),
            role: role,
            // The role's file's, else none: it stands on the registry's
            // default (A147).
            agent: rolesToTake(
              roles,
            ).where((each) => each.name == role).firstOrNull?.agent,
          ),
        ),
      ]),
    );
  }
}
