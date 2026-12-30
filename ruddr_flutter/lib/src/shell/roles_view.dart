import 'dart:async';
import 'dart:ui' show BoxWidthStyle;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_hooks/flutter_hooks.dart';
import 'package:hooks_riverpod/hooks_riverpod.dart';

import '../backend/backend.dart';
import '../backend/keyed_reads.dart';
import '../model/agents.dart';
import '../model/chat.dart';
import '../model/project.dart';
import '../model/role.dart';
import '../model/template_merge.dart';
import '../theme/form_factor.dart';
import '../theme/motion.dart';
import '../theme/palette.dart';
import '../theme/sizes.dart';
import '../theme/text_size.dart';
import '../theme/tokens.dart';
import '../widgets/beam.dart';
import '../widgets/buttons.dart';
import '../widgets/chips.dart';
import '../widgets/among_words.dart';
import '../widgets/cut_line.dart';
import '../widgets/escape_order.dart';
import '../widgets/fold.dart';
import '../widgets/glide_column.dart';
import '../widgets/glyph.dart';
import '../widgets/held_here.dart';
import '../widgets/middle_cut.dart' show lineWidthOf;
import '../widgets/out_of_sight.dart';
import '../widgets/own_menu.dart';
import '../widgets/sentence_input.dart';
import '../widgets/popover.dart';
import '../widgets/section_label.dart';
import '../widgets/selection_lines.dart';
import '../widgets/state_fade.dart';
import '../widgets/touch_target.dart';
import '../widgets/wheel_glide.dart';
import '../widgets/whole_pixels.dart';
import '../widgets/width_builder.dart';
import 'agent_card.dart';
import 'bar_panel.dart' show PanelBack;
import 'bring_in.dart';
import 'chat_area.dart' show viewRise;
import 'chat_avatar.dart';
import 'chat_name.dart';
import 'find_field.dart' show FindText, findsIn;
import 'goal_box.dart' show BoxAim, boxAimsProvider;
import 'new_chat.dart';
import 'new_team.dart';
import 'open_chat.dart';
import 'project_view.dart';
import 'queue_link.dart';
import 'rail_state.dart';
import 'save_template.dart';
import 'read_selection.dart';
import 'on_its_way.dart';
import 'time.dart';

// Roles and teams (agents.md, *Templates*; design page 17, Roles and teams):
// the templates new agents start from, roles and teams, in their two
// places, each edited where it stands.

/// A role or a team template, as the list picks it: its name, where it
/// lives, and which of the two it is.
typedef TemplateKey = ({String name, TemplatePlace place, bool team});

/// Where a name is being given: a new role or team, or a copy of one, at
/// the head of its place's group, the field starting with [start]. Each ask
/// for one is its own, whose field takes the keys.
class Naming {
  const Naming({
    required this.place,
    required this.team,
    required this.start,
    this.copy,
    this.refusal,
  });

  final TemplatePlace place;
  final bool team;
  final String start;
  final TemplateKey? copy;

  /// Why [start] stays in its field as it comes: its file was made meanwhile
  /// (A569); null for one not given yet.
  final String? refusal;
}

/// Why what you wrote in the role or the team picked isn't in its file
/// (A569): the file changed where you changed it, [at] a time the server may
/// not say, or it's [gone].
@immutable
class Unsaved {
  const Unsaved({this.at, this.gone = false});

  final DateTime? at;
  final bool gone;
}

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
    this.unsaved,
    this.editing = false,
    this.onList = true,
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

  /// What the list picked, and the picked role's file once read, as you have
  /// it.
  final TemplateKey? picked;
  final RoleFile? file;

  /// Why what you wrote in what is picked isn't saved; null while it is, or
  /// is about to be.
  final Unsaved? unsaved;

  /// Where a name is being given, if anywhere.
  final Naming? naming;

  /// Whether the picked role's instructions are open to edit, full screen,
  /// as on the phone (agents.md, *On the phone*).
  final bool editing;

  /// Whether, where the chat area doesn't hold the list and what is picked side
  /// by side, it shows the list (A649): as it opens, until you pick one or
  /// change what is picked, and again as ‹ brings it back or a name is given
  /// in it.
  final bool onList;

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

  /// Whether it lists [key].
  bool lists(TemplateKey key) => key.team
      ? teams?.any((each) => _keyOf(each) == key) ?? false
      : roles?.any((each) => _roleKeyOf(each) == key) ?? false;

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
    Object? unsaved = _same,
    bool? editing,
    bool? onList,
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
    unsaved: identical(unsaved, _same) ? this.unsaved : unsaved as Unsaved?,
    editing: editing ?? this.editing,
    onList: onList ?? this.onList,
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

/// What the list picks [role] by.
TemplateKey _roleKeyOf(Role role) =>
    (name: role.name, place: role.placed, team: false);

/// What the list picks [file] by.
TemplateKey _keyOf(TemplateFile file) => switch (file) {
  RoleFile(:final role) => _roleKeyOf(role),
  TeamTemplate(:final name, :final placed) => (
    name: name,
    place: placed,
    team: true,
  ),
};

/// [file] as one of [place].
TemplateFile _placed(TemplateFile file, TemplatePlace place) => switch (file) {
  RoleFile(:final role) => file.copyWith(role: role.copyWith(place: place)),
  TeamTemplate() => file.copyWith(place: place),
};

/// [file] as the reading [of] is: its path, and when it was written, of the
/// file as it's there.
TemplateFile _asRead(TemplateFile file, TemplateFile of) =>
    switch ((file, of)) {
      (final RoleFile file, final RoleFile of) => file.copyWith(
        role: file.role.copyWith(path: of.role.path),
        version: of.version,
        changedAt: of.changedAt,
      ),
      (final TeamTemplate file, final TeamTemplate of) => file.copyWith(
        path: of.path,
        version: of.version,
        changedAt: of.changedAt,
      ),
      _ => file,
    };

/// [file], as it was read, with the blank lines [said] leaves at the ends of
/// the same instructions, which its file never keeps and your cursor may
/// stand in.
RoleFile _keepingEnds(RoleFile said, RoleFile file) =>
    said.body.trim() == file.body.trim()
    ? file.copyWith(body: said.body)
    : file;

/// [file] as one with no file yet.
TemplateFile _withNoFile(TemplateFile file) => switch (file) {
  RoleFile() => file.copyWith(version: TemplateFile.none, changedAt: null),
  TeamTemplate() => file.copyWith(version: TemplateFile.none, changedAt: null),
};

/// What you wrote in the role or the team known by [key], in [project], that
/// its file may not hold yet (A569). It's kept until it does, picked or not,
/// so that nothing you wrote goes unsaid: one whose save failed, as while the
/// server can't be reached, goes again at the next save, and one whose file
/// changed where you changed it waits for you to choose.
class _Draft {
  _Draft(this.project, this.key, {required this.read, required this.yours});

  final ProjectId? project;

  /// What it's known by, which its move changes.
  TemplateKey key;

  /// The file as it was read, which [yours] was made of.
  TemplateFile read;
  TemplateFile yours;

  /// The file as it is, while it changed from [read] where [yours] did too:
  /// nothing is written until you choose one, or write what no longer meets
  /// it; or [gone], while it has no file any more.
  TemplateFile? theirs;
  var gone = false;

  /// What it was as its instructions opened full screen, which Back goes
  /// back to: nothing you type there is written until Done.
  ({TemplateFile read, TemplateFile yours})? before;

  /// [yours] as its save on its way was asked with.
  TemplateFile? asked;

  bool get typing => before != null;
  bool get waits => gone || theirs != null;

  /// Whether its file holds what you wrote.
  bool get saved => saysTheSame(yours, read);

  Unsaved? get unsaved =>
      waits ? Unsaved(at: theirs?.changedAt, gone: gone) : null;

  /// Has [yours] made on the file as it is [now], null once it's gone: both
  /// together, or, where they touch the same, waiting for you.
  void meet(TemplateFile? now) {
    gone = now == null;
    if (now == null) {
      theirs = null;
      return;
    }
    final merged = mergedFile(read: read, yours: yours, theirs: now);
    if (merged == null) {
      theirs = now;
      return;
    }
    theirs = null;
    read = now;
    yours = merged;
  }

  /// The file as last seen; null while it's gone.
  TemplateFile? get now => gone ? null : theirs ?? read;
}

/// What you had open as Roles and teams took the chat area, which Escape
/// goes back to (A569): a new chat, with what its ◎ had set, or the chat
/// whose card opened it.
typedef _Under = ({NewChat? draft, BoxAim? aim, ChatId? chat});

class RolesView extends Notifier<RolesAndTeams?> {
  /// How long after you stop writing in a role's instructions they are
  /// saved, as a note's are.
  static const saveAfter = Duration(seconds: 1);

  /// The instructions' save waiting for you to stop writing.
  Timer? _wait;

  /// What you wrote that its file may not hold, by role and team.
  final _drafts = <_Draft>[];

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

  /// Its reads, by what each is for (SPEC §12.5), at the project shown and
  /// the writes asked so far, the picked role's file at what is picked too.
  /// Each lands only while it's its kind's newest, whatever order the
  /// server's answers come in, and while what it was read at still shows: in
  /// another project, another's role may have its name, and what shows after
  /// a write is newer than a reading asked before it. What you write
  /// meanwhile stays: the file is read under it ([_Draft.meet]).
  late final _reads = KeyedReads<_RolesRead>(
    (read) => switch (state) {
      null => null,
      final shown => switch (read) {
        _RolesRead.lists => (project: shown.project?.id, asked: _asked),
        _RolesRead.file => (
          project: shown.project?.id,
          picked: shown.picked,
          asked: _asked,
        ),
      },
    },
  );

  /// The newest reading of each kind, done as it lands or fails.
  Future<void> _listing = Future.value();
  Future<void> _filing = Future.value();

  /// The watch of the files of the roles and teams it shows, and whether what
  /// it told is about to be read ([_told]).
  StreamSubscription<void>? _watch;
  var _toRead = false;

  /// Whether the next read that lands picks the first role, as opening
  /// asks while a write it waits for is on its way.
  var _pickOnRead = false;

  /// Whether it shows its first role where it has none picked, as in the chat
  /// area's place, and never on the phone, whose lists have a screen.
  var _picksFirst = false;

  /// What Escape goes back to; null on the phone, whose Back does.
  _Under? _under;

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
    final written = _writes.then((_) => write()).whenComplete(() => _writing--);
    _writes = written.then<void>((_) {}, onError: (Object _) {});
    ref.read(templateWritesProvider.notifier).wrote();
    return written;
  }

  /// New keys for [team]'s rows, its coordinator's first.
  List<int> _keysFor(TeamTemplate team) => [
    for (var row = 0; row <= team.members.length; row++) _rowKeys++,
  ];

  /// The keys of the picked team's rows as it shows [now] in place of [was]:
  /// each member's that stays, by its name, so that only one that came opens
  /// in and only one that went folds away.
  List<int>? _keysAfter(TeamTemplate? was, List<int>? keys, TeamTemplate now) {
    if (was == null || keys == null || keys.length != was.members.length + 1) {
      return _keysFor(now);
    }
    final kept = {
      for (final (at, name) in memberNamesOf(was).indexed) name: keys[at + 1],
    };
    return [
      keys.first,
      for (final name in memberNamesOf(now)) kept[name] ?? _rowKeys++,
    ];
  }

  /// A key for a row that comes, none of the others'.
  int newRowKey() => _rowKeys++;

  @override
  RolesAndTeams? build() {
    ref
      ..onDispose(() {
        _wait?.cancel();
        unawaited(_watch?.cancel());
      })
      ..onDispose(HeldHere.join(() => _drafts.any((draft) => !_done(draft))));
    return null;
  }

  /// Opens it at [chat]'s project, as its agent's card's roles are that
  /// project's and yours ([openAt]).
  void openFor(Chat chat) => openAt(projectOfChat(ref, chat));

  /// Opens it in the chat area's place, for [project], yours alone with
  /// none, leaving a new chat, the open chat, a project's view and Bring
  /// in; it reads the roles and teams afresh and picks the first role.
  void openAt(Project? project) {
    if (state == null) {
      final draft = ref.read(newChatProvider);
      _under = (
        draft: draft,
        aim: ref.read(boxAimsProvider)[draft?.key],
        chat: ref.read(openChatIdProvider),
      );
    }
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
    _putBackTyped();
    _flush();
    state = RolesAndTeams(project: project);
    ref.invalidate(agentModelsProvider);
    _pickOnRead = _picksFirst = pick;
    unawaited(_watch?.cancel());
    _watch = _backend
        .watchRoles(project: project?.id)
        .listen(
          (_) => _told(),
          onError: (Object error, StackTrace stack) =>
              _report(error, stack, "while following the roles' files"),
        );
    _read();
  }

  /// Goes back to what you had open as it opened, as Escape does on the
  /// desktop (navigation.md, *‹ goes up one level*; A569): the chat, or the
  /// new chat with what you picked and wrote in it. What you wrote here is
  /// saved, or kept.
  void back() {
    final under = _under;
    leave();
    if (under == null) return;
    if (under.draft case final draft?) {
      ref.read(newChatProvider.notifier).backTo(draft, aim: under.aim);
    } else {
      ref.read(openChatIdProvider.notifier).backTo(under.chat);
    }
  }

  /// Back from what is picked to the lists, as the phone's Back takes its
  /// screen off: saving what you wrote in its instructions, it picks none.
  void up() {
    final shown = state;
    if (shown == null || shown.picked == null) return;
    _putBackTyped();
    _flush();
    _pickNone();
  }

  void _pickNone() => state = state?.copyWith(
    picked: null,
    file: null,
    fileFailure: null,
    unsaved: null,
    rowKeys: null,
    editing: false,
    onList: true,
  );

  /// Goes back from what is picked to the list, where one of them shows at a
  /// time ([RolesAndTeams.onList]), as ‹ and Escape do there.
  void toList() => state = state?.copyWith(onList: true);

  /// Opens the picked role's instructions to edit, full screen, as Edit
  /// does on the phone, once its file is read.
  void edit() {
    final shown = state;
    final file = shown?.file;
    if (shown == null || file == null) return;
    final draft = _draftNow ?? _begin(file);
    draft.before = (read: draft.read, yours: draft.yours);
    state = shown.copyWith(editing: true);
  }

  /// You typed [body] in the instructions open full screen: it's written
  /// with Done alone ([keep]).
  void type(String body) {
    final file = state?.file;
    if (file == null || file.body == body) return;
    _change(file.copyWith(body: body));
  }

  /// Writes what you typed as the picked role's instructions at once,
  /// closing their full screen, as Done does on the phone.
  void keep() {
    final draft = _draftNow;
    if (draft != null) {
      draft.before = null;
      _settle(draft);
    }
    _flush();
    state = state?.copyWith(editing: false);
  }

  /// Closes the instructions' full screen, writing nothing, as Back does on
  /// the phone: what you typed there goes.
  void stopEditing() {
    final shown = state;
    if (shown == null || !shown.editing) return;
    _putBackTyped();
    _flush();
    state = state?.copyWith(editing: false);
  }

  /// What you typed in the instructions open full screen goes, and what they
  /// were before comes back, on the file as it is now.
  void _putBackTyped() {
    final draft = _draftNow;
    final before = draft?.before;
    if (draft == null || before == null) return;
    final now = draft.now;
    draft
      ..before = null
      ..read = before.read
      ..yours = before.yours
      ..meet(now);
    _settle(draft);
  }

  /// Leaves it, saving the instructions you were writing.
  void leave() {
    if (state == null) return;
    _putBackTyped();
    _flush();
    _pickOnRead = false;
    _under = null;
    unawaited(_watch?.cancel());
    _watch = null;
    state = null;
  }

  /// A team saved as a template from Teams' + has come: reads the
  /// roles and teams again while it shows, and has what keeps a reading of
  /// them elsewhere read them again ([templateWritesProvider]).
  void reread() {
    ref.read(templateWritesProvider.notifier).wrote();
    _read();
  }

  /// Reads them again after a read that failed: the first role is picked
  /// once they come only where opening it asked for that and none came
  /// since ([_pickOnRead]), as on the desktop, never on the phone, whose
  /// lists open with none picked.
  void readAgain() {
    final shown = state;
    if (shown == null) return;
    state = shown.copyWith(failure: null);
    _read();
  }

  /// Reads the picked role's file again after a read that failed.
  void readFileAgain() {
    final shown = state;
    final picked = shown?.picked;
    if (shown == null || picked == null || picked.team) return;
    state = shown.copyWith(fileFailure: null);
    _readFile(picked);
  }

  Backend get _backend => ref.read(backendProvider);

  /// A file of theirs was written, came or went (A569), or may have before
  /// the watch began: what shows is read again, once what's being read has
  /// come, so that it shows no later for it. What couldn't be read waits for
  /// your click, as its words say.
  void _told() {
    if (_toRead) return;
    _toRead = true;
    unawaited(
      Future.wait([_listing, _filing]).whenComplete(() {
        _toRead = false;
        if (!ref.mounted) return;
        final shown = state;
        if (shown == null || shown.failure != null) return;
        _read();
        if (shown.picked case final picked? when shown.file != null) {
          _readFile(picked);
        }
      }),
    );
  }

  void _read() {
    if (state == null) return;
    _listing = _readLists();
  }

  /// Reads the roles and teams again, picking the first role, the
  /// project's own first, once a read lands while [_pickOnRead].
  Future<void> _readLists() async {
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
    final (:listed, :freed) = _withYours(
      shown.copyWith(roles: roles, teams: teams, failure: null),
    );
    // A team picked keeps its rows' keys, each by its name.
    state = listed.copyWith(
      rowKeys: switch (listed.team) {
        final team? => _keysAfter(shown.team, shown.rowKeys, team),
        null => null,
      },
      unsaved: _draftOf(project, listed.picked)?.unsaved,
    );
    // What waited for you goes, now that it no longer meets what changed.
    freed.forEach(_send);
    _pickListed();
  }

  /// [listed], as the server lists them, with what you wrote that their files
  /// don't hold: a team as you have it, made on its file as it is now, and one
  /// whose file is gone, a role too, in its place still, so that what you
  /// wrote in it isn't lost with it; and the teams [freed], which waited for
  /// you and no longer do.
  ({RolesAndTeams listed, List<_Draft> freed}) _withYours(
    RolesAndTeams listed,
  ) {
    final roles = [...?listed.roles];
    final teams = [...?listed.teams];
    final freed = <_Draft>[];
    for (final draft in [..._drafts]) {
      if (draft.project != listed.project?.id) continue;
      final waited = draft.waits;
      final team = teams.indexWhere((each) => _keyOf(each) == draft.key);
      final there = listed.lists(draft.key);
      if (!there) {
        draft.meet(null);
      } else if (draft.key.team) {
        draft.meet(teams[team]);
      }
      if (_done(draft)) {
        _drafts.remove(draft);
      } else if (there && draft.key.team) {
        teams[team] = draft.yours as TeamTemplate;
        if (waited && !draft.waits) freed.add(draft);
      } else if (!there) {
        int placeIn(Iterable<String> names) => names
            .takeWhile((name) => name.compareTo(draft.key.name) < 0)
            .length;
        switch (draft.yours) {
          case RoleFile(:final role):
            roles.insert(placeIn(roles.map((each) => each.name)), role);
          case final TeamTemplate yours:
            teams.insert(placeIn(teams.map((each) => each.name)), yours);
        }
      }
    }
    return (listed: listed.copyWith(roles: roles, teams: teams), freed: freed);
  }

  /// Picks [key], as a click on its row does, and shows it.
  void pick(TemplateKey key) {
    state = state?.copyWith(onList: false);
    _pick(key);
  }

  /// Picks [key], reading a role's file whole: what you wrote in it that its
  /// file doesn't hold shows at once, as it may have no file any more.
  void _pick(TemplateKey key) {
    if (state == null) return;
    _putBackTyped();
    _flush();
    final shown = state!;
    final draft = _draftOf(shown.project?.id, key);
    final picked = shown.copyWith(
      picked: key,
      file: switch (draft?.yours) {
        final RoleFile yours => yours,
        _ => null,
      },
      fileFailure: null,
      unsaved: draft?.unsaved,
      naming: null,
      editing: false,
    );
    state = picked.copyWith(
      rowKeys: switch (picked.team) {
        final team? => _keysFor(team),
        null => null,
      },
    );
    if (!key.team) _readFile(key);
  }

  void _readFile(TemplateKey key) => _filing = _readRole(key);

  /// Reads [key]'s file, once the writes asked before have landed, so that
  /// it's never older than them. It lands only as the newest reading of a
  /// file, while [key] is picked in the project it was read for and no
  /// write was asked since it was ([_reads]), under what you wrote in it.
  Future<void> _readRole(TemplateKey key) async {
    final read = _reads.begin(_RolesRead.file);
    final project = state?.project?.id;
    final RoleFile file;
    try {
      await _writes;
      file = await _backend.roleFile(key.name, key.place, project: project);
    } catch (error, stack) {
      final shown = state;
      // One read again as it shows stays: its lists say once it's gone.
      if (!ref.mounted || shown == null || !read.lands || shown.file != null) {
        return;
      }
      _report(error, stack, "while reading a role's file");
      state = shown.copyWith(fileFailure: error);
      return;
    }
    final shown = state;
    if (!ref.mounted || shown == null || !read.lands) return;
    final draft = _draftOf(project, key);
    if (draft != null) {
      draft.meet(file);
      _settle(draft);
      state = state?.copyWith(fileFailure: null);
      // What waited, or failed, goes now, unless you're writing still.
      if (_wait == null) _send(draft);
      return;
    }
    state = shown.copyWith(
      file: switch (shown.file) {
        final said? => _keepingEnds(said, file),
        null => file,
      },
      fileFailure: null,
    );
  }

  /// What you wrote in [key], in [project], that its file may not hold.
  _Draft? _draftOf(ProjectId? project, TemplateKey? key) => _drafts
      .where((each) => each.project == project && each.key == key)
      .firstOrNull;

  /// What you wrote in what is picked.
  _Draft? get _draftNow => _draftOf(state?.project?.id, state?.picked);

  /// Begins what you write in what is picked, which shows [file].
  _Draft _begin(TemplateFile file) {
    final draft = _Draft(
      state?.project?.id,
      state!.picked!,
      read: file,
      yours: file,
    );
    _drafts.add(draft);
    return draft;
  }

  /// Has what is picked, which shows [file], say [yours].
  void _change(TemplateFile yours, {TemplateFile? file, List<int>? rowKeys}) {
    final shows = file ?? state?.file;
    if (shows == null) return;
    // What you change stays in sight as the window narrows.
    if (state!.onList) state = state!.copyWith(onList: false);
    final draft = _draftNow ?? _begin(shows);
    draft.yours = yours;
    // What you wrote may no longer meet what changed in its file.
    if (draft.waits) draft.meet(draft.now);
    _show(draft, rowKeys: rowKeys);
  }

  /// Whether nothing of [draft] is left to save, or to put back.
  static bool _done(_Draft draft) =>
      draft.saved && (draft.gone || !draft.typing && !draft.waits);

  /// Shows [draft] as it stands, and lets it go once its file holds it, or
  /// is gone with nothing of yours left to write: it's listed no more then.
  void _settle(_Draft draft) {
    draft.yours = _asRead(draft.yours, draft.read);
    if (_done(draft)) {
      _drafts.remove(draft);
      if (draft.gone) return _takeOff(draft);
    }
    _show(draft);
  }

  /// Takes the role or the team of [draft] off its list, and off the screen
  /// where it's picked.
  void _takeOff(_Draft draft) {
    final shown = state;
    if (shown == null || shown.project?.id != draft.project) return;
    state = shown.copyWith(
      roles: shown.roles
          ?.where((role) => _roleKeyOf(role) != draft.key)
          .toList(),
      teams: shown.teams?.where((team) => _keyOf(team) != draft.key).toList(),
    );
    _pickListed();
  }

  /// Picks none once what is picked is listed no more, as its file is gone
  /// with nothing of yours in it, and then, or as opening it asked, the first
  /// role listed, the project's own first, where it shows one ([_pickOnRead]).
  void _pickListed() {
    final shown = state;
    if (shown == null) return;
    if (shown.picked case final picked? when !shown.lists(picked)) {
      _pickNone();
      _pickOnRead = _picksFirst;
    }
    if (!_pickOnRead) return;
    _pickOnRead = false;
    final first = [
      for (final place in TemplatePlace.values)
        for (final role in shown.roles ?? const <Role>[])
          if (role.placed == place) role,
    ].firstOrNull;
    if (first != null) _pick(_roleKeyOf(first));
  }

  void _show(_Draft draft, {List<int>? rowKeys}) {
    final shown = state;
    if (shown == null || shown.project?.id != draft.project) return;
    final picked = shown.picked == draft.key;
    state = switch (draft.yours) {
      final RoleFile yours when picked => shown.copyWith(
        file: yours,
        unsaved: draft.unsaved,
      ),
      final TeamTemplate yours => shown.copyWith(
        teams: [
          for (final each in shown.teams ?? const <TeamTemplate>[])
            _keyOf(each) == draft.key ? yours : each,
        ],
        rowKeys: picked
            ? rowKeys ?? _keysAfter(shown.team, shown.rowKeys, yours)
            : shown.rowKeys,
        unsaved: picked ? draft.unsaved : shown.unsaved,
      ),
      _ => shown,
    };
  }

  /// Writes [body] as the picked role's instructions, saved a moment after
  /// you stop.
  void write(String body) {
    final file = state?.file;
    if (file == null || file.body == body) return;
    _change(file.copyWith(body: body));
    _wait?.cancel();
    _wait = Timer(saveAfter, _flush);
  }

  /// Saves what you wrote in what is picked, at once ([_send]).
  void _flush() {
    _wait?.cancel();
    _wait = null;
    if (_draftNow case final draft?) _send(draft);
  }

  /// Saves [draft], after the writes before it, unless its save is on its way
  /// or it waits for you, and lists the roles again, as what they run on
  /// shows.
  void _send(_Draft draft) {
    if (draft.typing ||
        draft.waits ||
        draft.asked == null && draft.saved ||
        identical(draft.asked, draft.yours)) {
      return;
    }
    final asked = draft.asked = draft.yours;
    final place = draft.key.place;
    unawaited(
      _inTurn(() => _save(draft, place))
          .whenComplete(() {
            if (identical(draft.asked, asked)) draft.asked = null;
          })
          .then(
            (_) => ref.mounted ? _read() : null,
            onError: (Object error, StackTrace stack) {
              _report(
                error,
                stack,
                draft.key.team
                    ? 'while saving a team template'
                    : 'while saving a role',
              );
              if (ref.mounted) _read();
            },
          ),
    );
  }

  /// Writes [draft] in [place], where it stood as its save was asked, over
  /// its file as you read it and nothing else: where the file changed since,
  /// what you wrote is made on it as it is now, and written, or waits for you
  /// ([_Draft.meet]).
  Future<void> _save(_Draft draft, TemplatePlace place) async {
    while (!draft.typing && !draft.waits && !draft.saved) {
      final sent = draft.yours;
      final yours = _placed(sent, place);
      final version = draft.read.version;
      final TemplateFile saved;
      try {
        saved = switch (yours) {
          RoleFile() => await _backend.saveRole(
            yours.copyWith(version: version),
            project: draft.project,
          ),
          TeamTemplate() => await _backend.saveTeam(
            yours.copyWith(version: version),
            project: draft.project,
          ),
        };
      } on FileChanged {
        final now = await _fileNow(draft, place);
        if (!ref.mounted) return;
        draft.meet(now == null ? null : _placed(now, draft.key.place));
        _settle(draft);
        continue;
      }
      if (!ref.mounted) return;
      draft.read = _placed(saved, draft.key.place);
      // As its file has it, whatever the server calls what it runs on.
      if (identical(draft.yours, sent)) {
        draft.yours = switch ((sent, draft.read)) {
          (final RoleFile sent, final RoleFile read) => _keepingEnds(
            sent,
            read,
          ),
          (_, final read) => read,
        };
      }
      _settle(draft);
      // What you wrote meanwhile goes with its own save.
      return;
    }
  }

  /// [draft]'s file in [place] as it is now; null once it's gone.
  Future<TemplateFile?> _fileNow(_Draft draft, TemplatePlace place) async {
    final project = draft.project;
    final key = (name: draft.key.name, place: place, team: draft.key.team);
    if (key.team) {
      final teams = await _backend.teams(project: project);
      return teams.where((team) => _keyOf(team) == key).firstOrNull;
    }
    final roles = await _backend.roles(project: project);
    if (!roles.any((role) => _roleKeyOf(role) == key)) return null;
    return _backend.roleFile(key.name, key.place, project: project);
  }

  /// Save my changes: writes what you wrote over the file as it is now, or as a
  /// file again once it's gone, and closes the instructions open full screen,
  /// as Done does.
  void saveMine() {
    final draft = _draftNow;
    if (draft == null || !draft.waits) return;
    final theirs = draft.theirs;
    draft
      ..read = theirs ?? _withNoFile(draft.read)
      ..yours = theirs == null ? draft.yours : yoursOver(draft.yours, theirs)
      ..theirs = null
      ..gone = false
      ..before = null;
    _show(draft);
    _flush();
    state = state?.copyWith(editing: false);
  }

  /// Use the file's version: what you wrote goes, and its file shows as it
  /// is.
  void showTheFile() {
    final draft = _draftNow;
    final theirs = draft?.theirs;
    if (draft == null || theirs == null) return;
    draft
      ..read = theirs
      ..yours = theirs
      ..theirs = null
      ..before = draft.typing ? (read: theirs, yours: theirs) : null;
    _settle(draft);
  }

  /// Has the picked role run on [kind], [model] and [effort], written to
  /// its file at once: another agent takes back its model and effort, and
  /// an [effort] of `''`, as a model that takes none has, takes back its
  /// effort.
  void runOn({AgentKind? kind, String? model, String? effort}) {
    final file = state?.file;
    if (file == null) return;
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
    // What you wrote before it goes first; this carries it.
    _flush();
    _change(state!.file!.copyWith(role: changed));
    _flush();
  }

  /// Moves what is picked to [to], its file with it: the project's own
  /// or yours. It stands there at once, gliding to its place in the list,
  /// and its file moves once what you wrote in it is saved; refused, it
  /// goes back to where the server has it.
  void moveTo(TemplatePlace to) {
    final picked = state?.picked;
    final project = state?.project?.id;
    if (picked == null || project == null || picked.place == to) return;
    _flush();
    final shown = state!;
    final from = picked.place;
    final moved = (name: picked.name, place: to, team: picked.team);
    bool isMoving(String name, TemplatePlace place) =>
        name == picked.name && place == from;
    // One of its name there already: the server refuses it, and it stays
    // where it is meanwhile, as the list holds one of a name in a place.
    final taken = shown.lists(moved);
    final file = shown.file;
    final draft = _draftNow;
    void standsIn(TemplatePlace place) => draft
      ?..key = (name: picked.name, place: place, team: picked.team)
      ..read = _placed(draft.read, place)
      ..yours = _placed(draft.yours, place);
    if (!taken) {
      standsIn(to);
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
    final asked = _inTurn<TemplateFile>(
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
          _read();
          await _listing;
          if (!ref.mounted) return;
          if (taken) {
            _pick(moved);
            return;
          }
          // Its path as the server moved it, the words you see kept; the
          // file as it moved while none was read yet, as its reading,
          // asked before the move, never lands.
          final now = state;
          if (done is! RoleFile || now == null || now.picked != moved) return;
          if (_draftNow case final draft?) {
            draft.meet(done);
            _settle(draft);
            return;
          }
          state = now.copyWith(
            file: switch (now.file) {
              final said? => _keepingEnds(said, done),
              null => done,
            },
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
          if (!taken) standsIn(from);
          _read();
          await _listing;
          if (ref.mounted && state?.picked == moved) _pick(picked);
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
  }) => state = state?.copyWith(
    onList: true,
    naming: Naming(
      place: place,
      team: team,
      start: copy == null ? '' : '${copy.name}-copy',
      copy: copy,
    ),
  );

  /// Closes the name's field, giving nothing.
  void stopNaming() {
    final shown = state;
    if (shown == null || shown.naming == null) return;
    state = shown.copyWith(naming: null);
  }

  /// What a name says under its field where [naming]'s place has one of it
  /// already, as Save as a template's does.
  String _takenIn(Naming naming) {
    final what = naming.team ? 'team template' : 'role';
    return switch (naming.place) {
      TemplatePlace.project =>
        '${state?.project?.name ?? 'the project'} has a $what by that name',
      TemplatePlace.yours => 'You have a $what by that name',
    };
  }

  /// Gives the name in the field: a new role on Claude with no model,
  /// effort or instructions, or a team of a coordinator alone, or a copy,
  /// written where the field stands, and picked. A name that can't be a
  /// file's, or one its place has already, leaves the field open: what it
  /// returns says why (A569); null once it's given.
  String? name(String typed) {
    final naming = state?.naming;
    if (naming == null) return null;
    final made = memberNameOf(typed);
    if (made == null) return namesTakeWords;
    final key = (name: made, place: naming.place, team: naming.team);
    if (state!.lists(key)) return _takenIn(naming);
    // A copy takes what you wrote in what it copies, saved first, or as you
    // have it where it can't be.
    _flush();
    final shown = state!;
    final project = shown.project?.id;
    final copied = _draftOf(project, naming.copy);
    // A new one runs on the first agent on the PC, read once the registry has
    // come (A147, A652); a copy on what it copies.
    Future<AgentKind> first() => launchAgentOf(ref, null);
    final Future<Object> asked;
    if (naming.team) {
      final copy = shown.teams
          ?.where((team) => _keyOf(team) == naming.copy)
          .firstOrNull;
      asked = _inTurn(() async {
        final team =
            (copy ??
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
                  version: TemplateFile.none,
                );
        return _backend.saveTeam(team, project: project);
      });
    } else {
      final copy = naming.copy;
      asked = _inTurn(() async {
        final file = switch (copied?.yours) {
          final RoleFile yours when copied!.waits => yours,
          _ when copy != null => await _backend.roleFile(
            copy.name,
            copy.place,
            project: project,
          ),
          _ => RoleFile(
            role: Role(name: made, agent: await first()),
            body: '',
          ),
        };
        return _backend.saveRole(
          file.copyWith(
            role: file.role.copyWith(
              name: made,
              place: naming.place,
              path: null,
              replaced: false,
            ),
            version: TemplateFile.none,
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
          _read();
          await _listing;
          // One you're naming next keeps its field.
          if (ref.mounted && state?.naming == null) pick(key);
        },
        onError: (Object error, StackTrace stack) {
          if (error is FileChanged) {
            // An agent made one of its name meanwhile: it's yours to change.
            if (!ref.mounted || state?.project?.id != project) return;
            _read();
            if (state?.naming != null) return;
            state = state?.copyWith(
              naming: Naming(
                place: naming.place,
                team: naming.team,
                start: made,
                copy: naming.copy,
                refusal: _takenIn(naming),
              ),
            );
            return;
          }
          _report(
            error,
            stack,
            naming.team
                ? 'while writing a team template'
                : 'while writing a role',
          );
        },
      ),
    );
    return null;
  }

  /// Writes the picked team template with [rows] as its agents, its
  /// coordinator first, at once, each row keeping its key as the others
  /// come and go. One you left as it was is written as its file has it, by
  /// the name it shows: what it runs on stays its role's.
  void changeRows(List<TeamRow> rows) {
    final shown = state;
    final team = shown?.team;
    if (shown == null || team == null || rows.isEmpty) return;
    final before = [team.coordinator, ...team.members];
    final drawn = rowsOf(
      team,
      shown.roles ?? const [],
      seed: (_, _) => '',
      key: 0,
    );
    TeamAgent agentOf(TeamRow row) {
      final agent = row.agent.copyWith(seed: null);
      final at = shown.rowKeys?.indexOf(row.key) ?? -1;
      if (at < 0 || agent != drawn[at].agent.copyWith(seed: null)) return agent;
      return at == 0 ? before[at] : before[at].copyWith(name: agent.name);
    }

    _change(
      team.copyWith(
        coordinator: agentOf(rows.first),
        members: [for (final row in rows.skip(1)) agentOf(row)],
      ),
      file: team,
      rowKeys: [for (final row in rows) row.key],
    );
    _flush();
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
/// replaces struck; and what it picked, edited where it stands. In a window
/// too narrow for both, one of the two shows at a time, as on the phone: the
/// list, and what you pick in its place, its ‹ going back to the list (A649).
///
/// Escape goes back to what you had open as it opened ([RolesView.back];
/// navigation.md, *‹ goes up one level*; A569), a name's field that shows
/// first, then what shows in the list's place.
class RolesTeamsView extends HookConsumerWidget {
  const RolesTeamsView({super.key});

  /// How wide the list is, as drawn.
  static const listWidth = 240.0;

  /// The least room what is picked takes beside the list.
  static const _least = 320.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final shown = ref.watch(rolesViewProvider);
    final route = ModalRoute.of(context);
    // Whether the list and what is picked stand side by side, as last laid
    // out.
    final beside = useRef(true);
    useEffect(
      () => EscapeOrder.join(() {
        final shown = ref.read(rolesViewProvider);
        if (shown == null || !(route?.isCurrent ?? true)) return false;
        final views = ref.read(rolesViewProvider.notifier);
        if (shown.naming != null) {
          views.stopNaming();
        } else if (!beside.value && !shown.onList) {
          views.toList();
        } else {
          views.back();
        }
        return true;
      }),
      [route],
    );
    if (shown == null) return const SizedBox.shrink();
    final palette = Palette.of(context);
    return ColoredBox(
      color: palette.page,
      child: WidthBuilder(
        builder: (context, width) {
          final both = beside.value = width >= listWidth + _least;
          final list = TemplateList(shown: shown);
          return Stack(
            fit: StackFit.expand,
            children: [
              Positioned(
                left: 0,
                top: 0,
                bottom: 0,
                width: both ? listWidth : width,
                child: _InTurn(
                  shows: both || shown.onList,
                  atOnce: both,
                  rise: -viewRise,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: both
                          ? PixelBorder.of(
                              context,
                              right: BorderSide(color: palette.line),
                            )
                          : null,
                    ),
                    child: list,
                  ),
                ),
              ),
              Positioned(
                left: both ? listWidth : 0,
                top: 0,
                bottom: 0,
                right: 0,
                child: _InTurn(
                  shows: both || !shown.onList,
                  atOnce: both,
                  rise: viewRise,
                  child: _Picked(
                    shown: shown,
                    hidden: !both && shown.onList,
                    onBack: both
                        ? null
                        : ref.read(rolesViewProvider.notifier).toList,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}

/// What is picked in Roles and teams. Another role or team picked fades in as
/// the one before fades out; one moved to the other place stays (motion.md, the
/// rule). [hidden] while the list stands in its place, which [onBack] goes
/// back to: one picked there comes in alone, the one before out of sight.
class _Picked extends HookConsumerWidget {
  const _Picked({
    required this.shown,
    required this.hidden,
    required this.onBack,
  });

  final RolesAndTeams shown;
  final bool hidden;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final known = switch (shown.picked) {
      final picked? => shown.knownAs(picked),
      null => null,
    };
    final before = useRef((known: known, hidden: hidden));
    // How many were picked out of sight.
    final alone = useRef(0);
    if (before.value.hidden && before.value.known != known) alone.value++;
    before.value = (known: known, hidden: hidden);
    return AnimatedSwitcher(
      key: ValueKey(alone.value),
      duration: Motion.of(context).medium,
      switchInCurve: Motion.curve,
      switchOutCurve: Motion.reverseCurve,
      layoutBuilder: (current, previous) =>
          Stack(fit: StackFit.expand, children: [...previous, ?current]),
      child: KeyedSubtree(
        key: ValueKey(known),
        child: switch (shown.picked) {
          // Until they're read, Ruddr's face once they've been on their way a
          // while, and the first role fades in as it goes (loading.md).
          null => WaitsFor(
            wait: templatesWait(ref, shown),
            builder: (_) => const SizedBox(),
          ),
          (team: true, name: _, place: _) => _TeamPane(
            shown: shown,
            onBack: onBack,
          ),
          _ => _RolePane(shown: shown, onBack: onBack),
        },
      ),
    );
  }
}

/// [child], one of two views that take each other's place, while it [shows]:
/// it fades in, moving [rise] of its height, and only fades as it goes
/// (motion.md, *Another view fades in*). Out of sight it's kept as it was, and
/// it's the same view beside the other as in its place, so that what you write
/// in it keeps its caret as the window narrows and widens. [atOnce], with both
/// side by side, neither moves; nor as the window's width parts them.
class _InTurn extends HookWidget {
  const _InTurn({
    required this.shows,
    required this.atOnce,
    required this.rise,
    required this.child,
  });

  final bool shows;
  final bool atOnce;
  final double rise;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final controller = useAnimationController(initialValue: shows ? 1 : 0)
      ..duration = Motion.of(context).medium;
    final share = useMemoized(() => Motion.curved(controller), [controller]);
    useEffect(() => share.dispose, [share]);
    final hidden = useState(!shows);
    useEffect(() {
      void ended(AnimationStatus status) => hidden.value = status.isDismissed;
      controller.addStatusListener(ended);
      return () => controller.removeStatusListener(ended);
    }, [controller]);
    final wasAtOnce = usePrevious(atOnce) ?? true;
    useEffect(() {
      if (atOnce || wasAtOnce) {
        controller.value = shows ? 1 : 0;
      } else {
        shows ? controller.forward() : controller.reverse();
      }
      return null;
    }, [shows, atOnce]);
    return OutOfSight(
      hidden: !shows && hidden.value,
      leaving: !shows,
      child: IgnorePointer(
        ignoring: !shows,
        child: ExcludeSemantics(
          excluding: !shows,
          child: FadeTransition(
            opacity: share,
            child: SlideTransition(
              position: Tween(
                begin: Offset(0, shows ? rise : 0),
                end: Offset.zero,
              ).animate(share),
              child: child,
            ),
          ),
        ),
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
      key: ObjectKey(naming),
      start: naming.start,
      refusal: naming.refusal,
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
                  child: _RowWords(
                    apart: phone ? 12 : 8,
                    name: name,
                    nameStyle: TextStyle(
                      fontSize: phone ? sizes.rowName : FontSizes.s,
                      fontWeight: picked ? FontWeight.w500 : FontWeight.w400,
                      color: replaced ? palette.ink3 : palette.ink,
                      decoration: replaced ? TextDecoration.lineThrough : null,
                      decorationColor: palette.ink4,
                    ),
                    detail: detail,
                    detailStyle: TextStyle(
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

/// A row's words in the list: its [name], and its [detail] at its end,
/// [apart] from it. Short of room, the name ends in …; with the phone's text
/// larger the detail does, the name whole while the row holds it, so that a
/// row is cut at its end alone (A649).
class _RowWords extends StatelessWidget {
  const _RowWords({
    required this.apart,
    required this.name,
    required this.nameStyle,
    required this.detail,
    required this.detailStyle,
  });

  final double apart;
  final String name;
  final TextStyle nameStyle;
  final String detail;
  final TextStyle detailStyle;

  @override
  Widget build(BuildContext context) {
    Widget line(String words, TextStyle style) =>
        Text(words, maxLines: 1, overflow: TextOverflow.ellipsis, style: style);
    final named = line(name, nameStyle);
    final detailed = line(detail, detailStyle);
    if (!TextSize.larger(context)) {
      return Row(
        spacing: apart,
        children: [
          Expanded(child: named),
          detailed,
        ],
      );
    }
    return LayoutBuilder(
      builder: (context, room) {
        final left =
            room.maxWidth -
            apart -
            lineWidthOf(context, name, style: nameStyle);
        // With no room for a few of its letters, it says nothing.
        final least = 2 * TextSize.line(context, detailStyle.fontSize!);
        return Row(
          children: [
            Expanded(child: named),
            if (left >= least) ...[
              SizedBox(width: apart),
              ConstrainedBox(
                constraints: BoxConstraints(maxWidth: left),
                child: detailed,
              ),
            ],
          ],
        );
      },
    );
  }
}

/// The field a new role's or team's name, or a copy's, is given in, at the
/// head of its place's group: Enter gives it, Esc leaves it. One that can't
/// be given stays, with why under it, as Save as a template's does, until you
/// change it (A569). Left for something else, it gives the name you typed
/// where it can, else closes and makes nothing.
class _NameRow extends HookWidget {
  const _NameRow({
    super.key,
    required this.start,
    required this.refusal,
    required this.onName,
    required this.onLeave,
  });

  final String start;

  /// Why [start] can't be given, as it comes back ([Naming.refusal]).
  final String? refusal;

  /// Gives a name, and says why where it can't ([RolesView.name]).
  final String? Function(String typed) onName;
  final VoidCallback onLeave;

  @override
  Widget build(BuildContext context) {
    final palette = Palette.of(context);
    final field = useTextEditingController(text: start);
    final focus = useFocusNode(debugLabel: 'Template name');
    final refusal = useState(this.refusal);
    // What it says goes as you change the name.
    useEffect(() {
      var last = field.text;
      void changed() {
        if (field.text == last) return;
        last = field.text;
        refusal.value = null;
      }

      field.addListener(changed);
      return () => field.removeListener(changed);
    }, [field]);
    void left() {
      // The window's own loss of the keys, as another takes them, leaves
      // nothing: they come back to it.
      final app = WidgetsBinding.instance.lifecycleState;
      if (focus.hasFocus || app != null && app != AppLifecycleState.resumed) {
        return;
      }
      if (field.text == start || onName(field.text) != null) onLeave();
    }

    final leaving = useRef(left)..value = left;
    useEffect(() {
      void moved() => leaving.value();
      focus.addListener(moved);
      return () => focus.removeListener(moved);
    }, [focus]);
    // On the phone, a row's height from the screen's side, in its words.
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SizedBox(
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
                onKeep: () {
                  final why = onName(field.text);
                  if (why == null) return;
                  refusal.value = why;
                  // The keyboard's Done lets the keys go.
                  focus.requestFocus();
                },
                onLeave: onLeave,
              ),
            ),
          ),
        ),
        // Why the name stays, under it, opening in and folding away.
        Fold(
          fades: true,
          child: switch (refusal.value) {
            final refused? => Padding(
              padding: phone
                  ? const EdgeInsets.fromLTRB(
                      SheetSizes.side,
                      0,
                      SheetSizes.side,
                      8,
                    )
                  : const EdgeInsets.fromLTRB(10, 4, 10, 6),
              child: Text(
                refused,
                style: TextStyle(
                  fontSize: phone ? FontSizes.m : FontSizes.s,
                  color: palette.negative,
                ),
              ),
            ),
            null => null,
          },
        ),
      ],
    );
  }
}

/// What is picked's head: where it lives and its name, which read as one
/// selection (`ReadSelection`; L179), copied a line each, its path whole
/// even when its line cuts it short ([CutLine]). Its place's chip and
/// Duplicate keep their presses.
class _Head extends StatelessWidget {
  const _Head({required this.shown, required this.path, required this.onBack});

  final RolesAndTeams shown;
  final String? path;

  /// Goes back to the list, where what is picked stands in its place; null
  /// beside it.
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context) => ReadSelection(
    child: SelectionLines(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          Row(
            spacing: 6,
            children: [
              if (onBack case final back?)
                PanelBack(label: 'Back to the list', onPressed: back),
              Expanded(
                child: TemplatePlaceLine(shown: shown, path: path),
              ),
            ],
          ),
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
  const _RolePane({required this.shown, required this.onBack});

  final RolesAndTeams shown;
  final VoidCallback? onBack;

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
          _Head(shown: shown, path: file?.role.path, onBack: onBack),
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
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Expanded(
                    child: RoleInstructions(
                      key: ValueKey((file.role.name, file.role.placed)),
                      body: file.body,
                      onWrite: views.write,
                    ),
                  ),
                  UnsavedLine(shown.unsaved),
                ],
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

/// Why what you wrote in a role or a team template isn't in its file (A569),
/// under its instructions or its agents: its file changed where you changed
/// it, and when, or it's missing, then Save my changes, which writes yours
/// over it, and Use the file's version, which takes yours back; on the phone
/// the two on a line of their own. In a composer's words for what it couldn't send, it
/// opens in as it comes and folds away as either is chosen, or as what you
/// write no longer meets what changed.
class UnsavedLine extends ConsumerWidget {
  const UnsavedLine(
    this.unsaved, {
    super.key,
    this.padding = const EdgeInsets.only(top: 6),
  });

  final Unsaved? unsaved;
  final EdgeInsets padding;

  static String _changed(DateTime at, DateTime now) {
    final hour = hourLabel(at);
    // Its time today, else its day too.
    return stampLabel(at, now) == hour
        ? 'Its file changed at $hour.'
        : 'Its file changed ${sinceTimeLabel(at, now)}.';
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) => Fold(
    fades: true,
    child: switch (unsaved) {
      null => null,
      final unsaved => Padding(
        padding: padding,
        child: _says(context, ref, unsaved),
      ),
    },
  );

  Widget _says(BuildContext context, WidgetRef ref, Unsaved unsaved) {
    final views = ref.read(rolesViewProvider.notifier);
    final style = TextStyle(
      fontSize: FontSizes.xs,
      height: 1.35,
      color: Palette.of(context).ink3,
    );
    InlineSpan act(String label, VoidCallback onTap) => AmongWords(
      alignment: PlaceholderAlignment.baseline,
      baseline: TextBaseline.alphabetic,
      child: QueueLink(label: label, style: style, onTap: onTap),
    );
    final why = [
      switch (unsaved) {
        Unsaved(gone: true) => "The role's file is missing.",
        Unsaved(:final at?) => _changed(at, ref.read(clockProvider).now()),
        _ => 'Its file changed.',
      },
      "Your changes aren't saved.",
    ].join(' ');
    final acts = [
      act('Save my changes', views.saveMine),
      if (!unsaved.gone) ...[
        const TextSpan(text: ' · '),
        act("Use the file's version", views.showTheFile),
      ],
    ];
    if (FormFactor.of(context) != FormFactor.phone) {
      return Text.rich(
        TextSpan(text: '$why · ', children: acts),
        style: style,
      );
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: 4,
      children: [
        Text(why, style: style),
        // The room at the first one's side stands out of its words' edge.
        Transform.translate(
          offset: const Offset(-QueueLink.room / 2, 0),
          child: Text.rich(TextSpan(children: acts), style: style),
        ),
      ],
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
    final effort = lists == null
        ? inherited
        : lists.effortForCard(model, inherited);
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
        ofFile: true,
        // The effort it shows stays unwritten, unless the model doesn't
        // take it (picker.md, *Effort*).
        onModel: (picked, taken) =>
            onRunOn(model: picked, effort: taken == effort ? null : taken),
        onEffort: (effort) => onRunOn(effort: effort),
        foot: const TextSpan(
          text:
              'Saved to its file. Agents in this role use it from their next '
              'start.',
        ),
      ),
    );
  }
}

/// A role's instructions, its file's body (`.md`): in the well, in the
/// mono type, edited in place, saved a moment after you stop. On the phone
/// they take the whole screen to edit (page 68's `#ph-edit`): on the page,
/// at the editor's size, the cursor at their end and the keyboard up as
/// they open, [onWrite] told each change, which Done writes. They follow
/// [body] as an agent writes its file, the cursor staying in its words
/// (A569). Escape lets go of the keys first, as in any box you write in.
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
    final focus = useFocusNode(debugLabel: 'Role instructions');
    final latest = useRef(body)..value = body;
    useEffect(() {
      if (field.text == body) return null;
      // After the frame, as its field draws as it changes.
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final body = latest.value;
        if (!context.mounted || field.text == body) return;
        field.value = TextEditingValue(
          text: body,
          selection: selectionIn(body, was: field.value),
        );
      });
      return null;
    }, [body]);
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
          child: CallbackShortcuts(
            bindings: {
              const SingleActivator(LogicalKeyboardKey.escape): focus.unfocus,
            },
            child: TextField(
              textCapitalization: sentenceCapitalization,
              controller: field,
              focusNode: focus,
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
      ),
    );
  }
}

/// The selection of the text [was], in [text], what it became: each end stays
/// in the words it stood in, or where what it stood in changed ([offsetIn]).
TextSelection selectionIn(String text, {required TextEditingValue was}) {
  if (!was.selection.isValid) return was.selection;
  int at(int offset) => offsetIn(text, was: was.text, offset: offset);
  return was.selection.copyWith(
    baseOffset: at(was.selection.baseOffset),
    extentOffset: at(was.selection.extentOffset),
  );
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
            using.isEmpty ? 'No agent uses it yet' : 'In use by',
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
        Text('· they use a change from their next start', style: said),
      ],
    );
  }
}

/// A team template picked: where it lives, its name, and its agents as New
/// team draws them, each change written to its file at once.
class _TeamPane extends ConsumerWidget {
  const _TeamPane({required this.shown, required this.onBack});

  final RolesAndTeams shown;
  final VoidCallback? onBack;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final team = shown.team;
    return Padding(
      padding: const EdgeInsets.fromLTRB(28, 18, 28, 22),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: 12,
        children: [
          _Head(shown: shown, path: team?.path, onBack: onBack),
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
    final agents = TeamRows(
      rows: rows,
      roles: roles,
      colors: AvatarPalettes.of(shown.project?.palette ?? ProjectPalette.teal),
      inside: team.label,
      ofFile: true,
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
        (agent) =>
            (agent.agent ?? ref.read(agentsProvider).value?.first) == kind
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
            // The role's file's, else none: it stands on the first agent on
            // the PC (A147, A652).
            agent: rolesToTake(
              roles,
            ).where((each) => each.name == role).firstOrNull?.agent,
          ),
        ),
      ]),
    );
    final phone = FormFactor.of(context) == FormFactor.phone;
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        agents,
        UnsavedLine(
          shown.unsaved,
          padding: EdgeInsets.fromLTRB(
            phone ? SheetSizes.side : 6,
            6,
            phone ? SheetSizes.side : 6,
            0,
          ),
        ),
      ],
    );
  }
}
